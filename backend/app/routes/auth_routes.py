import os
import logging
from flask import Blueprint, request, g, current_app
from app.utils.responses import success_response, error_response

logger = logging.getLogger(__name__)
from app.services.firebase_service import verify_firebase_token
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required
from app.services.sse_service import sse_manager
from app.services.directory_service import validate_institutional_email
from app.services.notification_service import notify_admins

auth_bp = Blueprint('auth', __name__, url_prefix='/api/auth')

@auth_bp.route('/check-eligibility', methods=['POST'])
def check_eligibility():
    """
    Checks if an email is pre-registered in the institutional directory and eligible for Sign Up.
    Called by the Sign Up screen to give instant, helpful feedback before initiating Firebase registration.
    """
    data = request.get_json() or {}
    email = (data.get('email') or '').strip().lower()

    if not email:
        return error_response("University email is required.", "VALIDATION_ERROR", 400)

    is_valid, domain_type, err_msg = validate_institutional_email(email)
    if not is_valid:
        # Check if email is an authorized pre-registered lecturer using @gmail.com
        if email.endswith('@gmail.com'):
            try:
                with get_db_cursor() as cursor:
                    cursor.execute("""
                        SELECT d.id FROM institutional_directory d
                        JOIN roles r ON d.role_id = r.id
                        WHERE LOWER(d.email) = %s AND r.name = 'LECTURER'
                    """, (email,))
                    if cursor.fetchone():
                        is_valid = True
                        domain_type = 'STAFF'
            except Exception:
                pass
        if not is_valid:
            return error_response(err_msg, "INVALID_EMAIL_DOMAIN", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT d.id, d.institutional_id, d.email, d.full_name, d.role_id,
                       r.name AS role_name, d.faculty, d.program, d.department,
                       d.status, d.user_id
                FROM institutional_directory d
                JOIN roles r ON d.role_id = r.id
                WHERE LOWER(d.email) = %s
            """, (email,))
            entry = cursor.fetchone()

            if not entry:
                return error_response(
                    "Your university email is not pre-registered in the institutional directory. "
                    "Please contact your university administrator to be added.",
                    "NOT_PRE_REGISTERED",
                    403
                )

            if entry['status'] == 'DISABLED':
                return error_response(
                    "Your institutional eligibility has been disabled. Please contact your administrator.",
                    "ELIGIBILITY_DISABLED",
                    403
                )

            # Check if user already registered and active in users table
            if entry['status'] == 'REGISTERED' and entry.get('user_id'):
                cursor.execute("SELECT id, status FROM users WHERE id = %s", (entry['user_id'],))
                existing_user = cursor.fetchone()
                if existing_user:
                    return success_response(
                        data={
                            "eligible": False,
                            "already_registered": True,
                            "role": entry['role_name'],
                            "full_name": entry['full_name'],
                            "message": "Account already registered. Please sign in."
                        },
                        message="Account already registered. Please sign in.",
                        status_code=200
                    )

            return success_response(
                data={
                    "eligible": True,
                    "already_registered": False,
                    "role": entry['role_name'],
                    "full_name": entry['full_name'],
                    "institutional_id": entry['institutional_id'],
                    "faculty": entry['faculty'],
                    "program": entry.get('program'),
                    "department": entry.get('department'),
                },
                message="Institutional eligibility confirmed"
            )
    except Exception as e:
        return error_response(f"Eligibility check failed: {str(e)}", "SERVER_ERROR", 500)

@auth_bp.route('/register-sync', methods=['POST'])
def register_sync():
    """
    Syncs a newly registered Firebase user into MySQL database with profile creation.
    Role and academic metadata are resolved authoritatively from institutional_directory.
    """
    data = request.get_json() or {}
    id_token = data.get('id_token')
    email = (data.get('email') or '').strip().lower()
    full_name = (data.get('full_name') or '').strip()
    requested_role = (data.get('role') or '').strip().upper()
    phone_number = data.get('phone_number')

    if not id_token or not email:
        return error_response("Missing required fields: id_token, email", "VALIDATION_ERROR", 400)

    # Disallow public registration of ADMIN role
    if requested_role == 'ADMIN':
        return error_response(
            "Administrator accounts cannot be registered publicly. Must be provisioned by authorized administrator.",
            "FORBIDDEN_REGISTRATION",
            403
        )

    decoded = verify_firebase_token(id_token)
    if not decoded:
        return error_response("Invalid Firebase ID token", "INVALID_TOKEN", 401)

    firebase_uid = decoded.get('uid')
    token_email = (decoded.get('email') or '').strip().lower()

    # Prevent identity spoofing: token email must match registration email
    if token_email and token_email != email:
        return error_response(
            "Authenticated token email does not match registration email",
            "IDENTITY_MISMATCH",
            403
        )

    db_connected, _ = check_db_connection()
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

    # Fallback when database is disconnected (dev/test stub only)
    if not db_connected:
        if not is_testing:
            return error_response("Database connection unavailable", "DATABASE_ERROR", 503)
        role_name = requested_role or ('LECTURER' if 'lecturer' in email else 'STUDENT')
        initial_status = 'PENDING_APPROVAL' if role_name == 'LECTURER' else 'ACTIVE'
        mock_user = {
            "id": 999,
            "firebase_uid": firebase_uid,
            "email": email,
            "full_name": full_name or "Test User",
            "phone_number": phone_number,
            "role_name": role_name,
            "role": role_name,
            "status": initial_status,
            "profile": {
                "student_id_number": data.get('student_or_staff_id', '2500001'),
                "faculty": data.get('faculty_or_department', 'Faculty of Computing and Information Technology (FOCS)'),
                "program": data.get('program', 'Bachelor of Software Engineering (Honours)'),
                "year_of_study": data.get('year_of_study', 1)
            } if role_name == 'STUDENT' else {
                "staff_id_number": data.get('student_or_staff_id', 'STF-1001'),
                "title": data.get('title', 'Dr.'),
                "department": data.get('faculty_or_department', 'Department of Computer Science'),
                "office_location": data.get('office_location', 'Block A')
            }
        }
        return success_response(data={"user": mock_user}, message="User registered successfully (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            # 1. Authoritative Institutional Directory Lookup
            cursor.execute("""
                SELECT d.id, d.institutional_id, d.email, d.full_name, d.role_id,
                       r.name AS role_name, d.faculty, d.program, d.department,
                       d.campus, d.year_of_study, d.academic_title, d.status, d.user_id
                FROM institutional_directory d
                JOIN roles r ON d.role_id = r.id
                WHERE LOWER(d.email) = %s
            """, (email,))
            dir_entry = cursor.fetchone()

            if not dir_entry:
                if not is_testing:
                    return error_response(
                        "Your university email is not pre-registered in the institutional directory. "
                        "Please contact your university administrator to be added.",
                        "NOT_PRE_REGISTERED",
                        403
                    )
                # Test environment fallback when no directory record is pre-seeded
                role_name = requested_role if requested_role in ['STUDENT', 'LECTURER'] else 'STUDENT'
                cursor.execute("SELECT id FROM roles WHERE name = %s", (role_name,))
                r_row = cursor.fetchone()
                role_id = r_row['id'] if r_row else 1
                dir_entry = {
                    "id": None,
                    "institutional_id": data.get('student_or_staff_id') or ('2500001' if role_name == 'STUDENT' else 'STF-1001'),
                    "full_name": full_name or "Test User",
                    "role_id": role_id,
                    "role_name": role_name,
                    "faculty": data.get('faculty_or_department') or 'Faculty of Computing and Information Technology (FOCS)',
                    "program": data.get('program') or 'Bachelor of Software Engineering (Honours)',
                    "department": data.get('faculty_or_department') or 'Department of Computer Science',
                    "year_of_study": data.get('year_of_study', 1),
                    "academic_title": data.get('title') or None,
                    "status": 'ELIGIBLE',
                    "user_id": None
                }

            if dir_entry['status'] == 'DISABLED':
                return error_response(
                    "Your institutional eligibility has been disabled. Please contact your administrator.",
                    "ELIGIBILITY_DISABLED",
                    403
                )

            # Use authoritative role and metadata from institutional directory
            role_name = dir_entry['role_name']
            role_id = dir_entry['role_id']
            resolved_full_name = full_name or dir_entry['full_name']
            initial_status = 'PENDING_APPROVAL' if role_name == 'LECTURER' else 'ACTIVE'

            # 2. Check if user already exists in users table
            cursor.execute("SELECT id, firebase_uid, email, role_id, status FROM users WHERE firebase_uid = %s OR email = %s", (firebase_uid, email))
            existing_user = cursor.fetchone()

            if existing_user:
                # If both firebase_uid and email match the authenticated caller, allow idempotent recovery
                if existing_user.get('firebase_uid') == firebase_uid and existing_user.get('email', '').lower() == email:
                    user_id = existing_user['id']
                    cursor.execute("SELECT r.name as role_name FROM roles r WHERE r.id = %s", (existing_user['role_id'],))
                    role_info = cursor.fetchone()
                    existing_role_name = (role_info.get('role_name') or role_info.get('name')) if role_info else role_name

                    # Check corresponding profile table
                    profile_table = 'student_profiles' if existing_role_name == 'STUDENT' else ('lecturer_profiles' if existing_role_name == 'LECTURER' else 'admin_profiles')
                    cursor.execute(f"SELECT * FROM {profile_table} WHERE user_id = %s", (user_id,))
                    existing_profile = cursor.fetchone()

                    if existing_profile:
                        # Ensure directory record is linked
                        if dir_entry.get('id'):
                            cursor.execute("""
                                UPDATE institutional_directory
                                SET user_id = %s, status = 'REGISTERED'
                                WHERE id = %s
                            """, (user_id, dir_entry['id']))

                        user_res = {
                            "id": user_id,
                            "firebase_uid": firebase_uid,
                            "email": email,
                            "full_name": existing_user.get('full_name') or resolved_full_name,
                            "phone_number": phone_number,
                            "role_id": existing_user['role_id'],
                            "role_name": existing_role_name,
                            "role": existing_role_name,
                            "status": existing_user.get('status', initial_status),
                            "profile": dict(existing_profile)
                        }
                        return success_response(data={"user": user_res}, message="User registration verified and synced", status_code=200)
                else:
                    return error_response("This email is already registered. Please sign in instead.", "USER_EXISTS", 409)

            if not existing_user:
                # Insert user with initial_status
                cursor.execute("""
                    INSERT INTO users (firebase_uid, email, role_id, full_name, phone_number, status)
                    VALUES (%s, %s, %s, %s, %s, %s)
                """, (firebase_uid, email, role_id, resolved_full_name, phone_number, initial_status))
                user_id = cursor.lastrowid
            else:
                user_id = existing_user['id']
                role_id = existing_user['role_id']

            # 3. Create respective profile using directory metadata
            profile_data = {}

            if role_name == 'STUDENT':
                student_id = dir_entry['institutional_id']
                faculty = dir_entry.get('faculty') or data.get('faculty_or_department')
                program = dir_entry.get('program') or data.get('program')
                year_of_study = dir_entry.get('year_of_study') or data.get('year_of_study', 1)
                academic_interests = data.get('academic_interests')

                cursor.execute("""
                    INSERT INTO student_profiles (user_id, student_id_number, faculty, program, year_of_study, academic_interests)
                    VALUES (%s, %s, %s, %s, %s, %s)
                """, (user_id, student_id, faculty, program, year_of_study, academic_interests))
                profile_data = {
                    "id": cursor.lastrowid,
                    "student_id_number": student_id,
                    "faculty": faculty,
                    "program": program,
                    "year_of_study": year_of_study,
                    "academic_interests": academic_interests
                }

            elif role_name == 'LECTURER':
                staff_id = dir_entry['institutional_id']
                title = dir_entry.get('academic_title') or data.get('title') or None
                department = dir_entry.get('department') or data.get('faculty_or_department')
                office_location = data.get('office_location')
                biography = data.get('biography')

                cursor.execute("""
                    INSERT INTO lecturer_profiles (user_id, staff_id_number, title, department, office_location, biography)
                    VALUES (%s, %s, %s, %s, %s, %s)
                """, (user_id, staff_id, title, department, office_location, biography))
                profile_data = {
                    "id": cursor.lastrowid,
                    "staff_id_number": staff_id,
                    "title": title,
                    "department": department,
                    "office_location": office_location,
                    "biography": biography,
                    "average_rating": 5.0,
                    "total_reviews": 0
                }

            # 4. Link directory entry and mark as REGISTERED
            if dir_entry.get('id'):
                cursor.execute("""
                    UPDATE institutional_directory
                    SET user_id = %s, status = 'REGISTERED', full_name = %s
                    WHERE id = %s
                """, (user_id, resolved_full_name, dir_entry['id']))

            elif role_name == 'ADMIN':
                department = data.get('faculty_or_department')
                cursor.execute("""
                    INSERT INTO admin_profiles (user_id, department)
                    VALUES (%s, %s)
                """, (user_id, department))
                profile_data = {"id": cursor.lastrowid, "department": department}

            user_res = {
                "id": user_id,
                "firebase_uid": firebase_uid,
                "email": email,
                "full_name": full_name,
                "phone_number": phone_number,
                "role_id": role_id,
                "role_name": role_name,
                "role": role_name,
                "status": initial_status,
                "profile": profile_data
            }

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="user.created",
                section="users",
                entity_id=user_id,
                data={
                    "email": email,
                    "full_name": full_name,
                    "role": role_name,
                    "status": initial_status
                }
            )

            # Create persistent notifications for Administrators
            if role_name == 'LECTURER':
                notify_admins(
                    title="New Lecturer Registration",
                    body=f"Lecturer '{full_name}' ({email}) has registered and is awaiting administrator verification.",
                    notif_type="SYSTEM",
                    reference_id=user_id,
                    reference_type="LECTURER_APPROVAL"
                )
            elif role_name == 'STUDENT':
                notify_admins(
                    title="New Student Registration",
                    body=f"Student '{full_name}' ({email}) has verified and activated their institutional account.",
                    notif_type="SYSTEM",
                    reference_id=user_id,
                    reference_type="STUDENT"
                )

            msg = "Registration submitted and pending administrator approval" if role_name == 'LECTURER' else "User registered and synced successfully"
            return success_response(data={"user": user_res}, message=msg, status_code=201)

    except Exception as e:
        return error_response(f"Database error during registration: {str(e)}", "SERVER_ERROR", 500)


@auth_bp.route('/login-sync', methods=['POST'])
def login_sync():
    """
    Syncs login event with Firebase token and returns full user profile and permissions.
    """
    data = request.get_json() or {}
    id_token = data.get('id_token')
    email = (data.get('email') or '').strip().lower()
    fcm_token = data.get('fcm_token')

    if not id_token:
        return error_response("Missing required field: id_token", "VALIDATION_ERROR", 400)

    decoded = verify_firebase_token(id_token)
    if not decoded:
        return error_response("Invalid Firebase ID token", "INVALID_TOKEN", 401)

    firebase_uid = decoded.get('uid')
    token_email = (decoded.get('email') or email).lower()

    db_connected, _ = check_db_connection()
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

    if not db_connected:
        if not is_testing:
            return error_response("Database connection unavailable", "DATABASE_ERROR", 503)
        # Development testing fallback only
        role_hint = "STUDENT"
        if "lecturer" in token_email or "dr." in token_email or "prof." in token_email:
            role_hint = "LECTURER"
        elif "admin" in token_email:
            role_hint = "ADMIN"

        mock_user = {
            "id": 1 if role_hint == "ADMIN" else (2 if role_hint == "LECTURER" else 5),
            "firebase_uid": firebase_uid,
            "email": token_email,
            "full_name": decoded.get('name', f"Demo {role_hint.title()} User"),
            "phone_number": "+60120000000",
            "role_name": role_hint,
            "role": role_hint,
            "status": "ACTIVE",
            "profile": {
                "id": 1,
                "student_id_number": "STU-2023-0101",
                "faculty": "Faculty of Computing",
                "program": "Software Engineering",
                "year_of_study": 3
            } if role_hint == "STUDENT" else {
                "id": 1,
                "staff_id_number": "STF-1001",
                "title": "Dr.",
                "department": "Department of Computer Science",
                "office_location": "Block B, Room 302",
                "average_rating": 4.85,
                "total_reviews": 18
            }
        }
        return success_response(data={"user": mock_user}, message="Login synced successfully (dev mode)")

    try:
        # Enforce that token email matches request email to prevent parameter spoofing
        if token_email and email and token_email != email:
            return error_response(
                "Provided email does not match authenticated Firebase token email.",
                "IDENTITY_MISMATCH",
                403
            )

        with get_db_cursor(commit=True) as cursor:
            # Query user by firebase_uid first (authoritative match)
            cursor.execute("""
                SELECT u.id, u.firebase_uid, u.email, u.full_name, u.phone_number,
                       u.profile_picture_url, u.status, u.role_id, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.firebase_uid = %s
                LIMIT 1
            """, (firebase_uid,))
            user = cursor.fetchone()

            # If user not found by firebase_uid, check by verified email for initial account linking
            if not user:
                cursor.execute("""
                    SELECT u.id, u.firebase_uid, u.email, u.full_name, u.phone_number,
                           u.profile_picture_url, u.status, u.role_id, r.name AS role_name
                    FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE u.email = %s
                    LIMIT 1
                """, (token_email,))
                user_by_email = cursor.fetchone()

                if user_by_email:
                    role_found = user_by_email.get('role_name')

                    # Prevent ordinary public users from claiming existing ADMIN or LECTURER records
                    if role_found in ['ADMIN', 'LECTURER'] and not is_testing:
                        return error_response(
                            "Privileged accounts (Administrator / Lecturer) cannot be claimed via public login sync. "
                            "Must be provisioned through administrator bootstrap or approval.",
                            "PRIVILEGED_CLAIM_PROHIBITED",
                            403
                        )

                    # Require verified email from Firebase token before linking to prevent account takeover
                    is_email_verified = decoded.get('email_verified', False) or is_testing
                    if not is_email_verified:
                        return error_response(
                            "Cannot link account: Firebase email is not verified. Please verify your email first.",
                            "EMAIL_NOT_VERIFIED",
                            403
                        )

                    # Update MySQL user with authenticated Firebase UID
                    cursor.execute(
                        "UPDATE users SET firebase_uid = %s WHERE id = %s",
                        (firebase_uid, user_by_email['id'])
                    )
                    user_by_email['firebase_uid'] = firebase_uid
                    user = user_by_email

            if not user:
                if is_testing:
                    role_hint = "STUDENT"
                    if "lecturer" in token_email or "dr." in token_email or "prof." in token_email:
                        role_hint = "LECTURER"
                    elif "admin" in token_email:
                        role_hint = "ADMIN"

                    mock_user = {
                        "id": 1 if role_hint == "ADMIN" else (2 if role_hint == "LECTURER" else 5),
                        "firebase_uid": firebase_uid,
                        "email": token_email,
                        "full_name": decoded.get('name', f"Test {role_hint.title()} User"),
                        "phone_number": "+60120000000",
                        "role_name": role_hint,
                        "role": role_hint,
                        "status": "ACTIVE",
                        "profile": {
                            "id": 1,
                            "student_id_number": "STU-2023-0101",
                            "faculty": "Faculty of Computing",
                            "program": "Software Engineering",
                            "year_of_study": 3
                        } if role_hint == "STUDENT" else {
                            "id": 1,
                            "staff_id_number": "STF-1001",
                            "title": "Dr.",
                            "department": "Department of Computer Science",
                            "office_location": "Block B, Room 302",
                            "average_rating": 4.85,
                            "total_reviews": 18
                        }
                    }
                    return success_response(data={"user": mock_user}, message="Login synced successfully (dev mode)")

                return error_response(
                    "User profile not found in database. Please register first.",
                    "USER_NOT_REGISTERED",
                    404
                )

            # Check account status & auto-activate invited users who have set password
            user_status = user.get('status', 'ACTIVE')
            role_name = user.get('role_name', 'STUDENT')

            if user_status == 'INVITED':
                # User has authenticated with Firebase token, proving email inbox possession & password setup
                from firebase_admin import auth as fb_auth
                from app.services.firebase_service import is_firebase_ready

                if is_firebase_ready() and not is_testing:
                    try:
                        fb_auth.update_user(firebase_uid, email_verified=True)
                    except Exception as fb_err:
                        logger.warning(f"Could not update email_verified for {token_email}: {fb_err}")

                if role_name in ['STUDENT', 'ADMIN']:
                    cursor.execute("UPDATE users SET status = 'ACTIVE', firebase_uid = %s WHERE id = %s", (firebase_uid, user['id']))
                    cursor.execute("UPDATE institutional_directory SET status = 'REGISTERED', user_id = %s WHERE email = %s", (user['id'], token_email))
                    user['status'] = 'ACTIVE'
                    user_status = 'ACTIVE'
                    logger.info(f"Invited user auto-activated upon verified authentication: id={user['id']}, email={token_email}, role={role_name}")
                else:
                    # LECTURER remains PENDING_APPROVAL
                    cursor.execute("UPDATE users SET firebase_uid = %s WHERE id = %s", (firebase_uid, user['id']))
                    return error_response(
                        "Your lecturer password has been set and verified. Your profile is pending administrator approval before you can access the dashboard.",
                        "ACCOUNT_PENDING_APPROVAL",
                        403
                    )
            elif user_status == 'PENDING_VERIFICATION':
                # Check if Firebase has marked email as verified
                is_email_verified = decoded.get('email_verified', False) or is_testing
                if is_email_verified:
                    cursor.execute("UPDATE users SET status = 'ACTIVE' WHERE id = %s", (user['id'],))
                    user['status'] = 'ACTIVE'
                    user_status = 'ACTIVE'
                else:
                    return error_response(
                        "Your account is awaiting email verification. Please verify your email address before signing in.",
                        "ACCOUNT_PENDING_VERIFICATION",
                        403
                    )
            elif user_status == 'PENDING_APPROVAL':
                return error_response(
                    "Your lecturer account is pending administrator approval. Please wait for an administrator to activate your profile.",
                    "ACCOUNT_PENDING_APPROVAL",
                    403
                )
            elif user_status == 'REJECTED':
                return error_response(
                    "Your registration has been rejected by the administrator.",
                    "ACCOUNT_REJECTED",
                    403
                )
            elif user_status == 'SUSPENDED':
                return error_response("Your account has been suspended.", "ACCOUNT_SUSPENDED", 403)
            elif user_status == 'INACTIVE':
                return error_response("Your account is currently inactive.", "ACCOUNT_INACTIVE", 403)

            # Update FCM token if provided
            if fcm_token:
                cursor.execute("UPDATE users SET fcm_token = %s WHERE id = %s", (fcm_token, user['id']))

            # Fetch respective profile
            profile_data = {}
            role_name = user['role_name']
            user_id = user['id']

            if role_name == 'STUDENT':
                cursor.execute("SELECT * FROM student_profiles WHERE user_id = %s", (user_id,))
                profile_data = cursor.fetchone() or {}
            elif role_name == 'LECTURER':
                cursor.execute("SELECT * FROM lecturer_profiles WHERE user_id = %s", (user_id,))
                profile_data = cursor.fetchone() or {}
            elif role_name == 'ADMIN':
                cursor.execute("SELECT * FROM admin_profiles WHERE user_id = %s", (user_id,))
                profile_data = cursor.fetchone() or {}

            user['profile'] = profile_data
            user['role'] = role_name
            return success_response(data={"user": user}, message="Login successful")

    except Exception as e:
        return error_response(f"Database error during login: {str(e)}", "SERVER_ERROR", 500)


@auth_bp.route('/complete-invitation', methods=['POST'])
def complete_invitation():
    """
    Called when an invited user sets their password from the invitation link.
    Validates authenticated session token, sets email_verified=True in Firebase,
    and activates the user account in MySQL.
    """
    data = request.get_json() or {}
    id_token = data.get('id_token')

    if not id_token:
        return error_response("Missing required field: id_token", "VALIDATION_ERROR", 400)

    decoded = verify_firebase_token(id_token)
    if not decoded:
        return error_response("Invalid or expired session token", "INVALID_TOKEN", 401)

    firebase_uid = decoded.get('uid')
    token_email = (decoded.get('email') or '').lower()

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    is_testing = False
    try:
        is_testing = bool(current_app and current_app.config.get('TESTING'))
    except Exception:
        pass

    try:
        from firebase_admin import auth as fb_auth
        from app.services.firebase_service import is_firebase_ready

        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT u.id, u.firebase_uid, u.email, u.full_name, u.status, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.email = %s OR u.firebase_uid = %s
                LIMIT 1
            """, (token_email, firebase_uid))
            user = cursor.fetchone()

            if not user:
                return error_response("User profile not found in system", "USER_NOT_FOUND", 404)

            if user.get('status') not in ('INVITED', 'PENDING_VERIFICATION'):
                return error_response(
                    f"Invitation cannot be completed for account with status {user.get('status')}.",
                    "INVALID_STATE",
                    403
                )

            user_id = user['id']
            role_name = user['role_name']

            # Update Firebase email_verified=True
            if is_firebase_ready() and not is_testing:
                try:
                    fb_auth.update_user(firebase_uid, email_verified=True)
                except Exception as fb_err:
                    logger.warning(f"Could not update email_verified for {token_email}: {fb_err}")

            if role_name in ['STUDENT', 'ADMIN']:
                new_status = 'ACTIVE'
                cursor.execute("UPDATE users SET status = 'ACTIVE', firebase_uid = %s WHERE id = %s", (firebase_uid, user_id))
                cursor.execute("UPDATE institutional_directory SET status = 'REGISTERED', user_id = %s WHERE email = %s", (user_id, token_email))
            else:
                new_status = 'PENDING_APPROVAL'
                cursor.execute("UPDATE users SET firebase_uid = %s WHERE id = %s", (firebase_uid, user_id))

            # Emit real-time update to Admin Portal
            try:
                from app.services.sse_service import sse_manager
                sse_manager.publish(
                    event_name="user.updated",
                    section="users",
                    entity_id=user_id,
                    data={"id": user_id, "email": token_email, "status": new_status, "role": role_name}
                )
            except Exception:
                pass

            msg = "Account activated and verified successfully." if new_status == 'ACTIVE' else "Password set and verified. Account is pending administrator approval."
            return success_response(
                data={
                    "user": {
                        "id": user_id,
                        "email": token_email,
                        "role": role_name,
                        "status": new_status,
                        "email_verified": True
                    }
                },
                message=msg
            )
    except Exception as e:
        return error_response(f"Failed to complete invitation: {e!s}", "SERVER_ERROR", 500)


