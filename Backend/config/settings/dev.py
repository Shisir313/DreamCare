"""Development settings for DermaCare project."""

from .base import *  # noqa: F403

DEBUG = True

# Allow local network/emulator hosts and arbitrary frontend origins during development.
ALLOWED_HOSTS = ["*"]

CORS_ALLOW_ALL_ORIGINS = True

# Print outgoing emails (e.g., verification/reset codes) to stdout instead of sending SMTP mail.
EMAIL_BACKEND = "django.core.mail.backends.console.EmailBackend"
