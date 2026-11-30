import 'package:derma_care/core/network/api_client.dart';
import 'package:derma_care/core/services/notification_service.dart';
import 'package:derma_care/core/storage/local_storage_service.dart';
import 'package:derma_care/core/utils/constants.dart';
import 'package:derma_care/features/home/presentation/providers/water_tracking_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('disabled app notifications suppress hydration notifications', () async {
    final apiClient = _FakeApiClient(remindersEnabled: true);
    final notificationService = _FakeNotificationService();
    final storage = LocalStorageService.inMemory();
    await storage.writeBool(StorageKeys.notificationsEnabled, false);
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(apiClient),
        notificationServiceProvider.overrideWithValue(notificationService),
        localStorageServiceProvider.overrideWithValue(storage),
      ],
    );
    addTearDown(container.dispose);

    await container.read(waterTrackingProvider.future);
    await container.read(waterTrackingProvider.notifier).addGlass();

    expect(notificationService.notificationsEnabled, isFalse);
    expect(notificationService.glassNotifications, 0);
  });

  test('hydration notifications follow the server preference', () async {
    final apiClient = _FakeApiClient();
    final notificationService = _FakeNotificationService();
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(apiClient),
        notificationServiceProvider.overrideWithValue(notificationService),
      ],
    );
    addTearDown(container.dispose);

    await container.read(waterTrackingProvider.future);
    final notifier = container.read(waterTrackingProvider.notifier);

    await notifier.addGlass();
    expect(notificationService.glassNotifications, 0);

    await notifier.enableReminders();
    await notifier.addGlass();
    expect(notificationService.glassNotifications, 1);

    await notifier.disableReminders();
    await notifier.addGlass();
    expect(notificationService.glassNotifications, 1);
    expect(apiClient.glassesCompleted, 3);
  });
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient({this.remindersEnabled = false}) : super(dio: Dio());

  bool remindersEnabled;
  int glassesCompleted = 0;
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
        'dailyGoal': 8,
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
  int glassNotifications = 0;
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
  Future<void> showGlassCompletedNotification(int glassNumber) async {
    glassNotifications++;
  }

  @override
  Future<void> showGoalReachedNotification(int dailyGoal) async {}
}
