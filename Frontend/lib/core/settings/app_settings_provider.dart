import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/local_storage_service.dart';
import '../utils/constants.dart';

class AppSettings {
  const AppSettings({
    this.notificationsEnabled = true,
    this.pushNotificationsEnabled = true,
    this.emailNotificationsEnabled = true,
    this.appointmentRemindersEnabled = true,
    this.prescriptionRemindersEnabled = true,
    this.darkMode = false,
  });

  final bool notificationsEnabled;
  final bool pushNotificationsEnabled;
  final bool emailNotificationsEnabled;
  final bool appointmentRemindersEnabled;
  final bool prescriptionRemindersEnabled;
  final bool darkMode;

  factory AppSettings.fromStorage(LocalStorageService storage) {
    return AppSettings(
      notificationsEnabled:
          storage.readBool(StorageKeys.notificationsEnabled) ?? true,
      pushNotificationsEnabled:
          storage.readBool(StorageKeys.pushNotificationsEnabled) ?? true,
      emailNotificationsEnabled:
          storage.readBool(StorageKeys.emailNotificationsEnabled) ?? true,
      appointmentRemindersEnabled:
          storage.readBool(StorageKeys.appointmentRemindersEnabled) ?? true,
      prescriptionRemindersEnabled:
          storage.readBool(StorageKeys.prescriptionRemindersEnabled) ?? true,
      darkMode: storage.getDarkMode() ?? false,
    );
  }

  AppSettings copyWith({
    bool? notificationsEnabled,
    bool? pushNotificationsEnabled,
    bool? emailNotificationsEnabled,
    bool? appointmentRemindersEnabled,
    bool? prescriptionRemindersEnabled,
    bool? darkMode,
  }) {
    return AppSettings(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      pushNotificationsEnabled:
          pushNotificationsEnabled ?? this.pushNotificationsEnabled,
      emailNotificationsEnabled:
          emailNotificationsEnabled ?? this.emailNotificationsEnabled,
      appointmentRemindersEnabled:
          appointmentRemindersEnabled ?? this.appointmentRemindersEnabled,
      prescriptionRemindersEnabled:
          prescriptionRemindersEnabled ?? this.prescriptionRemindersEnabled,
      darkMode: darkMode ?? this.darkMode,
    );
  }
}

final appSettingsProvider = NotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);

class AppSettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return AppSettings.fromStorage(ref.read(localStorageServiceProvider));
  }

  Future<void> setNotificationsEnabled(bool value) {
    return _save(
      StorageKeys.notificationsEnabled,
      value,
      state.copyWith(notificationsEnabled: value),
    );
  }

  Future<void> setPushNotificationsEnabled(bool value) {
    return _save(
      StorageKeys.pushNotificationsEnabled,
      value,
      state.copyWith(pushNotificationsEnabled: value),
    );
  }

  Future<void> setEmailNotificationsEnabled(bool value) {
    return _save(
      StorageKeys.emailNotificationsEnabled,
      value,
      state.copyWith(emailNotificationsEnabled: value),
    );
  }

  Future<void> setAppointmentRemindersEnabled(bool value) {
    return _save(
      StorageKeys.appointmentRemindersEnabled,
      value,
      state.copyWith(appointmentRemindersEnabled: value),
    );
  }

  Future<void> setPrescriptionRemindersEnabled(bool value) {
    return _save(
      StorageKeys.prescriptionRemindersEnabled,
      value,
      state.copyWith(prescriptionRemindersEnabled: value),
    );
  }

  Future<void> setDarkMode(bool value) {
    return _save(
      StorageKeys.isDarkMode,
      value,
      state.copyWith(darkMode: value),
    );
  }

  Future<void> resetPreferences() async {
    const defaults = AppSettings();
    final storage = ref.read(localStorageServiceProvider);
    final values = <String, bool>{
      StorageKeys.notificationsEnabled: defaults.notificationsEnabled,
      StorageKeys.pushNotificationsEnabled: defaults.pushNotificationsEnabled,
      StorageKeys.emailNotificationsEnabled: defaults.emailNotificationsEnabled,
      StorageKeys.appointmentRemindersEnabled:
          defaults.appointmentRemindersEnabled,
      StorageKeys.prescriptionRemindersEnabled:
          defaults.prescriptionRemindersEnabled,
      StorageKeys.isDarkMode: defaults.darkMode,
    };
    for (final entry in values.entries) {
      if (!await storage.writeBool(entry.key, entry.value)) {
        throw StateError('Could not save app preferences.');
      }
    }
    state = defaults;
  }

  Future<void> _save(String key, bool value, AppSettings updated) async {
    final saved = await ref
        .read(localStorageServiceProvider)
        .writeBool(key, value);
    if (!saved) throw StateError('Could not save app preferences.');
    state = updated;
  }
}
