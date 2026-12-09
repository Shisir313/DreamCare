"""Django application configuration for the payments app."""

from django.apps import AppConfig


class PaymentsConfig(AppConfig):
    """Configuration class for the payments application."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "payments"