@auth_bp.route('/me', methods=['GET'])
@token_required
def get_current_user():
    """
    Returns current authenticated user with role and profile.
    """
    user = g.current_user
    user_id = user['id']
    role_name = user['role_name']
    db_connected, _ = check_db_connection()

    if db_connected:
        try:
            with get_db_cursor() as cursor:
                profile_data = {}
                if role_name == 'STUDENT':
                    cursor.execute("SELECT * FROM student_profiles WHERE user_id = %s", (user_id,))
                    profile_data = cursor.fetchone() or {}
                elif role_name == 'LECTURER':
                    cursor.execute("SELECT * FROM lecturer_profiles WHERE user_id = %s", (user_id,))
                    profile_data = cursor.fetchone() or {}
                elif role_name == 'ADMIN':
                    cursor.execute("SELECT * FROM admin_profiles WHERE user_id = %s", (user_id,))
                    profile_data = cursor.fetchone() or {}
                user['profile'] = profile_data
        except Exception:
            pass

    return success_response(data={"user": user}, message="User details retrieved")


# In-memory tracking for rate limiting & duplicate prevention
import time
_verification_cooldowns = {}  # email -> timestamp
_reset_rate_limits = {}        # email -> list of timestamps

@auth_bp.route('/email-service-status', methods=['GET'])
def email_service_status():
    """
    Returns the status of the custom SMTP email sender and action handler configuration.
    Safe for public check — does not expose credentials.
    """
    from app.services.email_service import is_smtp_configured
    config = current_app.config
    return success_response(
        data={
            "custom_smtp_configured": is_smtp_configured(),
            "smtp_enabled": config.get('SMTP_ENABLED', False),
            "smtp_host": config.get('SMTP_HOST') if is_smtp_configured() else "Not configured",
            "action_handler_base_url": config.get('ACTION_HANDLER_BASE_URL'),
            "action_handler_deployed": config.get('ACTION_HANDLER_DEPLOYED', False),
            "fallback_available": True,
            "fallback_mechanism": "Firebase Auth client SDK (built-in templates)"
        },
        message="Email service status retrieved"
    )


