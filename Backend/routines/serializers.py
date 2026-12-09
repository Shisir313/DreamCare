"""Serializers for routines, tasks, hydration goals, and reminders."""

from rest_framework import serializers

from routines.models import (
    HydrationGoal,
    ReminderPreference,
    RoutineTask,
    RoutineTaskLog,
    UserRoutine,
)
from routines.services import get_local_kathmandu_date


class RoutineTaskSerializer(serializers.ModelSerializer):
    """Serializer for a routine task including today's completion status."""

    is_completed = serializers.SerializerMethodField()

    class Meta:
        model = RoutineTask
        fields = (
            "id",
            "period",
            "order",
            "step_name",
            "instructions",
            "product_type",
            "is_completed",
        )

    def get_is_completed(self, obj):
        """Check whether the task was completed on the current Asia/Kathmandu date."""
        return RoutineTaskLog.objects.filter(
            task=obj,
            user=obj.routine.user,
            log_date=get_local_kathmandu_date(),
        ).exists()


class UserRoutineSerializer(serializers.ModelSerializer):
    """Serializer for a user's personalized routine and its ordered AM/PM tasks."""

    tasks = RoutineTaskSerializer(many=True, read_only=True)

    class Meta:
        model = UserRoutine
        fields = (
            "id",
            "title",
            "disclaimer",
            "is_active",
            "tasks",
            "created_at",
        )


class ToggleTaskResponseSerializer(serializers.Serializer):
    """Response payload returned after toggling a routine task's completion state."""

    task_id = serializers.UUIDField()
    is_completed = serializers.BooleanField()
    date = serializers.DateField()


class HydrationGoalSerializer(serializers.ModelSerializer):
    """Serializer for the user's daily hydration goal and clinical disclaimers."""

    class Meta:
        model = HydrationGoal
        fields = (
            "daily_goal_ml",
            "daily_goal_glasses",
            "formula_citation",
            "limitations_disclaimer",
            "updated_at",
        )
        read_only_fields = ("updated_at",)


class CalculateHydrationRequestSerializer(serializers.Serializer):
    """Request payload for weight-based hydration goal calculation."""

    weight_kg = serializers.FloatField(required=False, min_value=20, max_value=300)


class SetHydrationGoalRequestSerializer(serializers.Serializer):
    """Request payload for manually setting a daily hydration goal in glasses."""

    daily_goal_glasses = serializers.IntegerField(min_value=4, max_value=16)


class LogWaterIntakeRequestSerializer(serializers.Serializer):
    """Request payload for logging consumed water glasses."""

    glasses = serializers.IntegerField(default=1, min_value=1, max_value=20)


class ReminderPreferenceSerializer(serializers.ModelSerializer):
    """Serializer for AM/PM routine and water reminder notification preferences."""

    class Meta:
        model = ReminderPreference
        fields = (
            "morning_routine_time",
            "evening_routine_time",
            "water_reminders_enabled",
            "water_interval_hours",
        )
