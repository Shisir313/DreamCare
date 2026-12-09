"""Integration tests for accounts authentication, registration, profile, and password reset."""

import io
from datetime import timedelta

import pytest
from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.urls import reverse
from PIL import Image
from rest_framework import status
from rest_framework.test import APIClient

from accounts.models import UserRole
from accounts.services import request_password_reset
from memberships.models import Membership, PlanCode

User = get_user_model()


@pytest.fixture
def api_client():
    """Return an unauthenticated DRF APIClient."""
    return APIClient()


@pytest.fixture
def existing_user(db):
    """Create and return a baseline patient user for auth flow tests."""
    return User.objects.create_user(
        email="existing@example.com",
        password="ValidPassword123!",
        name="Existing User",
        phone="9801111111",
    )


@pytest.mark.django_db
def test_patient_registration_success(api_client):
    """Verify patient registration creates a patient user, JWT pair, and 30-day free trial."""
    url = reverse("api_v1:accounts:register")
    payload = {
        "email": "sujana@example.com",
        "phone": "9801234567",
        "name": "Sujana Shrestha",
        "password": "SecurePassword123!",
    }
    response = api_client.post(url, payload, format="json")
    assert response.status_code == status.HTTP_201_CREATED
    data = response.json()
    assert "access" in data
    assert "refresh" in data
    assert data["user"]["email"] == "sujana@example.com"
    assert data["user"]["role"] == UserRole.PATIENT

    # Verify user in database is patient
    user = User.objects.get(email="sujana@example.com")
    assert user.role == UserRole.PATIENT
    trial = Membership.objects.get(user=user, plan__code=PlanCode.FREE_TRIAL)
    assert trial.status == "active"
    assert trial.plan.price_paisa == 0
    assert trial.consultations_remaining == 0
    assert trial.checkins_remaining == 4
    assert trial.end_date - trial.start_date == timedelta(days=30)


@pytest.mark.django_db
def test_registration_with_phone_only_generates_internal_email(api_client):
    """Verify phone-only registration synthesizes an internal @dermacare.np email."""
    url = reverse("api_v1:accounts:register")
    payload = {
        "phone": "9812345678",
        "name": "Triyog Shrestha",
        "password": "SecurePassword123!",
    }
    response = api_client.post(url, payload, format="json")
    assert response.status_code == status.HTTP_201_CREATED
    data = response.json()
    assert data["user"]["phone"] == "9812345678"
    assert "9812345678@dermacare.np" in data["user"]["email"]


@pytest.mark.django_db
def test_duplicate_registration_fails(api_client, existing_user):
    """Verify registering with an already-used email returns a validation error."""
    url = reverse("api_v1:accounts:register")
    response = api_client.post(
        url,
        {
            "email": "existing@example.com",
            "phone": "9809999999",
            "password": "Password123!",
        },
        format="json",
    )
    assert response.status_code == status.HTTP_400_BAD_REQUEST
    assert response.json()["error"]["code"] == "validation_error"


@pytest.mark.django_db
def test_registration_allows_duplicate_names(api_client, existing_user):
    """Verify display names are not required to be unique across accounts."""
    response = api_client.post(
        reverse("api_v1:accounts:register"),
        {
            "email": "different@example.com",
            "phone": "9802222222",
            "name": existing_user.name,
            "password": "Password123!",
        },
        format="json",
    )

    assert response.status_code == status.HTTP_201_CREATED
    assert User.objects.filter(name=existing_user.name).count() == 2


@pytest.mark.django_db
def test_duplicate_registration_returns_phone_field_error(api_client, existing_user):
    """Verify registering with an already-used phone returns a phone-specific field error."""
    response = api_client.post(
        reverse("api_v1:accounts:register"),
        {
            "email": "different@example.com",
            "phone": existing_user.phone,
            "name": "Different User",
            "password": "Password123!",
        },
        format="json",
    )

    assert response.status_code == status.HTTP_400_BAD_REQUEST
    assert response.json()["error"]["details"]["phone"] == [
        "An account with this phone number already exists."
    ]


