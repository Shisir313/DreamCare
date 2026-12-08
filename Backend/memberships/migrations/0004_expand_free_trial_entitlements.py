from django.db import migrations

FREE_TRIAL_FEATURES = [
    "Unlimited dermatologist appointments",
    "4 weekly photo skin check-ins",
    "Full access to paid membership features",
]


def expand_free_trial_entitlements(apps, schema_editor):
    Plan = apps.get_model("memberships", "Plan")
    Membership = apps.get_model("memberships", "Membership")
    database = schema_editor.connection.alias

    plan = Plan.objects.using(database).filter(code="free_trial").first()
    if not plan:
        return

    plan.description = "A 30-day trial with unlimited consultations and full membership access."
    plan.consultations_included = 0
    plan.checkins_included = 4
    plan.features = FREE_TRIAL_FEATURES
    plan.save(
        using=database,
        update_fields=[
            "description",
            "consultations_included",
            "checkins_included",
            "features",
            "updated_at",
        ],
    )
    Membership.objects.using(database).filter(plan_id=plan.pk).update(
        consultations_remaining=0,
        checkins_remaining=4,
    )


class Migration(migrations.Migration):
    dependencies = [
        ("memberships", "0003_alter_plan_code"),
    ]

    operations = [
        migrations.RunPython(
            expand_free_trial_entitlements,
            reverse_code=migrations.RunPython.noop,
        ),
    ]
