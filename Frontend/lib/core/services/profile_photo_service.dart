import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../network/api_client.dart';

Future<String> uploadProfilePhoto({
  required ApiClient apiClient,
  required XFile image,
}) async {
  final formData = FormData.fromMap({
    'file': await MultipartFile.fromFile(image.path, filename: image.name),
  });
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
}
