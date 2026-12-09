import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../domain/models/progress_photo.dart';
import '../../domain/models/weekly_skin_check_in.dart';

/// Provides a [ProgressRepository] backed by the shared [ApiClient].
final progressRepositoryProvider = Provider<ProgressRepository>((ref) {
  return ProgressRepository(apiClient: ref.read(apiClientProvider));
});

/// Handles progress photo uploads, photo gallery retrieval, and weekly check-ins.
class ProgressRepository {
  /// Creates a [ProgressRepository] using the given [apiClient].
  const ProgressRepository({required this.apiClient});

  /// HTTP client used for progress and check-in endpoints.
  final ApiClient apiClient;

  /// Fetches all uploaded progress photos sorted newest-first.
  Future<List<ProgressPhoto>> getPhotos() async {
    final response = await apiClient.get<dynamic>('/photos/');
    final data = response.data;
    if (data is! List) {
      throw const FormatException('Expected a progress photo array.');
    }

    final photos = data
        .map(
          (item) => ProgressPhoto.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    // Sort newest-first client-side so the gallery always shows recent uploads first.
    photos.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return photos;
  }

  /// Fetches the user's submitted weekly treatment check-ins sorted newest-first.
  Future<List<WeeklySkinCheckIn>> getWeeklyCheckIns() async {
    final response = await apiClient.get<dynamic>(
      '/prescriptions/check-ins/history/',
    );
    final data = response.data;
    if (data is! List) {
      throw const FormatException('Expected a weekly check-in array.');
    }

    final checkIns = data
        .map(
          (item) => WeeklySkinCheckIn.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    // Sort newest-first so the most recent check-in appears at the top.
    checkIns.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return checkIns;
  }

  /// Uploads a progress photo from [filePath] tagged with its capture [angle].
  Future<ProgressPhoto> uploadPhoto({
    required String filePath,
    required String angle,
  }) async {
    final formData = FormData.fromMap({
      'angle': angle,
      'file': await MultipartFile.fromFile(filePath),
    });
    final response = await apiClient.post<Map<String, dynamic>>(
      '/photos/upload/',
      data: formData,
    );
    return ProgressPhoto.fromJson(
      Map<String, dynamic>.from(response.data ?? const <String, dynamic>{}),
    );
  }

  /// Submits a weekly check-in linking the three uploaded angle photo IDs and an optional note.
  Future<void> submitWeeklyCheckIn({
    required int weekNumber,
    required String frontPhotoId,
    required String leftPhotoId,
    required String rightPhotoId,
    String patientNote = '',
  }) async {
    await apiClient.post<Map<String, dynamic>>(
      '/prescriptions/check-ins/submit/',
      data: {
        'week_number': weekNumber,
        'front_photo_id': frontPhotoId,
        'left_photo_id': leftPhotoId,
        'right_photo_id': rightPhotoId,
        'patient_note': patientNote,
      },
    );
  }
}
