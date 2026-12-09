/// Hydration profile captured during onboarding.
class HydrationProfile {
  /// Creates a [HydrationProfile] with the user's daily target and reminder preference.
  const HydrationProfile({
    required this.dailyGoalML,
    required this.remindersEnabled,
  });

  /// Target daily water intake in milliliters.
  final int dailyGoalML;

  /// Whether periodic hydration reminders should be scheduled.
  final bool remindersEnabled;

  /// Converts [dailyGoalML] to the number of 250 ml glasses per day.
  int get glassesPerDay {
    return (dailyGoalML / 250).ceil();
  }

  /// Returns a copy of this profile with the given fields updated.
  HydrationProfile copyWith({int? dailyGoalML, bool? remindersEnabled}) {
    return HydrationProfile(
      dailyGoalML: dailyGoalML ?? this.dailyGoalML,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    );
  }
}
