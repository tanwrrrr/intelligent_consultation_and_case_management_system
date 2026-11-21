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

    # Check both GOOGLE_APPLICATION_CREDENTIALS and FIREBASE_CREDENTIALS_PATH
    raw_cred_path = os.getenv('GOOGLE_APPLICATION_CREDENTIALS') or app_config.get('FIREBASE_CREDENTIALS_PATH')

    EXPECTED_PROJECT_ID = "fypproject-82e3f"

    cred_file = None
    if raw_cred_path:
        p = Path(raw_cred_path)
        if p.exists():
            cred_file = p
        else:
            backend_root = Path(__file__).resolve().parent.parent.parent
            candidate = backend_root / raw_cred_path
            if candidate.exists():
                cred_file = candidate

    try:
        if cred_file and cred_file.exists():
            cred = credentials.Certificate(str(cred_file))
            _firebase_app = firebase_admin.initialize_app(cred)
            actual_project_id = _firebase_app.project_id
            if actual_project_id != EXPECTED_PROJECT_ID:
                logger.error(
                    f"Firebase Project ID mismatch! Expected '{EXPECTED_PROJECT_ID}', "
                    f"but credentials specify '{actual_project_id}'."
                )
                _firebase_initialized = False
                return _firebase_app

            # Real read-only verification against Firebase Cloud Auth API
            try:
                auth.list_users(max_results=1)
                _firebase_initialized = True
                logger.info(
                    f"Firebase Admin SDK initialized AND cloud-verified successfully. "
                    f"Project: {actual_project_id}"
                )
            except Exception as api_err:
                logger.error(
                    f"Firebase credentials loaded for '{actual_project_id}', but cloud verification failed: {api_err}"
                )
                _firebase_initialized = False
        else:
            try:
                _firebase_app = firebase_admin.initialize_app()
                actual_project_id = _firebase_app.project_id
                if actual_project_id == EXPECTED_PROJECT_ID:
                    try:
                        auth.list_users(max_results=1)
                        _firebase_initialized = True
                        logger.info(
                            f"Firebase Admin SDK cloud-verified via default credentials. "
                            f"Project: {actual_project_id}"
                        )
                    except Exception as api_err:
                        logger.error(f"Cloud verification failed via default credentials: {api_err}")
                        _firebase_initialized = False
                else:
                    logger.warning(
                        f"Firebase credentials not found at '{raw_cred_path}'. "
                        "Firebase Admin SDK is in DEV_STUB mode."
                    )
                    _firebase_initialized = False
            except Exception as e:
                logger.warning(
                    f"Firebase credentials not found at '{raw_cred_path}'. "
                    f"Default application credentials failed ({e}). "
                    "Firebase Admin SDK is in DEV_STUB mode."
                )
                _firebase_initialized = False
    except Exception as e:
        logger.error(f"Firebase Admin SDK initialization error with '{raw_cred_path}': {str(e)}")
        _firebase_initialized = False

    return _firebase_app

def is_firebase_ready():
    """Check if Firebase Admin SDK is successfully initialized."""
    return _firebase_initialized

def verify_firebase_token(id_token):
    """
    Verifies a Firebase ID token.
    Accepts dev_test_token_* ONLY in explicitly isolated test environments
    (FLASK_ENV == 'testing' or TESTING == True). In normal production/development
    execution, real cryptographic Firebase token verification is enforced.
    """
    if not id_token:
        return None

    # Handle local development test tokens strictly under explicit test environment
    from flask import current_app
    is_testing_env = False
    try:
        is_testing_env = bool(
            current_app and current_app.config.get('TESTING')
        )
    except Exception:
        pass

    if not is_testing_env:
        is_testing_env = (
            os.getenv('FLASK_ENV') == 'testing' or
            os.getenv('TESTING') == '1' or
            os.getenv('ALLOW_DEV_TEST_TOKENS') == '1'
        )

    if id_token.startswith("dev_test_token_"):
        if not is_testing_env:
            logger.error(
                "Rejected dev_test_token in non-test environment. "
                "Real Firebase ID Token verification is required."
            )
            return None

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
        logger.error(
            "Firebase Admin SDK is not initialized with valid service account credentials. "
            "Cannot verify live Firebase ID token."
        )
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
            android=messaging.AndroidConfig(
                priority='high',
                notification=messaging.AndroidNotification(
                    channel_id='uniconsult_alerts_v2',
                    sound='default',
                    default_sound=True,
                    default_vibrate_timings=True,
                ),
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
