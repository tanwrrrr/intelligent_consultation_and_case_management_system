from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.sse_service import sse_manager
from app.services.notification_service import create_notification, notify_admins

case_bp = Blueprint('cases', __name__, url_prefix='/api/cases')


# ---------------------------------------------------------------------------
# MOCK DATA (dev mode — no DB connection)
# ---------------------------------------------------------------------------
MOCK_CASES = [
    {
        "id": 1,
        "case_number": "CASE-2026-0001",
        "title": "FYP Research Methodology Support",
        "description": "Student requires ongoing support in research methodology selection, literature review strategy, and data collection design for FYP.",
        "status": "IN_PROGRESS",
        "priority": "HIGH",
        "category_name": "Final Year Project (FYP) Mentorship",
        "student_name": "John Doe",
        "student_id_number": "STU-2023-0101",
        "lecturer_name": "Dr. Sarah Tan",
        "progress_percentage": 45,
        "resolution_summary": None,
        "initial_consultation_id": 101,
        "created_at": "2026-08-10T10:00:00",
        "updated_at": "2026-08-13T15:30:00"
    },
    {
        "id": 2,
        "case_number": "CASE-2026-0002",
        "title": "Flutter State Management Architecture Review",
        "description": "Student needs structured guidance on choosing and implementing proper state management for a production-level Flutter mobile application.",
        "status": "OPEN",
        "priority": "MEDIUM",
        "category_name": "Programming & Software Engineering",
        "student_name": "John Doe",
        "student_id_number": "STU-2023-0101",
        "lecturer_name": "Dr. Sarah Tan",
        "progress_percentage": 10,
        "resolution_summary": None,
        "initial_consultation_id": None,
        "created_at": "2026-08-14T09:00:00",
        "updated_at": "2026-08-14T09:00:00"
    }
]

MOCK_FOLLOWUPS = [
    {
        "id": 1,
        "case_id": 1,
        "title": "Initial Consultation & Problem Scoping",
        "notes": "Reviewed the student's research topic. Identified gaps in the methodology. Student to read quantitative vs qualitative research frameworks and return with a proposed methodology.",
        "action_items": "1. Read Creswell (2014) Chapter 3\n2. Draft initial research design\n3. Identify 5 primary data sources",
        "progress_percentage": 20,
        "lecturer_name": "Dr. Sarah Tan",
        "consultation_id": 101,
        "created_at": "2026-08-10T11:30:00"
    },
    {
        "id": 2,
        "case_id": 1,
        "title": "Literature Review Strategy Review",
        "notes": "Student presented draft literature review. Structure is reasonable but lacks critical analysis. Sources are mostly textbooks — needs more peer-reviewed journal articles. Discussed Scopus and Google Scholar search strategies.",
        "action_items": "1. Add 10 peer-reviewed journal sources (post 2020)\n2. Rewrite Section 2.3 with critical analysis\n3. Use PRISMA framework for systematic review",
        "progress_percentage": 45,
        "lecturer_name": "Dr. Sarah Tan",
        "consultation_id": None,
        "created_at": "2026-08-13T15:30:00"
    }
]


