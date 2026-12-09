import 'package:flutter/material.dart';

/// Domain model representing an in-app notification entry.
class NotificationItem {
  /// Creates an immutable [NotificationItem].
  const NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
  });

  /// Unique notification identifier.
  final String id;

  /// Short notification headline.
  final String title;

  /// Detailed notification message body.
  final String body;

  /// Category key (e.g., `'appointment'`, `'prescription'`, `'hydration'`).
  final String type;

  /// Whether the user has already read this notification.
  final bool isRead;

  /// Timestamp when the notification was created.
  final DateTime createdAt;

  /// Convenience inverse of [isRead].
  bool get isUnread => !isRead;

  /// Material icon corresponding to [type].
  IconData get icon {
    switch (type) {
      case 'appointment':
        return Icons.calendar_today;
      case 'prescription':
        return Icons.medication_outlined;
      case 'hydration':
        return Icons.water_drop_outlined;
      case 'checkin':
        return Icons.photo_camera_outlined;
      case 'routine':
        return Icons.event_note_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  /// Human-readable relative timestamp (e.g., `'5 min ago'`, `'Yesterday'`).
  String get relativeTime {
    final elapsed = DateTime.now().difference(createdAt);
    if (elapsed.inMinutes < 1) return 'Just now';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes} min ago';
    if (elapsed.inDays < 1) return '${elapsed.inHours} hours ago';
    if (elapsed.inDays == 1) return 'Yesterday';
    if (elapsed.inDays < 7) return '${elapsed.inDays} days ago';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  /// Parses a [NotificationItem] from a backend JSON map.
  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? 'general',
      // Support both `isRead` and legacy `unread` boolean fields from the API.
      isRead: json['isRead'] as bool? ?? !(json['unread'] as bool? ?? false),
      createdAt: DateTime.parse(json['createdAt'].toString()),
    );
  }
}
