import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';

/// Provider for local storage service
final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService.inMemory();
});

/// Local storage service for non-sensitive data
/// Uses shared_preferences for persistent storage or in-memory map as fallback
class LocalStorageService {
  /// Creates a storage service backed by [SharedPreferences].
  LocalStorageService(this._prefs) : _inMemoryMap = null;

  /// Creates an ephemeral in-memory storage fallback for tests or pre-init reads.
  LocalStorageService.inMemory()
    : _prefs = null,
      _inMemoryMap = <String, Object>{};

  final SharedPreferences? _prefs;
  final Map<String, Object>? _inMemoryMap;

  /// Reads a boolean preference by [key], or returns `null` if unset.
  bool? readBool(String key) {
    if (_prefs != null) return _prefs.getBool(key);
    return _inMemoryMap?[key] as bool?;
  }

  /// Writes a boolean preference [value] for [key].
  Future<bool> writeBool(String key, bool value) async {
    if (_prefs != null) return _prefs.setBool(key, value);
    _inMemoryMap?[key] = value;
    return true;
  }

  /// Persists the user's dark mode preference.
  Future<bool> setDarkMode(bool isDark) async {
    if (_prefs != null) {
      return await _prefs.setBool(StorageKeys.isDarkMode, isDark);
    }

    _inMemoryMap?[StorageKeys.isDarkMode] = isDark;
    return true;
  }

  /// Returns the persisted dark mode preference, or `null` if unset.
  bool? getDarkMode() {
    if (_prefs != null) {
      return _prefs.getBool(StorageKeys.isDarkMode);
    }
    return _inMemoryMap?[StorageKeys.isDarkMode] as bool?;
  }

  /// Persists whether the user has completed onboarding.
  Future<bool> setOnboardingComplete(bool complete) async {
    if (_prefs != null) {
      return await _prefs.setBool(StorageKeys.isOnboardingComplete, complete);
    }
    _inMemoryMap?[StorageKeys.isOnboardingComplete] = complete;
    return true;
  }

  /// Returns whether onboarding has been completed (defaults to `false`).
  bool isOnboardingComplete() {
    if (_prefs != null) {
      return _prefs.getBool(StorageKeys.isOnboardingComplete) ?? false;
    }
    return (_inMemoryMap?[StorageKeys.isOnboardingComplete] as bool?) ?? false;
  }

  /// Persists the user's privacy consent choice and its ISO-8601 timestamp.
  Future<bool> setPrivacyConsent({
    required bool given,
    required DateTime timestamp,
  }) async {
    if (_prefs != null) {
      final success1 = await _prefs.setBool(
        StorageKeys.privacyConsentGiven,
        given,
      );
      final success2 = await _prefs.setString(
        StorageKeys.privacyConsentTimestamp,
        timestamp.toIso8601String(),
      );
      return success1 && success2;
    }
    _inMemoryMap?[StorageKeys.privacyConsentGiven] = given;
    _inMemoryMap?[StorageKeys.privacyConsentTimestamp] = timestamp
        .toIso8601String();
    return true;
  }

  /// Returns the stored privacy consent flag, or `null` if not yet recorded.
  bool? getPrivacyConsent() {
    if (_prefs != null) {
      return _prefs.getBool(StorageKeys.privacyConsentGiven);
    }
    return _inMemoryMap?[StorageKeys.privacyConsentGiven] as bool?;
  }

  /// Returns the parsed timestamp when privacy consent was recorded.
  DateTime? getPrivacyConsentTimestamp() {
    final timestamp = _prefs != null
        ? _prefs.getString(StorageKeys.privacyConsentTimestamp)
        : (_inMemoryMap?[StorageKeys.privacyConsentTimestamp] as String?);
    if (timestamp == null) return null;
    return DateTime.tryParse(timestamp);
  }

  /// Persists the timestamp of the last successful data sync.
  Future<bool> setLastSyncTimestamp(DateTime timestamp) async {
    if (_prefs != null) {
      return await _prefs.setString(
        StorageKeys.lastSyncTimestamp,
        timestamp.toIso8601String(),
      );
    }
    _inMemoryMap?[StorageKeys.lastSyncTimestamp] = timestamp.toIso8601String();
    return true;
  }

  /// Returns the parsed timestamp of the last successful data sync.
  DateTime? getLastSyncTimestamp() {
    final timestamp = _prefs != null
        ? _prefs.getString(StorageKeys.lastSyncTimestamp)
        : (_inMemoryMap?[StorageKeys.lastSyncTimestamp] as String?);
    if (timestamp == null) return null;
    return DateTime.tryParse(timestamp);
  }

  /// Clears all non-sensitive local preferences (used during logout).
  Future<bool> clearAll() async {
    if (_prefs != null) {
      return await _prefs.clear();
    }
    _inMemoryMap?.clear();
    return true;
  }
}