# ---------------------------------------------------------------------------
# LECTURER: CREATE CASE
# ---------------------------------------------------------------------------
@case_bp.route('', methods=['POST'])
@require_roles('LECTURER')
def create_case():
    """
    Lecturer creates a multi-session consultation case for a student.
    Optionally linked to an initial consultation record.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    title = (data.get('title') or '').strip()
    description = (data.get('description') or '').strip()
    student_profile_id = data.get('student_profile_id')
    category_id = data.get('category_id')
    initial_consultation_id = data.get('initial_consultation_id')
    priority = (data.get('priority') or 'MEDIUM').upper()

    if not title or not description or not student_profile_id:
        return error_response(
            "Missing required fields: title, description, student_profile_id",
            "VALIDATION_ERROR", 400
        )

    if priority not in ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL'):
        priority = 'MEDIUM'

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_case = {
            "id": 999,
            "case_number": "CAS00001",
            "title": title,
            "description": description,
            "status": "OPEN",
            "priority": priority,
            "student_profile_id": student_profile_id,
            "progress_percentage": 0
        }
        return success_response(data={"case": mock_case}, message="Case created (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            # Validate that the student exists and has a profile
            cursor.execute("SELECT id FROM student_profiles WHERE id = %s", (student_profile_id,))
            sp = cursor.fetchone()
            if not sp:
                return error_response("Student profile not found", "NOT_FOUND", 404)

            # Validate optional initial consultation belongs to this lecturer
            if initial_consultation_id:
                cursor.execute(
                    "SELECT id FROM consultations WHERE id = %s AND lecturer_profile_id = %s",
                    (initial_consultation_id, lp['id'])
                )
                if not cursor.fetchone():
                    return error_response("Initial consultation not found or not owned by you", "FORBIDDEN", 403)

            # Generate case number in sequential CAS00001 format (MAX(id)+1 prevents collision after deletions)
            cursor.execute("SELECT COALESCE(MAX(id), 0) AS max_id FROM consultation_cases")
            row = cursor.fetchone()
            seq = (row['max_id'] if row else 0) + 1
            case_number = f"CAS{seq:05d}"

            cursor.execute("""
                INSERT INTO consultation_cases (
                    case_number, lecturer_profile_id, student_profile_id,
                    initial_consultation_id, title, description, status, priority
                ) VALUES (%s, %s, %s, %s, %s, %s, 'IN_PROGRESS', %s)
            """, (
                case_number, lp['id'], student_profile_id,
                initial_consultation_id, title, description, priority
            ))
            case_id = cursor.lastrowid

            # Notify student (in-app + FCM push)
            cursor.execute("SELECT user_id FROM student_profiles WHERE id = %s", (student_profile_id,))
            stu_row = cursor.fetchone()
            if stu_row:
                create_notification(
                    user_id=stu_row['user_id'],
                    title="New Consultation Case Opened",
                    body=f"Your consultation case '{title}' has been opened and is now in progress.",
                    notif_type="CASE",
                    reference_id=case_id,
                    reference_type="case"
                )

            # Notify Administrators of new case
            notify_admins(
                title="New Consultation Case",
                body=f"Lecturer {g.current_user.get('full_name')} opened Case {case_number}: '{title}'.",
                notif_type="CASE",
                reference_id=case_id,
                reference_type="case"
            )

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="case.created",
                section="cases",
                entity_id=case_id,
                data={
                    "case_number": case_number,
                    "title": title,
                    "status": "IN_PROGRESS"
                }
            )

            return success_response(
                data={"id": case_id, "case_number": case_number, "status": "IN_PROGRESS"},
                message=f"Consultation case {case_number} created successfully.",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# LIST CASES (Role-based)
# ---------------------------------------------------------------------------
@case_bp.route('', methods=['GET'])
@token_required
def list_cases():
    """
    LECTURER: returns all cases they manage.
    STUDENT: returns only their own cases.
    """
    user_id = g.current_user['id']
    role_name = g.current_user['role_name']
    status_filter = request.args.get('status')
    priority_filter = request.args.get('priority')

    db_connected, _ = check_db_connection()
    if not db_connected:
        filtered = MOCK_CASES if not status_filter else [c for c in MOCK_CASES if c['status'] == status_filter.upper()]
        return success_response(data={"cases": filtered}, message="Cases retrieved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            if role_name == 'LECTURER':
                cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
                lp = cursor.fetchone()
                if not lp:
                    return error_response("Lecturer profile not found", "NOT_FOUND", 404)

                query = """
                    SELECT cc.id, cc.case_number, cc.title, cc.description, cc.status,
                           COALESCE(cc.priority, 'MEDIUM') AS priority,
                           CASE WHEN cc.status IN ('RESOLVED', 'CLOSED') THEN 100 ELSE COALESCE((SELECT progress_percentage FROM case_followups WHERE case_id = cc.id ORDER BY id DESC LIMIT 1), 0) END AS progress_percentage,
                           cc.resolution_summary, cc.initial_consultation_id,
                           cc.created_at, cc.updated_at,
                           u_stu.full_name AS student_name,
                           sp.user_id AS student_user_id,
                           lp.user_id AS lecturer_user_id,
                           sp.student_id_number,
                           sp.program, sp.faculty
                    FROM consultation_cases cc
                    JOIN student_profiles sp ON cc.student_profile_id = sp.id
                    JOIN users u_stu ON sp.user_id = u_stu.id
                    JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                    WHERE cc.lecturer_profile_id = %s
                """
                params = [lp['id']]

            else:  # STUDENT
                cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (user_id,))
                sp = cursor.fetchone()
                if not sp:
                    return error_response("Student profile not found", "NOT_FOUND", 404)

                query = """
                    SELECT cc.id, cc.case_number, cc.title, cc.description, cc.status,
                           COALESCE(cc.priority, 'MEDIUM') AS priority,
                           CASE WHEN cc.status IN ('RESOLVED', 'CLOSED') THEN 100 ELSE COALESCE((SELECT progress_percentage FROM case_followups WHERE case_id = cc.id ORDER BY id DESC LIMIT 1), 0) END AS progress_percentage,
                           cc.resolution_summary, cc.initial_consultation_id,
                           cc.created_at, cc.updated_at,
                           u_lec.full_name AS lecturer_name,
                           sp.user_id AS student_user_id,
                           lp.user_id AS lecturer_user_id,
                           lp.title AS lecturer_title,
                           lp.department
                    FROM consultation_cases cc
                    JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                    JOIN users u_lec ON lp.user_id = u_lec.id
                    JOIN student_profiles sp ON cc.student_profile_id = sp.id
                    WHERE cc.student_profile_id = %s
                """
                params = [sp['id']]

            if status_filter:
                norm_filter = status_filter.upper()
                if norm_filter in ('IN_PROGRESS', 'OPEN'):
                    query += " AND cc.status IN ('IN_PROGRESS', 'OPEN')"
                else:
                    query += " AND cc.status = %s"
                    params.append(norm_filter)
            if priority_filter:
                query += " AND cc.priority = %s"
                params.append(priority_filter.upper())

            query += " ORDER BY cc.updated_at DESC"
            cursor.execute(query, params)
            cases = cursor.fetchall()

            # Append follow-up count to each case and normalize legacy OPEN status to IN_PROGRESS
            for case in cases:
                if case.get('status') == 'OPEN':
                    case['status'] = 'IN_PROGRESS'
                cursor.execute(
                    "SELECT COUNT(*) AS cnt FROM case_followups WHERE case_id = %s",
                    (case['id'],)
                )
                fc = cursor.fetchone()
                case['followup_count'] = fc['cnt'] if fc else 0

            return success_response(data={"cases": cases}, message="Cases retrieved successfully")

    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# GET SINGLE CASE + FOLLOW-UP TIMELINE
# ---------------------------------------------------------------------------
@case_bp.route('/<int:case_id>', methods=['GET'])
@token_required
def get_case_detail(case_id):
    """
    Returns full case details with complete follow-up timeline.
    Both Lecturer and Student can view; access is validated.
    """
    user_id = g.current_user['id']
    role_name = g.current_user['role_name']

    db_connected, _ = check_db_connection()
    if not db_connected:
        case = next((c for c in MOCK_CASES if c['id'] == case_id), None)
        if not case:
            return error_response("Case not found", "NOT_FOUND", 404)
        followups = [f for f in MOCK_FOLLOWUPS if f['case_id'] == case_id]
        return success_response(data={"case": case, "followups": followups}, message="Case detail retrieved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT cc.id, cc.case_number, cc.title, cc.description, cc.status,
                       COALESCE(cc.priority, 'MEDIUM') AS priority,
                       CASE WHEN cc.status IN ('RESOLVED', 'CLOSED') THEN 100 ELSE COALESCE((SELECT progress_percentage FROM case_followups WHERE case_id = cc.id ORDER BY id DESC LIMIT 1), 0) END AS progress_percentage,
                       cc.resolution_summary, cc.initial_consultation_id,
                       cc.created_at, cc.updated_at,
                       sp.id AS student_profile_id,
                       sp.user_id AS student_user_id,
                       sp.student_id_number, sp.program, sp.faculty,
                       u_stu.full_name AS student_name, u_stu.email AS student_email,
                       lp.id AS lecturer_profile_id,
                       lp.user_id AS lecturer_user_id,
                       lp.title AS lecturer_title, lp.department,
                       u_lec.full_name AS lecturer_name, u_lec.email AS lecturer_email
                FROM consultation_cases cc
                JOIN student_profiles sp ON cc.student_profile_id = sp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                JOIN users u_lec ON lp.user_id = u_lec.id
                WHERE cc.id = %s
            """, (case_id,))
            case = cursor.fetchone()
            if not case:
                return error_response("Case not found", "NOT_FOUND", 404)
            if case.get('status') == 'OPEN':
                case['status'] = 'IN_PROGRESS'

            # Authorization check
            if role_name == 'LECTURER':
                cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
                lp = cursor.fetchone()
                if not lp or lp['id'] != case['lecturer_profile_id']:
                    return error_response("Unauthorized to view this case", "FORBIDDEN", 403)
            elif role_name == 'STUDENT':
                cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (user_id,))
                sp = cursor.fetchone()
                if not sp or sp['id'] != case['student_profile_id']:
                    return error_response("Unauthorized to view this case", "FORBIDDEN", 403)

            # Follow-up timeline
            cursor.execute("""
                SELECT cf.id, cf.case_id, cf.title, cf.notes, cf.action_items,
                       cf.progress_percentage, cf.created_at, cf.consultation_id,
                       u.full_name AS lecturer_name
                FROM case_followups cf
                JOIN lecturer_profiles lp ON cf.lecturer_profile_id = lp.id
                JOIN users u ON lp.user_id = u.id
                WHERE cf.case_id = %s
                ORDER BY cf.created_at ASC
            """, (case_id,))
            followups = cursor.fetchall()

            # Mark unread CASE notifications for this case as read for the viewing user
            cursor.execute("""
                UPDATE notifications
                SET is_read = TRUE
                WHERE user_id = %s AND type = 'CASE' AND reference_id = %s AND is_read = FALSE
            """, (user_id, case_id))

            return success_response(
                data={"case": case, "followups": followups},
                message="Case detail retrieved successfully"
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# LECTURER: UPDATE CASE STATUS / RESOLUTION SUMMARY
# ---------------------------------------------------------------------------
@case_bp.route('/<int:case_id>/status', methods=['PUT'])
@require_roles('LECTURER')
def update_case_status(case_id):
    """
    Lecturer updates case status and optionally adds a resolution summary.
    Valid transitions: OPEN → IN_PROGRESS → RESOLVED → CLOSED
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}
    new_status = (data.get('status') or '').upper()
    if new_status == 'OPEN':
        new_status = 'IN_PROGRESS'
    resolution_summary = (data.get('resolution_summary') or '').strip() or None
    progress_percentage = data.get('progress_percentage')

    valid_statuses = ('IN_PROGRESS', 'RESOLVED', 'CLOSED')
    if new_status not in valid_statuses:
        return error_response(
            f"Invalid status. Must be one of: {', '.join(valid_statuses)}",
            "VALIDATION_ERROR", 400
        )

    db_connected, _ = check_db_connection()
    if not db_connected:
        if new_status in ('RESOLVED', 'CLOSED') and not resolution_summary:
            return error_response(
                "A resolution summary is required when resolving or closing a case.",
                "VALIDATION_ERROR", 400
            )
        return success_response(message=f"Case status updated to {new_status} (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            # Fetch the case with student user_id for notification
            cursor.execute("""
                SELECT cc.id, cc.case_number, cc.title, cc.status, cc.resolution_summary, sp.user_id AS student_user_id
                FROM consultation_cases cc
                JOIN student_profiles sp ON cc.student_profile_id = sp.id
                WHERE cc.id = %s AND cc.lecturer_profile_id = %s
            """, (case_id, lp['id']))
            case = cursor.fetchone()
            if not case:
                return error_response("Case not found or unauthorized", "NOT_FOUND", 404)

            if new_status in ('RESOLVED', 'CLOSED') and not resolution_summary and not (case.get('resolution_summary') or '').strip():
                return error_response(
                    "A resolution summary is required when resolving or closing a case.",
                    "VALIDATION_ERROR", 400
                )

            current_status = case['status']

            # Prevent unauthorized edits to finalized cases
            if current_status == 'CLOSED' and new_status != 'CLOSED':
                return error_response("Finalized (CLOSED) cases cannot be modified.", "INVALID_STATE", 400)

            # Valid transitions check
            allowed_transitions = {
                'OPEN': ('IN_PROGRESS', 'RESOLVED', 'CLOSED'),
                'IN_PROGRESS': ('IN_PROGRESS', 'RESOLVED', 'CLOSED'),
                'RESOLVED': ('CLOSED', 'IN_PROGRESS', 'RESOLVED'),
                'CLOSED': ('CLOSED',)
            }
            if current_status != new_status and new_status not in allowed_transitions.get(current_status, ()):
                return error_response(
                    f"Invalid status transition from {current_status} to {new_status}.",
                    "INVALID_TRANSITION",
                    400
                )

            # Update case
            updates = ["status = %s"]
            params = [new_status]

            if resolution_summary:
                updates.append("resolution_summary = %s")
                params.append(resolution_summary)

            params.append(case_id)
            cursor.execute(
                f"UPDATE consultation_cases SET {', '.join(updates)} WHERE id = %s",
                params
            )

            # Persist progress_percentage if provided or forced by RESOLVED/CLOSED
            pct = None
            if new_status in ('RESOLVED', 'CLOSED'):
                pct = 100
            elif progress_percentage is not None:
                try:
                    pct = max(0, min(100, int(progress_percentage)))
                except (ValueError, TypeError):
                    pct = None

            if pct is not None:
                cursor.execute(
                    "SELECT id FROM case_followups WHERE case_id = %s ORDER BY id DESC LIMIT 1",
                    (case_id,)
                )
                latest_fu = cursor.fetchone()
                if latest_fu:
                    cursor.execute(
                        "UPDATE case_followups SET progress_percentage = %s WHERE id = %s",
                        (pct, latest_fu['id'])
                    )
                else:
                    note_text = resolution_summary or f"Case status updated to {new_status.replace('_', ' ')} ({pct}%)."
                    cursor.execute(
                        """
                        INSERT INTO case_followups
                            (case_id, lecturer_profile_id, title, notes, progress_percentage)
                        VALUES (%s, %s, %s, %s, %s)
                        """,
                        (case_id, lp['id'], "Case Progress Update", note_text, pct)
                    )

            # Notify student of status change (in-app + FCM push)
            status_label = new_status.replace('_', ' ').title()
            create_notification(
                user_id=case['student_user_id'],
                title=f"Case Status Updated: {status_label}",
                body=f"Your consultation case '{case['title']}' is now {status_label}"
                + (f" ({pct}%)." if pct is not None else ".")
                + (f" Resolution: {resolution_summary}" if resolution_summary else ""),
                notif_type="CASE",
                reference_id=case_id,
                reference_type="case"
            )

            # Notify Administrators of case status update
            notify_admins(
                title="Case Status Updated",
                body=f"Case {case['case_number']} ('{case['title']}') was updated to {new_status}." + (f" Resolution: {resolution_summary}" if resolution_summary else ""),
                notif_type="CASE",
                reference_id=case_id,
                reference_type="case"
            )

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="case.updated",
                section="cases",
                entity_id=case_id,
                data={
                    "status": new_status,
                    "title": case.get('title'),
                    "resolution_summary": resolution_summary
                }
            )

            return success_response(message=f"Case status updated to {new_status} successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# LECTURER: ADD FOLLOW-UP RECORD
# ---------------------------------------------------------------------------
@case_bp.route('/<int:case_id>/followups', methods=['POST'])
@require_roles('LECTURER')
def add_followup(case_id):
    """
    Lecturer adds a follow-up record to a case — progress notes, action items, progress%.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    title = (data.get('title') or '').strip()
    notes = (data.get('notes') or '').strip()
    action_items = (data.get('action_items') or '').strip()
    progress_percentage = data.get('progress_percentage', 0)
    consultation_id = data.get('consultation_id')

    if not title or not notes:
        return error_response("Missing required fields: title, notes", "VALIDATION_ERROR", 400)

    try:
        pct = max(0, min(100, int(progress_percentage)))
    except (ValueError, TypeError):
        return error_response("Progress percentage must be an integer between 0 and 100", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_followup = {
            "id": 999,
            "case_id": case_id,
            "title": title,
            "notes": notes,
            "action_items": action_items,
            "progress_percentage": pct,
            "created_at": "2026-08-15T00:00:00"
        }
        return success_response(data={"followup": mock_followup}, message="Follow-up added (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            # Validate the case belongs to this lecturer
            cursor.execute("""
                SELECT cc.id, cc.title, cc.status, sp.user_id AS student_user_id
                FROM consultation_cases cc
                JOIN student_profiles sp ON cc.student_profile_id = sp.id
                WHERE cc.id = %s AND cc.lecturer_profile_id = %s
            """, (case_id, lp['id']))
            case = cursor.fetchone()
            if not case:
                return error_response("Case not found or unauthorized", "NOT_FOUND", 404)

            if case.get('status') in ('CLOSED', 'RESOLVED'):
                return error_response(
                    f"Cannot add follow-up records to a finalized ({case.get('status')}) case.",
                    "INVALID_STATE",
                    400
                )

            # Validate optional consultation_id
            if consultation_id:
                cursor.execute(
                    "SELECT id FROM consultations WHERE id = %s AND lecturer_profile_id = %s",
                    (consultation_id, lp['id'])
                )
                if not cursor.fetchone():
                    consultation_id = None

            # Insert follow-up
            cursor.execute("""
                INSERT INTO case_followups
                    (case_id, consultation_id, lecturer_profile_id, title, notes, action_items, progress_percentage)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
            """, (case_id, consultation_id, lp['id'], title, notes, action_items or None, pct))
            followup_id = cursor.lastrowid

            # Set status to IN_PROGRESS if it was OPEN
            cursor.execute("""
                UPDATE consultation_cases
                SET status = CASE WHEN status = 'OPEN' THEN 'IN_PROGRESS' ELSE status END
                WHERE id = %s
            """, (case_id,))

            # Notify student (in-app + FCM push)
            create_notification(
                user_id=case['student_user_id'],
                title="Case Follow-up Added",
                body=f"Your lecturer added a new follow-up to case '{case['title']}': {title}.",
                notif_type="CASE",
                reference_id=case_id,
                reference_type="case"
            )

            notify_admins(
                title="Case Follow-up Added",
                body=f"{g.current_user.get('full_name', 'Lecturer')} added follow-up '{title}' ({pct}%) to case '{case['title']}'.",
                notif_type="CASE",
                reference_id=case_id,
                reference_type="case"
            )

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="case.followup_added",
                section="cases",
                entity_id=case_id,
                data={
                    "followup_id": followup_id,
                    "title": title,
                    "progress_percentage": pct
                }
            )

            return success_response(
                data={"id": followup_id, "progress_percentage": pct},
                message="Follow-up record added successfully.",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# GET FOLLOW-UP TIMELINE FOR A CASE
# ---------------------------------------------------------------------------
@case_bp.route('/<int:case_id>/followups', methods=['GET'])
@token_required
def get_followups(case_id):
    """
    Returns all follow-up records for a case in chronological order.
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        followups = [f for f in MOCK_FOLLOWUPS if f['case_id'] == case_id]
        return success_response(data={"followups": followups}, message="Follow-ups retrieved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT cf.id, cf.case_id, cf.title, cf.notes, cf.action_items,
                       cf.progress_percentage, cf.created_at, cf.consultation_id,
                       u.full_name AS lecturer_name
                FROM case_followups cf
                JOIN lecturer_profiles lp ON cf.lecturer_profile_id = lp.id
                JOIN users u ON lp.user_id = u.id
                WHERE cf.case_id = %s
                ORDER BY cf.created_at ASC
            """, (case_id,))
            followups = cursor.fetchall()
            return success_response(data={"followups": followups}, message="Follow-ups retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# LECTURER: LIST STUDENTS THEY HAVE CONSULTED (for case creation)
# ---------------------------------------------------------------------------
@case_bp.route('/students', methods=['GET'])
@require_roles('LECTURER')
def get_consultable_students():
    """
    Returns students who have had at least one consultation with this lecturer.
    Used as the student picker when creating a new case.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()

    if not db_connected:
        mock_students = [
            {"student_profile_id": 1, "student_name": "John Doe", "student_id_number": "STU-2023-0101", "program": "BSc Computer Science", "faculty": "Faculty of Computing"},
            {"student_profile_id": 2, "student_name": "Jane Smith", "student_id_number": "STU-2023-0102", "program": "BSc Information Systems", "faculty": "Faculty of Computing"},
        ]
        return success_response(data={"students": mock_students}, message="Consultable students (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            cursor.execute("""
                SELECT sp.id AS student_profile_id, u.full_name AS student_name,
                       sp.student_id_number, sp.program, sp.faculty,
                       CASE WHEN EXISTS (
                           SELECT 1 FROM consultations c 
                           WHERE c.student_profile_id = sp.id AND c.lecturer_profile_id = %s
                       ) THEN 1 ELSE 0 END AS has_prior_consultation
                FROM student_profiles sp
                JOIN users u ON sp.user_id = u.id
                WHERE u.status = 'ACTIVE'
                ORDER BY has_prior_consultation DESC, u.full_name ASC
            """, (lp['id'],))
            students = cursor.fetchall()
            return success_response(data={"students": students}, message="Consultable students retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# ADMIN: LIST ALL CASES SYSTEM-WIDE
# ---------------------------------------------------------------------------
@case_bp.route('/admin/all', methods=['GET'])
@require_roles('ADMIN')
def admin_list_all_cases():
    """
    Admin endpoint to view and monitor all consultation cases across all faculties.
    """
    status_filter = request.args.get('status')
    priority_filter = request.args.get('priority')
    search = request.args.get('search', '').strip()

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"cases": [], "total": 0}, message="Cases retrieved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            query = """
                SELECT cc.id, cc.case_number, cc.title, cc.description, cc.status,
                       COALESCE(cc.priority, 'MEDIUM') AS priority,
                       CASE WHEN cc.status IN ('RESOLVED', 'CLOSED') THEN 100 ELSE COALESCE((SELECT progress_percentage FROM case_followups WHERE case_id = cc.id ORDER BY id DESC LIMIT 1), 0) END AS progress_percentage,
                       cc.resolution_summary, cc.initial_consultation_id,
                       cc.created_at, cc.updated_at,
                       u_stu.full_name AS student_name, sp.student_id_number, sp.program, sp.faculty,
                       u_lec.full_name AS lecturer_name, lp.title AS lecturer_title, lp.department
                FROM consultation_cases cc
                JOIN student_profiles sp ON cc.student_profile_id = sp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                JOIN users u_lec ON lp.user_id = u_lec.id
                WHERE 1=1
            """
            params = []

            if status_filter:
                norm_filter = status_filter.upper()
                if norm_filter in ('IN_PROGRESS', 'OPEN'):
                    query += " AND cc.status IN ('IN_PROGRESS', 'OPEN')"
                else:
                    query += " AND cc.status = %s"
                    params.append(norm_filter)
            if priority_filter:
                query += " AND cc.priority = %s"
                params.append(priority_filter.upper())
            if search:
                query += " AND (cc.title LIKE %s OR cc.case_number LIKE %s OR u_stu.full_name LIKE %s OR u_lec.full_name LIKE %s)"
                params.extend([f"%{search}%", f"%{search}%", f"%{search}%", f"%{search}%"])

            query += " ORDER BY cc.updated_at DESC"
            cursor.execute(query, params)
            cases = cursor.fetchall()

            for case in cases:
                if case.get('status') == 'OPEN':
                    case['status'] = 'IN_PROGRESS'
                cursor.execute(
                    "SELECT COUNT(*) AS cnt FROM case_followups WHERE case_id = %s",
                    (case['id'],)
                )
                fc = cursor.fetchone()
                case['followup_count'] = fc['cnt'] if fc else 0

            return success_response(data={"cases": cases, "total": len(cases)}, message="All cases retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

