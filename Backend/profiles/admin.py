"""Admin configuration for clinical skin profiles and lifestyle measurements."""

from django.contrib import admin

from profiles.models import LifestyleProfile, SkinProfile


@admin.register(SkinProfile)
class SkinProfileAdmin(admin.ModelAdmin):
    """Admin view for managing user clinical skin profiles."""

    list_display = [
        "user_email",
        "skin_type",
        "skin_tone",
        "routine_level",
        "sun_exposure",
        "created_at",
    ]
    list_filter = ["skin_type", "skin_tone", "routine_level", "sun_exposure"]
    search_fields = ["user__email", "user__name"]
    readonly_fields = ["created_at", "updated_at"]

    def user_email(self, obj):
        """Return the associated user's email address for list display."""
        return obj.user.email


@admin.register(LifestyleProfile)
class LifestyleProfileAdmin(admin.ModelAdmin):
    """Admin view for managing user lifestyle profiles and computed BMI."""

    list_display = [
        "user_email",
        "height_cm",
        "weight_kg",
        "bmi",
        "age",
        "sleep_hours",
        "created_at",
    ]
    search_fields = ["user__email", "user__name"]
    # BMI is derived server-side from height_cm and weight_kg.
    readonly_fields = ["created_at", "updated_at", "bmi"]

    def user_email(self, obj):
        """Return the associated user's email address for list display."""
        return obj.user.email
