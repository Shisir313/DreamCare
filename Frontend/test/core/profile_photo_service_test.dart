import 'dart:io';

import 'package:derma_care/core/network/api_client.dart';
import 'package:derma_care/core/services/profile_photo_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  test('uploads the selected image and returns its profile URL', () async {
    final directory = await Directory.systemTemp.createTemp(
      'profile-photo-upload-test',
    );
    addTearDown(() => directory.delete(recursive: true));
    final imageFile = File(
      '${directory.path}${Platform.pathSeparator}avatar.png',
    );
    await imageFile.writeAsBytes([1, 2, 3]);
    final apiClient = _ProfilePhotoApiClient();

    final photoUrl = await uploadProfilePhoto(
      apiClient: apiClient,
      image: XFile(imageFile.path),
    );

    expect(apiClient.path, '/auth/me/photo/');
    expect(apiClient.body, isA<FormData>());
    final photoFilePart = (apiClient.body! as FormData).files.single;
    expect(photoFilePart.key, 'file');
    expect(photoFilePart.value.filename, 'avatar.png');
    expect(photoUrl, '/api/v1/auth/me/photo/?v=test-version');
  });

  test('rejects a photo upload response without a URL', () async {
    final directory = await Directory.systemTemp.createTemp(
      'profile-photo-upload-test',
    );
    addTearDown(() => directory.delete(recursive: true));
    final imageFile = File(
      '${directory.path}${Platform.pathSeparator}avatar.png',
    );
    await imageFile.writeAsBytes([1, 2, 3]);
    final apiClient = _ProfilePhotoApiClient(includePhotoUrl: false);

    await expectLater(
      uploadProfilePhoto(apiClient: apiClient, image: XFile(imageFile.path)),
      throwsFormatException,
    );
  });
}

class _ProfilePhotoApiClient extends ApiClient {
  _ProfilePhotoApiClient({this.includePhotoUrl = true}) : super(dio: Dio());

  final bool includePhotoUrl;
  String? path;
  Object? body;

  @override
  Future<Response<T>> post<T>(String path, {Object? data}) async {
    this.path = path;
    body = data;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {
        if (includePhotoUrl)
          'profile_photo_url': '/api/v1/auth/me/photo/?v=test-version',
      } as T,
    );
  }
}
