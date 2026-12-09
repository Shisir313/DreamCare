/// Represents a submitted weekly treatment check-in and optional clinician feedback.
class WeeklySkinCheckIn {
  /// Creates a [WeeklySkinCheckIn].
  const WeeklySkinCheckIn({
    required this.id,
    required this.weekNumber,
    required this.status,
    required this.frontPhotoUrl,
    required this.leftPhotoUrl,
    required this.rightPhotoUrl,
    required this.patientNote,
    required this.dermatologistFeedback,
    required this.reviewedAt,
    required this.submittedAt,
  });

  /// Unique check-in identifier.
  final String id;

  /// 1-based treatment week number.
  final int weekNumber;

  /// Review status (e.g. `pending_review`, `reviewed`).
  final String status;

  /// Signed URL for the front-facing photo, if available.
  final String? frontPhotoUrl;

  /// Signed URL for the left-side photo, if available.
  final String? leftPhotoUrl;

  /// Signed URL for the right-side photo, if available.
  final String? rightPhotoUrl;

  /// Optional note submitted by the patient.
  final String patientNote;

  /// Feedback written by the reviewing dermatologist, if reviewed.
  final String dermatologistFeedback;

  /// Timestamp when the dermatologist reviewed the check-in, if any.
  final DateTime? reviewedAt;

  /// Timestamp when the patient submitted the check-in.
  final DateTime submittedAt;

  /// Parses a [WeeklySkinCheckIn] from a backend JSON payload.
  factory WeeklySkinCheckIn.fromJson(Map<String, dynamic> json) {
    final weekNumber = json['weekNumber'];
    return WeeklySkinCheckIn(
      id: json['id']?.toString() ?? '',
      weekNumber: weekNumber is num
          ? weekNumber.toInt()
          : int.parse(weekNumber.toString()),
      status: json['status']?.toString() ?? '',
      frontPhotoUrl: _optionalString(json['frontPhotoUrl']),
      leftPhotoUrl: _optionalString(json['leftPhotoUrl']),
      rightPhotoUrl: _optionalString(json['rightPhotoUrl']),
      patientNote: json['patientNote']?.toString() ?? '',
      dermatologistFeedback:
          json['dermatologistFeedback']?.toString() ?? '',
      reviewedAt: _optionalDate(json['reviewedAt']),
      submittedAt: DateTime.parse(json['submittedAt'].toString()),
    );
  }
}

String? _optionalString(Object? value) {
  final stringValue = value?.toString();
  return stringValue == null || stringValue.isEmpty ? null : stringValue;
}

DateTime? _optionalDate(Object? value) {
  return value == null ? null : DateTime.parse(value.toString());
}
