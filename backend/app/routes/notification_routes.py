import logging
from flask import Blueprint, request, jsonify, g
from app.middlewares.auth_middleware import token_required
from app.utils.responses import success_response
from app.services.notification_service import (
    create_notification,
    get_user_notifications,
    get_unread_count,
    mark_notification_as_read,
    mark_all_notifications_as_read,
    save_fcm_token,
)

logger = logging.getLogger(__name__)

notification_bp = Blueprint('notification_bp', __name__)


def _format_notification(n):
    """
    Normalise a raw PyMySQL notification row to a JSON-safe dict.
    Handles MySQL bit fields (is_read returned as bytes b'\\x00'/b'\\x01'),
    datetimes, and any other non-serialisable types that _sanitize_data
    will not see because we call success_response only at the top level.
    """
    return {
        'id': int(n.get('id', 0)),
        'user_id': int(n.get('user_id', 0)),
        'title': str(n.get('title') or 'Notification'),
        'body': str(n.get('body') or ''),
        'type': str(n.get('type') or 'SYSTEM').upper(),
        'reference_id': int(n['reference_id']) if n.get('reference_id') is not None else None,
        'reference_type': str(n['reference_type']) if n.get('reference_type') else None,
        # is_read can be True, False, 1, 0, b'\x01', b'\x00' – normalise to bool
        'is_read': bool(n.get('is_read')) if not isinstance(n.get('is_read'), bytes)
                   else (n.get('is_read') != b'\x00'),
        'created_at': str(n['created_at']) if n.get('created_at') else None,
    }


@notification_bp.route('', methods=['GET'])
@token_required
def list_notifications():
    """
    Get list of notifications for the authenticated user.
    Query params:
      - is_read: 'true' | 'false' (optional)
      - limit: int (default 50)
      - offset: int (default 0)
    """
    user_id = g.current_user['id']
    is_read_param = request.args.get('is_read')
    limit = request.args.get('limit', default=50, type=int)
    offset = request.args.get('offset', default=0, type=int)

    is_read_bool = None
    if is_read_param is not None:
        if is_read_param.lower() in ('true', '1'):
            is_read_bool = True
        elif is_read_param.lower() in ('false', '0'):
            is_read_bool = False

    raw_notifications = get_user_notifications(
        user_id=user_id,
        is_read=is_read_bool,
        limit=limit,
        offset=offset
    )
    notifications = [_format_notification(n) for n in raw_notifications]
    unread_count = get_unread_count(user_id)

    return success_response(data={
        'notifications': notifications,
        'unread_count': int(unread_count),
        'count': len(notifications)
    }, message="Notifications retrieved successfully")


@notification_bp.route('/unread-count', methods=['GET'])
@token_required
def get_unread_notification_count():
    """
    Get unread notification count badge for the authenticated user.
    """
    user_id = g.current_user['id']
    unread_count = get_unread_count(user_id)

    return success_response(data={
        'unread_count': int(unread_count)
    })


@notification_bp.route('/<int:notification_id>/read', methods=['PUT', 'POST'])
@token_required
def mark_as_read(notification_id):
    """
    Mark a specific notification as read.
    """
    user_id = g.current_user['id']
    success, err = mark_notification_as_read(notification_id, user_id)

    if err:
        return jsonify({'success': False, 'message': err}), 404 if 'not found' in err.lower() else 403

    unread_count = get_unread_count(user_id)
    return success_response(data={
        'unread_count': int(unread_count)
    }, message='Notification marked as read')


@notification_bp.route('/mark-all-read', methods=['PUT', 'POST'])
@token_required
def mark_all_read():
    """
    Mark all unread notifications for the authenticated user as read.
    """
    user_id = g.current_user['id']
    updated_count = mark_all_notifications_as_read(user_id)

    return success_response(data={
        'updated_count': int(updated_count),
        'unread_count': 0
    }, message=f'Marked {updated_count} notifications as read')


@notification_bp.route('/fcm-token', methods=['POST'])
@token_required
def update_fcm_token():
    """
    Register or update the device FCM token for push notifications.
    """
    user_id = g.current_user['id']
    data = request.get_json(silent=True) or {}
    fcm_token = data.get('fcm_token')

    if not fcm_token:
        return jsonify({'success': False, 'message': 'fcm_token is required'}), 400

    save_fcm_token(user_id, fcm_token)

    return success_response(message='FCM token registered successfully')


@notification_bp.route('/test', methods=['POST'])
@token_required
def create_test_notification():
    """
    Helper endpoint to create a test notification for the authenticated user.
    Only accessible in TESTING environment or by ADMIN role.
    """
    from flask import current_app
    if not (current_app.config.get('TESTING') or g.current_user.get('role') == 'ADMIN'):
        return jsonify({'success': False, 'message': 'Test notification endpoint disabled in production'}), 403

    user_id = g.current_user['id']
    data = request.get_json(silent=True) or {}
    title = data.get('title', 'Test Notification')
    body = data.get('body', 'This is a test notification from the Intelligent Consultation System.')
    notif_type = data.get('type', 'SYSTEM')
    reference_id = data.get('reference_id')
    reference_type = data.get('reference_type')

    notif_id = create_notification(
        user_id=user_id,
        title=title,
        body=body,
        notif_type=notif_type,
        reference_id=reference_id,
        reference_type=reference_type
    )

    return success_response(
        data={'notification_id': notif_id},
        message='Test notification created',
        status_code=201
    )
