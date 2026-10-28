import os
import logging
from pathlib import Path
import firebase_admin
from firebase_admin import credentials, auth, messaging

logger = logging.getLogger(__name__)

_firebase_app = None
_firebase_initialized = False

def init_firebase(app_config):
    """
    Initialize Firebase Admin SDK using credentials file path from config.
    Gracefully handles missing credentials during local setup.
    """
    global _firebase_app, _firebase_initialized
    if _firebase_initialized:
        return _firebase_app

    cred_path = app_config.get('FIREBASE_CREDENTIALS_PATH')

    try:
        if cred_path and Path(cred_path).exists():
            cred = credentials.Certificate(cred_path)
            _firebase_app = firebase_admin.initialize_app(cred)
            _firebase_initialized = True
            logger.info(f"Firebase Admin SDK initialized successfully with credentials: {cred_path}")
        else:
            try:
                _firebase_app = firebase_admin.initialize_app()
                _firebase_initialized = True
                logger.info("Firebase Admin SDK initialized with default application credentials.")
            except Exception:
                logger.warning(
                    f"Firebase credentials not found at '{cred_path}'. "
                    "Firebase Admin SDK is in DEV_STUB mode."
                )
                _firebase_initialized = False
    except Exception as e:
        logger.warning(f"Firebase Admin SDK initialization skipped/deferred: {str(e)}")
        _firebase_initialized = False

    return _firebase_app

def is_firebase_ready():
    """Check if Firebase Admin SDK is successfully initialized."""
    return _firebase_initialized

def verify_firebase_token(id_token):
    """
    Verifies a Firebase ID token.
    Supports dev_test_token_* for seamless local development and automated testing.
    """
    if not id_token:
        return None

    # Handle local development test tokens
    if id_token.startswith("dev_test_token_"):
        # Example format: dev_test_token_<role>_<uid>_<email>
        parts = id_token.split("_")
        role = "STUDENT"
        if len(parts) > 3:
            role = parts[3].upper()

        if len(parts) > 4 and parts[4] != 'uid':
            uid = parts[4]
        else:
            uid = f"demo_{role.lower()}_uid_001"

        email = parts[-1] if "@" in parts[-1] else f"{role.lower()}@test.edu"

        return {
            "uid": uid,
            "email": email,
            "name": f"Demo {role.title()} User",
            "role": role,
            "email_verified": True,
            "is_dev_token": True,
        }

    if not _firebase_initialized:
        logger.warning("Attempted to verify live Firebase token but Firebase credentials are not loaded.")
        return None

    try:
        decoded_token = auth.verify_id_token(id_token)
        return decoded_token
    except Exception as e:
        logger.error(f"Error verifying Firebase ID token: {str(e)}")
        return None

def send_push_notification(fcm_token, title, body, data=None):
    """
    Sends a push notification via Firebase Cloud Messaging (FCM).
    """
    if not _firebase_initialized:
        logger.info(f"[DEV_STUB] Mock FCM Push sent to {fcm_token}: {title} - {body}")
        return {"success": True, "message_id": "dev_stub_message_id"}

    if not fcm_token:
        return {"success": False, "error": "Missing FCM token"}

    try:
        message = messaging.Message(
            notification=messaging.Notification(
                title=title,
                body=body,
            ),
            data={str(k): str(v) for k, v in (data or {}).items()},
            token=fcm_token,
        )
        response = messaging.send(message)
        logger.info(f"Successfully sent FCM message: {response}")
        return {"success": True, "message_id": response}
    except Exception as e:
        logger.error(f"Failed to send FCM push notification: {str(e)}")
        return {"success": False, "error": str(e)}
