import 'package:derma_care/core/network/api_client.dart';
import 'package:derma_care/core/storage/local_storage_service.dart';
import 'package:derma_care/core/utils/constants.dart';
import 'package:derma_care/features/notifications/data/repositories/notification_repository.dart';
import 'package:derma_care/features/notifications/domain/models/notification_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';

void main() {
  test('appointment and prescription preferences filter the inbox', () async {
    final storage = LocalStorageService.inMemory();
    await storage.writeBool(StorageKeys.appointmentRemindersEnabled, false);
    await storage.writeBool(StorageKeys.prescriptionRemindersEnabled, false);
    final repository = _FakeNotificationRepository();
    final container = ProviderContainer(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storage),
        notificationRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final notifications = await container.read(notificationsProvider.future);

    expect(notifications.map((notification) => notification.type), ['routine']);
  });
}

class _FakeNotificationRepository extends NotificationRepository {
  _FakeNotificationRepository() : super(apiClient: ApiClient(dio: Dio()));

  @override
  Future<List<NotificationItem>> getNotifications() async {
    final createdAt = DateTime(2026, 1, 1);
    return [
      NotificationItem(
        id: 'appointment-1',
        title: 'Appointment',
        body: '',
        type: 'appointment',
        isRead: false,
        createdAt: createdAt,
      ),
      NotificationItem(
        id: 'prescription-1',
        title: 'Prescription',
        body: '',
        type: 'prescription',
        isRead: false,
        createdAt: createdAt,
      ),
      NotificationItem(
        id: 'routine-1',
        title: 'Routine',
        body: '',
        type: 'routine',
        isRead: false,
        createdAt: createdAt,
      ),
    ];
  }
}
