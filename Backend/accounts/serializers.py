"""Serializers for accounts authentication, profile, password, and tokens."""

import re

from django.urls import reverse
from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer, TokenRefreshSerializer

from accounts.models import User


def validate_strong_password(value):
    """Enforce password length, digit, and special-character requirements."""
    errors = []
    # Require strictly more than 8 characters (minimum 9) per account security policy.
    if len(value) <= 8:
        errors.append("Password must be more than 8 characters.")
    if not re.search(r"[0-9]", value):
        errors.append("Password must contain at least one number.")
    if not re.search(r"[^A-Za-z0-9\s]", value):
        errors.append("Password must contain at least one special character.")
    if len(value) > 128:
        errors.append("Password must be less than 128 characters.")
    if errors:
        raise serializers.ValidationError(errors)


class CustomTokenObtainPairSerializer(TokenObtainPairSerializer):
    """SimpleJWT serializer adding user claims into JWT token and response."""

    @classmethod
    def get_token(cls, user):
        """Embed user email, role, and name claims into the issued JWT."""
        token = super().get_token(user)
        token["email"] = user.email
        token["role"] = user.role
        token["name"] = user.name
        return token

    def validate(self, attrs):
        """Include the serialized user summary alongside the access and refresh tokens."""
        data = super().validate(attrs)
        # Return user profile fields upfront so clients do not need an immediate follow-up /me/ request.
        data["user"] = {
            "id": str(self.user.id),
            "email": self.user.email,
            "role": self.user.role,
            "name": self.user.name,
            "phone": self.user.phone,
            "is_onboarded": self.user.is_onboarded,
            "is_email_verified": self.user.is_email_verified,
            "profile_photo_url": UserProfileSerializer(self.user).data["profile_photo_url"],
        }
        return data


class CustomTokenRefreshSerializer(TokenRefreshSerializer):
    """Serializer for rotating and refreshing SimpleJWT access tokens."""

    pass


class RegisterRequestSerializer(serializers.Serializer):
    """Validate public patient registration payloads supporting email or phone."""

    email = serializers.EmailField(required=False, allow_blank=True)
    phone = serializers.CharField(max_length=20, required=False, allow_blank=True)
    name = serializers.CharField(max_length=255, required=False, default="", allow_blank=True)
    password = serializers.CharField(write_only=True, validators=[validate_strong_password])

    def validate(self, attrs):
        """Ensure at least one contact identifier is supplied and synthesize an internal email for phone-only signups."""
        email = attrs.get("email", "").strip()
        phone = attrs.get("phone", "").strip()

        if not email and not phone:
            raise serializers.ValidationError(
                "Either an email address or phone number must be provided."
            )

        # If email is empty but phone is present, formulate fallback internal email
        # because User.email is a required unique USERNAME_FIELD.
        if not email and phone:
            attrs["email"] = f"{phone}@dermacare.np"

        return attrs


class LoginRequestSerializer(serializers.Serializer):
    """Validate dual-identifier login credentials (email or phone plus password)."""

    phone = serializers.CharField(
        required=False, allow_blank=True, help_text="Phone number or email"
    )
    email = serializers.EmailField(required=False, allow_blank=True, help_text="Email address")
    password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        """Resolve a single login identifier from either phone or email."""
        identifier = attrs.get("phone") or attrs.get("email")
        if not identifier:
            raise serializers.ValidationError(
                "Please provide either phone number or email address."
            )
        attrs["identifier"] = identifier
        return attrs


class UserProfileSerializer(serializers.ModelSerializer):
    """Serialize the authenticated user's profile and versioned private photo URL."""

    profile_photo_url = serializers.SerializerMethodField(allow_null=True)

    class Meta:
        model = User
        fields = (
            "id",
            "email",
            "phone",
            "name",
            "profile_photo_url",
            "role",
            "date_of_birth",
            "is_email_verified",
            "is_onboarded",
            "date_joined",
        )
        read_only_fields = ("id", "role", "is_email_verified", "is_onboarded", "date_joined")

    def get_profile_photo_url(self, obj) -> str | None:
        """Build a cache-busted URL for the user's private profile photo endpoint."""
        if not obj.profile_photo:
            return None
        # Include microsecond updated_at timestamp so client image caches invalidate on photo replacement.
        version = int(obj.updated_at.timestamp() * 1_000_000)
        return f"{reverse('api_v1:accounts:profile_photo')}?v={obj.id}-{version}"


class ProfilePhotoUploadSerializer(serializers.Serializer):
    """Validate multipart upload of a user's profile photo."""

    file = serializers.FileField(help_text="Profile image (JPEG, PNG, or WEBP; maximum 10MB)")


class UpdateProfileSerializer(serializers.ModelSerializer):
    """Validate partial profile updates for mutable personal fields."""

    class Meta:
        model = User
        fields = ("name", "phone", "date_of_birth")


class ChangePasswordSerializer(serializers.Serializer):
    """Validate authenticated password change requests."""

    current_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True, validators=[validate_strong_password])


class DeleteAccountSerializer(serializers.Serializer):
    """Validate password confirmation required for permanent account deletion."""

    # Preserve whitespace so passwords containing leading/trailing spaces verify accurately.
    password = serializers.CharField(write_only=True, trim_whitespace=False)


class PasswordResetRequestSerializer(serializers.Serializer):
    """Validate identifier input for initiating a password reset."""

    identifier = serializers.CharField(help_text="Email address or phone number")


class PasswordResetConfirmSerializer(serializers.Serializer):
    """Validate reset code/token and replacement password."""

    code = serializers.CharField(max_length=64, help_text="6-digit reset code or token")
    new_password = serializers.CharField(write_only=True, validators=[validate_strong_password])


class EmailVerifyConfirmSerializer(serializers.Serializer):
    """Validate token submission for confirming an email address."""

    token = serializers.CharField(max_length=64)


class LogoutRequestSerializer(serializers.Serializer):
    """Validate refresh token input for logout blacklisting."""

    refresh = serializers.CharField(help_text="The refresh token to be blacklisted")


class AuthSuccessResponseSerializer(serializers.Serializer):
    """OpenAPI schema serializer representing a successful auth response."""

    access = serializers.CharField()
    refresh = serializers.CharField()
    user = UserProfileSerializer()
