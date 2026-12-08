import pytest


@pytest.fixture(autouse=True)
def use_local_photo_storage_for_tests(settings, tmp_path):
    settings.CLOUDINARY_URL = ""
    settings.MEDIA_ROOT = tmp_path
