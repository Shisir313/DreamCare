"""Django application configuration for the core app."""

from django.apps import AppConfig


class CoreConfig(AppConfig):
    """AppConfig for shared core models, utilities, and health endpoints."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "core"
