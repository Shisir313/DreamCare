"""Tests for plans, membership state machine, entitlements, and dual-layer expiry enforcement."""

from datetime import timedelta
from importlib import import_module
from types import SimpleNamespace

import pytest
from django.apps import apps
from django.contrib.auth import get_user_model
from django.core.exceptions import ValidationError
from django.db import connection
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient

from consent.models import ConsentPolicy, ConsentRecord
from consent.services import initialize_default_policies
from memberships.models import Membership, MembershipStatus, PlanCode
from memberships.services import (
    activate_membership,
    consume_checkin_entitlement,
    consume_consultation_entitlement,
    create_pending_membership,
    expire_outdated_memberships,
    get_active_membership_with_expiry_check,
    get_active_plans,
    grant_free_trial,
    seed_default_plans,
)

User = get_user_model()


@pytest.fixture
def api_client():
    """Return an unauthenticated DRF APIClient instance."""
    return APIClient()


@pytest.fixture
def user(db):
    """Create a test patient with default plans and mandatory consent records."""
    user = User.objects.create_user(
        email="sujana@example.com",
        password="Password123!",
        name="Sujana Shrestha",
    )
    initialize_default_policies()
    seed_default_plans()

    # Satisfy consent gates required by authenticated API views.
    for p in ConsentPolicy.objects.filter(is_mandatory=True):
        ConsentRecord.objects.create(
            user=user,
            policy_type=p.policy_type,
            policy_version=p.version,
            ip_hash="ip_hash",
            user_agent_hash="ua_hash",
        )
    return user


@pytest.mark.django_db
def test_list_plans_with_integer_paisa(api_client):
    """Verify public plan listing returns integer paisa and NPR rupee pricing."""
    url = reverse("api_v1:plans_direct")
    response = api_client.get(url)
    assert response.status_code == status.HTTP_200_OK
    data = response.json()
    assert len(data) >= 3

    # Check pricing in integer paisa and rupees
    basic = next(p for p in data if p["code"] == "basic")
    assert basic["price_paisa"] == 39900
    assert basic["price_npr"] == 399.0
    assert basic["duration_days"] == 28
    assert basic["consultations_included"] == 1
    assert basic["checkins_included"] == 4


@pytest.mark.django_db
def test_select_plan_and_activate_lifecycle(api_client, user):
    """Verify plan selection creates a PENDING membership and activation grants entitlements."""
    api_client.force_authenticate(user=user)

    # 1. Select Premium Plan -> PENDING
    select_url = reverse("api_v1:memberships:select_plan")
    response = api_client.post(select_url, {"plan_code": PlanCode.PREMIUM}, format="json")
    assert response.status_code == status.HTTP_201_CREATED
    data = response.json()
    assert data["status"] == "pending"
    assert data["is_currently_active"] is False

    membership_id = data["id"]
    membership = Membership.objects.get(id=membership_id)
    assert membership.status == MembershipStatus.PENDING

    # 2. Activate membership (simulates payment verification in M5)
    activated = activate_membership(membership)
    assert activated.status == MembershipStatus.ACTIVE
    assert activated.is_currently_active is True
    assert activated.consultations_remaining == 2
    assert activated.checkins_remaining == 4
    assert activated.end_date > timezone.now() + timedelta(days=27)

    # 3. Verify GET /current/ reflects active membership
    current_url = reverse("api_v1:memberships:current_membership")
    current_resp = api_client.get(current_url)
    assert current_resp.status_code == status.HTTP_200_OK
    assert current_resp.json()["status"] == "active"
    assert current_resp.json()["consultations_remaining"] == 2


@pytest.mark.django_db
def test_request_time_expiry_enforcement(user):
    """Verify request-time checks expire an active membership past its end_date."""
    membership = create_pending_membership(user, PlanCode.BASIC)
    activate_membership(membership)

    # Fast forward end_date to 1 hour in the past
    membership.end_date = timezone.now() - timedelta(hours=1)
    membership.save(update_fields=["end_date"])

    # Querying with request-time check enforces transition to expired
    active_m = get_active_membership_with_expiry_check(user)
    assert active_m is None

    # Verify database record transitioned to expired
    membership.refresh_from_db()
    assert membership.status == MembershipStatus.EXPIRED


@pytest.mark.django_db
def test_scheduled_expiry_job(user):
    """Verify the batch expiry task marks overdue active memberships as EXPIRED."""
    membership = create_pending_membership(user, PlanCode.BASIC)
    activate_membership(membership)

    # Move end_date to past
    membership.end_date = timezone.now() - timedelta(days=1)
    membership.save(update_fields=["end_date"])

    # Run background job
    expired_count = expire_outdated_memberships()
    assert expired_count == 1

    membership.refresh_from_db()
    assert membership.status == MembershipStatus.EXPIRED


