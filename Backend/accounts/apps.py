"""App configuration for the accounts Django application."""

from django.apps import AppConfig


class AccountsConfig(AppConfig):
    """Django AppConfig registering the accounts app."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "accounts"
