"""Views for routines, tasks, hydration, and daily progress summaries."""

from django.http import Http404
from drf_spectacular.utils import extend_schema, inline_serializer
from rest_framework import fields, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from routines.models import HydrationGoal, ReminderPreference, UserRoutine
from routines.serializers import (
    CalculateHydrationRequestSerializer,
    HydrationGoalSerializer,
    LogWaterIntakeRequestSerializer,
    ReminderPreferenceSerializer,
    SetHydrationGoalRequestSerializer,
    ToggleTaskResponseSerializer,
    UserRoutineSerializer,
)
from routines.services import (
    calculate_and_set_hydration_goal,
    evaluate_rules_for_user,
    get_daily_summary,
    get_local_kathmandu_date,
    log_water_intake,
    toggle_routine_task,
    undo_last_water_intake,
)


class GenerateRoutineView(APIView):
    """Evaluate versioned recommendation rules and provision user routine."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Generate Personalized Routine",
        description="Evaluates versioned rules against patient's skin and lifestyle profiles to create AM/PM routine.",
        request=None,
        responses={201: UserRoutineSerializer},
        tags=["Routines"],
    )
    def post(self, request):
        """Generate and activate a new personalized AM/PM routine for the user."""
        routine = evaluate_rules_for_user(request.user)
        return Response(UserRoutineSerializer(routine).data, status=status.HTTP_201_CREATED)


class CurrentRoutineView(APIView):
    """Retrieve current active routine with task completion flags for today."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Get Current Active Routine",
        description="Returns currently active routine and tasks for the user.",
        responses={200: UserRoutineSerializer},
        tags=["Routines"],
    )
    def get(self, request):
        """Return the user's active routine, generating one if none exists yet."""
        routine = (
            UserRoutine.objects.filter(user=request.user, is_active=True)
            .prefetch_related("tasks")
            .first()
        )
        if not routine:
            # Auto-provision on first access so new users always have an initial routine.
            routine = evaluate_rules_for_user(request.user)

        return Response(UserRoutineSerializer(routine).data, status=status.HTTP_200_OK)


class ToggleTaskView(APIView):
    """Toggle routine task completion for today's calendar date in Asia/Kathmandu."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Toggle Routine Task Completion",
        description="Checks off or unchecks a routine task for today in Asia/Kathmandu.",
        request=None,
        responses={200: ToggleTaskResponseSerializer},
        tags=["Routines"],
    )
    def post(self, request, task_id):
        """Toggle today's completion state for the given routine task."""
        try:
            today_nepal = get_local_kathmandu_date()
            is_completed, task = toggle_routine_task(
                user=request.user,
                task_id=task_id,
                target_date=today_nepal,
            )
        except Exception as exc:
            # Hide ownership/existence details by returning 404 for missing or foreign task IDs.
            raise Http404("Routine task not found.") from exc

        return Response(
            {
                "task_id": task.id,
                "is_completed": is_completed,
                "date": today_nepal,
            },
            status=status.HTTP_200_OK,
        )


class DailySummaryView(APIView):
    """Aggregated daily progress summary for home dashboard."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Get Daily Progress Summary",
        description="Returns daily routine task completion and hydration progress in Asia/Kathmandu.",
        responses={
            200: inline_serializer(
                name="DailySummaryResponse",
                fields={
                    "date": fields.CharField(),
                    "routine": fields.DictField(),
                    "hydration": fields.DictField(),
                },
            )
        },
        tags=["Routines"],
    )
    def get(self, request):
        """Return today's aggregated routine and hydration progress in Asia/Kathmandu."""
        summary = get_daily_summary(request.user)
        return Response(summary, status=status.HTTP_200_OK)


class HydrationGoalView(APIView):
    """Retrieve current user's hydration target and scientific citation."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Get Hydration Target",
        description="Returns target ml, glasses, and clinical calculation limitations disclaimer.",
        responses={200: HydrationGoalSerializer},
        tags=["Hydration"],
    )
    def get(self, request):
        """Return the user's daily hydration goal, creating the 2000 mL default if absent."""
        goal, _ = HydrationGoal.objects.get_or_create(
            user=request.user,
            defaults={"daily_goal_ml": 2000, "daily_goal_glasses": 8},
        )
        return Response(HydrationGoalSerializer(goal).data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Set Hydration Target",
        description="Stores the patient's selected daily target in 250ml glasses.",
        request=SetHydrationGoalRequestSerializer,
        responses={200: HydrationGoalSerializer},
        tags=["Hydration"],
    )
    def put(self, request):
        """Update the user's daily hydration goal in 250 mL glasses."""
        serializer = SetHydrationGoalRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        glasses = serializer.validated_data["daily_goal_glasses"]
        goal, _ = HydrationGoal.objects.get_or_create(user=request.user)
        goal.daily_goal_glasses = glasses
        goal.daily_goal_ml = glasses * 250
        goal.save(update_fields=["daily_goal_glasses", "daily_goal_ml", "updated_at"])
        return Response(HydrationGoalSerializer(goal).data, status=status.HTTP_200_OK)


