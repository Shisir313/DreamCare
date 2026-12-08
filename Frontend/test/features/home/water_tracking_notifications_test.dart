import 'package:derma_care/core/network/api_client.dart';
import 'package:derma_care/core/services/notification_service.dart';
import 'package:derma_care/core/storage/local_storage_service.dart';
import 'package:derma_care/core/utils/constants.dart';
import 'package:derma_care/features/auth/domain/models/user_simple.dart';
import 'package:derma_care/features/auth/presentation/providers/auth_provider_simple.dart';
import 'package:derma_care/features/home/presentation/providers/water_tracking_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('disabled app notifications suppress hydration notifications', () async {
    final apiClient = _FakeApiClient(remindersEnabled: true);
    final notificationService = _FakeNotificationService();
    final storage = LocalStorageService.inMemory();
    final auth = _FakeAuth('user-1');
    await storage.writeBool(StorageKeys.notificationsEnabled, false);
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => auth),
        apiClientProvider.overrideWithValue(apiClient),
        notificationServiceProvider.overrideWithValue(notificationService),
        localStorageServiceProvider.overrideWithValue(storage),
      ],
    );
    addTearDown(container.dispose);

    await container.read(waterTrackingProvider.future);
    await container.read(waterTrackingProvider.notifier).addGlass();

    expect(notificationService.notificationsEnabled, isFalse);
    expect(notificationService.glassNotifications, isEmpty);
  });

  test('hydration notifications follow the server preference', () async {
    final apiClient = _FakeApiClient();
    final notificationService = _FakeNotificationService();
    final auth = _FakeAuth('user-1');
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => auth),
        apiClientProvider.overrideWithValue(apiClient),
        notificationServiceProvider.overrideWithValue(notificationService),
      ],
    );
    addTearDown(container.dispose);

    await container.read(waterTrackingProvider.future);
    final notifier = container.read(waterTrackingProvider.notifier);

    await notifier.addGlass();
    expect(notificationService.glassNotifications, isEmpty);

    await notifier.enableReminders();
    await notifier.addGlass();
    expect(notificationService.glassNotifications, hasLength(1));

    await notifier.disableReminders();
    await notifier.addGlass();
    expect(notificationService.glassNotifications, hasLength(1));
    expect(apiClient.glassesCompleted, 3);
  });

  test('glass notification uses the user hydration goal', () async {
    final apiClient = _FakeApiClient(remindersEnabled: true)
      ..dailyGoal = 12
      ..glassesCompleted = 9;
    final notificationService = _FakeNotificationService();
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuth('user-1')),
        apiClientProvider.overrideWithValue(apiClient),
        notificationServiceProvider.overrideWithValue(notificationService),
      ],
    );
    addTearDown(container.dispose);

    await container.read(waterTrackingProvider.future);
    await container.read(waterTrackingProvider.notifier).addGlass();

    expect(notificationService.glassNotifications, [(10, 12)]);
  });

  test('hydration tracking reloads when the signed-in user changes', () async {
    final apiClient = _FakeApiClient();
    final auth = _FakeAuth('user-1');
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => auth),
        apiClientProvider.overrideWithValue(apiClient),
        notificationServiceProvider.overrideWith(
          (ref) => _FakeNotificationService(),
        ),
      ],
    );
    addTearDown(container.dispose);

    final firstUserTracking = await container.read(
      waterTrackingProvider.future,
    );
    expect(firstUserTracking.dailyGoal, 8);

    apiClient.dailyGoal = 12;
    auth.switchUser('user-2');

    final secondUserTracking = await container.read(
      waterTrackingProvider.future,
    );
    expect(secondUserTracking.dailyGoal, 12);
  });
}

class _FakeAuth extends Auth {
  _FakeAuth(this._userId);

  String _userId;

  @override
  AuthState build() => AuthState(user: _user(_userId));

  void switchUser(String userId) {
    _userId = userId;
    state = AuthState(user: _user(userId));
  }

  User _user(String id) => User(
    id: id,
    phone: '9801234567',
    name: id,
    isOnboarded: true,
    createdAt: DateTime(2026),
  );
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient({this.remindersEnabled = false}) : super(dio: Dio());

  bool remindersEnabled;
  int glassesCompleted = 0;
  int dailyGoal = 8;
  final List<String> timestamps = [];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final data = switch (path) {
      '/hydration/today/' => {
        'date': DateTime.now().toIso8601String(),
        'glassesCompleted': glassesCompleted,
        'dailyGoal': dailyGoal,
        'timestamps': timestamps,
      },
      '/routines/reminders/' => {'water_reminders_enabled': remindersEnabled},
      _ => throw StateError('Unexpected GET endpoint: $path'),
    };
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: data as T,
    );
  }

  @override
  Future<Response<T>> post<T>(String path, {Object? data}) async {
    if (path != '/hydration/log/') {
      throw StateError('Unexpected POST endpoint: $path');
    }
    glassesCompleted++;
    timestamps.add(DateTime.now().toIso8601String());
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {'status': 'success', 'glassesLogged': 1} as T,
    );
  }

  @override
  Future<Response<T>> put<T>(String path, {Object? data}) async {
    if (path != '/routines/reminders/') {
      throw StateError('Unexpected PUT endpoint: $path');
    }
    remindersEnabled =
        (data as Map<String, dynamic>)['water_reminders_enabled'] as bool;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {'water_reminders_enabled': remindersEnabled} as T,
    );
  }
}

class _FakeNotificationService implements NotificationService {
  final List<(int, int)> glassNotifications = [];
  bool _enabled = true;

  @override
  bool get notificationsEnabled => _enabled;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
  }

  @override
  Future<void> scheduleWaterReminders() async {}

  @override
  Future<void> cancelAllReminders() async {}

  @override
  Future<void> showGlassCompletedNotification(
    int glassNumber,
    int dailyGoal,
  ) async {
    glassNotifications.add((glassNumber, dailyGoal));
  }

  @override
  Future<void> showGoalReachedNotification(int dailyGoal) async {}
}
