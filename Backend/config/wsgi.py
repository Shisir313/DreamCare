"""WSGI config for DermaCare project."""

import os

from django.core.wsgi import get_wsgi_application

# Fall back to dev settings when WSGI is launched without an explicit settings module.
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings.dev")

application = get_wsgi_application()
