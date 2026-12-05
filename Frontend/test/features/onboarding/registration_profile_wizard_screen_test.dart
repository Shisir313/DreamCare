import 'package:derma_care/core/network/api_client.dart';
import 'package:derma_care/core/storage/local_storage_service.dart';
import 'package:derma_care/features/auth/domain/models/auth_tokens_simple.dart';
import 'package:derma_care/features/auth/domain/models/login_request_simple.dart';
import 'package:derma_care/features/auth/domain/models/user_simple.dart';
import 'package:derma_care/features/auth/presentation/providers/auth_provider_simple.dart';
import 'package:derma_care/features/onboarding/presentation/screens/registration_profile_wizard_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('registration steps 3 and 5 fit a narrow phone layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const RegistrationProfileWizardScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'page 1');

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'skin profile page');
    await tester.ensureVisible(find.text('Analyze Habits'));
    await tester.tap(find.text('Analyze Habits'));
    await tester.pumpAndSettle();
    expect(find.text('Primary skin concerns'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'page 3');

    await tester.ensureVisible(find.text('Generate Summary'));
    await tester.tap(find.text('Generate Summary'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue to Hydration'));
    await tester.tap(find.text('Continue to Hydration'));
    await tester.pumpAndSettle();
    expect(find.text("Let's talk hydration"), findsOneWidget);

    final measurementFields = find.byType(TextField);
    await tester.ensureVisible(measurementFields.at(1));
    await tester.enterText(measurementFields.at(1), '80');
    await tester.pump();
    expect(find.text('3.0 L / day'), findsOneWidget);
    expect(find.text('12 glasses of 250 ml'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('new account is created only after the final profile step', (
    tester,
  ) async {
    final auth = _RegistrationAuth();
    final apiClient = _OnboardingApiClient();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const RegistrationProfileWizardScreen(
            registrationRequest: RegisterRequest(
              phone: '9801234567',
              name: 'Test User',
              password: 'StrongPass123!',
            ),
          ),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('Home')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(() => auth),
          apiClientProvider.overrideWithValue(apiClient),
          localStorageServiceProvider.overrideWithValue(
            LocalStorageService.inMemory(),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(auth.registrationRequests, isEmpty);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oily'));
    await tester.ensureVisible(find.text('Analyze Habits'));
    await tester.tap(find.text('Analyze Habits'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    expect(find.text('Oily'), findsOneWidget);
    await tester.ensureVisible(find.text('Analyze Habits'));
    await tester.tap(find.text('Analyze Habits'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Generate Summary'));
    await tester.tap(find.text('Generate Summary'));
    await tester.pumpAndSettle();
    expect(find.text('Oily Skin Type'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue to Hydration'));
    await tester.tap(find.text('Continue to Hydration'));
    await tester.pumpAndSettle();
    expect(auth.registrationRequests, isEmpty);

    await tester.ensureVisible(find.text('Complete Profile'));
    await tester.tap(find.text('Complete Profile'));
    await tester.pumpAndSettle();

    expect(auth.registrationRequests, hasLength(1));
    expect(
      auth.registrationRequests.single,
      const RegisterRequest(
        phone: '9801234567',
        name: 'Test User',
        password: 'StrongPass123!',
      ),
    );
    expect(apiClient.patches['/profile/skin/']?['skin_type'], 'oily');
    expect(find.text('Home'), findsOneWidget);
  });
}

class _RegistrationAuth extends Auth {
  final List<RegisterRequest> registrationRequests = [];

  @override
  AuthState build() => const AuthState();

  @override
  Future<void> register(
    String phone,
    String name,
    String password, {
    String? email,
  }) async {
    registrationRequests.add(
      RegisterRequest(
        phone: phone,
        name: name,
        password: password,
        email: email,
      ),
    );
    state = AuthState(
      user: User(
        id: 'test-user',
        phone: phone,
        name: name,
        email: email,
        isOnboarded: false,
        createdAt: DateTime(2026),
      ),
      tokens: AuthTokens(
        accessToken: 'access',
        refreshToken: 'refresh',
        expiresAt: DateTime(2030),
      ),
    );
  }
}

class _OnboardingApiClient extends ApiClient {
  _OnboardingApiClient() : super(dio: Dio());

  final Map<String, Map<String, dynamic>> patches = {};

  @override
  Future<Response<T>> getPublic<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _response(path, <dynamic>[]);
  }

  @override
  Future<Response<T>> post<T>(String path, {Object? data}) async {
    return _response(path, <String, dynamic>{});
  }

  @override
  Future<Response<T>> patch<T>(String path, {Object? data}) async {
    patches[path] = Map<String, dynamic>.from(data! as Map);
    return _response(path, <String, dynamic>{});
  }

  @override
  Future<Response<T>> put<T>(String path, {Object? data}) async {
    return _response(path, <String, dynamic>{});
  }

  Response<T> _response<T>(String path, Object data) {
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: data as T,
    );
  }
}
