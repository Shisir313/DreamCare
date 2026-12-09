/// Represents a user's daily water intake progress and log timestamps.
class WaterTracking {
  final DateTime date;
  final int glassesCompleted;
  final int dailyGoal;
  final List<DateTime> timestamps;

  /// Creates a [WaterTracking] snapshot for a given [date].
  WaterTracking({
    required this.date,
    required this.glassesCompleted,
    required this.dailyGoal,
    required this.timestamps,
  });

  /// Fraction of [dailyGoal] completed (may exceed 1.0 if goal is surpassed).
  double get progress => glassesCompleted / dailyGoal;

  /// Number of glasses left to reach [dailyGoal].
  int get remainingGlasses => dailyGoal - glassesCompleted;

  /// Whether [glassesCompleted] has met or exceeded [dailyGoal].
  bool get goalReached => glassesCompleted >= dailyGoal;

  /// Completion percentage clamped to `[0, 100]` for display.
  int get percentComplete => ((progress * 100).clamp(0, 100)).toInt();

  /// Serializes this tracking snapshot to a JSON map.
  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'glassesCompleted': glassesCompleted,
    'dailyGoal': dailyGoal,
    'timestamps': timestamps.map((t) => t.toIso8601String()).toList(),
  };

  /// Parses a [WaterTracking] instance from an API JSON response.
  factory WaterTracking.fromJson(Map<String, dynamic> json) {
    final dailyGoal = json['dailyGoal'];
    // Guard against zero or non-int goals to prevent division-by-zero in progress.
    if (dailyGoal is! int || dailyGoal <= 0) {
      throw const FormatException('Water tracking response has no valid goal.');
    }
    return WaterTracking(
      date: DateTime.parse(json['date']),
      glassesCompleted: json['glassesCompleted'],
      dailyGoal: dailyGoal,
      timestamps: (json['timestamps'] as List)
          .map((t) => DateTime.parse(t as String))
          .toList(),
    );
  }

  /// Returns a copy of this [WaterTracking] with the given fields replaced.
  WaterTracking copyWith({
    DateTime? date,
    int? glassesCompleted,
    int? dailyGoal,
    List<DateTime>? timestamps,
  }) {
    return WaterTracking(
      date: date ?? this.date,
      glassesCompleted: glassesCompleted ?? this.glassesCompleted,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      timestamps: timestamps ?? this.timestamps,
    );
  }
}
