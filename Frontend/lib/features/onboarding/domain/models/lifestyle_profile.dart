/// Lifestyle profile captured during onboarding.
class LifestyleProfile {
  /// Creates a [LifestyleProfile] with sleep, stress, and activity details.
  const LifestyleProfile({
    required this.sleepHours,
    required this.stressLevel,
    required this.activityLevel,
  });

  /// Average nightly sleep duration in hours.
  final int sleepHours;

  /// Self-reported typical stress level.
  final StressLevel stressLevel;

  /// Self-reported weekly physical activity level.
  final ActivityLevel activityLevel;

  /// Returns a copy of this profile with the given fields updated.
  LifestyleProfile copyWith({
    int? sleepHours,
    StressLevel? stressLevel,
    ActivityLevel? activityLevel,
  }) {
    return LifestyleProfile(
      sleepHours: sleepHours ?? this.sleepHours,
      stressLevel: stressLevel ?? this.stressLevel,
      activityLevel: activityLevel ?? this.activityLevel,
    );
  }
}

/// Self-reported stress level options shown during onboarding.
enum StressLevel {
  low('Low', 'Rarely stressed, calm most days'),
  moderate('Moderate', 'Some stress, manageable'),
  high('High', 'Often stressed, hard to relax');

  const StressLevel(this.label, this.description);

  /// Short display label for selection chips.
  final String label;

  /// Supporting description explaining the stress level.
  final String description;
}

/// Physical activity level options shown during onboarding.
enum ActivityLevel {
  sedentary('Sedentary', 'Mostly sitting, minimal exercise'),
  light('Light', 'Light exercise 1-2 days/week'),
  moderate('Moderate', 'Moderate exercise 3-4 days/week'),
  active('Active', 'Intense exercise 5+ days/week');

  const ActivityLevel(this.label, this.description);

  /// Short display label for selection chips.
  final String label;

  /// Supporting description explaining weekly exercise frequency.
  final String description;
}
