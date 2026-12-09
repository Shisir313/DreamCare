import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Singleton service managing local push notifications and daily hydration reminders.
class NotificationService {
  static const List<int> _reminderHours = [9, 11, 13, 15, 17, 19, 21];

  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _notificationsEnabled = true;
  bool _waterRemindersRequested = false;

  /// Whether local notifications are currently enabled by user settings.
  bool get notificationsEnabled => _notificationsEnabled;

  /// Initializes timezone data, platform notification settings, and permissions.
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Initialize timezone
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kathmandu'));

    // Android settings
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const windowsSettings = WindowsInitializationSettings(
      appName: 'Dreamcare',
      appUserModelId: 'Com.DermaCare.DermaCare',
      guid: 'e712ba23-19ec-4b99-b1ec-13dcb16e5e30',
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
      windows: windowsSettings,
    );

    final initialized = await _notifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    if (initialized != true) {
      debugPrint('Failed to initialize notifications');
    }

    // Request permissions
    await _requestPermissions();
    _isInitialized = true;
  }

  /// Enables or disables notifications, preserving water reminder intent across toggles.
  Future<void> setEnabled(bool enabled) async {
    _notificationsEnabled = enabled;
    if (enabled) {
      await initialize();
      if (_waterRemindersRequested) await scheduleWaterReminders();
    } else {
      // Preserve whether reminders were requested so re-enabling restores them.
      final resumeWaterReminders = _waterRemindersRequested;
      await _cancelAllNotifications();
      _waterRemindersRequested = resumeWaterReminders;
    }
  }

  Future<void> _requestPermissions() async {
    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  void _onNotificationTap(NotificationResponse response) {
    // Handle notification tap - navigate to water tracking screen
    debugPrint('Notification tapped: ${response.payload}');
  }

  /// Schedules daily water reminders every 2 hours from 9 AM to 9 PM.
  Future<void> scheduleWaterReminders() async {
    _waterRemindersRequested = true;
    if (!_notificationsEnabled) return;
    await _cancelAllNotifications();

    for (var i = 0; i < _reminderHours.length; i++) {
      await _scheduleDailyNotification(
        id: i,
        hour: _reminderHours[i],
        minute: 0,
      );
    }
  }

  Future<void> _scheduleDailyNotification({
    required int id,
    required int hour,
    required int minute,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'water_reminder',
      'Water Reminders',
      channelDescription: 'Reminders to drink water throughout the day',
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      windows: WindowsNotificationDetails(),
    );

    // Get motivational messages
    final messages = _getMotivationalMessages();
    final message = messages[id % messages.length];

    await _notifications.zonedSchedule(
      id: id,
      title: '💧 Time to Hydrate!',
      body: message,
      scheduledDate: _nextInstanceOfTime(hour, minute),
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'water_reminder',
    );
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    // Roll forward to tomorrow if today's target time has already elapsed.
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    return scheduledDate;
  }

  List<String> _getMotivationalMessages() {
    return [
      'Stay hydrated for glowing skin! 🌟',
      'Your skin needs water. Drink up! 💦',
      'Hydration is the key to healthy skin! ✨',
      'Time for a water break! Keep that skin glowing! 🌊',
      'Don\'t forget to drink water! Your skin will thank you! 💧',
      'Healthy skin starts with hydration! Drink water now! 🥤',
      'Keep your skin fresh! Time to hydrate! 🌿',
    ];
  }

  /// Shows an immediate milestone notification when a water glass is logged.
  Future<void> showGlassCompletedNotification(
    int glassNumber,
    int dailyGoal,
  ) async {
    if (!_notificationsEnabled) return;
    const androidDetails = AndroidNotificationDetails(
      'water_achievement',
      'Water Achievements',
      channelDescription: 'Notifications for water drinking milestones',
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
    );

    const iosDetails = DarwinNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      windows: WindowsNotificationDetails(),
    );

    await _notifications.show(
      id: 1000 + glassNumber,
      title: '🎉 Great Job!',
      body: 'You completed glass $glassNumber of $dailyGoal! Keep it up!',
      notificationDetails: details,
    );
  }

  /// Shows a celebration notification when the daily hydration goal is reached.
  Future<void> showGoalReachedNotification(int dailyGoal) async {
    if (!_notificationsEnabled) return;
    const androidDetails = AndroidNotificationDetails(
      'water_achievement',
      'Water Achievements',
      channelDescription: 'Notifications for water drinking milestones',
      importance: Importance.max,
      priority: Priority.max,
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      windows: WindowsNotificationDetails(),
    );

    await _notifications.show(
      id: 2000,
      title: '🎉🎉 Amazing! Goal Reached! 🎉🎉',
      body: 'You reached your daily goal of $dailyGoal glasses! 💧✨',
      notificationDetails: details,
    );
  }

  /// Cancels all scheduled reminders and clears the active reminder request flag.
  Future<void> cancelAllReminders() async {
    _waterRemindersRequested = false;
    await _cancelAllNotifications();
  }

  Future<void> _cancelAllNotifications() async {
    for (var id = 0; id < _reminderHours.length; id++) {
      await _notifications.cancel(id: id);
    }
    await _notifications.cancelAll();
  }
}
