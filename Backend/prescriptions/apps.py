"""Django app configuration for the prescriptions app."""

from django.apps import AppConfig


class PrescriptionsConfig(AppConfig):
    """AppConfig for clinical prescriptions, audit logs, and weekly check-ins."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "prescriptions"