@pytest.mark.django_db
def test_registration_rejects_password_shorter_than_eight_characters(api_client):
    """Verify registration enforces password length, digit, and special-character rules."""
    response = api_client.post(
        reverse("api_v1:accounts:register"),
        {
            "email": "short-password@example.com",
            "phone": "9809999999",
            "name": "Test User",
            "password": "short",
        },
        format="json",
    )

    assert response.status_code == status.HTTP_400_BAD_REQUEST
    assert response.json()["error"]["details"]["password"] == [
        "Password must be more than 8 characters.",
        "Password must contain at least one number.",
        "Password must contain at least one special character.",
    ]


@pytest.mark.django_db
def test_login_with_phone_and_email(api_client, existing_user):
    """Verify login succeeds with either email or phone number."""
    login_url = reverse("api_v1:accounts:login")

    # 1. Login with email
    resp1 = api_client.post(
        login_url,
        {"email": "existing@example.com", "password": "ValidPassword123!"},
        format="json",
    )
    assert resp1.status_code == status.HTTP_200_OK
    assert "access" in resp1.json()

    # 2. Login with phone
    resp2 = api_client.post(
        login_url,
        {"phone": "9801111111", "password": "ValidPassword123!"},
        format="json",
    )
    assert resp2.status_code == status.HTTP_200_OK
    assert "access" in resp2.json()


@pytest.mark.django_db
def test_logout_blacklists_token(api_client, existing_user):
    """Verify logout blacklists the refresh token so it cannot be reused."""
    login_url = reverse("api_v1:accounts:login")
    login_resp = api_client.post(
        login_url,
        {"email": "existing@example.com", "password": "ValidPassword123!"},
        format="json",
    )
    tokens = login_resp.json()

    logout_url = reverse("api_v1:accounts:logout")
    api_client.credentials(HTTP_AUTHORIZATION=f"Bearer {tokens['access']}")
    logout_resp = api_client.post(logout_url, {"refresh": tokens["refresh"]}, format="json")
    assert logout_resp.status_code == status.HTTP_200_OK

    # Try refreshing blacklisted token
    refresh_url = reverse("api_v1:accounts:token_refresh")
    refresh_resp = api_client.post(refresh_url, {"refresh": tokens["refresh"]}, format="json")
    assert refresh_resp.status_code == status.HTTP_401_UNAUTHORIZED


@pytest.mark.django_db
def test_get_and_patch_current_user_profile(api_client, existing_user):
    """Verify authenticated user can retrieve and partially update their profile."""
    login_url = reverse("api_v1:accounts:login")
    tokens = api_client.post(
        login_url,
        {"email": "existing@example.com", "password": "ValidPassword123!"},
        format="json",
    ).json()

    api_client.credentials(HTTP_AUTHORIZATION=f"Bearer {tokens['access']}")
    me_url = reverse("api_v1:accounts:current_user")

    # GET profile
    get_resp = api_client.get(me_url)
    assert get_resp.status_code == status.HTTP_200_OK
    assert get_resp.json()["email"] == "existing@example.com"

    # PATCH profile
    patch_resp = api_client.patch(
        me_url,
        {"name": "Updated Name", "date_of_birth": "1998-05-15"},
        format="json",
    )
    assert patch_resp.status_code == status.HTTP_200_OK
    assert patch_resp.json()["name"] == "Updated Name"
    assert patch_resp.json()["date_of_birth"] == "1998-05-15"


