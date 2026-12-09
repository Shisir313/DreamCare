"""Notification dispatch services and push integration."""

import logging

from accounts.models import User
from notifications.models import DevicePlatform, DeviceToken, Notification, NotificationType
from notifications.push import get_push_service

logger = logging.getLogger(__name__)


def send_notification(
    user: User,
    title: str,
    body: str,
    notification_type: str = NotificationType.GENERAL,
    data: dict = None,
) -> Notification:
    """Create in-app notification record and deliver via FCM push service."""
    data = data or {}

    # Persist the in-app record first so push transport failures never drop notifications.
    notification = Notification.objects.create(
        user=user,
        title=title,
        body=body,
        notification_type=notification_type,
        data=data,
    )

    # Dispatch to user devices via push hook; failures are logged without failing callers.
    try:
        push_service = get_push_service()
        push_service.send_to_user(
            user=user,
            title=title,
            body=body,
            # Include notification_id and type so the mobile client can deep-link on tap.
            data={"notification_id": str(notification.id), "type": notification_type, **data},
        )
    except Exception as exc:
        logger.warning("Failed to dispatch push notification for user=%s: %s", user.id, exc)

    return notification


def mark_notification_as_read(notification_id, user: User) -> Notification:
    """Mark a specific notification as read."""
    # Scope lookup by user to prevent cross-user access to another user's notification ID.
    notification = Notification.objects.get(id=notification_id, user=user)
    if not notification.is_read:
        notification.is_read = True
        # Restrict update_fields to avoid overwriting concurrent changes and minimize SQL work.
        notification.save(update_fields=["is_read", "updated_at"])
    return notification


def mark_all_notifications_as_read(user: User) -> int:
    """Mark all unread notifications for a user as read."""
    # Bulk QuerySet update skips per-row save() signals for efficiency on large backlogs.
    return Notification.objects.filter(user=user, is_read=False).update(is_read=True)


def register_device_token(
    user: User,
    fcm_token: str,
    device_type: str = DevicePlatform.ANDROID,
) -> DeviceToken:
    """Register or update an FCM push device token."""
    # Key on fcm_token so re-registration or account switching on the same device updates ownership.
    device_token, _ = DeviceToken.objects.update_or_create(
        fcm_token=fcm_token,
        defaults={"user": user, "device_type": device_type},
    )
    return device_token
