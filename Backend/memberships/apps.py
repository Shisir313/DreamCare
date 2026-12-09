"""App configuration for plans, memberships, and entitlements."""

from django.apps import AppConfig


class MembershipsConfig(AppConfig):
    """Django AppConfig for memberships."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "memberships"
