"""App configuration for the private facial photo vault."""

from django.apps import AppConfig


class MediaVaultConfig(AppConfig):
    """Django AppConfig for media_vault."""

    default_auto_field = "django.db.models.BigAutoField"
    name = "media_vault"
