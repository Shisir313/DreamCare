import 'package:derma_care/core/errors/failure_simple.dart';
import 'package:derma_care/core/storage/secure_storage_service.dart';
import 'package:derma_care/core/utils/result.dart';
import 'package:derma_care/features/auth/data/repositories/fake_auth_repository.dart';
import 'package:derma_care/features/auth/domain/models/auth_tokens_simple.dart';
import 'package:derma_care/features/auth/domain/models/user_simple.dart';
import 'package:derma_care/features/auth/presentation/providers/auth_provider_simple.dart';
import 'package:derma_care/features/splash/presentation/screens/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('splash restores a saved session and opens home', (tester) async {
    final storage = _MemorySecureStorage()
      ..accessToken = 'valid-access'
      ..refreshToken = 'saved-refresh';
    final repository = _SessionRepository();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
        GoRoute(
          path: '/home',
          builder: (context, state) => const Text('Restored home'),
        ),
        GoRoute(
          path: '/onboarding/welcome',
          builder: (context, state) => const Text('Restored onboarding'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Restored home'), findsOneWidget);
  });

  test('restores a session with a valid saved access token', () async {
    final storage = _MemorySecureStorage()
      ..accessToken = 'valid-access'
      ..refreshToken = 'saved-refresh';
    final repository = _SessionRepository();
    final container = _createContainer(storage, repository);
    addTearDown(container.dispose);

    final result = await container.read(authProvider.notifier).restoreSession();

    expect(result.valueOrNull, isTrue);
    expect(repository.userRequests, 1);
    expect(repository.refreshRequests, 0);
    expect(container.read(authProvider).user?.id, 'demo-user');
    expect(storage.userId, 'demo-user');
  });

  test(
    'refreshes an expired access token before restoring the session',
    () async {
      final storage = _MemorySecureStorage()
        ..accessToken = 'expired-access'
        ..refreshToken = 'saved-refresh';
      final repository = _SessionRepository(accessExpired: true);
      final container = _createContainer(storage, repository);
      addTearDown(container.dispose);

      final result = await container
          .read(authProvider.notifier)
          .restoreSession();

      expect(result.valueOrNull, isTrue);
      expect(repository.userRequests, 2);
      expect(repository.refreshRequests, 1);
      expect(storage.accessToken, 'refreshed-access');
      expect(storage.refreshToken, 'refreshed-refresh');
      expect(container.read(authProvider).isAuthenticated, isTrue);
    },
  );

  test('does not make auth requests when no saved tokens exist', () async {
    final storage = _MemorySecureStorage();
    final repository = _SessionRepository();
    final container = _createContainer(storage, repository);
    addTearDown(container.dispose);

    final result = await container.read(authProvider.notifier).restoreSession();

    expect(result.valueOrNull, isFalse);
    expect(repository.userRequests, 0);
    expect(repository.refreshRequests, 0);
    expect(container.read(authProvider).isAuthenticated, isFalse);
  });
}

ProviderContainer _createContainer(
  _MemorySecureStorage storage,
  _SessionRepository repository,
) {
  return ProviderContainer(
    overrides: [
      secureStorageServiceProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(repository),
    ],
  );
}

class _MemorySecureStorage extends SecureStorageService {
  String? accessToken;
  String? refreshToken;
  String? userId;

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<String?> getRefreshToken() async => refreshToken;

  @override
  Future<void> saveAccessToken(String token) async {
    accessToken = token;
  }

  @override
  Future<void> saveRefreshToken(String token) async {
    refreshToken = token;
  }

  @override
  Future<void> saveUserId(String value) async {
    userId = value;
  }

  @override
  Future<void> clearAll() async {
    accessToken = null;
    refreshToken = null;
    userId = null;
  }
}

class _SessionRepository extends FakeAuthRepository {
  _SessionRepository({this.accessExpired = false})
    : _accessIsValid = !accessExpired;

  final bool accessExpired;
  int userRequests = 0;
  int refreshRequests = 0;
  bool _accessIsValid;

  @override
  Future<Result<User>> getCurrentUser() async {
    userRequests++;
    if (accessExpired && !_accessIsValid) {
      return Result.error(
        const Failure(
          message: 'Access token expired',
          code: 'authentication_failed',
        ),
      );
    }
    return Result.success(_demoUser);
  }

  @override
  Future<Result<AuthTokens>> refreshToken(String refreshToken) async {
    refreshRequests++;
    _accessIsValid = true;
    return Result.success(
      AuthTokens(
        accessToken: 'refreshed-access',
        refreshToken: 'refreshed-refresh',
        expiresAt: DateTime.now().add(const Duration(minutes: 15)),
      ),
    );
  }
}

final _demoUser = User(
  id: 'demo-user',
  phone: '9801234567',
  name: 'Demo Patient',
  email: 'demo@example.com',
  isOnboarded: true,
  createdAt: DateTime.utc(2025),
);
