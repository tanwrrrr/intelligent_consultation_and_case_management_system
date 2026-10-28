from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.services.firebase_service import verify_firebase_token
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required
from app.services.sse_service import sse_manager

auth_bp = Blueprint('auth', __name__, url_prefix='/api/auth')

@auth_bp.route('/register-sync', methods=['POST'])
def register_sync():
    """
    Syncs a newly registered Firebase user into MySQL database with profile creation.
    """
    data = request.get_json() or {}
    id_token = data.get('id_token')
    email = (data.get('email') or '').strip().lower()
    full_name = (data.get('full_name') or '').strip()
    role_name = (data.get('role') or 'STUDENT').strip().upper()
    phone_number = data.get('phone_number')

    if not id_token or not email or not full_name:
        return error_response("Missing required fields: id_token, email, full_name", "VALIDATION_ERROR", 400)

    if role_name not in ['STUDENT', 'LECTURER', 'ADMIN']:
        return error_response(f"Invalid role: {role_name}. Must be STUDENT or LECTURER.", "INVALID_ROLE", 400)

    decoded = verify_firebase_token(id_token)
    if not decoded:
        return error_response("Invalid Firebase ID token", "INVALID_TOKEN", 401)

    firebase_uid = decoded.get('uid')
    db_connected, _ = check_db_connection()

    if not db_connected:
        # Development fallback response
        mock_user = {
            "id": 999,
            "firebase_uid": firebase_uid,
            "email": email,
            "full_name": full_name,
            "phone_number": phone_number,
            "role_name": role_name,
            "role": role_name,
            "status": "ACTIVE",
            "profile": {
                "student_id_number": data.get('student_or_staff_id', 'STU-DEV-001'),
                "faculty": data.get('faculty_or_department', 'Faculty of Computing'),
                "program": data.get('program', 'Computer Science'),
                "year_of_study": data.get('year_of_study', 1)
            } if role_name == 'STUDENT' else {
                "staff_id_number": data.get('student_or_staff_id', 'STF-DEV-001'),
                "title": data.get('title', 'Dr.'),
                "department": data.get('faculty_or_department', 'Department of Computer Science'),
                "office_location": data.get('office_location', 'Block A')
            }
        }
        return success_response(data={"user": mock_user}, message="User registered successfully (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            # Check if user already exists
            cursor.execute("SELECT id, role_id FROM users WHERE firebase_uid = %s OR email = %s", (firebase_uid, email))
            existing_user = cursor.fetchone()

            if existing_user:
                return error_response("User already registered in the system", "USER_EXISTS", 409)

            # Get role ID
            cursor.execute("SELECT id FROM roles WHERE name = %s", (role_name,))
            role_row = cursor.fetchone()
            if not role_row:
                return error_response(f"Role '{role_name}' does not exist in database", "ROLE_NOT_FOUND", 400)
            role_id = role_row['id']

            # Insert user
            cursor.execute("""
                INSERT INTO users (firebase_uid, email, role_id, full_name, phone_number, status)
                VALUES (%s, %s, %s, %s, %s, 'ACTIVE')
            """, (firebase_uid, email, role_id, full_name, phone_number))
            user_id = cursor.lastrowid

            # Create respective profile
            student_or_staff_id = data.get('student_or_staff_id') or f"{'STU' if role_name == 'STUDENT' else 'STF'}-{user_id:04d}"
            profile_data = {}

            if role_name == 'STUDENT':
                faculty = data.get('faculty_or_department')
                program = data.get('program')
                year_of_study = data.get('year_of_study', 1)
                academic_interests = data.get('academic_interests')

                cursor.execute("""
                    INSERT INTO student_profiles (user_id, student_id_number, faculty, program, year_of_study, academic_interests)
                    VALUES (%s, %s, %s, %s, %s, %s)
                """, (user_id, student_or_staff_id, faculty, program, year_of_study, academic_interests))
                profile_data = {
                    "id": cursor.lastrowid,
                    "student_id_number": student_or_staff_id,
                    "faculty": faculty,
                    "program": program,
                    "year_of_study": year_of_study,
                    "academic_interests": academic_interests
                }

            elif role_name == 'LECTURER':
                title = data.get('title', 'Dr.')
                department = data.get('faculty_or_department')
                office_location = data.get('office_location')
                biography = data.get('biography')

                cursor.execute("""
                    INSERT INTO lecturer_profiles (user_id, staff_id_number, title, department, office_location, biography)
                    VALUES (%s, %s, %s, %s, %s, %s)
                """, (user_id, student_or_staff_id, title, department, office_location, biography))
                profile_data = {
                    "id": cursor.lastrowid,
                    "staff_id_number": student_or_staff_id,
                    "title": title,
                    "department": department,
                    "office_location": office_location,
                    "biography": biography,
                    "average_rating": 5.0,
                    "total_reviews": 0
                }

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
                "status": "ACTIVE",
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
                    "status": "ACTIVE"
                }
            )

            return success_response(data={"user": user_res}, message="User registered and synced successfully", status_code=201)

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
    if not db_connected:
        # Development fallback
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
        with get_db_cursor(commit=bool(fcm_token)) as cursor:
            # Query user and role
            cursor.execute("""
                SELECT u.id, u.firebase_uid, u.email, u.full_name, u.phone_number,
                       u.profile_picture_url, u.status, u.role_id, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.firebase_uid = %s OR u.email = %s
                LIMIT 1
            """, (firebase_uid, token_email))
            user = cursor.fetchone()

            if not user:
                return error_response(
                    "User profile not found in database. Please register first.",
                    "USER_NOT_REGISTERED",
                    404
                )

            if user['status'] == 'SUSPENDED':
                return error_response("Your account has been suspended.", "ACCOUNT_SUSPENDED", 403)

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
