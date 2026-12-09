"""Global pytest configuration and fixtures for the DermaCare backend test suite."""

import pytest


@pytest.fixture(autouse=True)
def use_local_photo_storage_for_tests(settings, tmp_path):
    """Force local temporary storage for media uploads during tests."""
    # Clearing CLOUDINARY_URL disables remote Cloudinary uploads in PrivatePhotoStorage,
    # while tmp_path isolates test files from the repository's media directory.
    settings.CLOUDINARY_URL = ""
    settings.MEDIA_ROOT = tmp_path