@pytest.mark.django_db
def test_entitlement_consumption_and_guard(user):
    """Verify consultation and check-in counters decrement and reject when exhausted."""
    membership = create_pending_membership(user, PlanCode.BASIC)
    activate_membership(membership)
    assert membership.consultations_remaining == 1

    # 1. Consume the 1 included consultation
    consume_consultation_entitlement(user)
    membership.refresh_from_db()
    assert membership.consultations_remaining == 0

    # 2. Attempting to consume with 0 remaining raises ValidationError
    with pytest.raises(ValidationError, match="You have no remaining consultation credits"):
        consume_consultation_entitlement(user)

    # 3. Test check-in consumption
    assert membership.checkins_remaining == 4
    consume_checkin_entitlement(user)
    membership.refresh_from_db()
    assert membership.checkins_remaining == 3


@pytest.mark.django_db
def test_free_trial_is_one_time_and_not_listed_as_a_paid_plan(user):
    """Verify free trial is granted once, hidden from paid plans, and sets trial quotas."""
    trial = grant_free_trial(user)

    assert trial is not None
    assert trial.plan.code == PlanCode.FREE_TRIAL
    assert trial.plan.price_paisa == 0
    assert trial.end_date - trial.start_date == timedelta(days=30)
    # Free trial allows unlimited consultations without tracking a numeric counter.
    assert trial.consultations_remaining == 0
    assert trial.checkins_remaining == 4
    assert trial.is_currently_active
    assert PlanCode.FREE_TRIAL not in {plan.code for plan in get_active_plans()}
    assert grant_free_trial(user).id == trial.id


@pytest.mark.django_db
def test_existing_patient_backfill_grants_a_full_trial_once(user):
    """Verify data migrations idempotently backfill one full 30-day trial per existing patient."""
    initial_trial_migration = import_module(
        "memberships.migrations.0002_free_trial_plan_and_existing_trials"
    )
    expanded_trial_migration = import_module(
        "memberships.migrations.0004_expand_free_trial_entitlements"
    )
    schema_editor = SimpleNamespace(connection=connection)

    # Invoke twice to confirm the backfill migration is safe to re-run without duplicates.
    initial_trial_migration.grant_trials_to_existing_patients(apps, schema_editor)
    initial_trial_migration.grant_trials_to_existing_patients(apps, schema_editor)
    expanded_trial_migration.expand_free_trial_entitlements(apps, schema_editor)

    trial = Membership.objects.get(user=user, plan__code=PlanCode.FREE_TRIAL)
    assert trial.status == MembershipStatus.ACTIVE
    assert trial.consultations_remaining == 0
    assert trial.checkins_remaining == 4
    assert trial.end_date - trial.start_date == timedelta(days=30)
    assert Membership.objects.filter(user=user, plan__code=PlanCode.FREE_TRIAL).count() == 1


@pytest.mark.django_db
def test_free_trial_does_not_replace_an_active_paid_membership(user):
    """Verify granting a trial queues it as PENDING until the active paid plan ends."""
    paid_membership = create_pending_membership(user, PlanCode.BASIC)
    activate_membership(paid_membership)

    trial = grant_free_trial(user)
    assert trial.status == MembershipStatus.PENDING
    assert trial.start_date == paid_membership.end_date
    assert get_active_membership_with_expiry_check(user).id == paid_membership.id


@pytest.mark.django_db
def test_queued_trial_activates_when_paid_membership_expires(user):
    """Verify a queued free trial activates automatically once the paid plan expires."""
    paid_membership = create_pending_membership(user, PlanCode.BASIC)
    activate_membership(paid_membership)
    trial = grant_free_trial(user)

    trial.start_date = timezone.now() - timedelta(minutes=1)
    trial.save(update_fields=["start_date"])
    paid_membership.end_date = timezone.now() - timedelta(minutes=1)
    paid_membership.save(update_fields=["end_date"])
    consume_consultation_entitlement(user)

    paid_membership.refresh_from_db()
    trial.refresh_from_db()
    assert paid_membership.status == MembershipStatus.EXPIRED
    assert trial.status == MembershipStatus.ACTIVE
    assert trial.consultations_remaining == 0


@pytest.mark.django_db
def test_cancelling_paid_membership_starts_queued_trial(user):
    """Verify cancelling an active paid membership immediately activates a queued free trial."""
    paid_membership = create_pending_membership(user, PlanCode.BASIC)
    activate_membership(paid_membership)
    trial = grant_free_trial(user)

    paid_membership.cancel()
    active_membership = get_active_membership_with_expiry_check(user)

    trial.refresh_from_db()
    assert active_membership.id == trial.id
    assert trial.status == MembershipStatus.ACTIVE


@pytest.mark.django_db
def test_membership_cancellation(api_client, user):
    """Verify the cancel endpoint transitions an active membership and stores the reason."""
    api_client.force_authenticate(user=user)
    membership = create_pending_membership(user, PlanCode.BASIC)
    activate_membership(membership)

    cancel_url = reverse(
        "api_v1:memberships:cancel_membership", kwargs={"membership_id": membership.id}
    )
    response = api_client.post(cancel_url, {"reason": "Personal reasons"}, format="json")
    assert response.status_code == status.HTTP_200_OK
    assert response.json()["status"] == "cancelled"

    membership.refresh_from_db()
    assert membership.status == MembershipStatus.CANCELLED
    assert membership.cancellation_reason == "Personal reasons"
