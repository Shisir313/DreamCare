import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:flutter/services.dart';

import '../../../../core/errors/failure_simple.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/utils/result.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/real_auth_repository.dart';
import '../../domain/models/auth_tokens_simple.dart';
import '../../domain/models/login_request_simple.dart';
import '../../domain/models/user_simple.dart';

part 'auth_provider_simple.g.dart';

/// Provider for auth repository
@riverpod
AuthRepository authRepository(Ref ref) {
  return RealAuthRepository(
    secureStorage: ref.read(secureStorageServiceProvider),
  );
}

/// Auth state
class AuthState {
  const AuthState({
    this.user,
    this.tokens,
    this.isLoading = false,
    this.error,
    this.errorDetails,
  });

  final User? user;
  final AuthTokens? tokens;
  final bool isLoading;
  final String? error;
  final Map<String, dynamic>? errorDetails;

  bool get isAuthenticated => user != null && tokens != null;
  bool get needsOnboarding => user != null && user!.isOnboarded == false;

  AuthState copyWith({
    User? user,
    AuthTokens? tokens,
    bool? isLoading,
    String? error,
    Map<String, dynamic>? errorDetails,
    bool clearUser = false,
    bool clearTokens = false,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      tokens: clearTokens ? null : (tokens ?? this.tokens),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      errorDetails: clearError ? null : (errorDetails ?? this.errorDetails),
    );
  }
}

/// Auth notifier using Riverpod 3.x
@Riverpod(keepAlive: true)
class Auth extends _$Auth {
  @override
  AuthState build() => const AuthState();

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  SecureStorageService get _secureStorage =>
      ref.read(secureStorageServiceProvider);

  void markOnboarded() {
    final user = state.user;
    if (user == null || user.isOnboarded) return;
    state = state.copyWith(user: user.copyWith(isOnboarded: true));
  }

  void updateProfilePhoto(String photoUrl) {
    final user = state.user;
    if (user == null) return;
    state = state.copyWith(user: user.copyWith(profilePhotoUrl: photoUrl));
  }

  Future<Result<bool>> restoreSession() async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final accessToken = await _secureStorage.getAccessToken();
      final refreshToken = await _secureStorage.getRefreshToken();

      if (accessToken != null && accessToken.isNotEmpty) {
        final currentUser = await _repository.getCurrentUser();
        switch (currentUser) {
          case Success(value: final user):
            await _setRestoredSession(user, accessToken, refreshToken ?? '');
            return Result.success(true);
          case Error(failure: final failure):
            if (!_isAuthenticationFailure(failure)) {
              return _sessionRestoreError(failure);
            }
        }
      }

      if (refreshToken == null || refreshToken.isEmpty) {
        await _secureStorage.clearAll();
        state = const AuthState();
        return Result.success(false);
      }

      final refreshResult = await _repository.refreshToken(refreshToken);
      switch (refreshResult) {
        case Error(failure: final failure):
          if (_isAuthenticationFailure(failure)) {
            await _secureStorage.clearAll();
            state = const AuthState();
            return Result.success(false);
          }
          return _sessionRestoreError(failure);
        case Success(value: final tokens):
          await _secureStorage.saveAccessToken(tokens.accessToken);
          await _secureStorage.saveRefreshToken(tokens.refreshToken);
          final currentUser = await _repository.getCurrentUser();
          switch (currentUser) {
            case Success(value: final user):
              await _setRestoredSession(
                user,
                tokens.accessToken,
                tokens.refreshToken,
              );
              return Result.success(true);
            case Error(failure: final failure):
              if (_isAuthenticationFailure(failure)) {
                await _secureStorage.clearAll();
                state = const AuthState();
                return Result.success(false);
              }
              return _sessionRestoreError(failure);
          }
      }
    } on PlatformException {
      return _sessionRestoreError(
        const Failure(
          message: 'Secure login storage is unavailable. Please log in again.',
          code: 'secure_storage_error',
        ),
      );
    }
  }

  Future<void> _setRestoredSession(
    User user,
    String accessToken,
    String refreshToken,
  ) async {
    await _secureStorage.saveUserId(user.id);
    state = AuthState(
      user: user,
      tokens: AuthTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresAt: _accessTokenExpiry(accessToken),
      ),
    );
  }

  Result<bool> _sessionRestoreError(Failure failure) {
    state = AuthState(error: failure.message, errorDetails: failure.details);
    return Result.error(failure);
  }

  bool _isAuthenticationFailure(Failure failure) {
    return const {
      'authentication_failed',
      'token_not_valid',
      'invalid_token',
      'unauthorized',
    }.contains(failure.code);
  }

  DateTime _accessTokenExpiry(String token) {
    final parts = token.split('.');
    if (parts.length == 3) {
      try {
        final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
        );
        if (payload is Map && payload['exp'] is num) {
          return DateTime.fromMillisecondsSinceEpoch(
            ((payload['exp'] as num) * 1000).round(),
          );
        }
      } on FormatException {
        // Fall back for malformed or non-JWT test tokens.
      }
    }
    return DateTime.now().add(const Duration(hours: 24));
  }

  Future<void> login(String phone, String password) async {
    print('🔐 Auth: Login started for $phone');
    state = state.copyWith(isLoading: true, clearError: true);

    final result = await _repository.login(
      LoginRequest(phone: phone, password: password),
    );

    switch (result) {
      case Success(value: final data):
        final (user, tokens) = data;
        await _secureStorage.saveAccessToken(tokens.accessToken);
        await _secureStorage.saveRefreshToken(tokens.refreshToken);
        await _secureStorage.saveUserId(user.id);
        state = AuthState(user: user, tokens: tokens);
      case Error(failure: final failure):
        print('❌ Auth: Login failed - ${failure.message}');
        state = state.copyWith(
          isLoading: false,
          error: failure.message,
          errorDetails: failure.details,
        );
    }
  }

  Future<void> register(
    String phone,
    String name,
    String password, {
    String? email,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    final result = await _repository.register(
      RegisterRequest(
        phone: phone,
        name: name,
        password: password,
        email: email,
      ),
    );

    switch (result) {
      case Success(value: final data):
        final (user, tokens) = data;
        await _secureStorage.saveAccessToken(tokens.accessToken);
        await _secureStorage.saveRefreshToken(tokens.refreshToken);
        await _secureStorage.saveUserId(user.id);
        state = AuthState(user: user, tokens: tokens);
      case Error(failure: final failure):
        state = state.copyWith(
          isLoading: false,
          error: failure.message,
          errorDetails: failure.details,
        );
    }
  }

  Future<Result<User>> updateProfile({
    String? name,
    String? phone,
    DateTime? dateOfBirth,
  }) async {
    final result = await _repository.updateProfile(
      name: name,
      phone: phone,
      dateOfBirth: dateOfBirth,
    );

    switch (result) {
      case Success(value: final user):
        state = state.copyWith(user: user);
      case Error():
        break;
    }

    return result;
  }

  Future<void> logout() async {
    await _repository.logout();
    await _secureStorage.clearAll();
    state = const AuthState();
  }

  Future<Result<void>> deleteAccount(String password) async {
    final result = await _repository.deleteAccount(password);
    if (result.isSuccess) {
      await _secureStorage.clearAll();
      state = const AuthState();
    }
    return result;
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

// Convenience providers
@riverpod
User? currentUser(Ref ref) {
  return ref.watch(authProvider).user;
}

@riverpod
bool isAuthenticated(Ref ref) {
  return ref.watch(authProvider).isAuthenticated;
}
