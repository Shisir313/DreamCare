import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/settings/app_settings_provider.dart';
import '../../../../core/services/notification_service.dart';
import '../../../auth/presentation/providers/auth_provider_simple.dart';
import '../../domain/models/water_tracking.dart';

part 'water_tracking_provider.g.dart';

/// Provides the local [NotificationService] instance for hydration reminders.
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

/// Manages daily water intake state, server sync, and hydration reminder scheduling.
@Riverpod(keepAlive: true)
class WaterTrackingNotifier extends _$WaterTrackingNotifier {
  late ApiClient _api;
  late NotificationService _notificationService;
  Future<void> _operationQueue = Future<void>.value();
  bool _remindersEnabled = false;

  @override
  Future<WaterTracking> build() async {
    // Re-initialize tracking whenever the authenticated user changes.
    final userId = ref.watch(
      authProvider.select((authState) => authState.user?.id),
    );
    if (userId == null) {
      throw StateError('Sign in to load hydration tracking.');
    }

    _api = ref.read(apiClientProvider);
    _notificationService = ref.read(notificationServiceProvider);
    final settings = ref.read(appSettingsProvider);
    await _notificationService.setEnabled(
      settings.notificationsEnabled && settings.pushNotificationsEnabled,
    );
    final tracking = await _fetchTracking();
    final reminderResponse = await _api.get<Map<String, dynamic>>(
      '/routines/reminders/',
    );
    _remindersEnabled =
        reminderResponse.data?['water_reminders_enabled'] as bool? ?? false;
    // Sync local scheduled notifications with the server-stored reminder preference.
    if (_remindersEnabled) {
      await _notificationService.scheduleWaterReminders();
    }
    return tracking;
  }

  /// Logs one additional glass of water and triggers completion/goal notifications.
  Future<void> addGlass() async {
    // Serialize mutations so rapid taps don't race against the server count.
    final updated = await _runSerialized<WaterTracking?>(() async {
      final current = await future;
      if (current.glassesCompleted >= current.dailyGoal) return null;

      await _api.post<Map<String, dynamic>>(
        '/hydration/log/',
        data: const {'glasses': 1},
      );
      final updated = await _fetchTracking();
      state = AsyncData(updated);
      return updated;
    });
    if (updated == null) return;

    if (!remindersEnabled || !_notificationService.notificationsEnabled) {
      return;
    }

    await _notificationService.showGlassCompletedNotification(
      updated.glassesCompleted,
      updated.dailyGoal,
    );

    // Special notification when goal reached
    if (updated.goalReached) {
      await _notificationService.showGoalReachedNotification(updated.dailyGoal);
    }
  }

  /// Removes the most recently logged glass of water for today.
  Future<void> undoLastGlass() async {
    await _runSerialized<WaterTracking?>(() async {
      final current = await future;
      if (current.glassesCompleted <= 0) return null;

      await _api.delete<Map<String, dynamic>>('/hydration/log/');
      final updated = await _fetchTracking();
      state = AsyncData(updated);
      return updated;
    });
  }

  /// Chains async state mutations sequentially so concurrent taps execute in order.
  Future<T> _runSerialized<T>(Future<T> Function() operation) {
    final result = _operationQueue.then((_) => operation());
    // Swallow errors on the queue tail so one failed request doesn't stall future operations.
    _operationQueue = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  Future<WaterTracking> _fetchTracking() async {
    final response = await _api.get<Map<String, dynamic>>('/hydration/today/');
    final data = response.data;
    if (data == null) {
      throw StateError('The server returned no hydration data.');
    }
    return WaterTracking.fromJson(data);
  }

  /// Enables periodic water reminders locally and persists the setting on the server.
  Future<void> enableReminders() async {
    await _notificationService.scheduleWaterReminders();
    try {
      await _api.put<Map<String, dynamic>>(
        '/routines/reminders/',
        data: const {'water_reminders_enabled': true},
      );
      _remindersEnabled = true;
    } catch (_) {
      // Roll back local scheduled reminders if persisting the preference fails.
      await _notificationService.cancelAllReminders();
      rethrow;
    }
  }

  /// Disables water reminders on the server and cancels local scheduled notifications.
  Future<void> disableReminders() async {
    await _api.put<Map<String, dynamic>>(
      '/routines/reminders/',
      data: const {'water_reminders_enabled': false},
    );
    _remindersEnabled = false;
    await _notificationService.cancelAllReminders();
  }

  /// Whether periodic water reminders are currently enabled.
  bool get remindersEnabled {
    return _remindersEnabled;
  }
}
