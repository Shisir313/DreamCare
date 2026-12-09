"""Views for managing skin profiles and lifestyle measurements."""

from drf_spectacular.utils import extend_schema
from rest_framework import permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from profiles.models import LifestyleProfile, SkinProfile
from profiles.serializers import LifestyleProfileSerializer, SkinProfileSerializer


class SkinProfileView(APIView):
    """Retrieve or update skin profile for current patient."""

    # Require authentication only; consent is not gated so onboarding can complete first.
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = SkinProfileSerializer

    @extend_schema(
        summary="Get Skin Profile",
        description="Returns skin profile attributes, concerns, and routine level.",
        responses={200: SkinProfileSerializer},
        tags=["Profiles"],
    )
    def get(self, request):
        """Return the current user's skin profile, creating a default one if absent."""
        # Lazily provision a default profile so newly registered users always receive a 200 payload.
        profile, _ = SkinProfile.objects.get_or_create(user=request.user)
        serializer = SkinProfileSerializer(profile)
        return Response(serializer.data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Create or Update Skin Profile",
        description="Updates skin type, skin tone, reported conditions, concerns, routine level, and sun exposure.",
        request=SkinProfileSerializer,
        responses={200: SkinProfileSerializer},
        tags=["Profiles"],
    )
    def put(self, request):
        """Update the current user's skin profile and mark onboarding complete."""
        profile, _ = SkinProfile.objects.get_or_create(user=request.user)
        # Allow partial updates on PUT so incremental onboarding steps can submit field subsets.
        serializer = SkinProfileSerializer(profile, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()

        # Submitting a profile marks the user as onboarded on first completion.
        if not request.user.is_onboarded:
            request.user.is_onboarded = True
            request.user.save(update_fields=["is_onboarded"])
        return Response(serializer.data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Partially Update Skin Profile",
        description="Partially updates skin profile attributes.",
        request=SkinProfileSerializer,
        responses={200: SkinProfileSerializer},
        tags=["Profiles"],
    )
    def patch(self, request):
        """Partially update the current user's skin profile via PUT handler."""
        return self.put(request)


class LifestyleProfileView(APIView):
    """Retrieve or update lifestyle attributes and measurements."""

    # Require authentication only; consent is not gated so onboarding can complete first.
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = LifestyleProfileSerializer

    @extend_schema(
        summary="Get Lifestyle Profile & Measurements",
        description="Returns height, weight, sleep, stress, activity level, and server-side computed BMI.",
        responses={200: LifestyleProfileSerializer},
        tags=["Profiles"],
    )
    def get(self, request):
        """Return the current user's lifestyle profile, creating a default one if absent."""
        # Lazily provision a default profile so newly registered users always receive a 200 payload.
        profile, _ = LifestyleProfile.objects.get_or_create(user=request.user)
        serializer = LifestyleProfileSerializer(profile)
        return Response(serializer.data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Create or Update Lifestyle Profile",
        description="Updates height, weight, sleep hours, stress level, and activity level. Calculates BMI.",
        request=LifestyleProfileSerializer,
        responses={200: LifestyleProfileSerializer},
        tags=["Profiles"],
    )
    def put(self, request):
        """Update the current user's lifestyle measurements and mark onboarding complete."""
        profile, _ = LifestyleProfile.objects.get_or_create(user=request.user)
        # Allow partial updates on PUT so clients can update individual measurements.
        serializer = LifestyleProfileSerializer(profile, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        # Submitting measurements marks the user as onboarded on first completion.
        if not request.user.is_onboarded:
            request.user.is_onboarded = True
            request.user.save(update_fields=["is_onboarded"])
        return Response(serializer.data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Partially Update Lifestyle Profile",
        description="Partially updates lifestyle attributes and measurements.",
        request=LifestyleProfileSerializer,
        responses={200: LifestyleProfileSerializer},
        tags=["Profiles"],
    )
    def patch(self, request):
        """Partially update the current user's lifestyle profile via PUT handler."""
        return self.put(request)
