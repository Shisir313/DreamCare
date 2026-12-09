import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../network/api_client.dart';

/// Uploads a profile photo to `/auth/me/photo/` and returns the resulting URL.
Future<String> uploadProfilePhoto({
  required ApiClient apiClient,
  required XFile image,
}) async {
  var filename = image.name;
  final lowerName = filename.toLowerCase();
  // Normalize Apple HEIC/HEIF extensions to .jpg so multipart upload validation accepts them.
  if (lowerName.endsWith('.heic') || lowerName.endsWith('.heif')) {
    final dot = filename.lastIndexOf('.');
    final base = dot > 0 ? filename.substring(0, dot) : 'profile_photo';
    filename = '$base.jpg';
  }
  final formData = FormData.fromMap({
    'file': await MultipartFile.fromFile(image.path, filename: filename),
  });
  try {
    final response = await apiClient.post<Map<String, dynamic>>(
      '/auth/me/photo/',
      data: formData,
    );
    final photoUrl = response.data?['profile_photo_url']?.toString();
    if (photoUrl == null || photoUrl.isEmpty) {
      throw const FormatException(
        'The server did not return the uploaded profile photo.',
      );
    }
    return photoUrl;
  } on DioException catch (e) {
    // Unwrap structured API validation errors (`error.details` or `error.message`).
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      final details = err['details'];
      if (details is Map && details.isNotEmpty) {
        final first = details.values.first;
        if (first is List && first.isNotEmpty) {
          throw StateError(first.first.toString());
        }
      }
      final msg = err['message']?.toString();
      if (msg != null && msg.isNotEmpty) {
        throw StateError(msg);
      }
    }
    rethrow;
  }
}
