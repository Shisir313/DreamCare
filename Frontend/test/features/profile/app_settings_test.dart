import 'package:derma_care/core/settings/app_settings_provider.dart';
import 'package:derma_care/core/storage/local_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('settings are persisted and restored from local storage', () async {
    final storage = LocalStorageService.inMemory();
    final firstContainer = ProviderContainer(
      overrides: [localStorageServiceProvider.overrideWithValue(storage)],
    );
    addTearDown(firstContainer.dispose);

    final notifier = firstContainer.read(appSettingsProvider.notifier);
    await notifier.setDarkMode(true);
    await notifier.setNotificationsEnabled(false);
    await notifier.setAppointmentRemindersEnabled(false);

    expect(firstContainer.read(appSettingsProvider).darkMode, isTrue);
    expect(
      firstContainer.read(appSettingsProvider).notificationsEnabled,
      isFalse,
    );

    final restoredContainer = ProviderContainer(
      overrides: [localStorageServiceProvider.overrideWithValue(storage)],
    );
    addTearDown(restoredContainer.dispose);

    final restored = restoredContainer.read(appSettingsProvider);
    expect(restored.darkMode, isTrue);
    expect(restored.notificationsEnabled, isFalse);
    expect(restored.appointmentRemindersEnabled, isFalse);
    expect(restored.emailNotificationsEnabled, isTrue);
  });

  test('reset restores all default app preferences', () async {
    final storage = LocalStorageService.inMemory();
    final container = ProviderContainer(
      overrides: [localStorageServiceProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(appSettingsProvider.notifier);
    await notifier.setDarkMode(true);
    await notifier.setPushNotificationsEnabled(false);
    await notifier.resetPreferences();

    final settings = container.read(appSettingsProvider);
    expect(settings.darkMode, isFalse);
    expect(settings.pushNotificationsEnabled, isTrue);
    expect(settings.notificationsEnabled, isTrue);
  });
}
