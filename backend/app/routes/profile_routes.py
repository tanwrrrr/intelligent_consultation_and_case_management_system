from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.sse_service import sse_manager

profile_bp = Blueprint('profile', __name__, url_prefix='/api/profile')

# -----------------------------------------------------------------------------
# CATEGORIES & GENERAL EXPERTISE (Public / Shared)
# -----------------------------------------------------------------------------
@profile_bp.route('/categories', methods=['GET'])
def get_categories():
    """
    Returns list of all active consultation categories.
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_categories = [
            {"id": 1, "name": "Programming & Software Engineering", "description": "Algorithms, OOP, Flutter, Python, Mobile & Web development", "is_active": 1},
            {"id": 2, "name": "Final Year Project (FYP) Mentorship", "description": "Project proposal, methodology, documentation, and defense", "is_active": 1},
            {"id": 3, "name": "Data Science & Analytics", "description": "Statistical analysis, machine learning concepts, and SQL", "is_active": 1},
            {"id": 4, "name": "Academic Advising & Course Planning", "description": "Degree requirements, course selection, and study advice", "is_active": 1},
            {"id": 5, "name": "Career & Industry Readiness", "description": "Resume review, portfolio critique, technical interview guidance", "is_active": 1}
        ]
        return success_response(data={"categories": mock_categories}, message="Categories retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("SELECT * FROM categories WHERE is_active = TRUE ORDER BY name ASC")
            categories = cursor.fetchall()
            return success_response(data={"categories": categories}, message="Categories retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# -----------------------------------------------------------------------------
# STUDENT PROFILE
# -----------------------------------------------------------------------------
@profile_bp.route('/student', methods=['GET'])
@require_roles('STUDENT')
def get_student_profile():
    """
    Retrieves the profile of the currently logged-in student.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_student = {
            "user_id": user_id,
            "full_name": g.current_user.get('full_name', 'Demo Student'),
            "email": g.current_user.get('email', 'student@student.edu'),
            "phone_number": g.current_user.get('phone_number', '+60120000005'),
            "student_id_number": "STU-2023-0101",
            "faculty": "Faculty of Computing",
            "program": "Bachelor of Computer Science (Software Engineering)",
            "year_of_study": 3,
            "academic_interests": "Full-stack development, Flutter, Cloud computing"
        }
        return success_response(data={"profile": mock_student}, message="Student profile retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT u.id AS user_id, u.full_name, u.email, u.phone_number, u.profile_picture_url,
                       sp.id AS profile_id, sp.student_id_number, sp.faculty, sp.program,
                       sp.year_of_study, sp.academic_interests
                FROM users u
                LEFT JOIN student_profiles sp ON u.id = sp.user_id
                WHERE u.id = %s
            """, (user_id,))
            profile = cursor.fetchone()
            if not profile:
                return error_response("Student profile not found", "NOT_FOUND", 404)
            return success_response(data={"profile": profile}, message="Student profile retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/student', methods=['PUT'])
@require_roles('STUDENT')
def update_student_profile():
    """
    Updates the profile of the currently logged-in student.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    full_name = data.get('full_name')
    phone_number = data.get('phone_number')
    faculty = data.get('faculty')
    program = data.get('program')
    year_of_study = data.get('year_of_study')
    academic_interests = data.get('academic_interests')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"updated": data}, message="Student profile updated successfully (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # Update user table
            cursor.execute("""
                UPDATE users
                SET full_name = COALESCE(%s, full_name),
                    phone_number = COALESCE(%s, phone_number)
                WHERE id = %s
            """, (full_name, phone_number, user_id))

            # Update student_profiles table
            cursor.execute("""
                UPDATE student_profiles
                SET faculty = COALESCE(%s, faculty),
                    program = COALESCE(%s, program),
                    year_of_study = COALESCE(%s, year_of_study),
                    academic_interests = COALESCE(%s, academic_interests)
                WHERE user_id = %s
            """, (faculty, program, year_of_study, academic_interests, user_id))

            return success_response(message="Student profile updated successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# -----------------------------------------------------------------------------
# LECTURER PROFILE & EXPERTISE MANAGEMENT
# -----------------------------------------------------------------------------
@profile_bp.route('/lecturer', methods=['GET'])
@require_roles('LECTURER')
def get_lecturer_profile():
    """
    Retrieves profile and expertise tags for the currently logged-in lecturer.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_lecturer = {
            "user_id": user_id,
            "full_name": g.current_user.get('full_name', 'Dr. Sarah Tan'),
            "email": g.current_user.get('email', 'dr.sarah.tan@consultation.edu'),
            "phone_number": "+60120000002",
            "staff_id_number": "STF-1001",
            "title": "Dr.",
            "department": "Department of Computer Science",
            "office_location": "Block B, Level 3, Room 302",
            "biography": "Senior Lecturer specializing in Software Engineering, Mobile Applications, and Distributed Systems.",
            "average_rating": 4.85,
            "total_reviews": 18,
            "expertise": [
                {"id": 1, "category_id": 1, "category_name": "Programming & Software Engineering", "expertise_name": "Flutter & Dart Development", "proficiency_level": "EXPERT"},
                {"id": 2, "category_id": 1, "category_name": "Programming & Software Engineering", "expertise_name": "Python & Flask Backend", "proficiency_level": "EXPERT"},
                {"id": 3, "category_id": 2, "category_name": "Final Year Project (FYP) Mentorship", "expertise_name": "System Architecture & Design", "proficiency_level": "EXPERT"}
            ]
        }
        return success_response(data={"profile": mock_lecturer}, message="Lecturer profile retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT u.id AS user_id, u.full_name, u.email, u.phone_number, u.profile_picture_url,
                       lp.id AS profile_id, lp.staff_id_number, lp.title, lp.department,
                       lp.office_location, lp.biography, lp.average_rating, lp.total_reviews
                FROM users u
                LEFT JOIN lecturer_profiles lp ON u.id = lp.user_id
                WHERE u.id = %s
            """, (user_id,))
            profile = cursor.fetchone()

            if not profile:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            profile_id = profile.get('profile_id')
            expertise_list = []
            if profile_id:
                cursor.execute("""
                    SELECT le.id, le.category_id, c.name AS category_name,
                           le.expertise_name, le.proficiency_level
                    FROM lecturer_expertise le
                    JOIN categories c ON le.category_id = c.id
                    WHERE le.lecturer_profile_id = %s
                    ORDER BY c.name, le.expertise_name
                """, (profile_id,))
                expertise_list = cursor.fetchall()

            profile['expertise'] = expertise_list
            return success_response(data={"profile": profile}, message="Lecturer profile retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/lecturer', methods=['PUT'])
@require_roles('LECTURER')
def update_lecturer_profile():
    """
    Updates the basic information and biography of the logged-in lecturer.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    full_name = data.get('full_name')
    phone_number = data.get('phone_number')
    title = data.get('title')
    department = data.get('department')
    office_location = data.get('office_location')
    biography = data.get('biography')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"updated": data}, message="Lecturer profile updated (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                UPDATE users
                SET full_name = COALESCE(%s, full_name),
                    phone_number = COALESCE(%s, phone_number)
                WHERE id = %s
            """, (full_name, phone_number, user_id))

            cursor.execute("""
                UPDATE lecturer_profiles
                SET title = COALESCE(%s, title),
                    department = COALESCE(%s, department),
                    office_location = COALESCE(%s, office_location),
                    biography = COALESCE(%s, biography)
                WHERE user_id = %s
            """, (title, department, office_location, biography, user_id))

            return success_response(message="Lecturer profile updated successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/expertise', methods=['POST'])
@require_roles('LECTURER')
def add_expertise():
    """
    Adds a new expertise / specialization tag for the lecturer.
    Used by the recommendation module to match student consultation requests.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}
    category_id = data.get('category_id')
    expertise_name = (data.get('expertise_name') or '').strip()
    proficiency_level = (data.get('proficiency_level') or 'EXPERT').upper()

    if not category_id or not expertise_name:
        return error_response("Missing category_id or expertise_name", "VALIDATION_ERROR", 400)

    if proficiency_level not in ['BEGINNER', 'INTERMEDIATE', 'EXPERT']:
        proficiency_level = 'EXPERT'

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_tag = {
            "id": 999,
            "category_id": category_id,
            "expertise_name": expertise_name,
            "proficiency_level": proficiency_level
        }
        return success_response(data={"expertise": mock_tag}, message="Expertise added (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            profile_id = lp['id']
            cursor.execute("""
                INSERT INTO lecturer_expertise (lecturer_profile_id, category_id, expertise_name, proficiency_level)
                VALUES (%s, %s, %s, %s)
                ON DUPLICATE KEY UPDATE proficiency_level = VALUES(proficiency_level)
            """, (profile_id, category_id, expertise_name, proficiency_level))

            return success_response(
                data={"id": cursor.lastrowid, "expertise_name": expertise_name, "proficiency_level": proficiency_level},
                message="Expertise tag added successfully",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/expertise/<int:expertise_id>', methods=['DELETE'])
@require_roles('LECTURER')
def delete_expertise(expertise_id):
    """
    Deletes an expertise tag belonging to the current lecturer.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Expertise tag removed (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            profile_id = lp['id']
            cursor.execute("""
                DELETE FROM lecturer_expertise
                WHERE id = %s AND lecturer_profile_id = %s
            """, (expertise_id, profile_id))

            if cursor.rowcount == 0:
                return error_response("Expertise tag not found or not owned by you", "NOT_FOUND", 404)

            return success_response(message="Expertise tag deleted successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# -----------------------------------------------------------------------------
# ADMIN USER MANAGEMENT
# -----------------------------------------------------------------------------
@profile_bp.route('/admin/users', methods=['GET'])
@require_roles('ADMIN')
def list_users():
    """
    Admin endpoint to view and filter all system users.
    """
    role_filter = request.args.get('role')
    status_filter = request.args.get('status')
    search = request.args.get('search', '').strip()

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_users = [
            {"id": 1, "full_name": "System Administrator", "email": "admin@consultation.edu", "role_name": "ADMIN", "status": "ACTIVE"},
            {"id": 2, "full_name": "Dr. Sarah Tan", "email": "dr.sarah.tan@consultation.edu", "role_name": "LECTURER", "status": "ACTIVE"},
            {"id": 3, "full_name": "Assoc. Prof. Ahmad Razak", "email": "prof.ahmad.razak@consultation.edu", "role_name": "LECTURER", "status": "ACTIVE"},
            {"id": 4, "full_name": "Dr. Kavita Nair", "email": "dr.kavita.nair@consultation.edu", "role_name": "LECTURER", "status": "ACTIVE"},
            {"id": 5, "full_name": "John Doe", "email": "john.doe@student.edu", "role_name": "STUDENT", "status": "ACTIVE"},
            {"id": 6, "full_name": "Jane Smith", "email": "jane.smith@student.edu", "role_name": "STUDENT", "status": "ACTIVE"}
        ]
        return success_response(data={"users": mock_users, "total": len(mock_users)}, message="Users list retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT u.id, u.email, u.full_name, u.phone_number, u.status, u.created_at,
                       r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE 1=1
            """
            params = []

            if role_filter:
                query += " AND r.name = %s"
                params.append(role_filter.upper())
            if status_filter:
                query += " AND u.status = %s"
                params.append(status_filter.upper())
            if search:
                query += " AND (u.full_name LIKE %s OR u.email LIKE %s)"
                params.extend([f"%{search}%", f"%{search}%"])

            query += " ORDER BY u.id ASC"
            cursor.execute(query, params)
            users = cursor.fetchall()
            return success_response(data={"users": users, "total": len(users)}, message="Users retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>/status', methods=['PUT'])
@require_roles('ADMIN')
def update_user_status(target_user_id):
    """
    Admin endpoint to change a user's account status (ACTIVE, INACTIVE, SUSPENDED).
    """
    data = request.get_json() or {}
    new_status = (data.get('status') or '').upper()

    if new_status not in ['ACTIVE', 'INACTIVE', 'SUSPENDED']:
        return error_response("Invalid status. Must be ACTIVE, INACTIVE, or SUSPENDED.", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} status updated to {new_status} (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("UPDATE users SET status = %s WHERE id = %s", (new_status, target_user_id))
            if cursor.rowcount == 0:
                return error_response("User not found", "NOT_FOUND", 404)

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={"status": new_status}
            )

            return success_response(message=f"User status updated to {new_status}")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users', methods=['POST'])
@require_roles('ADMIN')
def admin_create_user():
    """
    Admin creates a user account directly with role and profile.
    """
    data = request.get_json() or {}
    email = (data.get('email') or '').strip().lower()
    full_name = (data.get('full_name') or '').strip()
    role_name = (data.get('role') or 'STUDENT').strip().upper()
    phone_number = data.get('phone_number')

    if not email or not full_name:
        return error_response("Missing required fields: email, full_name", "VALIDATION_ERROR", 400)

    if role_name not in ['STUDENT', 'LECTURER', 'ADMIN']:
        return error_response("Invalid role. Must be STUDENT, LECTURER, or ADMIN.", "INVALID_ROLE", 400)

    import uuid
    firebase_uid = f"admin_created_{uuid.uuid4().hex[:12]}"

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"user": {"id": 999, "email": email, "full_name": full_name, "role_name": role_name, "status": "ACTIVE"}}, message="User created (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM users WHERE email = %s", (email,))
            if cursor.fetchone():
                return error_response("A user with this email already exists", "USER_EXISTS", 409)

            cursor.execute("SELECT id FROM roles WHERE name = %s", (role_name,))
            role_row = cursor.fetchone()
            if not role_row:
                return error_response(f"Role '{role_name}' does not exist", "ROLE_NOT_FOUND", 400)
            role_id = role_row['id']

            cursor.execute("""
                INSERT INTO users (firebase_uid, email, role_id, full_name, phone_number, status)
                VALUES (%s, %s, %s, %s, %s, 'ACTIVE')
            """, (firebase_uid, email, role_id, full_name, phone_number))
            user_id = cursor.lastrowid

            student_or_staff_id = data.get('student_or_staff_id') or f"{'STU' if role_name == 'STUDENT' else 'STF'}-{user_id:04d}"

            if role_name == 'STUDENT':
                faculty = data.get('faculty_or_department') or 'Faculty of Computing'
                program = data.get('program') or 'Computer Science'
                year_of_study = int(data.get('year_of_study') or 1)
                cursor.execute("""
                    INSERT INTO student_profiles (user_id, student_id_number, faculty, program, year_of_study)
                    VALUES (%s, %s, %s, %s, %s)
                """, (user_id, student_or_staff_id, faculty, program, year_of_study))
            elif role_name == 'LECTURER':
                title = data.get('title') or 'Dr.'
                department = data.get('faculty_or_department') or 'Department of Computer Science'
                office_location = data.get('office_location') or 'Block A'
                cursor.execute("""
                    INSERT INTO lecturer_profiles (user_id, staff_id_number, title, department, office_location, average_rating, total_reviews)
                    VALUES (%s, %s, %s, %s, %s, 5.0, 0)
                """, (user_id, student_or_staff_id, title, department, office_location))
            elif role_name == 'ADMIN':
                department = data.get('faculty_or_department') or 'Administration Office'
                cursor.execute("""
                    INSERT INTO admin_profiles (user_id, department)
                    VALUES (%s, %s)
                """, (user_id, department))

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

            return success_response(
                data={"user": {"id": user_id, "email": email, "full_name": full_name, "role_name": role_name, "status": "ACTIVE"}},
                message="User created successfully",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>', methods=['PUT'])
@require_roles('ADMIN')
def admin_update_user(target_user_id):
    """
    Admin updates a user's details and role.
    """
    data = request.get_json() or {}
    full_name = data.get('full_name')
    phone_number = data.get('phone_number')
    status = data.get('status')
    role_name = data.get('role')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} updated (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            updates = []
            params = []
            if full_name:
                updates.append("full_name = %s")
                params.append(full_name.strip())
            if phone_number is not None:
                updates.append("phone_number = %s")
                params.append(phone_number.strip())
            if status and status.upper() in ['ACTIVE', 'INACTIVE', 'SUSPENDED']:
                updates.append("status = %s")
                params.append(status.upper())
            if role_name:
                cursor.execute("SELECT id FROM roles WHERE name = %s", (role_name.upper(),))
                r = cursor.fetchone()
                if r:
                    updates.append("role_id = %s")
                    params.append(r['id'])

            if not updates:
                return error_response("No fields to update", "VALIDATION_ERROR", 400)

            params.append(target_user_id)
            cursor.execute(f"UPDATE users SET {', '.join(updates)} WHERE id = %s", params)

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={"action": "updated"}
            )

            return success_response(message="User updated successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>', methods=['DELETE'])
@require_roles('ADMIN')
def admin_delete_user(target_user_id):
    """
    Admin deletes a user account with safety checks.
    """
    current_admin_id = g.current_user['id']
    if target_user_id == current_admin_id:
        return error_response("You cannot delete your own admin account", "FORBIDDEN", 403)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} deleted (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("DELETE FROM users WHERE id = %s", (target_user_id,))
            if cursor.rowcount == 0:
                return error_response("User not found", "NOT_FOUND", 404)

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={"action": "deleted"}
            )

            return success_response(message="User account deleted successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

