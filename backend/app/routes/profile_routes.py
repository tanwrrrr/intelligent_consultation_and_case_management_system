import datetime
import logging

from flask import Blueprint, g, request

from app.database import check_db_connection, get_db_cursor
from app.middlewares.auth_middleware import require_roles
from app.services.notification_service import create_notification, notify_admins
from app.services.sse_service import sse_manager
from app.utils.responses import error_response, success_response

logger = logging.getLogger(__name__)
audit_logger = logging.getLogger("security_audit")

profile_bp = Blueprint('profile', __name__, url_prefix='/api/profile')

# -----------------------------------------------------------------------------
# CATEGORIES & GENERAL EXPERTISE (Public / Shared)
# -----------------------------------------------------------------------------
@profile_bp.route('/categories', methods=['GET'])
def get_categories():
    """
    Returns list of all active consultation categories, with their faculty,
    academic field, and canonical topics.
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_categories = [
            {"id": 1, "name": "Programming & Software Engineering", "faculty_code": "FOCS", "academic_field": "Technology & Computing", "description": "Algorithms, OOP, Flutter, Python, Mobile & Web development", "is_active": 1, "topics": []},
            {"id": 2, "name": "Final Year Project (FYP) Mentorship", "faculty_code": "GENERAL", "academic_field": "Interdisciplinary & Research", "description": "Project proposal, methodology, documentation, and defense", "is_active": 1, "topics": []},
            {"id": 3, "name": "Data Science & Artificial Intelligence", "faculty_code": "FOCS", "academic_field": "Data & Artificial Intelligence", "description": "Statistical analysis, machine learning concepts, and SQL", "is_active": 1, "topics": []},
            {"id": 6, "name": "Financial Accounting & Reporting", "faculty_code": "FAFB", "academic_field": "Accounting & Financial Reporting", "description": "MFRS/IFRS accounting standards, company financial statements", "is_active": 1, "topics": []},
        ]
        return success_response(data={"categories": mock_categories}, message="Categories retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT id, name, faculty_code, academic_field, description, is_active, created_at
                FROM categories
                WHERE is_active = TRUE
                ORDER BY faculty_code ASC, id ASC
            """)
            categories = cursor.fetchall()

            # Load canonical topics for each category
            cursor.execute("""
                SELECT id, category_id, faculty_code, topic_name, description
                FROM academic_topics
                WHERE is_active = TRUE
                ORDER BY topic_name ASC
            """)
            topics = cursor.fetchall()
            topics_by_cat = {}
            for t in topics:
                topics_by_cat.setdefault(t['category_id'], []).append(t)

            for cat in categories:
                cat['topics'] = topics_by_cat.get(cat['id'], [])

            return success_response(data={"categories": categories}, message="Categories retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/taxonomy', methods=['GET'])
def get_taxonomy():
    """
    Returns the authoritative multi-faculty academic taxonomy hierarchy:
    Faculty / Academic Field -> Consultation Category -> Specialization / Topic.
    Supports all 8 TAR UMT faculties and general interdisciplinary areas.
    """
    faculty_definitions = [
        {"code": "FOCS", "name": "Faculty of Computing and Information Technology", "academic_field": "Computing & IT"},
        {"code": "FAFB", "name": "Faculty of Accountancy, Finance and Business", "academic_field": "Accountancy, Finance & Business"},
        {"code": "FOET", "name": "Faculty of Engineering and Technology", "academic_field": "Engineering & Technology"},
        {"code": "FOAS", "name": "Faculty of Applied Sciences", "academic_field": "Applied Sciences"},
        {"code": "FOBE", "name": "Faculty of Built Environment", "academic_field": "Built Environment"},
        {"code": "FCCI", "name": "Faculty of Communication and Creative Industries", "academic_field": "Communication & Creative Media"},
        {"code": "FSSH", "name": "Faculty of Social Science and Humanities", "academic_field": "Social Science & Humanities"},
        {"code": "CPUS", "name": "Centre for Pre-University Studies", "academic_field": "Pre-University Studies"},
        {"code": "GENERAL", "name": "Interdisciplinary & General Academic Support", "academic_field": "Interdisciplinary Guidance"},
    ]

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"faculties": faculty_definitions}, message="Taxonomy retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT id, name, faculty_code, academic_field, description, is_active
                FROM categories
                WHERE is_active = TRUE
                ORDER BY id ASC
            """)
            categories = cursor.fetchall()

            cursor.execute("""
                SELECT id, category_id, faculty_code, topic_name, description
                FROM academic_topics
                WHERE is_active = TRUE
                ORDER BY topic_name ASC
            """)
            topics = cursor.fetchall()

            topics_by_cat = {}
            for t in topics:
                topics_by_cat.setdefault(t['category_id'], []).append(t)

            cats_by_fac = {}
            for c in categories:
                c['topics'] = topics_by_cat.get(c['id'], [])
                cats_by_fac.setdefault(c['faculty_code'], []).append(c)

            hierarchy = []
            for fac in faculty_definitions:
                fac_code = fac['code']
                fac_cats = cats_by_fac.get(fac_code, [])
                hierarchy.append({
                    "code": fac_code,
                    "name": fac["name"],
                    "academic_field": fac["academic_field"],
                    "categories": fac_cats
                })

            return success_response(data={"taxonomy": hierarchy}, message="Academic taxonomy retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/topics', methods=['GET'])
def get_topics():
    """
    Returns active topics, optionally filtered by category_id or faculty_code.
    """
    category_id = request.args.get('category_id')
    faculty_code = request.args.get('faculty_code')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"topics": []}, message="Topics retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            query = "SELECT id, category_id, faculty_code, topic_name, description FROM academic_topics WHERE is_active = TRUE"
            params = []
            if category_id:
                query += " AND category_id = %s"
                params.append(int(category_id))
            if faculty_code and faculty_code.upper() != 'ALL':
                query += " AND faculty_code = %s"
                params.append(faculty_code.upper())
            query += " ORDER BY topic_name ASC"

            cursor.execute(query, tuple(params))
            topics = cursor.fetchall()
            return success_response(data={"topics": topics}, message="Topics retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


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
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/student', methods=['PUT'])
@require_roles('STUDENT')
def update_student_profile():
    """
    Updates the profile of the currently logged-in student.
    Guarantees that an empty academic_interests list or string correctly wipes
    stale interests in MySQL rather than being ignored by COALESCE.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    full_name = data.get('full_name')
    phone_number = data.get('phone_number')

    current_role = getattr(g, 'current_role', None) or (getattr(g, 'current_user', {}) or {}).get('role_name')
    is_admin = current_role == 'ADMIN'
    faculty = data.get('faculty') if is_admin else None
    program = data.get('program') if is_admin else None
    year_of_study = data.get('year_of_study') if is_admin else None

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"updated": data}, message="Student profile updated successfully (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # Update user table
            user_updates = []
            user_params = []
            if full_name is not None:
                user_updates.append("full_name = %s")
                user_params.append(full_name.strip())
            if phone_number is not None:
                user_updates.append("phone_number = %s")
                user_params.append(phone_number.strip())
            if user_updates:
                user_params.append(user_id)
                cursor.execute(f"UPDATE users SET {', '.join(user_updates)} WHERE id = %s", tuple(user_params))

            # Update student_profiles table
            sp_updates = []
            sp_params = []
            if is_admin:
                if faculty is not None:
                    sp_updates.append("faculty = %s")
                    sp_params.append(faculty.strip())
                if program is not None:
                    sp_updates.append("program = %s")
                    sp_params.append(program.strip())
                if year_of_study is not None:
                    try:
                        sp_updates.append("year_of_study = %s")
                        sp_params.append(int(year_of_study))
                    except (ValueError, TypeError):
                        pass

            # CRITICAL: If 'academic_interests' is provided in request body, directly overwrite!
            # Empty string or empty list or None becomes NULL in DB, fully clearing stale interests.
            if 'academic_interests' in data:
                raw_interests = data.get('academic_interests')
                if isinstance(raw_interests, list):
                    clean_interests = ', '.join([str(i).strip() for i in raw_interests if str(i).strip()])
                elif isinstance(raw_interests, str):
                    clean_interests = raw_interests.strip()
                else:
                    clean_interests = ''
                sp_updates.append("academic_interests = %s")
                sp_params.append(clean_interests if clean_interests else None)

            if sp_updates:
                sp_params.append(user_id)
                cursor.execute(f"UPDATE student_profiles SET {', '.join(sp_updates)} WHERE user_id = %s", tuple(sp_params))

            return success_response(message="Student profile updated successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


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
                    SELECT le.id, le.category_id, le.topic_id, c.name AS category_name,
                           c.faculty_code, c.academic_field,
                           le.expertise_name, le.proficiency_level
                    FROM lecturer_expertise le
                    JOIN categories c ON le.category_id = c.id
                    WHERE le.lecturer_profile_id = %s
                    ORDER BY c.faculty_code, c.name, le.expertise_name
                """, (profile_id,))
                expertise_list = cursor.fetchall()

            profile['expertise'] = expertise_list
            return success_response(data={"profile": profile}, message="Lecturer profile retrieved")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/lecturer', methods=['PUT'])
@require_roles('LECTURER')
def update_lecturer_profile():
    """
    Updates the basic information and office location of the logged-in lecturer.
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
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/expertise', methods=['POST'])
@require_roles('LECTURER')
def add_expertise():
    """
    Adds a new expertise / specialization tag for the lecturer.
    Supports canonical topic_id, category_id, full proficiency levels
    (BEGINNER, INTERMEDIATE, ADVANCED, EXPERT), prevents duplicate rows,
    and returns complete record.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}
    category_id = data.get('category_id')
    topic_id = data.get('topic_id')
    expertise_name = (data.get('expertise_name') or '').strip()
    proficiency_level = (data.get('proficiency_level') or 'EXPERT').upper()

    if proficiency_level not in ['BEGINNER', 'INTERMEDIATE', 'ADVANCED', 'EXPERT']:
        proficiency_level = 'EXPERT'

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_tag = {
            "id": 999,
            "category_id": category_id or 1,
            "topic_id": topic_id,
            "category_name": "Programming & Software Engineering",
            "expertise_name": expertise_name or "Flutter Development",
            "proficiency_level": proficiency_level
        }
        return success_response(data={"expertise": mock_tag, "id": 999}, message="Expertise added (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            profile_id = lp['id']

            # If topic_id is provided but category_id or expertise_name is missing, resolve from academic_topics
            if topic_id:
                cursor.execute("SELECT id, category_id, topic_name FROM academic_topics WHERE id = %s", (int(topic_id),))
                top_row = cursor.fetchone()
                if top_row:
                    if not category_id:
                        category_id = top_row['category_id']
                    if not expertise_name:
                        expertise_name = top_row['topic_name']

            # If category_id and expertise_name are provided, try resolving canonical topic_id
            if category_id and not topic_id and expertise_name:
                cursor.execute("""
                    SELECT id FROM academic_topics
                    WHERE category_id = %s AND LOWER(topic_name) = %s
                """, (int(category_id), expertise_name.lower()))
                top_match = cursor.fetchone()
                if top_match:
                    topic_id = top_match['id']

            if not category_id or not expertise_name:
                return error_response("Missing consultation category or expertise name.", "VALIDATION_ERROR", 400)

            # Prevent duplicate tag: check if lecturer already has this expertise in this category
            cursor.execute("""
                SELECT id FROM lecturer_expertise
                WHERE lecturer_profile_id = %s AND category_id = %s AND LOWER(expertise_name) = %s
            """, (profile_id, int(category_id), expertise_name.lower()))
            existing = cursor.fetchone()

            if existing:
                exp_id = existing['id']
                cursor.execute("""
                    UPDATE lecturer_expertise
                    SET proficiency_level = %s, topic_id = COALESCE(%s, topic_id)
                    WHERE id = %s
                """, (proficiency_level, topic_id, exp_id))
            else:
                cursor.execute("""
                    INSERT INTO lecturer_expertise (lecturer_profile_id, category_id, topic_id, expertise_name, proficiency_level)
                    VALUES (%s, %s, %s, %s, %s)
                """, (profile_id, int(category_id), topic_id, expertise_name, proficiency_level))
                exp_id = cursor.lastrowid

            # Return complete updated row with category and academic field info
            cursor.execute("""
                SELECT le.id, le.category_id, le.topic_id, c.name AS category_name,
                       c.faculty_code, c.academic_field,
                       le.expertise_name, le.proficiency_level
                FROM lecturer_expertise le
                JOIN categories c ON le.category_id = c.id
                WHERE le.id = %s
            """, (exp_id,))
            full_record = cursor.fetchone()

            return success_response(
                data={
                    "id": exp_id,
                    "expertise": full_record,
                    "category_id": category_id,
                    "expertise_name": expertise_name,
                    "proficiency_level": proficiency_level
                },
                message="Expertise tag added successfully",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/expertise/<int:expertise_id>', methods=['PUT', 'PATCH'])
@require_roles('LECTURER')
def update_expertise(expertise_id):
    """
    Updates the proficiency level or details of an existing expertise tag.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}
    proficiency_level = (data.get('proficiency_level') or '').upper()

    if proficiency_level and proficiency_level not in ['BEGINNER', 'INTERMEDIATE', 'ADVANCED', 'EXPERT']:
        return error_response("Proficiency must be BEGINNER, INTERMEDIATE, ADVANCED, or EXPERT.", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Expertise tag updated (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            profile_id = lp['id']
            cursor.execute("SELECT id FROM lecturer_expertise WHERE id = %s AND lecturer_profile_id = %s", (expertise_id, profile_id))
            if not cursor.fetchone():
                return error_response("Expertise tag not found or not owned by you", "NOT_FOUND", 404)

            if proficiency_level:
                cursor.execute("UPDATE lecturer_expertise SET proficiency_level = %s WHERE id = %s", (proficiency_level, expertise_id))

            cursor.execute("""
                SELECT le.id, le.category_id, le.topic_id, c.name AS category_name,
                       c.faculty_code, c.academic_field,
                       le.expertise_name, le.proficiency_level
                FROM lecturer_expertise le
                JOIN categories c ON le.category_id = c.id
                WHERE le.id = %s
            """, (expertise_id,))
            record = cursor.fetchone()

            return success_response(data={"expertise": record}, message="Expertise updated successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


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
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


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
                       r.name AS role_name,
                       COALESCE(sp.student_id_number, idir.institutional_id) AS student_id,
                       COALESCE(sp.faculty, idir.faculty) AS faculty,
                       COALESCE(sp.program, idir.program) AS program,
                       COALESCE(sp.year_of_study, idir.year_of_study) AS year_of_study,
                       COALESCE(lp.staff_id_number, idir.institutional_id) AS staff_id,
                       COALESCE(lp.title, idir.academic_title) AS academic_title,
                       COALESCE(ap.department, lp.department, idir.department) AS department,
                       lp.office_location,
                       idir.campus
                FROM users u
                JOIN roles r ON u.role_id = r.id
                LEFT JOIN student_profiles sp ON u.id = sp.user_id
                LEFT JOIN lecturer_profiles lp ON u.id = lp.user_id
                LEFT JOIN admin_profiles ap ON u.id = ap.user_id
                LEFT JOIN institutional_directory idir ON (u.id = idir.user_id OR (u.email = idir.email AND idir.user_id IS NULL))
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
                clean_search = search.lstrip('#').strip()
                id_search_param = f"%{clean_search}%" if clean_search else f"%{search}%"
                query += """ AND (
                    u.full_name LIKE %s 
                    OR u.email LIKE %s 
                    OR CAST(u.id AS CHAR) LIKE %s 
                    OR sp.student_id_number LIKE %s 
                    OR lp.staff_id_number LIKE %s 
                    OR idir.institutional_id LIKE %s
                )"""
                term = f"%{search}%"
                params.extend([term, term, id_search_param, term, term, term])

            query += " ORDER BY u.id ASC"
            cursor.execute(query, params)
            users = cursor.fetchall()
            return success_response(data={"users": users, "total": len(users)}, message="Users retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>/status', methods=['PUT'])
@require_roles('ADMIN')
def update_user_status(target_user_id):
    """
    Admin endpoint to change a user's account status (ACTIVE, INACTIVE, SUSPENDED, PENDING_APPROVAL, REJECTED).
    """
    data = request.get_json() or {}
    new_status = (data.get('status') or '').upper()

    if new_status not in ['ACTIVE', 'INACTIVE', 'SUSPENDED', 'PENDING_APPROVAL', 'REJECTED']:
        return error_response(
            "Invalid status. Must be ACTIVE, INACTIVE, SUSPENDED, PENDING_APPROVAL, or REJECTED.",
            "VALIDATION_ERROR",
            400
        )

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} status updated to {new_status} (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # Query existing user state
            cursor.execute("""
                SELECT u.id, u.email, u.full_name, u.status, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.id = %s
            """, (target_user_id,))
            user_record = cursor.fetchone()
            if not user_record:
                return error_response("User not found", "NOT_FOUND", 404)

            prev_status = user_record.get('status')
            is_target_admin = user_record.get('role_name') == 'ADMIN'

            # Safety check: prevent deactivating or suspending the last active Administrator
            if is_target_admin and prev_status == 'ACTIVE' and new_status in ['INACTIVE', 'SUSPENDED', 'REJECTED']:
                cursor.execute("""
                    SELECT COUNT(*) AS count
                    FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE' AND u.id != %s
                """, (target_user_id,))
                active_admins_left = cursor.fetchone()['count']
                if active_admins_left == 0:
                    return error_response(
                        "Cannot deactivate or suspend the last active Administrator account. At least one active Administrator must remain.",
                        "LAST_ADMIN_PROTECTED",
                        400
                    )

            cursor.execute("UPDATE users SET status = %s WHERE id = %s", (new_status, target_user_id))

            # Security Audit Trail Logging
            actor_id = getattr(g, 'current_user', {}).get('id') if hasattr(g, 'current_user') and g.current_user else 'SYSTEM'
            actor_email = getattr(g, 'current_user', {}).get('email') if hasattr(g, 'current_user') and g.current_user else 'SYSTEM'
            audit_logger.info(
                f"[SECURITY AUDIT] Status change: target_id={target_user_id}, target_email={user_record.get('email')}, "
                f"role={user_record.get('role_name')}, prev_status={prev_status}, new_status={new_status}, actor_id={actor_id}, actor_email={actor_email}"
            )

            # If modifying an Administrator's status, notify all other active administrators
            if is_target_admin:
                cursor.execute("""
                    SELECT u.id FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE' AND u.id != %s
                """, (target_user_id,))
                for adm in cursor.fetchall():
                    create_notification(
                        user_id=adm['id'],
                        title="Security Alert: Admin Status Changed",
                        body=f"Administrator '{user_record.get('full_name')}' status was updated to {new_status} by {actor_email}.",
                        notif_type="SYSTEM"
                    )

            # Send in-app & FCM push notification on approval or rejection
            if prev_status == 'PENDING_APPROVAL' and new_status == 'ACTIVE':
                create_notification(
                    user_id=target_user_id,
                    title="Lecturer Account Approved",
                    body="Congratulations! Your lecturer account application has been approved by the administrator. You may now log in to the system.",
                    notif_type="ACCOUNT_STATUS"
                )
            elif new_status == 'REJECTED':
                reason = data.get('reason', 'Application did not meet departmental criteria')
                create_notification(
                    user_id=target_user_id,
                    title="Account Application Update",
                    body=f"Your lecturer account application has been reviewed and rejected: {reason}",
                    notif_type="ACCOUNT_STATUS"
                )

            # Publish real-time events to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={
                    "status": new_status,
                    "previous_status": prev_status,
                    "role": user_record.get('role_name')
                }
            )

            if prev_status == 'PENDING_APPROVAL' or new_status in ['ACTIVE', 'REJECTED']:
                sse_manager.publish(
                    event_name="approval.decided",
                    section="users",
                    entity_id=target_user_id,
                    data={
                        "user_id": target_user_id,
                        "status": new_status,
                        "full_name": user_record.get('full_name')
                    }
                )

            return success_response(
                data={"user_id": target_user_id, "previous_status": prev_status, "status": new_status},
                message=f"User status updated to {new_status}"
            )
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/pending', methods=['GET'])
@require_roles('ADMIN')
def admin_get_pending_lecturers():
    """
    Admin endpoint to retrieve all lecturer applications pending approval,
    including detailed profile and contact information.
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"pending_users": [], "total": 0}, message="Pending users retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT u.id, u.email, u.full_name, u.phone_number, u.status, u.created_at,
                       r.name AS role_name,
                       lp.staff_id_number, lp.title, lp.department, lp.office_location, lp.biography
                FROM users u
                JOIN roles r ON u.role_id = r.id
                LEFT JOIN lecturer_profiles lp ON lp.user_id = u.id
                WHERE u.status = 'PENDING_APPROVAL'
                ORDER BY u.created_at ASC
            """
            cursor.execute(query)
            pending_users = cursor.fetchall()

            for u in pending_users:
                if u.get('created_at'):
                    u['created_at'] = str(u['created_at'])

            return success_response(
                data={"pending_users": pending_users, "total": len(pending_users)},
                message="Pending users retrieved successfully"
            )
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>/approve', methods=['POST'])
@require_roles('ADMIN')
def admin_approve_user(target_user_id):
    """
    Explicit admin endpoint to approve a pending lecturer account.
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} approved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT u.id, u.email, u.full_name, u.status, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.id = %s
            """, (target_user_id,))
            user_record = cursor.fetchone()
            if not user_record:
                return error_response("User not found", "NOT_FOUND", 404)

            prev_status = user_record.get('status')
            cursor.execute("UPDATE users SET status = 'ACTIVE' WHERE id = %s", (target_user_id,))

            create_notification(
                user_id=target_user_id,
                title="Lecturer Account Approved",
                body="Congratulations! Your lecturer account application has been approved by the administrator. You may now log in to the system.",
                notif_type="SYSTEM"
            )

            # Notify other administrators
            actor_id = getattr(g, 'current_user', {}).get('id')
            actor_email = getattr(g, 'current_user', {}).get('email', 'Administrator')
            notify_admins(
                title="Lecturer Account Approved",
                body=f"Lecturer '{user_record.get('full_name')}' ({user_record.get('email')}) was approved by {actor_email}.",
                notif_type="SYSTEM",
                reference_id=target_user_id,
                reference_type="user",
                exclude_user_id=actor_id
            )

            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={"status": "ACTIVE", "previous_status": prev_status}
            )
            sse_manager.publish(
                event_name="approval.decided",
                section="users",
                entity_id=target_user_id,
                data={"user_id": target_user_id, "status": "ACTIVE", "action": "APPROVED"}
            )

            return success_response(
                data={"user_id": target_user_id, "previous_status": prev_status, "status": "ACTIVE"},
                message="Lecturer account approved successfully"
            )
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>/reject', methods=['POST'])
@require_roles('ADMIN')
def admin_reject_user(target_user_id):
    """
    Explicit admin endpoint to reject a pending lecturer application with an optional reason.
    """
    data = request.get_json() or {}
    reason = data.get('reason', 'Application did not meet departmental criteria')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} rejected (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT u.id, u.email, u.full_name, u.status, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.id = %s
            """, (target_user_id,))
            user_record = cursor.fetchone()
            if not user_record:
                return error_response("User not found", "NOT_FOUND", 404)

            prev_status = user_record.get('status')
            cursor.execute("UPDATE users SET status = 'REJECTED' WHERE id = %s", (target_user_id,))

            create_notification(
                user_id=target_user_id,
                title="Account Registration Update",
                body=f"Your lecturer account application has been reviewed and rejected: {reason}",
                notif_type="SYSTEM"
            )

            # Notify other administrators
            actor_id = getattr(g, 'current_user', {}).get('id')
            actor_email = getattr(g, 'current_user', {}).get('email', 'Administrator')
            notify_admins(
                title="Lecturer Application Rejected",
                body=f"Lecturer application for '{user_record.get('full_name')}' ({user_record.get('email')}) was rejected by {actor_email}.",
                notif_type="SYSTEM",
                reference_id=target_user_id,
                reference_type="user",
                exclude_user_id=actor_id
            )

            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={"status": "REJECTED", "previous_status": prev_status}
            )
            sse_manager.publish(
                event_name="approval.decided",
                section="users",
                entity_id=target_user_id,
                data={"user_id": target_user_id, "status": "REJECTED", "action": "REJECTED", "reason": reason}
            )

            return success_response(
                data={"user_id": target_user_id, "previous_status": prev_status, "status": "REJECTED", "reason": reason},
                message="Lecturer application rejected"
            )
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users', methods=['POST'])
@require_roles('ADMIN')
def admin_create_user():
    """
    Admin creates a user account via Firebase invitation flow.
    Creates a real Firebase Auth user, saves to MySQL with status=INVITED,
    generates a password-reset link, and emails the invitation to the new user.
    """
    from firebase_admin import auth as fb_auth
    from app.services.firebase_service import is_firebase_ready
    from app.services.email_service import send_invitation_email, generate_action_link

    data = request.get_json() or {}
    email = (data.get('email') or '').strip().lower()
    full_name = (data.get('full_name') or '').strip()
    role_name = (data.get('role') or 'STUDENT').strip().upper()
    phone_number = data.get('phone_number')

    if not email or not full_name:
        return error_response("Missing required fields: email, full_name", "VALIDATION_ERROR", 400)

    if role_name not in ['STUDENT', 'LECTURER', 'ADMIN']:
        return error_response("Invalid role. Must be STUDENT, LECTURER, or ADMIN.", "INVALID_ROLE", 400)

    # Validate TAR UMT academic combination for Student / Lecturer
    if role_name in ['STUDENT', 'LECTURER']:
        campus = data.get('campus') or 'Main Campus (Kuala Lumpur)'
        faculty = data.get('faculty') or data.get('faculty_or_department')
        prog = data.get('program') if role_name == 'STUDENT' else None
        dept = data.get('department') if role_name == 'LECTURER' else None
        if faculty:
            from app.services.directory_service import validate_academic_combination
            is_valid_acad, acad_err = validate_academic_combination(campus, faculty, prog, dept)
            if not is_valid_acad:
                return error_response(acad_err, "INVALID_ACADEMIC_COMBINATION", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    # ── STEP 1: Check MySQL and Directory for duplicate email ─────────────────
    existing_dir = None
    try:
        with get_db_cursor() as cursor:
            cursor.execute("SELECT id FROM users WHERE email = %s", (email,))
            if cursor.fetchone():
                return error_response(
                    "This email is already registered. Please sign in instead.",
                    "USER_EXISTS", 409
                )

            cursor.execute("SELECT * FROM institutional_directory WHERE email = %s", (email,))
            existing_dir = cursor.fetchone()
            if existing_dir and existing_dir.get('user_id'):
                return error_response(
                    "This email is already registered. Please sign in instead.",
                    "USER_EXISTS", 409
                )

            cursor.execute("SELECT id FROM roles WHERE name = %s", (role_name,))
            role_row = cursor.fetchone()
            if not role_row:
                return error_response(f"Role '{role_name}' does not exist", "ROLE_NOT_FOUND", 400)
            role_id = role_row['id']
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)

    # ── STEP 2: Create Firebase Auth user ────────────────────────────────────
    from flask import current_app
    is_testing = current_app.config.get('TESTING', False) if current_app else False

    firebase_uid = None
    firebase_created = False

    if is_firebase_ready() and not is_testing:
        # Check if Firebase already has this email
        try:
            existing_fb = fb_auth.get_user_by_email(email)
            # CASE C: Email exists in Firebase but MySQL was missing — reconcile identity
            firebase_uid = existing_fb.uid
            firebase_created = False
            logger.info(f"Reconciling existing Firebase account for {email}: uid={firebase_uid}")
            try:
                fb_auth.update_user(firebase_uid, display_name=full_name)
            except Exception as up_err:
                logger.warning(f"Could not update Firebase display name: {up_err}")
        except fb_auth.UserNotFoundError:
            # Good — email is available in Firebase, create new account
            try:
                fb_user = fb_auth.create_user(
                    email=email,
                    display_name=full_name,
                    email_verified=False,
                    disabled=False,
                )
                firebase_uid = fb_user.uid
                firebase_created = True
                logger.info(f"Firebase Auth user created: uid={firebase_uid}, email={email}")
            except Exception as e:
                logger.error(f"Firebase create_user failed for {email}: {e}")
                return error_response(
                    f"Failed to create Firebase identity for {email}: {e}",
                    "FIREBASE_ERROR", 500
                )
        except Exception as e:
            logger.warning(f"Firebase email lookup failed for {email}: {e}")
            return error_response(f"Authentication service error: {e}", "FIREBASE_ERROR", 500)
    else:
        # Firebase not available or running in automated test suite — use a placeholder
        import uuid
        firebase_uid = f"dev_invited_{uuid.uuid4().hex[:12]}"
        logger.info(f"Using isolated dev placeholder UID for {email}: {firebase_uid}")

    # ── STEP 3: Insert into MySQL ─────────────────────────────────────────────
    # LECTURER starts PENDING_APPROVAL (needs admin review after password set).
    # STUDENT and ADMIN start as INVITED (auto-activated after email verify).
    initial_status = 'PENDING_APPROVAL' if role_name == 'LECTURER' else 'INVITED'

    user_id = None
    try:
        from app.services.directory_service import generate_next_student_id

        with get_db_cursor(commit=True) as cursor:
            # Allocate or resolve Student/Staff ID
            if role_name == 'STUDENT':
                if existing_dir and existing_dir.get('institutional_id'):
                    # CASE B: Reuse pre-allocated Student ID from directory
                    student_or_staff_id = str(existing_dir['institutional_id']).strip()
                    faculty = existing_dir.get('faculty') or data.get('department') or data.get('faculty_or_department') or 'Faculty of Computing'
                    program = existing_dir.get('program') or data.get('program') or 'Computer Science'
                    campus = existing_dir.get('campus') or data.get('campus') or 'Main Campus (Kuala Lumpur)'
                    year_of_study = int(existing_dir.get('year_of_study') or data.get('year_of_study') or 1)
                    reg_year = existing_dir.get('registration_year') or datetime.date.today().year
                else:
                    reg_year_raw = data.get('registration_year') or data.get('intake_year') or datetime.date.today().year
                    try:
                        reg_year = int(reg_year_raw)
                    except (ValueError, TypeError):
                        reg_year = datetime.date.today().year
                    # Auto-generate 7-digit ID (YYNNNNN) with transaction-safe locking
                    student_or_staff_id = generate_next_student_id(reg_year, cursor)
                    faculty = data.get('department') or data.get('faculty_or_department') or 'Faculty of Computing'
                    program = data.get('program') or 'Computer Science'
                    campus = data.get('campus') or 'Main Campus (Kuala Lumpur)'
                    year_of_study = int(data.get('year_of_study') or 1)
            elif role_name == 'LECTURER':
                if existing_dir and existing_dir.get('institutional_id'):
                    student_or_staff_id = str(existing_dir['institutional_id']).strip()
                else:
                    student_or_staff_id = (data.get('id_number') or data.get('student_or_staff_id') or data.get('staff_id_number') or '').strip()
                    if not student_or_staff_id:
                        cursor.execute("SELECT COUNT(*) AS c FROM lecturer_profiles")
                        staff_seq = cursor.fetchone()['c'] + 1
                        student_or_staff_id = f"STF-{staff_seq:04d}"
            else:
                student_or_staff_id = f"ADM-{datetime.date.today().year % 100}"

            cursor.execute("""
                INSERT INTO users (firebase_uid, email, role_id, full_name, phone_number, status)
                VALUES (%s, %s, %s, %s, %s, %s)
            """, (firebase_uid, email, role_id, full_name, phone_number, initial_status))
            user_id = cursor.lastrowid

            if role_name == 'STUDENT':
                cursor.execute("""
                    INSERT INTO student_profiles (user_id, student_id_number, faculty, program, year_of_study)
                    VALUES (%s, %s, %s, %s, %s)
                """, (user_id, student_or_staff_id, faculty, program, year_of_study))
            elif role_name == 'LECTURER':
                title = (data.get('title') or data.get('academic_title') or '').strip() or None
                department = data.get('department') or data.get('faculty_or_department') or 'Department of Computer Science'
                office_location = data.get('office_location') or 'Block A'
                cursor.execute("""
                    INSERT INTO lecturer_profiles (user_id, staff_id_number, title, department, office_location, average_rating, total_reviews)
                    VALUES (%s, %s, %s, %s, %s, 5.0, 0)
                """, (user_id, student_or_staff_id, title, department, office_location))
            elif role_name == 'ADMIN':
                department = data.get('department') or data.get('faculty_or_department') or 'Administration Office'
                cursor.execute("""
                    INSERT INTO admin_profiles (user_id, department)
                    VALUES (%s, %s)
                """, (user_id, department))

            # Institutional Directory consistency for Student and Lecturer
            if role_name in ['STUDENT', 'LECTURER']:
                if existing_dir:
                    cursor.execute("""
                        UPDATE institutional_directory
                        SET user_id = %s, status = 'REGISTERED', full_name = %s, institutional_id = %s
                        WHERE id = %s
                    """, (user_id, full_name, student_or_staff_id, existing_dir['id']))
                else:
                    campus = data.get('campus') or 'Main Campus (Kuala Lumpur)'
                    if role_name == 'STUDENT':
                        cursor.execute("""
                            INSERT INTO institutional_directory (
                                institutional_id, email, full_name, role_id, registration_year,
                                faculty, program, campus, year_of_study, status, user_id
                            ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, 'REGISTERED', %s)
                        """, (
                            student_or_staff_id, email, full_name, role_id,
                            reg_year,
                            faculty, program, campus, year_of_study, user_id
                        ))
                    elif role_name == 'LECTURER':
                        cursor.execute("""
                            INSERT INTO institutional_directory (
                                institutional_id, email, full_name, role_id,
                                faculty, department, campus, academic_title, status, user_id
                            ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, 'REGISTERED', %s)
                        """, (
                            student_or_staff_id, email, full_name, role_id,
                            faculty or 'Faculty of Computing and Information Technology (FOCS)',
                            department, campus, title, user_id
                        ))

    except Exception as db_err:
        # MySQL failed after Firebase user was created → compensate by deleting Firebase user
        if firebase_created and firebase_uid and is_firebase_ready():
            try:
                fb_auth.delete_user(firebase_uid)
                logger.info(f"Compensating Firebase user deletion after MySQL failure: uid={firebase_uid}")
            except Exception as cleanup_err:
                logger.error(f"Failed to clean up Firebase user {firebase_uid} after MySQL error: {cleanup_err}")
        return error_response(f"Database error while creating user: {db_err!s}", "SERVER_ERROR", 500)

    # ── STEP 4: Send invitation email ─────────────────────────────────────────
    email_result = send_invitation_email(
        email=email,
        name=full_name,
        role=role_name,
        action_url=None  # generate_action_link called inside send_invitation_email
    )
    email_sent = email_result.get('success', False)
    invitation_link = email_result.get('action_url', '')

    # ── STEP 5: Audit + notifications + SSE ───────────────────────────────────
    actor_id = getattr(g, 'current_user', {}).get('id') if hasattr(g, 'current_user') and g.current_user else 'SYSTEM'
    actor_email = getattr(g, 'current_user', {}).get('email') if hasattr(g, 'current_user') and g.current_user else 'SYSTEM'
    audit_logger.info(
        f"[SECURITY AUDIT] User account invited: new_user_id={user_id}, firebase_uid={firebase_uid}, "
        f"email={email}, role={role_name}, status={initial_status}, "
        f"invitation_sent={email_sent}, actor_id={actor_id}, actor_email={actor_email}"
    )

    if role_name == 'ADMIN':
        try:
            with get_db_cursor() as cursor:
                cursor.execute("""
                    SELECT u.id FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE' AND u.id != %s
                """, (user_id,))
                for adm in cursor.fetchall():
                    create_notification(
                        user_id=adm['id'],
                        title="Security Alert: New Administrator Invitation Sent",
                        body=f"An Administrator invitation was sent to '{full_name}' ({email}) by {actor_email}.",
                        notif_type="SYSTEM"
                    )
        except Exception:
            pass

    try:
        sse_manager.publish(
            event_name="user.created",
            section="users",
            entity_id=user_id,
            data={"email": email, "full_name": full_name, "role": role_name, "status": initial_status}
        )
    except Exception:
        pass

    # Build response message
    if email_sent:
        msg = f"Invitation sent to {email}. The user will receive an email to set their password."
    elif email_result.get('provider') == 'log_only':
        msg = f"User created. SMTP not configured — invitation link logged on server: {invitation_link}"
    else:
        msg = f"User created but invitation email failed: {email_result.get('message', 'unknown error')}. Link: {invitation_link}"

    return success_response(
        data={
            "user": {
                "id": user_id,
                "email": email,
                "full_name": full_name,
                "role_name": role_name,
                "status": initial_status,
                "firebase_uid": firebase_uid,
            },
            "invitation": {
                "email_sent": email_sent,
                "provider": email_result.get('provider'),
                "action_url": invitation_link if not email_sent else None,
            }
        },
        message=msg,
        status_code=201
    )


@profile_bp.route('/admin/users/<int:target_user_id>/resend-invitation', methods=['POST'])
@require_roles('ADMIN')
def resend_invitation(target_user_id):
    """
    Resends an invitation email to an INVITED or PENDING_VERIFICATION user.
    Generates a new Firebase password-reset link and emails it.
    """
    from firebase_admin import auth as fb_auth
    from app.services.firebase_service import is_firebase_ready
    from app.services.email_service import send_invitation_email

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT u.id, u.email, u.full_name, u.firebase_uid, u.status, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.id = %s
            """, (target_user_id,))
            user = cursor.fetchone()

        if not user:
            return error_response("User not found", "USER_NOT_FOUND", 404)

        if user['status'] not in ('INVITED', 'PENDING_VERIFICATION', 'PENDING_APPROVAL'):
            return error_response(
                f"Cannot resend invitation: user status is '{user['status']}'. "
                "Only INVITED, PENDING_VERIFICATION, or PENDING_APPROVAL users can receive a resend.",
                "INVALID_STATUS", 400
            )

        # Verify the Firebase UID is genuine (in production/live mode)
        from flask import current_app
        is_testing = current_app.config.get('TESTING', False) if current_app else False
        if is_firebase_ready() and not is_testing:
            try:
                fb_auth.get_user(user['firebase_uid'])
            except Exception:
                return error_response(
                    "Cannot resend invitation: the user does not have a valid Firebase identity. "
                    "The original account may need to be re-created.",
                    "FIREBASE_USER_NOT_FOUND", 400
                )

        email_result = send_invitation_email(
            email=user['email'],
            name=user['full_name'],
            role=user['role_name'],
            action_url=None
        )

        actor_email = getattr(g, 'current_user', {}).get('email') if hasattr(g, 'current_user') and g.current_user else 'SYSTEM'
        audit_logger.info(
            f"[SECURITY AUDIT] Invitation resent: user_id={target_user_id}, email={user['email']}, "
            f"sent={email_result.get('success')}, actor={actor_email}"
        )

        if email_result.get('success'):
            msg = f"Invitation resent to {user['email']}."
        else:
            msg = (
                f"Failed to resend invitation email: {email_result.get('message')}. "
                f"Link: {email_result.get('action_url', '')}"
            )

        return success_response(
            data={"invitation": email_result},
            message=msg
        )
    except Exception as e:
        return error_response(f"Error resending invitation: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>', methods=['PUT'])
@require_roles('ADMIN')
def admin_update_user(target_user_id):
    """
    Admin updates a user's details, role, and academic profile with transactional integrity,
    last-admin safety protection, institutional directory synchronization, and security audit trail.
    """
    data = request.get_json() or {}
    full_name = data.get('full_name')
    phone_number = data.get('phone_number')
    status = data.get('status')
    role_name = data.get('role') or data.get('role_name')

    # Academic & Profile fields
    faculty = data.get('faculty')
    program = data.get('program') or data.get('programme')
    year_of_study = data.get('year_of_study')
    campus = data.get('campus')
    academic_title = data.get('academic_title') or data.get('title')
    department = data.get('department')
    office_location = data.get('office_location')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} updated (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # Query existing user state
            cursor.execute("""
                SELECT u.id, u.firebase_uid, u.email, u.full_name, u.phone_number, u.status, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.id = %s
            """, (target_user_id,))
            target_user = cursor.fetchone()
            if not target_user:
                return error_response("User not found", "NOT_FOUND", 404)

            # Sync Firebase Auth display_name if full_name is updated
            if full_name and target_user.get('firebase_uid'):
                try:
                    from firebase_admin import auth as fb_auth
                    from app.services.firebase_service import is_firebase_ready
                    if is_firebase_ready():
                        fb_auth.update_user(target_user['firebase_uid'], display_name=full_name.strip())
                except Exception as fb_err:
                    logger.warning(f"Could not update Firebase display_name for user {target_user_id}: {fb_err}")

            current_role_name = target_user.get('role_name')
            current_status = target_user.get('status')

            # Prevent demoting or deactivating the last active Administrator
            is_demoting_admin = (role_name and role_name.upper() != 'ADMIN' and current_role_name == 'ADMIN' and current_status == 'ACTIVE')
            is_deactivating_admin = (status and status.upper() in ['INACTIVE', 'SUSPENDED'] and current_role_name == 'ADMIN' and current_status == 'ACTIVE')

            if is_demoting_admin or is_deactivating_admin:
                cursor.execute("""
                    SELECT COUNT(*) AS count
                    FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE' AND u.id != %s
                """, (target_user_id,))
                active_admins_left = cursor.fetchone()['count']
                if active_admins_left == 0:
                    return error_response(
                        "Cannot demote or deactivate the last active Administrator account. At least one active Administrator must remain.",
                        "LAST_ADMIN_PROTECTED",
                        400
                    )

            # 1. Update users table
            user_updates = []
            user_params = []
            if full_name:
                user_updates.append("full_name = %s")
                user_params.append(full_name.strip())
            if phone_number is not None:
                user_updates.append("phone_number = %s")
                user_params.append(phone_number.strip())
            if status and status.upper() in ['ACTIVE', 'INACTIVE', 'SUSPENDED', 'PENDING_APPROVAL', 'REJECTED']:
                user_updates.append("status = %s")
                user_params.append(status.upper())
            if role_name:
                cursor.execute("SELECT id FROM roles WHERE name = %s", (role_name.upper(),))
                r = cursor.fetchone()
                if r:
                    user_updates.append("role_id = %s")
                    user_params.append(r['id'])

            if user_updates:
                user_params.append(target_user_id)
                cursor.execute(f"UPDATE users SET {', '.join(user_updates)} WHERE id = %s", user_params)

            # 2. Update Role-specific profile & Institutional Directory
            effective_role = (role_name or current_role_name or '').upper()

            if effective_role == 'STUDENT':
                # Update student_profiles if exists
                cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (target_user_id,))
                sp_row = cursor.fetchone()
                if sp_row:
                    sp_updates = []
                    sp_params = []
                    if faculty:
                        sp_updates.append("faculty = %s")
                        sp_params.append(faculty.strip())
                    if program:
                        sp_updates.append("program = %s")
                        sp_params.append(program.strip())
                    if year_of_study is not None:
                        try:
                            sp_updates.append("year_of_study = %s")
                            sp_params.append(int(year_of_study))
                        except (ValueError, TypeError):
                            pass
                    if sp_updates:
                        sp_params.append(target_user_id)
                        cursor.execute(f"UPDATE student_profiles SET {', '.join(sp_updates)} WHERE user_id = %s", sp_params)

                # Synchronize institutional_directory
                idir_updates = []
                idir_params = []
                if full_name:
                    idir_updates.append("full_name = %s")
                    idir_params.append(full_name.strip())
                if faculty:
                    idir_updates.append("faculty = %s")
                    idir_params.append(faculty.strip())
                if program:
                    idir_updates.append("program = %s")
                    idir_params.append(program.strip())
                if year_of_study is not None:
                    try:
                        idir_updates.append("year_of_study = %s")
                        idir_params.append(int(year_of_study))
                    except (ValueError, TypeError):
                        pass
                if campus:
                    idir_updates.append("campus = %s")
                    idir_params.append(campus.strip())
                if idir_updates:
                    idir_params.extend([target_user_id, target_user['email']])
                    cursor.execute(
                        f"UPDATE institutional_directory SET {', '.join(idir_updates)} WHERE user_id = %s OR email = %s",
                        idir_params
                    )

            elif effective_role == 'LECTURER':
                # Update lecturer_profiles if exists
                cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (target_user_id,))
                lp_row = cursor.fetchone()
                if lp_row:
                    lp_updates = []
                    lp_params = []
                    if academic_title:
                        lp_updates.append("title = %s")
                        lp_params.append(academic_title.strip())
                    if department:
                        lp_updates.append("department = %s")
                        lp_params.append(department.strip())
                    if office_location is not None:
                        lp_updates.append("office_location = %s")
                        lp_params.append(office_location.strip())
                    if lp_updates:
                        lp_params.append(target_user_id)
                        cursor.execute(f"UPDATE lecturer_profiles SET {', '.join(lp_updates)} WHERE user_id = %s", lp_params)

                # Synchronize institutional_directory
                idir_updates = []
                idir_params = []
                if full_name:
                    idir_updates.append("full_name = %s")
                    idir_params.append(full_name.strip())
                if academic_title:
                    idir_updates.append("academic_title = %s")
                    idir_params.append(academic_title.strip())
                if department:
                    idir_updates.append("department = %s")
                    idir_params.append(department.strip())
                if faculty:
                    idir_updates.append("faculty = %s")
                    idir_params.append(faculty.strip())
                if campus:
                    idir_updates.append("campus = %s")
                    idir_params.append(campus.strip())
                if idir_updates:
                    idir_params.extend([target_user_id, target_user['email']])
                    cursor.execute(
                        f"UPDATE institutional_directory SET {', '.join(idir_updates)} WHERE user_id = %s OR email = %s",
                        idir_params
                    )

            elif effective_role == 'ADMIN':
                idir_updates = []
                idir_params = []
                if full_name:
                    idir_updates.append("full_name = %s")
                    idir_params.append(full_name.strip())
                if department:
                    idir_updates.append("department = %s")
                    idir_params.append(department.strip())
                if idir_updates:
                    idir_params.extend([target_user_id, target_user['email']])
                    cursor.execute(
                        f"UPDATE institutional_directory SET {', '.join(idir_updates)} WHERE user_id = %s OR email = %s",
                        idir_params
                    )

            # Security audit trail logging
            actor_id = getattr(g, 'current_user', {}).get('id', 'SYSTEM')
            actor_email = getattr(g, 'current_user', {}).get('email', 'SYSTEM')
            audit_logger.info(
                f"[SECURITY AUDIT] User updated: target_id={target_user_id}, target_email={target_user['email']}, "
                f"role={effective_role}, actor_id={actor_id}, actor_email={actor_email}"
            )

            if current_role_name == 'ADMIN' or (role_name and role_name.upper() == 'ADMIN'):
                cursor.execute("""
                    SELECT u.id FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE' AND u.id != %s
                """, (target_user_id,))
                for adm in cursor.fetchall():
                    create_notification(
                        user_id=adm['id'],
                        title="Security Alert: Admin Profile/Role Updated",
                        body=f"Administrator account '{target_user['full_name']}' was updated by {actor_email}.",
                        notif_type="SYSTEM"
                    )

            # Query the updated user record with academic joins to return in response
            cursor.execute("""
                SELECT u.id, u.email, u.full_name, u.phone_number, u.status, u.created_at,
                       r.name AS role_name,
                       COALESCE(sp.student_id_number, idir.institutional_id) AS student_id,
                       COALESCE(sp.faculty, idir.faculty) AS faculty,
                       COALESCE(sp.program, idir.program) AS program,
                       COALESCE(sp.year_of_study, idir.year_of_study) AS year_of_study,
                       COALESCE(lp.staff_id_number, idir.institutional_id) AS staff_id,
                       COALESCE(lp.title, idir.academic_title) AS academic_title,
                       COALESCE(lp.department, idir.department) AS department,
                       lp.office_location,
                       idir.campus
                FROM users u
                JOIN roles r ON u.role_id = r.id
                LEFT JOIN student_profiles sp ON u.id = sp.user_id
                LEFT JOIN lecturer_profiles lp ON u.id = lp.user_id
                LEFT JOIN institutional_directory idir ON (u.id = idir.user_id OR (u.email = idir.email AND idir.user_id IS NULL))
                WHERE u.id = %s
            """, (target_user_id,))
            updated_user = cursor.fetchone()
            if updated_user and updated_user.get('created_at'):
                updated_user['created_at'] = str(updated_user['created_at'])

            # Publish SSE real-time event to Admin Dashboard
            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={
                    "full_name": full_name or target_user['full_name'],
                    "role": role_name or current_role_name,
                    "status": status or current_status,
                    "user": updated_user
                }
            )

            return success_response(data={"user": updated_user}, message=f"User {target_user_id} updated successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)


@profile_bp.route('/admin/users/<int:target_user_id>', methods=['DELETE'])
@require_roles('ADMIN')
def admin_delete_user(target_user_id):
    """
    Admin deletes a user account with last-admin safety checks and audit trail.
    """
    current_admin_id = g.current_user['id']
    if target_user_id == current_admin_id:
        return error_response("You cannot delete your own admin account", "FORBIDDEN", 403)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"User {target_user_id} deleted (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT u.id, u.email, u.full_name, u.status, r.name AS role_name
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.id = %s
            """, (target_user_id,))
            target_user = cursor.fetchone()
            if not target_user:
                return error_response("User not found", "NOT_FOUND", 404)

            # Safety check: prevent deleting the last active Administrator
            if target_user.get('role_name') == 'ADMIN' and target_user.get('status') == 'ACTIVE':
                cursor.execute("""
                    SELECT COUNT(*) AS count
                    FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE' AND u.id != %s
                """, (target_user_id,))
                active_admins_left = cursor.fetchone()['count']
                if active_admins_left == 0:
                    return error_response(
                        "Cannot delete the last active Administrator account. At least one active Administrator must remain.",
                        "LAST_ADMIN_PROTECTED",
                        400
                    )

            # Reset linked institutional directory status so record reverts to ELIGIBLE
            cursor.execute("""
                UPDATE institutional_directory
                SET user_id = NULL, status = 'ELIGIBLE'
                WHERE user_id = %s
            """, (target_user_id,))

            cursor.execute("DELETE FROM users WHERE id = %s", (target_user_id,))

            actor_id = getattr(g, 'current_user', {}).get('id', 'SYSTEM')
            actor_email = getattr(g, 'current_user', {}).get('email', 'SYSTEM')
            audit_logger.info(
                f"[SECURITY AUDIT] User deleted: target_id={target_user_id}, target_email={target_user['email']}, "
                f"role={target_user['role_name']}, actor_id={actor_id}, actor_email={actor_email}"
            )

            if target_user.get('role_name') == 'ADMIN':
                cursor.execute("""
                    SELECT u.id FROM users u
                    JOIN roles r ON u.role_id = r.id
                    WHERE r.name = 'ADMIN' AND u.status = 'ACTIVE' AND u.id != %s
                """, (target_user_id,))
                for adm in cursor.fetchall():
                    create_notification(
                        user_id=adm['id'],
                        title="Security Alert: Admin Account Deleted",
                        body=f"Administrator account '{target_user['full_name']}' was deleted by {actor_email}.",
                        notif_type="SYSTEM"
                    )

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="user.updated",
                section="users",
                entity_id=target_user_id,
                data={"action": "deleted"}
            )

            return success_response(message="User account deleted successfully")
    except Exception as e:
        return error_response(f"Database error: {e!s}", "SERVER_ERROR", 500)

