import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/secure_storage_service.dart';
import '../utils/constants.dart';

/// Riverpod provider for the shared [ApiClient] instance.
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(storage: ref.read(secureStorageServiceProvider));
});

/// HTTP client wrapper around [Dio] that injects bearer authentication tokens.
class ApiClient {
  /// Creates an [ApiClient] with optional custom [Dio] and [SecureStorageService] instances.
  ApiClient({Dio? dio, SecureStorageService? storage})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiConstants.baseUrl,
              connectTimeout: ApiConstants.connectTimeout,
              receiveTimeout: ApiConstants.receiveTimeout,
              sendTimeout: ApiConstants.sendTimeout,
              // Bypass ngrok's browser warning interstitial when hitting tunneled dev servers.
              headers: const {'ngrok-skip-browser-warning': 'true'},
            ),
          ),
      _storage = storage ?? SecureStorageService();

  final Dio _dio;
  final SecureStorageService _storage;

  /// Sends an unauthenticated `GET` request to [path].
  Future<Response<T>> getPublic<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) {
    return _dio.get<T>(path, queryParameters: queryParameters);
  }

  /// Sends an authenticated `GET` request to [path].
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _dio.get<T>(
      path,
      queryParameters: queryParameters,
      options: await _authorizedOptions(),
    );
  }

  /// Sends an authenticated `POST` request to [path] with optional [data].
  Future<Response<T>> post<T>(String path, {Object? data}) async {
    return _dio.post<T>(
      path,
      data: data,
      options: await _authorizedOptions(isMultipart: data is FormData),
    );
  }

  /// Sends an authenticated `PATCH` request to [path] with optional [data].
  Future<Response<T>> patch<T>(String path, {Object? data}) async {
    return _dio.patch<T>(
      path,
      data: data,
      options: await _authorizedOptions(isMultipart: data is FormData),
    );
  }

  /// Sends an authenticated `PUT` request to [path] with optional [data].
  Future<Response<T>> put<T>(String path, {Object? data}) async {
    return _dio.put<T>(
      path,
      data: data,
      options: await _authorizedOptions(isMultipart: data is FormData),
    );
  }

  /// Sends an authenticated `DELETE` request to [path] with optional [data].
  Future<Response<T>> delete<T>(String path, {Object? data}) async {
    return _dio.delete<T>(
      path,
      data: data,
      options: await _authorizedOptions(),
    );
  }

  Future<Options> _authorizedOptions({bool isMultipart = false}) async {
    final accessToken = await _storage.getAccessToken();
    // Fail fast before hitting the network if no session token is available.
    if (accessToken == null || accessToken.isEmpty) {
      throw StateError('You must be signed in to access this data.');
    }

    return Options(
      // Let FormData uploads use multipart headers while defaulting standard payloads to JSON.
      contentType: isMultipart
          ? Headers.multipartFormDataContentType
          : Headers.jsonContentType,
      headers: {'Authorization': 'Bearer $accessToken'},
    );
  }
}
