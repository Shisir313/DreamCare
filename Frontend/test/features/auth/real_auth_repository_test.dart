import 'package:derma_care/features/auth/data/repositories/real_auth_repository.dart';
import 'package:derma_care/features/auth/domain/models/login_request_simple.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('login sends phone identifiers as digits only', () async {
    final request = await _captureLoginRequest('981-313-5471');

    expect(request['phone'], '9813135471');
    expect(request['email'], '');
  });

  test('login preserves email identifiers', () async {
    final request = await _captureLoginRequest('user@example.com');

    expect(request['phone'], 'user@example.com');
    expect(request['email'], 'user@example.com');
  });

  test('refresh uses a rotated refresh token returned by the API', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://auth.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {'access': 'new-access', 'refresh': 'rotated-refresh'},
            ),
          );
        },
      ),
    );

    final result = await RealAuthRepository(dio: dio)
        .refreshToken('old-refresh');

    expect(result.valueOrNull?.accessToken, 'new-access');
    expect(result.valueOrNull?.refreshToken, 'rotated-refresh');
  });

  test(
    'connection errors explain how to restore local Android forwarding',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://auth.test'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          },
        ),
      );

      final result = await RealAuthRepository(dio: dio).login(
        const LoginRequest(phone: '9813135471', password: 'a-test-password'),
      );

      expect(result.failureOrNull?.code, 'connection_error');
      expect(result.failureOrNull?.message, contains('Cannot connect to'));
    },
  );
}

Future<Map<String, dynamic>> _captureLoginRequest(String identifier) async {
  Map<String, dynamic>? capturedRequest;
  final dio = Dio(BaseOptions(baseUrl: 'https://auth.test'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        capturedRequest = Map<String, dynamic>.from(options.data as Map);
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'access': 'access-token',
              'refresh': 'refresh-token',
              'user': {
                'id': 'user-id',
                'phone': '9813135471',
                'name': 'Test User',
                'profile_photo_url': '/api/v1/auth/me/photo/?v=user-id-1',
              },
            },
          ),
        );
      },
    ),
  );
  final repository = RealAuthRepository(dio: dio);

  final result = await repository.login(
    LoginRequest(phone: identifier, password: 'a-test-password'),
  );

  expect(result.isSuccess, isTrue);
  expect(
    result.valueOrNull?.$1.profilePhotoUrl,
    '/api/v1/auth/me/photo/?v=user-id-1',
  );
  return capturedRequest!;
}
