"""Django application configuration for the consultations app."""

from django.apps import AppConfig


class ConsultationsConfig(AppConfig):
    """AppConfig registering consultation models, services, and endpoints."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "consultations"
