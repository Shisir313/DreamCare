"""Django application configuration for the notifications app."""

from django.apps import AppConfig


class NotificationsConfig(AppConfig):
    """Configuration class registering the notifications application."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "notifications"
