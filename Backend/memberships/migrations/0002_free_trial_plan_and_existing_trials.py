from datetime import timedelta

from django.conf import settings
from django.db import migrations
from django.db.models import Q
from django.utils import timezone

FREE_TRIAL_PLAN = {
    "name": "Free Trial",
    "description": "A 30-day trial with one dermatologist consultation and no payment required.",
    "price_paisa": 0,
    "currency": "NPR",
    "duration_days": 30,
    "consultations_included": 1,
    "checkins_included": 0,
    "features": ["1 free dermatologist consultation during the 30-day trial"],
    "is_active": False,
}


def grant_trials_to_existing_patients(apps, schema_editor):
    User = apps.get_model(*settings.AUTH_USER_MODEL.split("."))
    Plan = apps.get_model("memberships", "Plan")
    Membership = apps.get_model("memberships", "Membership")
    database = schema_editor.connection.alias

    plan, _ = Plan.objects.using(database).get_or_create(
        code="free_trial",
        defaults=FREE_TRIAL_PLAN,
    )
    now = timezone.now()

    patients = User.objects.using(database).filter(role="patient").iterator()
    for patient in patients:
        has_trial = Membership.objects.using(database).filter(
            user_id=patient.pk,
            plan_id=plan.pk,
        ).exists()
        if has_trial:
            continue

        active_membership = (
            Membership.objects.using(database)
            .filter(user_id=patient.pk, status="active")
            .filter(Q(end_date__isnull=True) | Q(end_date__gt=now))
            .order_by("-end_date")
            .first()
        )
        if active_membership and active_membership.end_date is None:
            continue

        start_date = active_membership.end_date if active_membership else now
        Membership.objects.using(database).create(
            user_id=patient.pk,
            plan_id=plan.pk,
            status="pending" if start_date > now else "active",
            start_date=start_date,
            end_date=start_date + timedelta(days=plan.duration_days),
            consultations_remaining=plan.consultations_included,
            checkins_remaining=0,
            activated_at=now if start_date <= now else None,
        )


class Migration(migrations.Migration):
    dependencies = [
        ("memberships", "0001_initial"),
    ]

    operations = [
        migrations.RunPython(
            grant_trials_to_existing_patients,
            reverse_code=migrations.RunPython.noop,
        ),
    ]