class CalculateHydrationGoalView(APIView):
    """Calculate and set hydration target using weight formula."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Recalculate Hydration Goal",
        description="Calculates recommended fluid intake based on weight in kg (35 mL/kg).",
        request=CalculateHydrationRequestSerializer,
        responses={200: HydrationGoalSerializer},
        tags=["Hydration"],
    )
    def post(self, request):
        """Recalculate and persist the hydration goal from body weight (35 mL/kg)."""
        serializer = CalculateHydrationRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        weight_kg = serializer.validated_data.get("weight_kg")
        goal = calculate_and_set_hydration_goal(request.user, weight_kg=weight_kg)
        return Response(HydrationGoalSerializer(goal).data, status=status.HTTP_200_OK)


class LogWaterIntakeView(APIView):
    """Log water intake (+1 glass / 250ml)."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Log Water Intake",
        description="Records consumed water glasses for today.",
        request=LogWaterIntakeRequestSerializer,
        responses={
            201: inline_serializer(
                name="LogWaterResponse",
                fields={"status": fields.CharField(), "glassesLogged": fields.IntegerField()},
            )
        },
        tags=["Hydration"],
    )
    def post(self, request):
        """Record one or more 250 mL glasses of water intake for today."""
        serializer = LogWaterIntakeRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        glasses = serializer.validated_data.get("glasses", 1)
        log_water_intake(user=request.user, glasses=glasses)
        return Response(
            {"status": "success", "glassesLogged": glasses}, status=status.HTTP_201_CREATED
        )

    @extend_schema(
        summary="Undo Last Water Intake",
        description="Removes one glass from the most recent water intake event for today.",
        responses={
            200: inline_serializer(
                name="UndoWaterIntakeResponse",
                fields={"status": fields.CharField(), "glassesRemoved": fields.IntegerField()},
            ),
            404: None,
        },
        tags=["Hydration"],
    )
    def delete(self, request):
        """Undo one glass from the latest water intake entry logged today."""
        if not undo_last_water_intake(user=request.user):
            return Response(
                {"detail": "No water intake to undo today."},
                status=status.HTTP_404_NOT_FOUND,
            )

        return Response(
            {"status": "success", "glassesRemoved": 1},
            status=status.HTTP_200_OK,
        )


class TodayWaterIntakeView(APIView):
    """Retrieve today's water tracking model matching Flutter's WaterTracking format."""

    permission_classes = [permissions.IsAuthenticated]

    @extend_schema(
        summary="Get Today's Water Tracking",
        description="Returns glasses completed, goal, progress, and intake timestamps for Flutter.",
        responses={
            200: inline_serializer(
                name="TodayWaterResponse",
                fields={
                    "date": fields.CharField(),
                    "glassesCompleted": fields.IntegerField(),
                    "dailyGoal": fields.IntegerField(),
                    "timestamps": fields.ListField(),
                },
            )
        },
        tags=["Hydration"],
    )
    def get(self, request):
        """Return today's water intake count, goal, and timestamps in Flutter format."""
        summary = get_daily_summary(request.user)
        hyd = summary["hydration"]
        response_data = {
            "date": summary["date"],
            "glassesCompleted": hyd["glassesCompleted"],
            "dailyGoal": hyd["dailyGoal"],
            "timestamps": hyd["timestamps"],
        }
        return Response(response_data, status=status.HTTP_200_OK)


class ReminderPreferencesView(APIView):
    """Get or update routine and hydration reminder time preferences."""

    permission_classes = [permissions.IsAuthenticated]
    serializer_class = ReminderPreferenceSerializer

    @extend_schema(
        summary="Get Reminder Preferences",
        description="Returns user reminder notification times for AM/PM routines and hydration.",
        responses={200: ReminderPreferenceSerializer},
        tags=["Routines"],
    )
    def get(self, request):
        """Return the user's AM/PM routine and hydration reminder preferences."""
        pref, _ = ReminderPreference.objects.get_or_create(user=request.user)
        return Response(ReminderPreferenceSerializer(pref).data, status=status.HTTP_200_OK)

    @extend_schema(
        summary="Update Reminder Preferences",
        description="Updates reminder times and hydration alert intervals.",
        request=ReminderPreferenceSerializer,
        responses={200: ReminderPreferenceSerializer},
        tags=["Routines"],
    )
    def put(self, request):
        """Partially update the user's routine and hydration reminder preferences."""
        pref, _ = ReminderPreference.objects.get_or_create(user=request.user)
        serializer = ReminderPreferenceSerializer(pref, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data, status=status.HTTP_200_OK)
