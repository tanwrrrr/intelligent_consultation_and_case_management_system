from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.sse_service import sse_manager

waiting_list_bp = Blueprint('waiting_list', __name__, url_prefix='/api/waiting-list')

# ---------------------------------------------------------------------------
# MOCK DATA (dev fallback)
# ---------------------------------------------------------------------------
MOCK_WAITING_LIST = [
    {
        "id": 1,
        "student_profile_id": 1,
        "lecturer_profile_id": 1,
        "lecturer_name": "Dr. Sarah Tan",
        "lecturer_title": "Dr.",
        "department": "Department of Computer Science",
        "student_name": "John Doe",
        "student_id_number": "TP012345",
        "preferred_date": "2026-08-20",
        "preferred_time_start": "10:00:00",
        "preferred_time_end": "11:00:00",
        "category_name": "Programming",
        "reason": "Need urgent guidance for FYP Chapter 3 architecture before submission.",
        "status": "WAITING",
        "queue_position": 1,
        "created_at": "2026-08-15T10:00:00"
    }
]


# ---------------------------------------------------------------------------
# 1. JOIN WAITING LIST (Student Only)
# ---------------------------------------------------------------------------
@waiting_list_bp.route('/join', methods=['POST'])
@token_required
@require_roles('STUDENT')
def join_waiting_list():
    """
    Student joins the waiting list for a lecturer and date when slots are full.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    lecturer_profile_id = data.get('lecturer_profile_id')
    preferred_date = data.get('preferred_date')
    preferred_time_start = data.get('preferred_time_start')
    preferred_time_end = data.get('preferred_time_end')
    category_id = data.get('category_id')
    reason = (data.get('reason') or '').strip()

    if not lecturer_profile_id or not preferred_date or not preferred_time_start or not preferred_time_end or not reason:
        return error_response(
            "lecturer_profile_id, preferred_date, preferred_time_start, preferred_time_end, and reason are required",
            "VALIDATION_ERROR",
            400
        )

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(
            data={
                "id": 99,
                "student_profile_id": 1,
                "lecturer_profile_id": lecturer_profile_id,
                "preferred_date": preferred_date,
                "preferred_time_start": preferred_time_start,
                "preferred_time_end": preferred_time_end,
                "reason": reason,
                "status": "WAITING",
                "queue_position": 1
            },
            message="Successfully joined waiting list (dev mode)",
            status_code=201
        )

    try:
        with get_db_cursor(commit=True) as cursor:
            # 1. Get student_profile_id
            cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (user_id,))
            student_row = cursor.fetchone()
            if not student_row:
                return error_response("Student profile not found", "NOT_FOUND", 404)
            student_profile_id = student_row['id']

            # 2. Check if already waiting for same lecturer & date
            cursor.execute("""
                SELECT id FROM waiting_list
                WHERE student_profile_id = %s AND lecturer_profile_id = %s AND preferred_date = %s AND status = 'WAITING'
            """, (student_profile_id, lecturer_profile_id, preferred_date))
            if cursor.fetchone():
                return error_response("You already have an active waiting list request for this lecturer on this date", "CONFLICT", 409)

            # 3. Calculate queue position
            cursor.execute("""
                SELECT COALESCE(MAX(queue_position), 0) + 1 AS next_pos
                FROM waiting_list
                WHERE lecturer_profile_id = %s AND preferred_date = %s AND status = 'WAITING'
            """, (lecturer_profile_id, preferred_date))
            next_pos = cursor.fetchone()['next_pos']

            # 4. Insert waiting list record
            cursor.execute("""
                INSERT INTO waiting_list (
                    student_profile_id, lecturer_profile_id, preferred_date,
                    preferred_time_start, preferred_time_end, category_id, reason, status, queue_position
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, 'WAITING', %s)
            """, (student_profile_id, lecturer_profile_id, preferred_date, preferred_time_start, preferred_time_end, category_id, reason, next_pos))
            waitlist_id = cursor.lastrowid

            # 5. Notify lecturer of queue request
            cursor.execute("""
                SELECT lp.user_id, u.full_name
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                WHERE lp.id = %s
            """, (lecturer_profile_id,))
            lec_row = cursor.fetchone()

            if lec_row:
                cursor.execute("""
                    INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                    VALUES (%s, %s, %s, 'WAITING_LIST', %s, 'waiting_list')
                """, (
                    lec_row['user_id'],
                    "New Student on Waiting List",
                    f"{g.current_user['full_name']} joined waiting list (Position #{next_pos}) for {preferred_date}.",
                    waitlist_id
                ))

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="waiting_list.updated",
                section="waiting_list",
                entity_id=waitlist_id,
                data={
                    "status": "WAITING",
                    "queue_position": next_pos,
                    "preferred_date": str(preferred_date)
                }
            )

            return success_response(
                data={
                    "id": waitlist_id,
                    "student_profile_id": student_profile_id,
                    "lecturer_profile_id": lecturer_profile_id,
                    "preferred_date": preferred_date,
                    "preferred_time_start": preferred_time_start,
                    "preferred_time_end": preferred_time_end,
                    "status": "WAITING",
                    "queue_position": next_pos
                },
                message=f"Joined waiting list! You are position #{next_pos} in queue.",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 2. LIST WAITING LIST (Role Based)
# ---------------------------------------------------------------------------
@waiting_list_bp.route('', methods=['GET'])
@token_required
def list_waiting_list():
    """
    Lists waiting list entries. Students see their own; Lecturers see requests for their slots.
    """
    user_id = g.current_user['id']
    role = g.current_role or g.current_user.get('role_name')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"waiting_list": MOCK_WAITING_LIST}, message="Waiting list retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            if role == 'STUDENT':
                query = """
                    SELECT wl.id, wl.student_profile_id, wl.lecturer_profile_id,
                           wl.preferred_date, wl.preferred_time_start, wl.preferred_time_end,
                           wl.reason, wl.status, wl.queue_position, wl.created_at,
                           u_lec.full_name AS lecturer_name, lp.title AS lecturer_title, lp.department,
                           c.name AS category_name
                    FROM waiting_list wl
                    JOIN student_profiles sp ON wl.student_profile_id = sp.id
                    JOIN lecturer_profiles lp ON wl.lecturer_profile_id = lp.id
                    JOIN users u_lec ON lp.user_id = u_lec.id
                    LEFT JOIN categories c ON wl.category_id = c.id
                    WHERE sp.user_id = %s
                    ORDER BY wl.created_at DESC
                """
                params = (user_id,)
            elif role == 'LECTURER':
                query = """
                    SELECT wl.id, wl.student_profile_id, wl.lecturer_profile_id,
                           wl.preferred_date, wl.preferred_time_start, wl.preferred_time_end,
                           wl.reason, wl.status, wl.queue_position, wl.created_at,
                           u_stu.full_name AS student_name, sp.student_id_number, sp.program,
                           c.name AS category_name
                    FROM waiting_list wl
                    JOIN lecturer_profiles lp ON wl.lecturer_profile_id = lp.id
                    JOIN student_profiles sp ON wl.student_profile_id = sp.id
                    JOIN users u_stu ON sp.user_id = u_stu.id
                    LEFT JOIN categories c ON wl.category_id = c.id
                    WHERE lp.user_id = %s
                    ORDER BY wl.preferred_date ASC, wl.queue_position ASC
                """
                params = (user_id,)
            else: # ADMIN
                query = """
                    SELECT wl.id, wl.student_profile_id, wl.lecturer_profile_id,
                           wl.preferred_date, wl.preferred_time_start, wl.preferred_time_end,
                           wl.reason, wl.status, wl.queue_position, wl.created_at,
                           u_stu.full_name AS student_name, u_lec.full_name AS lecturer_name,
                           c.name AS category_name
                    FROM waiting_list wl
                    JOIN student_profiles sp ON wl.student_profile_id = sp.id
                    JOIN users u_stu ON sp.user_id = u_stu.id
                    JOIN lecturer_profiles lp ON wl.lecturer_profile_id = lp.id
                    JOIN users u_lec ON lp.user_id = u_lec.id
                    LEFT JOIN categories c ON wl.category_id = c.id
                    ORDER BY wl.created_at DESC
                """
                params = ()

            cursor.execute(query, params)
            entries = cursor.fetchall()
            return success_response(data={"waiting_list": entries}, message="Waiting list retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 3. CANCEL WAITING LIST (Student Only)
# ---------------------------------------------------------------------------
@waiting_list_bp.route('/<int:waitlist_id>/cancel', methods=['POST'])
@token_required
@require_roles('STUDENT')
def cancel_waiting_list(waitlist_id):
    """
    Student leaves/cancels their waiting list position.
    """
    user_id = g.current_user['id']

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Removed from waiting list (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # Verify ownership
            cursor.execute("""
                SELECT wl.id, wl.lecturer_profile_id, wl.preferred_date, wl.queue_position
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                WHERE wl.id = %s AND sp.user_id = %s AND wl.status = 'WAITING'
            """, (waitlist_id, user_id))
            item = cursor.fetchone()

            if not item:
                return error_response("Waiting list entry not found or already resolved", "NOT_FOUND", 404)

            # Update status to REMOVED
            cursor.execute("UPDATE waiting_list SET status = 'REMOVED' WHERE id = %s", (waitlist_id,))

            # Adjust subsequent queue positions
            cursor.execute("""
                UPDATE waiting_list
                SET queue_position = queue_position - 1
                WHERE lecturer_profile_id = %s
                  AND preferred_date = %s
                  AND status = 'WAITING'
                  AND queue_position > %s
            """, (item['lecturer_profile_id'], item['preferred_date'], item['queue_position']))

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="waiting_list.updated",
                section="waiting_list",
                entity_id=waitlist_id,
                data={"status": "REMOVED"}
            )

            return success_response(message="Removed from waiting list successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 4. ACCEPT OFFERED SLOT (Student Only)
# ---------------------------------------------------------------------------
@waiting_list_bp.route('/<int:waitlist_id>/accept', methods=['POST'])
@token_required
@require_roles('STUDENT')
def accept_offered_slot():
    """
    Student accepts an offered slot from the waiting list -> creates a confirmed booking.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}
    waitlist_id = data.get('waitlist_id')

    if not waitlist_id:
        return error_response("waitlist_id is required", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Offered slot accepted and consultation booked (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT wl.id, wl.student_profile_id, wl.lecturer_profile_id, wl.preferred_date,
                       wl.preferred_time_start, wl.preferred_time_end, wl.category_id, wl.reason
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                WHERE wl.id = %s AND sp.user_id = %s AND wl.status = 'OFFERED'
            """, (waitlist_id, user_id))
            offer = cursor.fetchone()

            if not offer:
                return error_response("Offered waiting list slot not found or expired", "NOT_FOUND", 404)

            # Create consultation
            cursor.execute("""
                INSERT INTO consultations (
                    student_profile_id, lecturer_profile_id, consultation_date,
                    start_time, end_time, category_id, title, description, mode, status
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, 'PHYSICAL', 'APPROVED')
            """, (
                offer['student_profile_id'], offer['lecturer_profile_id'], offer['preferred_date'],
                offer['preferred_time_start'], offer['preferred_time_end'], offer['category_id'],
                "Consultation (Claimed from Waiting List)", offer['reason']
            ))
            consult_id = cursor.lastrowid

            # Update waiting list status
            cursor.execute("UPDATE waiting_list SET status = 'ACCEPTED' WHERE id = %s", (waitlist_id,))

            # Publish real-time events to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="waiting_list.updated",
                section="waiting_list",
                entity_id=waitlist_id,
                data={"status": "ACCEPTED"}
            )
            sse_manager.publish(
                event_name="consultation.created",
                section="consultations",
                entity_id=consult_id,
                data={"status": "APPROVED", "title": "Consultation (Claimed from Waiting List)"}
            )

            return success_response(
                data={"consultation_id": consult_id},
                message="Slot accepted! Your consultation is confirmed.",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)
