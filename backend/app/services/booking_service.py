def check_booking_conflict(
    cursor, lecturer_profile_id, student_profile_id, consultation_date,
    start_time, end_time, exclude_consultation_id=None
):
    "Check for overlapping consultations inside the caller's transaction."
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
