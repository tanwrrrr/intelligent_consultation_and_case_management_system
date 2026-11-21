import logging
from app.database import get_db_cursor
from app.services.firebase_service import send_push_notification

logger = logging.getLogger(__name__)

# Allowed notification types matching database/schema.sql enum
ALLOWED_NOTIF_TYPES = {'BOOKING', 'CASE', 'MESSAGE', 'WAITING_LIST', 'ATTENDANCE', 'SYSTEM'}

def create_notification(user_id, title, body, notif_type='SYSTEM', reference_id=None, reference_type=None):
    """
    Creates an in-app notification record in MySQL and sends an FCM push notification if available.
    """
    try:
        norm_type = (notif_type or 'SYSTEM').upper()
        if norm_type not in ALLOWED_NOTIF_TYPES:
            norm_type = 'SYSTEM'

        with get_db_cursor(commit=True) as cursor:
            cursor.execute(
                """
                INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type, is_read)
                VALUES (%s, %s, %s, %s, %s, %s, FALSE)
                """,
                (user_id, title, body, norm_type, reference_id, reference_type)
            )
            notif_id = cursor.lastrowid

            # Check if recipient has an active FCM token
            cursor.execute("SELECT fcm_token, full_name, email FROM users WHERE id = %s", (user_id,))
            user_row = cursor.fetchone()

        if user_row and user_row.get('fcm_token'):
            fcm_token = user_row['fcm_token']
            push_data = {
                'notification_id': str(notif_id),
                'type': norm_type,
                'reference_id': str(reference_id) if reference_id is not None else '',
                'reference_type': str(reference_type) if reference_type else '',
            }
            send_push_notification(fcm_token, title, body, data=push_data)

        return notif_id
    except Exception as e:
        logger.error(f"Error creating notification for user {user_id}: {str(e)}")
        return None


def notify_admins(title, body, notif_type='SYSTEM', reference_id=None, reference_type=None, exclude_user_id=None):
    """
    Creates an in-app notification record for all active Administrator accounts in MySQL,
    sends FCM push notifications where registered, and emits an SSE event to update
    the Admin Portal unread badge and notification feed in real time.
    """
    try:
        from app.services.sse_service import sse_manager

        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT u.id, u.email, u.full_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE'
            """)
            admins = cursor.fetchall()

        created_notif_ids = []
        for admin in admins:
            if exclude_user_id and admin['id'] == exclude_user_id:
                continue
            nid = create_notification(
                user_id=admin['id'],
                title=title,
                body=body,
                notif_type=notif_type,
                reference_id=reference_id,
                reference_type=reference_type
            )
            if nid:
                created_notif_ids.append(nid)

        # Broadcast SSE event to update Admin Portal unread badge and notification list immediately
        sse_manager.publish(
            event_name="notification.created",
            section="notifications",
            entity_id=created_notif_ids[0] if created_notif_ids else None,
            data={
                "title": title,
                "body": body,
                "type": (notif_type or 'SYSTEM').upper(),
                "reference_id": reference_id,
                "reference_type": reference_type,
                "created_ids": created_notif_ids
            }
        )
        return created_notif_ids
    except Exception as e:
        logger.error(f"Error notifying admins: {str(e)}")
        return []

def get_user_notifications(user_id, is_read=None, limit=50, offset=0):
    """
    Retrieves notification logs for a specific user.
    """
    with get_db_cursor() as cursor:
        query = "SELECT * FROM notifications WHERE user_id = %s"
        params = [user_id]

        if is_read is not None:
            query += " AND is_read = %s"
            params.append(bool(is_read))

        query += " ORDER BY created_at DESC, id DESC LIMIT %s OFFSET %s"
        params.extend([limit, offset])

        cursor.execute(query, tuple(params))
        notifications = cursor.fetchall()

    # Format datetime
    for n in notifications:
        if n.get('created_at'):
            n['created_at'] = str(n['created_at'])

    return notifications

def get_unread_count(user_id):
    """
    Returns the count of unread notifications for a user.
    """
    with get_db_cursor() as cursor:
        cursor.execute(
            "SELECT COUNT(*) as count FROM notifications WHERE user_id = %s AND is_read = FALSE",
            (user_id,)
        )
        row = cursor.fetchone()
        return row['count'] if row else 0

def mark_notification_as_read(notification_id, user_id):
    """
    Marks a single notification as read for the authorized user.
    """
    with get_db_cursor(commit=True) as cursor:
        cursor.execute(
            "SELECT id, user_id FROM notifications WHERE id = %s",
            (notification_id,)
        )
        notif = cursor.fetchone()

        if not notif:
            return None, "Notification not found"

        if notif['user_id'] != user_id:
            return None, "Unauthorized access to notification"

        cursor.execute(
            "UPDATE notifications SET is_read = TRUE WHERE id = %s",
            (notification_id,)
        )
        return True, None

def mark_all_notifications_as_read(user_id):
    """
    Marks all unread notifications for a user as read.
    """
    with get_db_cursor(commit=True) as cursor:
        cursor.execute(
            "UPDATE notifications SET is_read = TRUE WHERE user_id = %s AND is_read = FALSE",
            (user_id,)
        )
        updated_rows = cursor.rowcount
        return updated_rows

def save_fcm_token(user_id, fcm_token):
    """
    Updates the FCM token for a user.
    """
    with get_db_cursor(commit=True) as cursor:
        cursor.execute(
            "UPDATE users SET fcm_token = %s WHERE id = %s",
            (fcm_token, user_id)
        )
        return True
