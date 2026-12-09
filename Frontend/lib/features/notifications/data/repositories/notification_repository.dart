import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/settings/app_settings_provider.dart';
import '../../domain/models/notification_item.dart';

/// Provides the [NotificationRepository] backed by [apiClientProvider].
final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(apiClient: ref.read(apiClientProvider));
});

/// Fetches notifications and filters them against the user's reminder preferences.
final notificationsProvider = FutureProvider<List<NotificationItem>>((
  ref,
) async {
  final settings = ref.watch(appSettingsProvider);
  final notifications = await ref
      .read(notificationRepositoryProvider)
      .getNotifications();
  // Filter client-side so toggling reminder preferences updates the list without a backend call.
  return notifications.where((notification) {
    if (notification.type == 'appointment' &&
        !settings.appointmentRemindersEnabled) {
      return false;
    }
    if (notification.type == 'prescription' &&
        !settings.prescriptionRemindersEnabled) {
      return false;
    }
    return true;
  }).toList();
});

/// Repository for fetching and updating in-app notifications.
class NotificationRepository {
  /// Creates a [NotificationRepository] using [apiClient].
  const NotificationRepository({required this.apiClient});

  /// HTTP client used to call notification endpoints.
  final ApiClient apiClient;

  /// Fetches all notifications for the signed-in user.
  Future<List<NotificationItem>> getNotifications() async {
    final response = await apiClient.get<dynamic>('/notifications/');
    final data = response.data;
    if (data is! List) {
      throw const FormatException('Expected a notifications array.');
    }
    return data
        .map(
          (item) =>
              NotificationItem.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  /// Marks a single notification [notificationId] as read.
  Future<void> markRead(String notificationId) async {
    await apiClient.post<void>('/notifications/$notificationId/read/');
  }

  /// Marks all notifications for the current user as read.
  Future<void> markAllRead() async {
    await apiClient.post<void>('/notifications/mark-all-read/');
  }
}
