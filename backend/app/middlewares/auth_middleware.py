import functools
import logging
import os

from flask import current_app, g, request

from app.database import check_db_connection, get_db_cursor
from app.services.firebase_service import verify_firebase_token
from app.utils.responses import error_response

logger = logging.getLogger(__name__)


def token_required(f):
    """
    Decorator to verify Firebase Authentication ID token from Authorization header,
    query the authoritative user record and role from MySQL, and attach
    the authenticated user data to Flask's global 'g' object.
    """
    @functools.wraps(f)
    def decorated(*args, **kwargs):
        auth_header = request.headers.get('Authorization')
        if not auth_header and request.args.get('token'):
            auth_header = f"Bearer {request.args.get('token')}"

        if not auth_header:
            return error_response(
                message="Authorization header missing",
                error_code="UNAUTHORIZED",
                status_code=401
            )

        parts = auth_header.split()
        if len(parts) != 2 or parts[0].lower() != 'bearer':
            return error_response(
                message="Invalid Authorization header format. Format must be 'Bearer <token>'",
                error_code="UNAUTHORIZED",
                status_code=401
            )

        token = parts[1]
        decoded_token = verify_firebase_token(token)
        if not decoded_token:
            return error_response(
                message="Invalid or expired authentication token",
                error_code="INVALID_TOKEN",
                status_code=401
            )

        uid = decoded_token.get('uid')
        email = (decoded_token.get('email') or '').strip().lower()

        # Determine if running in explicitly isolated test environment
        is_testing = False
        try:
            is_testing = bool(current_app and current_app.config.get('TESTING'))
        except Exception:
            pass

        if not is_testing:
            is_testing = (
                os.getenv('FLASK_ENV') == 'testing' or
                os.getenv('TESTING') == '1' or
                os.getenv('ALLOW_DEV_TEST_TOKENS') == '1'
            )

        # Check DB connectivity
        db_connected, db_msg = check_db_connection()
        if not db_connected:
            if not is_testing:
                logger.error(f"Authentication failed: MySQL database unreachable. {db_msg}")
                return error_response(
                    message="Database service is unavailable. Please try again later.",
                    error_code="SERVER_UNAVAILABLE",
                    status_code=503
                )

        user = None
        if db_connected:
            try:
                with get_db_cursor() as cursor:
                    # Authoritative match by cryptographic Firebase UID
                    cursor.execute("""
                        SELECT u.id, u.firebase_uid, u.email, u.full_name, u.phone_number,
                               u.profile_picture_url, u.status, u.role_id, r.name AS role_name
                        FROM users u
                        JOIN roles r ON u.role_id = r.id
                        WHERE u.firebase_uid = %s
                        LIMIT 1
                    """, (uid,))
                    user = cursor.fetchone()

                    # Fallback match by email ONLY in isolated automated testing environments
                    if not user and is_testing and email:
                        cursor.execute("""
                            SELECT u.id, u.firebase_uid, u.email, u.full_name, u.phone_number,
                                   u.profile_picture_url, u.status, u.role_id, r.name AS role_name
                            FROM users u
                            JOIN roles r ON u.role_id = r.id
                            WHERE u.email = %s
                            LIMIT 1
                        """, (email,))
                        user = cursor.fetchone()
            except Exception as e:
                logger.error(f"Database error querying user profile for UID '{uid}': {e}")
                if not is_testing:
                    return error_response(
                        message="Internal database error while verifying user identity.",
                        error_code="DATABASE_ERROR",
                        status_code=500
                    )
                user = None

        # Fallback ONLY for synthetic dev test tokens in isolated test suite
        if not user and is_testing and decoded_token.get('is_dev_token'):
            role_hint = decoded_token.get('role')
            if not role_hint:
                email_lower = email.lower()
                uid_lower = uid.lower() if uid else ''
                if "lecturer" in email_lower or "lecturer" in uid_lower or "dr." in email_lower:
                    role_hint = "LECTURER"
                elif "admin" in email_lower or "admin" in uid_lower:
                    role_hint = "ADMIN"
                else:
                    role_hint = "STUDENT"

            user = {
                "id": 1 if role_hint == "ADMIN" else (2 if role_hint == "LECTURER" else 3),
                "firebase_uid": uid,
                "email": email,
                "full_name": decoded_token.get('name', f"Test {role_hint.title()} User"),
                "phone_number": "+60120000000",
                "profile_picture_url": None,
                "status": "ACTIVE",
                "role_id": 3 if role_hint == "ADMIN" else (2 if role_hint == "LECTURER" else 1),
                "role_name": role_hint,
                "is_mock_user": True
            }

        # User must exist in database in production
        if not user:
            return error_response(
                message="User account not found. Please complete registration.",
                error_code="USER_NOT_REGISTERED",
                status_code=404
            )

        # Enforce account status restrictions
        user_status = user.get('status', 'ACTIVE')
        if user_status == 'PENDING_APPROVAL':
            return error_response(
                message="Your account is pending administrator approval.",
                error_code="ACCOUNT_PENDING_APPROVAL",
                status_code=403
            )
        elif user_status == 'REJECTED':
            return error_response(
                message="Your registration has been rejected by the administrator.",
                error_code="ACCOUNT_REJECTED",
                status_code=403
            )
        elif user_status == 'SUSPENDED':
            return error_response(
                message="Your account has been suspended. Please contact the administrator.",
                error_code="ACCOUNT_SUSPENDED",
                status_code=403
            )
        elif user_status == 'INACTIVE':
            return error_response(
                message="Your account is inactive.",
                error_code="ACCOUNT_INACTIVE",
                status_code=403
            )

        # Attach authenticated user and authoritative role to Flask global context
        g.current_user = user
        g.current_role = user.get('role_name')
        return f(*args, **kwargs)

    return decorated


def require_roles(*allowed_roles):
    """
    Decorator to enforce Role-Based Access Control (RBAC).
    Allowed roles: 'STUDENT', 'LECTURER', 'ADMIN'.
    """
    def decorator(f):
        @functools.wraps(f)
        @token_required
        def decorated_function(*args, **kwargs):
            current_role = getattr(g, 'current_role', None)
            if not current_role and hasattr(g, 'current_user') and g.current_user:
                current_role = g.current_user.get('role_name')

            if not current_role or current_role not in allowed_roles:
                return error_response(
                    message=f"Access forbidden: requires one of roles {list(allowed_roles)}. Your role is '{current_role}'",
                    error_code="FORBIDDEN_ROLE",
                    status_code=403
                )
            return f(*args, **kwargs)
        return decorated_function
    return decorator
