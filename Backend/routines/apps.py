"""Django app configuration for the routines app."""

from django.apps import AppConfig


class RoutinesConfig(AppConfig):
    """AppConfig for skincare recommendation rules, routines, hydration, and reminders."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "routines"
