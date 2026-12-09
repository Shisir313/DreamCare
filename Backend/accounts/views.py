"""Views for authentication, registration, profile, password, and tokens."""

from django.core.exceptions import ValidationError as DjangoValidationError
from django.http import FileResponse, Http404
from drf_spectacular.utils import extend_schema, inline_serializer
from rest_framework import fields, permissions, status
from rest_framework.exceptions import ValidationError
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.views import TokenObtainPairView, TokenRefreshView

from accounts.serializers import (
    AuthSuccessResponseSerializer,
    ChangePasswordSerializer,
    CustomTokenObtainPairSerializer,
    CustomTokenRefreshSerializer,
    DeleteAccountSerializer,
    EmailVerifyConfirmSerializer,
    LoginRequestSerializer,
    LogoutRequestSerializer,
    PasswordResetConfirmSerializer,
    PasswordResetRequestSerializer,
    ProfilePhotoUploadSerializer,
    RegisterRequestSerializer,
    UpdateProfileSerializer,
    UserProfileSerializer,
)
from accounts.services import (
    authenticate_user_by_credentials,
    change_user_password,
    create_jwt_tokens_for_user,
    register_patient,
    request_email_verification,
    request_password_reset,
    reset_password_with_token_or_code,
    verify_email_with_token,
)
from media_vault.services import sanitize_and_strip_exif


@extend_schema(
    summary="Obtain JWT Token Pair",
    description="Takes email and password credentials and returns an access token (15m) and refresh token (7d).",
    tags=["Authentication"],
)
class CustomTokenObtainPairView(TokenObtainPairView):
    """Issue a JWT access/refresh pair using CustomTokenObtainPairSerializer."""

    serializer_class = CustomTokenObtainPairSerializer


@extend_schema(
    summary="Refresh JWT Access Token",
    description="Takes a valid refresh token and returns a new access token while rotating and blacklisting the previous refresh token.",
    tags=["Authentication"],
)
class CustomTokenRefreshView(TokenRefreshView):
    """Rotate a JWT refresh token and return a new access/refresh pair."""

    serializer_class = CustomTokenRefreshSerializer


class RegisterView(APIView):
    """Patient registration endpoint. Strictly provisions accounts with patient role."""

    permission_classes = [permissions.AllowAny]

    @extend_schema(
        summary="Register New Patient",
        description="Creates a new patient user account. Dermatologists and admins are provisioned by admin.",
        request=RegisterRequestSerializer,
        responses={201: AuthSuccessResponseSerializer},
        tags=["Authentication"],
    )
    def post(self, request):
        """Register a new patient account and return JWT tokens plus profile data."""
        serializer = RegisterRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)


        try:
            user = register_patient(
                email=serializer.validated_data["email"],
                password=serializer.validated_data["password"],
                name=serializer.validated_data.get("name", ""),
                phone=serializer.validated_data.get("phone", ""),
            )
        except DjangoValidationError as exc:
            # Translate Django service-layer ValidationError into DRF ValidationError for consistent 400 responses.
            raise ValidationError(
                exc.message_dict if hasattr(exc, "message_dict") else exc.messages
            ) from exc

        tokens = create_jwt_tokens_for_user(user)
        user_data = UserProfileSerializer(user).data

        return Response(
            {
                "access": tokens["access"],
                "refresh": tokens["refresh"],
                "user": user_data,
            },
            status=status.HTTP_201_CREATED,
        )


class LoginView(APIView):
    """Dual-identifier login endpoint supporting email or phone."""

    permission_classes = [permissions.AllowAny]

    @extend_schema(
        summary="Login with Phone or Email",
        description="Authenticates with email or Nepal phone number + password. Returns JWT pair and user profile.",
        request=LoginRequestSerializer,
        responses={200: AuthSuccessResponseSerializer},
        tags=["Authentication"],
    )
    def post(self, request):
        """Authenticate via email or phone and return JWT tokens plus profile data."""
        serializer = LoginRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        try:
            user = authenticate_user_by_credentials(
                identifier=serializer.validated_data["identifier"],
                password=serializer.validated_data["password"],
            )
        except DjangoValidationError as exc:
            # Translate Django service-layer ValidationError into DRF ValidationError for consistent 400 responses.
            raise ValidationError(
                exc.message_dict if hasattr(exc, "message_dict") else exc.messages
            ) from exc

        tokens = create_jwt_tokens_for_user(user)
        user_data = UserProfileSerializer(user).data

        return Response(
            {
                "access": tokens["access"],
                "refresh": tokens["refresh"],
                "user": user_data,
            },
            status=status.HTTP_200_OK,
        )