@pytest.mark.django_db
def test_authenticated_user_can_upload_and_view_private_profile_photo(api_client, existing_user):
    """Verify profile photo upload strips EXIF, streams to owner, and isolates other users."""
    photo_url = reverse("api_v1:accounts:profile_photo")
    api_client.force_authenticate(user=existing_user)

    image_buffer = io.BytesIO()
    Image.new("RGB", (32, 32), color="blue").save(image_buffer, format="JPEG")
    image_bytes = image_buffer.getvalue()

    upload_response = api_client.post(
        photo_url,
        {
            "file": SimpleUploadedFile(
                "profile.jpg",
                image_bytes,
                content_type="image/jpeg",
            )
        },
        format="multipart",
    )
    assert upload_response.status_code == status.HTTP_200_OK
    data = upload_response.json()
    assert data["profile_photo_url"].startswith(f"{photo_url}?v={existing_user.id}-")

    existing_user.refresh_from_db()
    saved_image = Image.open(existing_user.profile_photo.path)
    # Privacy requirement: uploaded photos must have all EXIF metadata stripped.
    assert len(saved_image.getexif()) == 0

    stream_response = api_client.get(data["profile_photo_url"])
    assert stream_response.status_code == status.HTTP_200_OK
    assert stream_response["Content-Type"] == "image/jpeg"
    streamed_image = Image.open(io.BytesIO(b"".join(stream_response.streaming_content)))
    assert streamed_image.size == (32, 32)

    another_user = User.objects.create_user(
        email="another@example.com",
        password="ValidPassword123!",
    )
    other_client = APIClient()
    other_client.force_authenticate(user=another_user)
    # Endpoint is scoped to request.user, so another user without a photo gets 404.
    assert other_client.get(photo_url).status_code == status.HTTP_404_NOT_FOUND


@pytest.mark.django_db
def test_change_password(api_client, existing_user):
    """Verify password change validates current password, strength rules, and new login."""
    login_url = reverse("api_v1:accounts:login")
    tokens = api_client.post(
        login_url,
        {"email": "existing@example.com", "password": "ValidPassword123!"},
        format="json",
    ).json()

    api_client.credentials(HTTP_AUTHORIZATION=f"Bearer {tokens['access']}")
    change_url = reverse("api_v1:accounts:change_password")

    # Wrong current password
    fail_resp = api_client.post(
        change_url,
        {"current_password": "WrongPassword!", "new_password": "BrandNewPassword123!"},
        format="json",
    )
    assert fail_resp.status_code == status.HTTP_400_BAD_REQUEST
    assert fail_resp.json()["error"]["details"]["current_password"] == [
        "Current password is incorrect."
    ]

    weak_password_resp = api_client.post(
        change_url,
        {"current_password": "ValidPassword123!", "new_password": "password"},
        format="json",
    )
    assert weak_password_resp.status_code == status.HTTP_400_BAD_REQUEST
    assert (
        "Password must contain at least one number."
        in weak_password_resp.json()["error"]["details"]["new_password"]
    )

    # Correct current password
    ok_resp = api_client.post(
        change_url,
        {"current_password": "ValidPassword123!", "new_password": "BrandNewPassword123!"},
        format="json",
    )
    assert ok_resp.status_code == status.HTTP_200_OK

    # Verify new password works
    login_again = api_client.post(
        login_url,
        {"email": "existing@example.com", "password": "BrandNewPassword123!"},
        format="json",
    )
    assert login_again.status_code == status.HTTP_200_OK


@pytest.mark.django_db
def test_password_reset_flow(api_client, existing_user):
    """Verify password reset with a generated 6-digit code updates the user's password."""
    token = request_password_reset("existing@example.com")
    assert token is not None

    confirm_url = reverse("api_v1:accounts:password_reset_confirm")
    confirm_resp = api_client.post(
        confirm_url,
        {"code": token.code, "new_password": "NewResetPassword123!"},
        format="json",
    )
    assert confirm_resp.status_code == status.HTTP_200_OK

    # Verify user can log in with new password
    login_url = reverse("api_v1:accounts:login")
    login_resp = api_client.post(
        login_url,
        {"email": "existing@example.com", "password": "NewResetPassword123!"},
        format="json",
    )
    assert login_resp.status_code == status.HTTP_200_OK
