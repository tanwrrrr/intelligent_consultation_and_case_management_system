from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.sse_service import sse_manager
from app.services.notification_service import create_notification, notify_admins

attendance_bp = Blueprint('attendance', __name__, url_prefix='/api/attendance')

# ---------------------------------------------------------------------------
# MOCK DATA (dev fallback)
# ---------------------------------------------------------------------------
MOCK_ATTENDANCE_HISTORY = [
    {
        "id": 1,
        "consultation_id": 101,
        "consultation_title": "FYP Chapter 2 Architecture Review",
        "consultation_date": "2026-08-14",
        "start_time": "10:00:00",
        "end_time": "11:00:00",
        "status": "ATTENDED",
        "remarks": "Student arrived on time. Discussed backend MySQL normalization.",
        "recorded_at": "2026-08-14T11:05:00",
        "student_name": "John Doe",
        "student_id_number": "TP012345",
        "lecturer_name": "Dr. Sarah Tan",
        "lecturer_title": "Dr."
    }
]


# ---------------------------------------------------------------------------
# 1. RECORD ATTENDANCE (Lecturer Only)
# ---------------------------------------------------------------------------
@attendance_bp.route('/record', methods=['POST'])
@token_required
@require_roles('LECTURER')
def record_attendance():
    """
    Lecturer records attendance for an approved consultation.
    Valid statuses: ATTENDED, STUDENT_NO_SHOW, LECTURER_NO_SHOW, CANCELLED
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    consultation_id = data.get('consultation_id')
    status = (data.get('status') or '').upper()
    remarks = (data.get('remarks') or '').strip()

    if not consultation_id:
        return error_response("consultation_id is required", "VALIDATION_ERROR", 400)

    valid_statuses = ['ATTENDED', 'STUDENT_NO_SHOW', 'LECTURER_NO_SHOW', 'CANCELLED']
    if status not in valid_statuses:
        return error_response(f"Invalid status. Must be one of: {', '.join(valid_statuses)}", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(
            data={
                "id": 1,
                "consultation_id": consultation_id,
                "status": status,
                "remarks": remarks,
                "recorded_at": "2026-08-16T00:30:00"
            },
            message="Attendance recorded successfully (dev mode)",
            status_code=201
        )

    try:
        with get_db_cursor(commit=True) as cursor:
            # 1. Verify consultation belongs to this lecturer
            cursor.execute("""
                SELECT c.id, c.slot_id, c.student_profile_id, c.lecturer_profile_id, c.title,
                       c.status AS consult_status, c.consultation_date, c.start_time, c.end_time,
                       sp.user_id AS student_user_id, u_student.full_name AS student_name
                FROM consultations c
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN users u_student ON sp.user_id = u_student.id
                WHERE c.id = %s AND lp.user_id = %s
            """, (consultation_id, user_id))
            consult = cursor.fetchone()

            if not consult:
                return error_response("Consultation not found or unauthorized", "NOT_FOUND", 404)

            if (consult.get('consult_status') or '').upper() not in ('APPROVED', 'COMPLETED', 'NO_SHOW'):
                return error_response(
                    "Attendance can only be recorded for approved or completed consultations.",
                    "INVALID_STATE",
                    400
                )

            # Prevent flipping a COMPLETED consultation with existing student feedback to NO_SHOW/CANCELLED
            if (consult.get('consult_status') or '').upper() == 'COMPLETED' and status != 'ATTENDED':
                cursor.execute("SELECT id FROM feedback WHERE consultation_id = %s LIMIT 1", (consultation_id,))
                if cursor.fetchone():
                    return error_response(
                        "Cannot change attendance away from ATTENDED because student feedback has already been submitted.",
                        "INVALID_STATE",
                        409
                    )

            # 2. Insert or update attendance
            cursor.execute("""
                INSERT INTO attendance (consultation_id, status, remarks, recorded_by_user_id, recorded_at)
                VALUES (%s, %s, %s, %s, CURRENT_TIMESTAMP)
                ON DUPLICATE KEY UPDATE
                    status = VALUES(status),
                    remarks = VALUES(remarks),
                    recorded_by_user_id = VALUES(recorded_by_user_id),
                    recorded_at = CURRENT_TIMESTAMP
            """, (consultation_id, status, remarks if remarks else None, user_id))
            attendance_id = cursor.lastrowid
            if not attendance_id:
                cursor.execute("SELECT id FROM attendance WHERE consultation_id = %s LIMIT 1", (consultation_id,))
                att_row = cursor.fetchone()
                attendance_id = att_row['id'] if att_row else 0

            # 3. Update consultation status (and release slot if CANCELLED)
            new_consult_status = 'COMPLETED' if status == 'ATTENDED' else ('NO_SHOW' if status == 'STUDENT_NO_SHOW' else 'CANCELLED')
            cursor.execute("""
                UPDATE consultations
                SET status = %s
                WHERE id = %s
            """, (new_consult_status, consultation_id))

            if new_consult_status == 'CANCELLED':
                if consult.get('slot_id'):
                    cursor.execute("UPDATE consultation_slots SET is_available = TRUE WHERE id = %s", (consult['slot_id'],))
                else:
                    cursor.execute("""
                        UPDATE consultation_slots SET is_available = TRUE
                        WHERE lecturer_profile_id = %s AND slot_date = %s AND start_time = %s AND end_time = %s
                    """, (consult['lecturer_profile_id'], consult['consultation_date'], consult['start_time'], consult['end_time']))

            # 4. Notify student (in-app + FCM push)
            notif_body = f"Attendance marked as '{status.replace('_', ' ')}' for '{consult['title']}'."
            if remarks:
                notif_body += f" Note: {remarks}"

            create_notification(
                user_id=consult['student_user_id'],
                title="Consultation Attendance Recorded",
                body=notif_body,
                notif_type="ATTENDANCE",
                reference_id=consultation_id,
                reference_type="consultation"
            )

            # 4b. Notify admins in real-time (in-app + SSE notification.created)
            lecturer_name = g.current_user.get('full_name') or 'Lecturer'
            student_name = consult.get('student_name') or 'Student'
            admin_body = (
                f"{lecturer_name} marked {student_name} as '{status.replace('_', ' ')}' "
                f"for '{consult['title']}'."
            )
            notify_admins(
                title="Attendance Updated",
                body=admin_body,
                notif_type="ATTENDANCE",
                reference_id=consultation_id,
                reference_type="consultation"
            )

            # Publish real-time events to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="attendance.updated",
                section="attendance",
                entity_id=attendance_id,
                data={
                    "consultation_id": consultation_id,
                    "status": status,
                    "consultation_status": new_consult_status
                }
            )
            sse_manager.publish(
                event_name="consultation.updated",
                section="consultations",
                entity_id=consultation_id,
                data={
                    "status": new_consult_status,
                    "title": consult.get('title')
                }
            )

            return success_response(
                data={
                    "id": attendance_id,
                    "consultation_id": consultation_id,
                    "status": status,
                    "remarks": remarks,
                    "consultation_status": new_consult_status
                },
                message=f"Attendance recorded as {status.replace('_', ' ')}",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 2. GET ATTENDANCE FOR A CONSULTATION
# ---------------------------------------------------------------------------
@attendance_bp.route('/consultation/<int:consultation_id>', methods=['GET'])
@token_required
def get_consultation_attendance(consultation_id):
    """
    Retrieves attendance record for a specific consultation.
    """
    user_id = g.current_user['id']
    role = g.current_role or g.current_user.get('role_name')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"attendance": MOCK_ATTENDANCE_HISTORY[0]}, message="Attendance retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT a.id, a.consultation_id, a.status, a.remarks, a.recorded_at,
                       u_rec.full_name AS recorded_by_name,
                       c.title AS consultation_title, c.consultation_date, c.start_time, c.end_time
                FROM attendance a
                JOIN users u_rec ON a.recorded_by_user_id = u_rec.id
                JOIN consultations c ON a.consultation_id = c.id
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                WHERE a.consultation_id = %s
                  AND (sp.user_id = %s OR lp.user_id = %s OR %s = 'ADMIN')
            """, (consultation_id, user_id, user_id, role))
            att = cursor.fetchone()

            if not att:
                return success_response(data={"attendance": None}, message="No attendance record found")

            return success_response(data={"attendance": att}, message="Attendance retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 3. GET ATTENDANCE HISTORY & STATS
# ---------------------------------------------------------------------------
@attendance_bp.route('/history', methods=['GET'])
@token_required
def get_attendance_history():
    """
    Retrieves attendance history and stats for the authenticated student or lecturer.
    """
    user_id = g.current_user['id']
    role = g.current_role or g.current_user.get('role_name')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(
            data={
                "history": MOCK_ATTENDANCE_HISTORY,
                "stats": {
                    "total_recorded": 1,
                    "attended_count": 1,
                    "no_show_count": 0,
                    "attendance_rate": 100.0
                }
            },
            message="Attendance history retrieved (dev mode)"
        )

    try:
        with get_db_cursor() as cursor:
            if role == 'STUDENT':
                query = """
                    SELECT a.id, a.consultation_id, a.status, a.remarks, a.recorded_at,
                           c.title AS consultation_title, c.consultation_date, c.start_time, c.end_time,
                           u_lec.full_name AS lecturer_name, lp.title AS lecturer_title, lp.department
                    FROM attendance a
                    JOIN consultations c ON a.consultation_id = c.id
                    JOIN student_profiles sp ON c.student_profile_id = sp.id
                    JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                    JOIN users u_lec ON lp.user_id = u_lec.id
                    WHERE sp.user_id = %s
                    ORDER BY a.recorded_at DESC
                """
                params = (user_id,)
            elif role == 'LECTURER':
                query = """
                    SELECT a.id, a.consultation_id, a.status, a.remarks, a.recorded_at,
                           c.title AS consultation_title, c.consultation_date, c.start_time, c.end_time,
                           u_stu.full_name AS student_name, sp.student_id_number, sp.program
                    FROM attendance a
                    JOIN consultations c ON a.consultation_id = c.id
                    JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                    JOIN student_profiles sp ON c.student_profile_id = sp.id
                    JOIN users u_stu ON sp.user_id = u_stu.id
                    WHERE lp.user_id = %s
                    ORDER BY a.recorded_at DESC
                """
                params = (user_id,)
            else: # ADMIN
                query = """
                    SELECT a.id, a.consultation_id, a.status, a.remarks, a.recorded_at,
                           c.title AS consultation_title, c.consultation_date, c.start_time, c.end_time,
                           u_stu.full_name AS student_name, u_lec.full_name AS lecturer_name
                    FROM attendance a
                    JOIN consultations c ON a.consultation_id = c.id
                    JOIN student_profiles sp ON c.student_profile_id = sp.id
                    JOIN users u_stu ON sp.user_id = u_stu.id
                    JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                    JOIN users u_lec ON lp.user_id = u_lec.id
                    ORDER BY a.recorded_at DESC
                """
                params = ()

            cursor.execute(query, params)
            history = cursor.fetchall()

            # Compute stats
            total = len(history)
            attended = sum(1 for h in history if h['status'] == 'ATTENDED')
            no_show = sum(1 for h in history if h['status'] in ['STUDENT_NO_SHOW', 'LECTURER_NO_SHOW'])
            rate = round((attended / total) * 100.0, 1) if total > 0 else 100.0

            return success_response(
                data={
                    "history": history,
                    "stats": {
                        "total_recorded": total,
                        "attended_count": attended,
                        "no_show_count": no_show,
                        "attendance_rate": rate
                    }
                },
                message="Attendance history retrieved"
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)
