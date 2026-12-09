"""ASGI config for DermaCare project."""

import os

from django.core.asgi import get_asgi_application

# Fall back to dev settings when ASGI is launched without an explicit settings module.
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings.dev")

application = get_asgi_application()
