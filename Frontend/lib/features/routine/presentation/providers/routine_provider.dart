import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';

/// Fetches the authenticated user's active skincare routine from the backend.
final currentRoutineProvider = FutureProvider<RoutineData>((ref) async {
  final response = await ref
      .read(apiClientProvider)
      .get<Map<String, dynamic>>('/routines/current/');
  final data = response.data;
  if (data == null) {
    throw StateError('The server returned no routine data.');
  }
  return RoutineData.fromJson(data);
});

/// Represents a user's assigned skincare routine, including its tasks and medical disclaimer.
class RoutineData {
  /// Creates a [RoutineData] instance.
  const RoutineData({
    required this.title,
    required this.disclaimer,
    required this.tasks,
  });

  /// Display title of the routine plan.
  final String title;

  /// Optional guidance or medical disclaimer shown above the steps.
  final String disclaimer;

  /// Ordered list of morning and evening routine steps.
  final List<RoutineTaskData> tasks;

  /// Parses [RoutineData] from an API JSON payload.
  factory RoutineData.fromJson(Map<String, dynamic> json) {
    // Fall back to empty strings/lists so partial API payloads do not crash the UI.
    return RoutineData(
      title: json['title']?.toString() ?? '',
      disclaimer: json['disclaimer']?.toString() ?? '',
      tasks: (json['tasks'] as List<dynamic>? ?? const [])
          .map(
            (task) => RoutineTaskData.fromJson(
              Map<String, dynamic>.from(task as Map),
            ),
          )
          .toList(),
    );
  }
}

/// Represents a single step within a morning or evening skincare routine.
class RoutineTaskData {
  /// Creates a [RoutineTaskData] instance.
  const RoutineTaskData({
    required this.id,
    required this.period,
    required this.stepName,
    required this.instructions,
    required this.productType,
    required this.isCompleted,
  });

  /// Unique server identifier used when toggling completion.
  final String id;

  /// Time of day for this step (e.g. `morning` or `evening`).
  final String period;

  /// Short name of the routine step.
  final String stepName;

  /// Application instructions for the user.
  final String instructions;

  /// Recommended product category or type.
  final String productType;

  /// Whether the step has been marked completed today.
  final bool isCompleted;

  /// Parses a [RoutineTaskData] item from an API JSON map.
  factory RoutineTaskData.fromJson(Map<String, dynamic> json) {
    return RoutineTaskData(
      id: json['id']?.toString() ?? '',
      period: json['period']?.toString() ?? '',
      stepName: json['step_name']?.toString() ?? '',
      instructions: json['instructions']?.toString() ?? '',
      productType: json['product_type']?.toString() ?? '',
      isCompleted: json['is_completed'] as bool? ?? false,
    );
  }
}
