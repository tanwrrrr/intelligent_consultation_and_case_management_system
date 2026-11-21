import json
import logging
import os
import queue
import time
from datetime import datetime
from flask import Blueprint, request, Response, g, stream_with_context
from app.services.sse_service import sse_manager
from app.services.firebase_service import verify_firebase_token
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.utils.responses import success_response, error_response

logger = logging.getLogger(__name__)

admin_events_bp = Blueprint('admin_events', __name__, url_prefix='/api/admin/events')


def _authenticate_admin_user():
    """
    Helper to authenticate and authorize an Admin user for SSE.
    Checks in order:
    1. Authorization Bearer header
    2. Single-use query parameter ticket (?ticket=...)
    3. Session cookie
    
    Returns (user_dict, None) on success, or (None, (error_message, status_code)) on failure.
    """
    # 1. Try single-use ticket first (standard for browser EventSource)
    ticket_id = request.args.get('ticket')
    if ticket_id:
        user = sse_manager.consume_ticket(ticket_id)
        if user:
            return user, None
        return None, ("Invalid or expired SSE ticket", 401)

    # 2. Try Authorization header
    auth_header = request.headers.get('Authorization')
    token = None
    if auth_header:
        parts = auth_header.split()
        if len(parts) == 2 and parts[0].lower() == 'bearer':
            token = parts[1]

    # 3. Try cookie fallback
    if not token:
        token = request.cookies.get('admin_sse_token')

    if not token:
        return None, ("Authentication required. Provide Authorization header or ticket.", 401)

    decoded = verify_firebase_token(token)
    if not decoded:
        return None, ("Invalid or expired authentication token", 401)

    uid = decoded.get('uid')
    email = decoded.get('email', '')

    # Verify MySQL database status & role
    is_testing = False
    try:
        from flask import current_app
        is_testing = bool(current_app and current_app.config.get('TESTING'))
    except Exception:
        pass
    if not is_testing:
        is_testing = (
            os.getenv('FLASK_ENV') == 'testing' or
            os.getenv('TESTING') == '1' or
            os.getenv('ALLOW_DEV_TEST_TOKENS') == '1'
        )

    db_connected, _ = check_db_connection()
    if not db_connected:
        # Dev fallback mode
        role = decoded.get('role', 'ADMIN')
        if role != 'ADMIN':
            return None, ("Forbidden: Administrator access required", 403)
        return {
            "id": 1,
            "email": email or "admin@consultation.edu",
            "full_name": "System Administrator",
            "role_name": "ADMIN",
            "status": "ACTIVE"
        }, None

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT u.id, u.firebase_uid, u.email, u.full_name, u.status, u.role_id, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE (u.firebase_uid = %s OR u.email = %s)
                LIMIT 1
            """, (uid, email))
            user = cursor.fetchone()

        if not user:
            if is_testing:
                role = decoded.get('role', 'ADMIN')
                if role != 'ADMIN':
                    return None, ("Forbidden: Administrator access required", 403)
                return {
                    "id": 1,
                    "email": email or "admin@test.edu",
                    "full_name": "Test Administrator",
                    "role_name": "ADMIN",
                    "status": "ACTIVE"
                }, None
            return None, ("User not found in system", 404)

        if user.get('status') != 'ACTIVE':
            return None, ("Account is inactive or suspended", 403)

        if user.get('role_name') != 'ADMIN':
            return None, ("Forbidden: Administrator access required", 403)

        return user, None

    except Exception as e:
        logger.exception(f"Database error authenticating admin for SSE: {e}")
        return None, (f"Database error: {str(e)}", 500)


@admin_events_bp.route('/ticket', methods=['POST'])
@require_roles('ADMIN')
def issue_sse_ticket():
    """
    Issues a short-lived (30s), single-use ticket for establishing an SSE connection.
    This prevents exposing sensitive Firebase ID tokens in URL query strings.
    """
    user = getattr(g, 'current_user', None)
    if not user:
        return error_response("User not found", "UNAUTHORIZED", 401)

    ticket_id = sse_manager.create_ticket(user)
    return success_response(
        data={
            "ticket": ticket_id,
            "expires_in_seconds": 30,
            "sse_endpoint": "/api/admin/events"
        },
        message="SSE ticket issued successfully"
    )


@admin_events_bp.route('', methods=['GET'])
def stream_admin_events():
    """
    Server-Sent Events (SSE) streaming endpoint for authenticated Administrators.
    Emits real-time notifications for consultations, cases, attendance, users, and feedback.
    """
    user, err = _authenticate_admin_user()
    if err:
        msg, code = err
        return Response(
            json.dumps({"error": msg, "status": code}),
            status=code,
            mimetype="application/json"
        )

    connection_id, client_queue = sse_manager.register_subscriber(user)

    @stream_with_context
    def event_stream():
        try:
            # 1. Send initial connection greeting
            connect_payload = {
                "event": "connection.established",
                "section": "system",
                "timestamp": datetime.utcnow().isoformat() + "Z",
                "data": {
                    "connection_id": connection_id,
                    "admin_email": user.get('email'),
                    "message": "Connected to Administrator Real-time Event Stream"
                }
            }
            yield f"event: connection.established\ndata: {json.dumps(connect_payload)}\n\n"

            # 2. Main event loop with periodic keepalive
            while True:
                try:
                    # Wait up to 15 seconds for a queued event
                    message = client_queue.get(timeout=15)
                    yield message
                except queue.Empty:
                    # Send standard SSE keepalive comment and ping event
                    ping_payload = {
                        "event": "ping",
                        "section": "system",
                        "timestamp": datetime.utcnow().isoformat() + "Z"
                    }
                    yield f": keepalive\n\nevent: ping\ndata: {json.dumps(ping_payload)}\n\n"

        except GeneratorExit:
            # Client closed connection
            logger.info(f"[SSEStream] Client closed SSE connection: {connection_id}")
        except Exception as e:
            logger.error(f"[SSEStream] Error during event stream {connection_id}: {e}")
        finally:
            sse_manager.unregister_subscriber(connection_id)

    response = Response(
        event_stream(),
        mimetype="text/event-stream"
    )
    # Prevent caching and proxy buffering
    response.headers["Cache-Control"] = "no-cache, no-transform"
    response.headers["X-Accel-Buffering"] = "no"
    response.headers["Connection"] = "keep-alive"
    response.headers["Access-Control-Allow-Origin"] = "*"
    return response


@admin_events_bp.route('/status', methods=['GET'])
@require_roles('ADMIN')
def get_sse_status():
    """
    Admin diagnostic endpoint returning active SSE subscriber count and details.
    """
    return success_response(
        data=sse_manager.get_status(),
        message="SSE status retrieved successfully"
    )
