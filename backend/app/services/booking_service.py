import logging
from app.database import get_db_cursor, check_db_connection

logger = logging.getLogger(__name__)

def check_booking_conflict(lecturer_profile_id, student_profile_id, consultation_date, start_time, end_time, exclude_consultation_id=None):
    """
    Validates that:
    1. The lecturer does not have another conflicting APPROVED or PENDING consultation at the same time window.
    2. The student does not have another conflicting APPROVED consultation at the same time window.
    Returns (has_conflict: bool, conflict_reason: str).
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        return False, None

    try:
        with get_db_cursor() as cursor:
            # 1. Check Lecturer schedule conflict
            query_lecturer = """
                SELECT id, title, start_time, end_time, status
                FROM consultations
                WHERE lecturer_profile_id = %s
                  AND consultation_date = %s
                  AND status IN ('APPROVED', 'PENDING')
                  AND (
                      (start_time < %s AND end_time > %s)
                  )
            """
            params_lecturer = [lecturer_profile_id, consultation_date, end_time, start_time]
            if exclude_consultation_id:
                query_lecturer += " AND id != %s"
                params_lecturer.append(exclude_consultation_id)

            cursor.execute(query_lecturer, params_lecturer)
            conflicting_lecturer_slot = cursor.fetchone()

            if conflicting_lecturer_slot:
                status = conflicting_lecturer_slot['status']
                return True, f"Lecturer already has a {status.lower()} consultation scheduled from {conflicting_lecturer_slot['start_time']} to {conflicting_lecturer_slot['end_time']}."

            # 2. Check Student schedule conflict
            query_student = """
                SELECT id, title, start_time, end_time, status
                FROM consultations
                WHERE student_profile_id = %s
                  AND consultation_date = %s
                  AND status IN ('APPROVED', 'PENDING')
                  AND (
                      (start_time < %s AND end_time > %s)
                  )
            """
            params_student = [student_profile_id, consultation_date, end_time, start_time]
            if exclude_consultation_id:
                query_student += " AND id != %s"
                params_student.append(exclude_consultation_id)

            cursor.execute(query_student, params_student)
            conflicting_student_slot = cursor.fetchone()

            if conflicting_student_slot:
                return True, f"You already have a {conflicting_student_slot['status'].lower()} consultation scheduled at this time."

            return False, None

    except Exception as e:
        logger.error(f"Error during booking conflict check: {str(e)}")
        return False, None