class LogoutView(APIView):
    """Logout endpoint by blacklisting refresh token."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Logout",
        description="Blacklists the provided refresh token.",
        request=LogoutRequestSerializer,
        responses={
            200: inline_serializer(name="LogoutResponse", fields={"detail": fields.CharField()})
        },
        tags=["Authentication"],
    )
    def post(self, request):
        """Blacklist the submitted refresh token to end the session."""
        serializer = LogoutRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        try:
            token = RefreshToken(serializer.validated_data["refresh"])
            token.blacklist()
        except Exception as exc:
            raise ValidationError({"refresh": ["Invalid or expired refresh token."]}) from exc

        return Response({"detail": "Successfully logged out."}, status=status.HTTP_200_OK)


class CurrentUserView(APIView):
    """Retrieve or update current authenticated user profile."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Get Current User Profile",
        description="Returns full profile of currently authenticated user.",
        responses={200: UserProfileSerializer},
        tags=["Accounts"],
    )
    def get(self, request):
        """Return the authenticated user's profile."""
        serializer = UserProfileSerializer(request.user)
        return Response(serializer.data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Update Current User Profile",
        description="Update profile attributes: name, phone, or date of birth.",
        request=UpdateProfileSerializer,
        responses={200: UserProfileSerializer},
        tags=["Accounts"],
    )
    def patch(self, request):
        """Partially update the authenticated user's profile fields."""
        serializer = UpdateProfileSerializer(request.user, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(UserProfileSerializer(request.user).data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Permanently Delete Account & Photos",
        description="Permanently erases user database records and all facial photographs from storage.",
        request=DeleteAccountSerializer,
        responses={
            200: inline_serializer(
                name="AccountHardDeleteInlineResponse",
                fields={"status": fields.CharField(), "message": fields.CharField()},
            )
        },
        tags=["Accounts"],
    )
    def delete(self, request):
        """Verify password and permanently delete the user account and media files."""
        serializer = DeleteAccountSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        if not request.user.check_password(serializer.validated_data["password"]):
            raise ValidationError({"password": ["The password you entered is incorrect."]})

        from accounts.services import hard_delete_user_account

        result = hard_delete_user_account(request.user)
        return Response(result, status=status.HTTP_200_OK)


class ProfilePhotoView(APIView):
    """Upload or stream the authenticated user's private profile photo."""

    permission_classes = [permissions.IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]

    @extend_schema(
        summary="Get Current User Profile Photo",
        responses={(200, "image/jpeg"): bytes, 404: None},
        tags=["Accounts"],
    )
    def get(self, request):
        """Stream the authenticated user's profile photo without caching."""
        if not request.user.profile_photo:
            raise Http404("Profile photo not found.")

        response = FileResponse(request.user.profile_photo.open("rb"), content_type="image/jpeg")
        # Prevent shared/proxy caching of private user imagery.
        response["Cache-Control"] = "private, no-cache, no-store, must-revalidate"
        response["Pragma"] = "no-cache"
        return response

    @extend_schema(
        summary="Upload Current User Profile Photo",
        request=ProfilePhotoUploadSerializer,
        responses={200: UserProfileSerializer},
        tags=["Accounts"],
    )
    def post(self, request):
        """Sanitize, strip EXIF from, and save a new profile photo."""
        serializer = ProfilePhotoUploadSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        try:
            content_file, _, _ = sanitize_and_strip_exif(serializer.validated_data["file"])
        except DjangoValidationError as exc:
            # Translate Django service-layer ValidationError into DRF ValidationError for consistent 400 responses.
            raise ValidationError(
                exc.message_dict if hasattr(exc, "message_dict") else exc.messages
            ) from exc

        previous_name = request.user.profile_photo.name
        request.user.profile_photo.save(content_file.name, content_file, save=False)
        request.user.save(update_fields=["profile_photo", "updated_at"])

        # Persist the new photo before deleting the old file so a save failure never leaves none.
        if previous_name:
            request.user.profile_photo.storage.delete(previous_name)

        return Response(
            UserProfileSerializer(request.user).data,
            status=status.HTTP_200_OK,
        )


class ChangePasswordView(APIView):
    """Change user password requiring current password verification."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Change Password",
        description="Changes user password upon confirming current password.",
        request=ChangePasswordSerializer,
        responses={
            200: inline_serializer(
                name="ChangePasswordResponse", fields={"detail": fields.CharField()}
            )
        },
        tags=["Accounts"],
    )
    def post(self, request):
        """Change the authenticated user's password after verifying the current one."""
        serializer = ChangePasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        try:
            change_user_password(
                request.user,
                current_password=serializer.validated_data["current_password"],
                new_password=serializer.validated_data["new_password"],
            )
        except DjangoValidationError as exc:
            # Translate Django service-layer ValidationError into DRF ValidationError for consistent 400 responses.
            raise ValidationError(
                exc.message_dict if hasattr(exc, "message_dict") else exc.messages
            ) from exc

        return Response({"detail": "Password changed successfully."}, status=status.HTTP_200_OK)


class PasswordResetRequestView(APIView):
    """Initiate password reset by identifier."""

    permission_classes = [permissions.AllowAny]

    @extend_schema(
        summary="Request Password Reset",
        description="Sends a 6-digit reset code or token to user email or phone.",
        request=PasswordResetRequestSerializer,
        responses={
            200: inline_serializer(
                name="PasswordResetRequestResponse", fields={"detail": fields.CharField()}
            )
        },
        tags=["Accounts"],
    )
    def post(self, request):
        """Trigger a password reset token while returning a generic enumeration-safe response."""
        serializer = PasswordResetRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        token = request_password_reset(serializer.validated_data["identifier"])
        # Return generic safe response to avoid leaking whether an account exists.
        detail = "If an account matches that identifier, a reset code has been sent."
        resp_data = {"detail": detail}
        # Expose token/code only when debug=true for local or automated testing without an email/SMS gateway.
        if token and request.query_params.get("debug") == "true":
            resp_data["code"] = token.code
            resp_data["token"] = token.token

        return Response(resp_data, status=status.HTTP_200_OK)


class PasswordResetConfirmView(APIView):
    """Confirm password reset with code and new password."""

    permission_classes = [permissions.AllowAny]

    @extend_schema(
        summary="Confirm Password Reset",
        description="Resets user password with valid 6-digit code or reset token.",
        request=PasswordResetConfirmSerializer,
        responses={
            200: inline_serializer(
                name="PasswordResetConfirmResponse", fields={"detail": fields.CharField()}
            )
        },
        tags=["Accounts"],
    )
    def post(self, request):
        """Reset a user's password using a valid 6-digit code or reset token."""
        serializer = PasswordResetConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        try:
            reset_password_with_token_or_code(
                code_or_token=serializer.validated_data["code"],
                new_password=serializer.validated_data["new_password"],
            )
        except DjangoValidationError as exc:
            # Translate Django service-layer ValidationError into DRF ValidationError for consistent 400 responses.
            raise ValidationError(
                exc.message_dict if hasattr(exc, "message_dict") else exc.messages
            ) from exc

        return Response(
            {"detail": "Password has been successfully reset."}, status=status.HTTP_200_OK
        )


class EmailVerifyRequestView(APIView):
    """Request email verification token."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Request Email Verification",
        description="Generates an email verification token for the current user.",
        request=None,
        responses={
            200: inline_serializer(
                name="EmailVerifyRequestResponse", fields={"detail": fields.CharField()}
            )
        },
        tags=["Accounts"],
    )
    def post(self, request):
        """Generate a new email verification token for the authenticated user."""
        token = request_email_verification(request.user)
        resp_data = {"detail": "Verification email has been dispatched."}
        # Expose token only when debug=true for local or automated testing without an email gateway.
        if request.query_params.get("debug") == "true":
            resp_data["token"] = token.token
        return Response(resp_data, status=status.HTTP_200_OK)


class EmailVerifyConfirmView(APIView):
    """Confirm email verification with token."""

    permission_classes = [permissions.AllowAny]

    @extend_schema(
        summary="Confirm Email Verification",
        description="Verifies user's email address using token.",
        request=EmailVerifyConfirmSerializer,
        responses={
            200: inline_serializer(
                name="EmailVerifyConfirmResponse", fields={"detail": fields.CharField()}
            )
        },
        tags=["Accounts"],
    )
    def post(self, request):
        """Confirm a user's email address using a verification token."""
        serializer = EmailVerifyConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        try:
            verify_email_with_token(serializer.validated_data["token"])
        except DjangoValidationError as exc:
            # Translate Django service-layer ValidationError into DRF ValidationError for consistent 400 responses.
            raise ValidationError(
                exc.message_dict if hasattr(exc, "message_dict") else exc.messages
            ) from exc

        return Response(
            {"detail": "Email address verified successfully."}, status=status.HTTP_200_OK
        )


class UserDataExportView(APIView):
    """Export complete user data archive in compliance with privacy regulations."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Export User Data Archive",
        description="Returns full machine-readable JSON archive of user account, clinical assessments, consents, and photos.",
        responses={
            200: inline_serializer(
                name="UserDataExportResponse", fields={"export_metadata": fields.DictField()}
            )
        },
        tags=["Accounts"],
    )
    def get(self, request):
        """Return a JSON export of the authenticated user's personal and clinical data."""
        from accounts.services import export_user_data

        data = export_user_data(request.user)
        return Response(data, status=status.HTTP_200_OK)


class AccountHardDeleteView(APIView):
    """User-initiated permanent hard deletion of account and stored files."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Permanently Delete Account & Photos",
        description="Permanently erases user database records and all facial photographs from storage.",
        responses={
            200: inline_serializer(
                name="AccountHardDeleteResponse",
                fields={"status": fields.CharField(), "message": fields.CharField()},
            )
        },
        tags=["Accounts"],
    )
    def delete(self, request):
        """Permanently delete the authenticated user's account and stored media."""
        from accounts.services import hard_delete_user_account

        result = hard_delete_user_account(request.user)
        return Response(result, status=status.HTTP_200_OK)
