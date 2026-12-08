"""Data migration to grant 1 month of free Premium access to all existing users."""

from datetime import timedelta

from django.db import migrations
from django.utils import timezone


def grant_free_premium_to_existing_users(apps, schema_editor):
    User = apps.get_model("accounts", "User")
    Plan = apps.get_model("memberships", "Plan")
    Membership = apps.get_model("memberships", "Membership")

    premium_plan, _ = Plan.objects.get_or_create(
        code="premium",
        defaults={
            "name": "Premium Plan",
            "description": "Comprehensive dermatology care with 2 video consultations and routine reviews.",
            "price_paisa": 49900,
            "currency": "NPR",
            "duration_days": 28,
            "consultations_included": 2,
            "checkins_included": 4,
            "features": [
                "2 Video Consultations with verified Dermatologist",
                "4 Weekly Photo Skin Check-ins",
                "Priority Dermatologist Routine Review",
                "Prescription Access & Follow-up Guidance",
                "Full Hydration & Lifestyle Insights",
            ],
            "is_active": True,
        },
    )

    now = timezone.now()
    active_user_ids = set(
        Membership.objects.filter(status="active", end_date__gt=now).values_list(
            "user_id", flat=True
        )
    )

    to_create = []
    for user in User.objects.filter(is_active=True):
        if user.id in active_user_ids:
            continue
        to_create.append(
            Membership(
                user=user,
                plan=premium_plan,
                status="active",
                activated_at=now,
                start_date=now,
                end_date=now + timedelta(days=30),
                consultations_remaining=premium_plan.consultations_included,
                checkins_remaining=premium_plan.checkins_included,
                auto_renew=False,
            )
        )

    if to_create:
        Membership.objects.bulk_create(to_create)


class Migration(migrations.Migration):

    dependencies = [
        ("memberships", "0001_initial"),
        ("accounts", "0003_user_profile_photo"),
    ]

    operations = [
        migrations.RunPython(
            grant_free_premium_to_existing_users,
            migrations.RunPython.noop,
        ),
    ]
