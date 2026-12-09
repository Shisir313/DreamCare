"""Serializers for skin and lifestyle profiles."""

from rest_framework import serializers

from profiles.models import LifestyleProfile, SkinProfile


class SkinProfileSerializer(serializers.ModelSerializer):
    """Serializer for reading and updating a user's clinical skin profile."""

    class Meta:
        """Serializer field configuration for SkinProfile."""

        model = SkinProfile
        fields = (
            "id",
            "skin_type",
            "skin_tone",
            "conditions",
            "concerns",
            "allergies",
            "current_medications",
            "is_pregnant",
            "is_breastfeeding",
            "additional_notes",
            "goals",
            "routine_level",
            "sun_exposure",
            "created_at",
            "updated_at",
        )
        read_only_fields = ("id", "created_at", "updated_at")


class LifestyleProfileSerializer(serializers.ModelSerializer):
    """Serializer for lifestyle attributes, measurements, and computed BMI."""

    # Expose server-computed BMI fields as read-only so clients cannot spoof them.
    bmi = serializers.FloatField(read_only=True)
    bmi_category = serializers.CharField(read_only=True)

    class Meta:
        """Serializer field configuration for LifestyleProfile."""

        model = LifestyleProfile
        fields = (
            "id",
            "height_cm",
            "weight_kg",
            "age",
            "sleep_hours",
            "stress_level",
            "activity_level",
            "bmi",
            "bmi_category",
            "created_at",
            "updated_at",
        )
        read_only_fields = ("id", "bmi", "bmi_category", "created_at", "updated_at")

    def validate_height_cm(self, value):
        """Ensure provided height falls within a plausible human range (50-250 cm)."""
        # Allow None for unpopulated profiles while rejecting out-of-range inputs.
        if value is not None and (value < 50 or value > 250):
            raise serializers.ValidationError("Height must be between 50 cm and 250 cm.")
        return value

    def validate_weight_kg(self, value):
        """Ensure provided weight falls within a plausible human range (20-300 kg)."""
        # Allow None for unpopulated profiles while rejecting out-of-range inputs.
        if value is not None and (value < 20 or value > 300):
            raise serializers.ValidationError("Weight must be between 20 kg and 300 kg.")
        return value