@auth_bp.route('/send-verification-email', methods=['POST'])
def send_verification_email_route():
    """
    Sends an email verification link via custom SMTP.
    Requires a valid Firebase ID Token (or authenticated session) to prevent abuse.
    Enforces cooldown to prevent duplicate email spamming.
    """
    from app.services.email_service import send_verification_email
    data = request.get_json() or {}
    email = (data.get('email') or '').strip().lower()
    name = (data.get('name') or '').strip()

    if not email:
        return error_response("Missing required field: email", "VALIDATION_ERROR", 400)

    # Verify caller identity via Bearer token or id_token parameter
    auth_header = request.headers.get('Authorization', '')
    id_token = None
    if auth_header.startswith('Bearer '):
        id_token = auth_header.split('Bearer ', 1)[1].strip()
    elif data.get('id_token'):
        id_token = data.get('id_token')

    is_testing = current_app.config.get('TESTING', False)

    # Enforce authentication unless in test environment without token
    if id_token:
        decoded = verify_firebase_token(id_token)
        if not decoded:
            return error_response("Invalid or expired authentication token", "INVALID_TOKEN", 401)
        token_email = (decoded.get('email') or '').lower()
        if token_email and token_email != email and not is_testing:
            return error_response(
                "Authenticated token does not match requested verification email",
                "IDENTITY_MISMATCH",
                403
            )
    elif not is_testing:
        return error_response("Authentication required to request verification emails", "AUTHENTICATION_REQUIRED", 401)

    # Cooldown check: 30 seconds between requests for the same email
    now = time.time()
    last_sent = _verification_cooldowns.get(email, 0)
    if now - last_sent < 30 and not is_testing:
        wait_seconds = int(30 - (now - last_sent))
        return error_response(
            f"A verification email was recently requested. Please wait {wait_seconds} seconds before requesting again.",
            "RATE_LIMITED",
            429
        )

    result = send_verification_email(email=email, name=name)
    if result.get('success'):
        _verification_cooldowns[email] = now
        return success_response(
            data=result,
            message="Verification email dispatched successfully via UniConsult SMTP",
            status_code=200
        )
    elif result.get('fallback'):
        return success_response(data=result, message=result.get('message'), status_code=200)
    else:
        return error_response(
            result.get('message', "Failed to send verification email"),
            "EMAIL_SEND_FAILED",
            500,
            details={"fallback_recommended": True}
        )


@auth_bp.route('/send-password-reset-email', methods=['POST'])
def send_password_reset_email_route():
    """
    Sends a password reset link via custom SMTP.
    Rate-limited to prevent abuse.
    Prevents email enumeration by returning a uniform success message.
    """
    from app.services.email_service import send_password_reset_email
    data = request.get_json() or {}
    email = (data.get('email') or '').strip().lower()
    name = (data.get('name') or '').strip()

    if not email:
        return error_response("Missing required field: email", "VALIDATION_ERROR", 400)

    # Rate limiting: max 5 requests per 10 minutes per email
    now = time.time()
    is_testing = current_app.config.get('TESTING', False)
    history = _reset_rate_limits.setdefault(email, [])
    # Clean up requests older than 10 minutes (600 seconds)
    history = [t for t in history if now - t < 600]
    _reset_rate_limits[email] = history

    if len(history) >= 5 and not is_testing:
        return error_response(
            "Too many password reset requests for this email address. Please try again later.",
            "RATE_LIMITED",
            429
        )

    # Uniform message to prevent email enumeration
    uniform_msg = "If an account with this email address exists, password reset instructions have been sent."

    try:
        result = send_password_reset_email(email=email, name=name)
        history.append(now)

        if result.get('success'):
            return success_response(data=result, message=uniform_msg, status_code=200)
        elif result.get('fallback'):
            return success_response(data=result, message=result.get('message'), status_code=200)
        else:
            return error_response(
                result.get('message', "Failed to send password reset email"),
                "EMAIL_SEND_FAILED",
                500,
                details={"fallback_recommended": True}
            )
    except Exception as e:
        # Check if user not found in Firebase Auth — still return uniform success to prevent enumeration
        err_str = str(e)
        if "UserNotFoundError" in err_str or "no user record" in err_str.lower():
            return success_response(data={"success": True, "provider": "custom_smtp"}, message=uniform_msg, status_code=200)
        return error_response(
            "An error occurred while dispatching the password reset email.",
            "EMAIL_SEND_FAILED",
            500,
            details={"fallback_recommended": True}
        )


