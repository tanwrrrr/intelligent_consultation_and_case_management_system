from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.booking_service import check_booking_conflict
from app.services.firebase_service import send_push_notification
from app.services.sse_service import sse_manager

consultation_bp = Blueprint('consultations', __name__, url_prefix='/api/consultations')

# -----------------------------------------------------------------------------
# DISCOVERY (Lecturers & Available Slots)
# -----------------------------------------------------------------------------
@consultation_bp.route('/lecturers', methods=['GET'])
def list_lecturers():
    """
    Returns list of lecturers with profiles, ratings, and expertise tags for student discovery.
    """
    category_id = request.args.get('category_id')
    search = request.args.get('search', '').strip()

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_lecturers = [
            {
                "id": 1,
                "user_id": 2,
                "full_name": "Dr. Sarah Tan",
                "email": "dr.sarah.tan@consultation.edu",
                "title": "Dr.",
                "department": "Department of Computer Science",
                "office_location": "Block B, Level 3, Room 302",
                "biography": "Specializing in Mobile Apps (Flutter), Python Backend, and Software Engineering.",
                "average_rating": 4.85,
                "total_reviews": 18,
                "expertise": [
                    {"id": 1, "expertise_name": "Flutter & Dart Development", "category_id": 1, "proficiency_level": "EXPERT"},
                    {"id": 2, "expertise_name": "Python & Flask Backend", "category_id": 1, "proficiency_level": "EXPERT"}
                ]
            },
            {
                "id": 2,
                "user_id": 3,
                "full_name": "Assoc. Prof. Ahmad Razak",
                "email": "prof.ahmad.razak@consultation.edu",
                "title": "Assoc. Prof.",
                "department": "Department of Artificial Intelligence",
                "office_location": "Block B, Level 4, Room 410",
                "biography": "Head of AI Research Group focusing on Data Analytics and Database Architectures.",
                "average_rating": 4.70,
                "total_reviews": 24,
                "expertise": [
                    {"id": 3, "expertise_name": "Relational Database Design & MySQL", "category_id": 3, "proficiency_level": "EXPERT"},
                    {"id": 4, "expertise_name": "Data Analytics & Statistics", "category_id": 3, "proficiency_level": "EXPERT"}
                ]
            },
            {
                "id": 3,
                "user_id": 4,
                "full_name": "Dr. Kavita Nair",
                "email": "dr.kavita.nair@consultation.edu",
                "title": "Dr.",
                "department": "Department of Information Systems",
                "office_location": "Block A, Level 2, Room 205",
                "biography": "Academic advisor and FYP Coordinator specializing in Web Technologies and Mentorship.",
                "average_rating": 4.90,
                "total_reviews": 31,
                "expertise": [
                    {"id": 5, "expertise_name": "FYP Defense Preparation", "category_id": 2, "proficiency_level": "EXPERT"},
                    {"id": 6, "expertise_name": "Tech Interview & Portfolio Review", "category_id": 5, "proficiency_level": "EXPERT"}
                ]
            }
        ]
        return success_response(data={"lecturers": mock_lecturers}, message="Lecturers list retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT lp.id, lp.user_id, u.full_name, u.email, u.phone_number, u.profile_picture_url,
                       lp.staff_id_number, lp.title, lp.department, lp.office_location,
                       lp.biography, lp.average_rating, lp.total_reviews
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                WHERE u.status = 'ACTIVE'
            """
            params = []
            if search:
                query += " AND (u.full_name LIKE %s OR lp.department LIKE %s OR lp.biography LIKE %s)"
                params.extend([f"%{search}%", f"%{search}%", f"%{search}%"])

            cursor.execute(query, params)
            lecturers = cursor.fetchall()

            for lecturer in lecturers:
                cursor.execute("""
                    SELECT le.id, le.category_id, c.name AS category_name,
                           le.expertise_name, le.proficiency_level
                    FROM lecturer_expertise le
                    JOIN categories c ON le.category_id = c.id
                    WHERE le.lecturer_profile_id = %s
                """, (lecturer['id'],))
                lecturer['expertise'] = cursor.fetchall()

            if category_id:
                cid = int(category_id)
                lecturers = [
                    l for l in lecturers
                    if any(e['category_id'] == cid for e in l.get('expertise', []))
                ]

            return success_response(data={"lecturers": lecturers}, message="Lecturers retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@consultation_bp.route('/lecturers/<int:lecturer_profile_id>/slots', methods=['GET'])
def get_lecturer_slots(lecturer_profile_id):
    """
    Returns available consultation slots for a specific lecturer.
    """
    slot_date = request.args.get('date')
    db_connected, _ = check_db_connection()

    if not db_connected:
        mock_slots = [
            {"id": 1, "lecturer_profile_id": lecturer_profile_id, "slot_date": "2026-08-16", "start_time": "10:00:00", "end_time": "11:00:00", "is_available": 1},
            {"id": 2, "lecturer_profile_id": lecturer_profile_id, "slot_date": "2026-08-16", "start_time": "14:00:00", "end_time": "15:00:00", "is_available": 1},
            {"id": 3, "lecturer_profile_id": lecturer_profile_id, "slot_date": "2026-08-17", "start_time": "11:00:00", "end_time": "12:00:00", "is_available": 1}
        ]
        return success_response(data={"slots": mock_slots}, message="Lecturer slots retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT id, lecturer_profile_id, slot_date, start_time, end_time, is_available, recurrence_type
                FROM consultation_slots
                WHERE lecturer_profile_id = %s AND is_available = TRUE AND slot_date >= CURRENT_DATE()
            """
            params = [lecturer_profile_id]
            if slot_date:
                query += " AND slot_date = %s"
                params.append(slot_date)

            query += " ORDER BY slot_date ASC, start_time ASC"
            cursor.execute(query, params)
            slots = cursor.fetchall()
            return success_response(data={"slots": slots}, message="Available slots retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# -----------------------------------------------------------------------------
# LECTURER AVAILABILITY SLOTS MANAGEMENT
# -----------------------------------------------------------------------------
@consultation_bp.route('/slots', methods=['GET'])
@require_roles('LECTURER')
def get_my_slots():
    """
    Lecturer retrieves their own list of created availability slots.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()

    if not db_connected:
        mock_slots = [
            {"id": 1, "slot_date": "2026-08-16", "start_time": "10:00:00", "end_time": "11:00:00", "is_available": 1, "recurrence_type": "NONE"},
            {"id": 2, "slot_date": "2026-08-16", "start_time": "14:00:00", "end_time": "15:00:00", "is_available": 1, "recurrence_type": "NONE"},
            {"id": 3, "slot_date": "2026-08-17", "start_time": "11:00:00", "end_time": "12:00:00", "is_available": 1, "recurrence_type": "WEEKLY"}
        ]
        return success_response(data={"slots": mock_slots}, message="Slots retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            cursor.execute("""
                SELECT id, slot_date, start_time, end_time, is_available, recurrence_type, created_at
                FROM consultation_slots
                WHERE lecturer_profile_id = %s
                ORDER BY slot_date ASC, start_time ASC
            """, (lp['id'],))
            slots = cursor.fetchall()
            return success_response(data={"slots": slots}, message="Slots retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@consultation_bp.route('/slots', methods=['POST'])
@require_roles('LECTURER')
def create_slot():
    """
    Lecturer creates a new availability time slot.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    slot_date = data.get('slot_date')
    start_time = data.get('start_time')
    end_time = data.get('end_time')
    recurrence_type = (data.get('recurrence_type') or 'NONE').upper()

    if not slot_date or not start_time or not end_time:
        return error_response("Missing required fields: slot_date, start_time, end_time", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_slot = {
            "id": 999,
            "slot_date": slot_date,
            "start_time": start_time,
            "end_time": end_time,
            "is_available": 1,
            "recurrence_type": recurrence_type
        }
        return success_response(data={"slot": mock_slot}, message="Slot created (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            cursor.execute("""
                INSERT INTO consultation_slots (lecturer_profile_id, slot_date, start_time, end_time, is_available, recurrence_type)
                VALUES (%s, %s, %s, %s, TRUE, %s)
            """, (lp['id'], slot_date, start_time, end_time, recurrence_type))

            return success_response(
                data={"id": cursor.lastrowid, "slot_date": slot_date, "start_time": start_time, "end_time": end_time},
                message="Consultation slot added successfully",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@consultation_bp.route('/slots/<int:slot_id>', methods=['DELETE'])
@require_roles('LECTURER')
def delete_slot(slot_id):
    """
    Lecturer deletes an availability slot.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Slot removed (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            cursor.execute("""
                DELETE FROM consultation_slots
                WHERE id = %s AND lecturer_profile_id = %s
            """, (slot_id, lp['id']))

            if cursor.rowcount == 0:
                return error_response("Slot not found or not owned by you", "NOT_FOUND", 404)

            return success_response(message="Slot deleted successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# -----------------------------------------------------------------------------
# CONSULTATION BOOKING & LIFECYCLE
# -----------------------------------------------------------------------------
@consultation_bp.route('/book', methods=['POST'])
@require_roles('STUDENT')
def book_consultation():
    """
    Student submits a consultation request with strict conflict prevention.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    lecturer_profile_id = data.get('lecturer_profile_id')
    slot_id = data.get('slot_id')
    consultation_date = data.get('consultation_date')
    start_time = data.get('start_time')
    end_time = data.get('end_time')
    category_id = data.get('category_id')
    title = (data.get('title') or '').strip()
    description = (data.get('description') or '').strip()
    mode = (data.get('mode') or 'PHYSICAL').upper()
    venue_or_link = data.get('meeting_link_or_venue')

    if not lecturer_profile_id or not consultation_date or not start_time or not end_time or not title or not description:
        return error_response("Missing required booking fields", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_booking = {
            "id": 888,
            "student_profile_id": 1,
            "lecturer_profile_id": lecturer_profile_id,
            "consultation_date": consultation_date,
            "start_time": start_time,
            "end_time": end_time,
            "title": title,
            "description": description,
            "status": "PENDING",
            "mode": mode
        }
        return success_response(data={"consultation": mock_booking}, message="Consultation requested (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            # 1. Get student profile id
            cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (user_id,))
            sp = cursor.fetchone()
            if not sp:
                return error_response("Student profile not found", "NOT_FOUND", 404)
            student_profile_id = sp['id']

            # 2. Check conflict prevention
            has_conflict, conflict_reason = check_booking_conflict(
                lecturer_profile_id=lecturer_profile_id,
                student_profile_id=student_profile_id,
                consultation_date=consultation_date,
                start_time=start_time,
                end_time=end_time
            )

            if has_conflict:
                return error_response(
                    message=f"Booking conflict: {conflict_reason}",
                    error_code="SCHEDULE_CONFLICT",
                    status_code=409
                )

            # 3. Create Consultation record
            cursor.execute("""
                INSERT INTO consultations (
                    student_profile_id, lecturer_profile_id, slot_id,
                    consultation_date, start_time, end_time, category_id,
                    title, description, mode, meeting_link_or_venue, status
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, 'PENDING')
            """, (
                student_profile_id, lecturer_profile_id, slot_id,
                consultation_date, start_time, end_time, category_id,
                title, description, mode, venue_or_link
            ))
            consultation_id = cursor.lastrowid

            # 4. Mark slot as unavailable if slot_id provided
            if slot_id:
                cursor.execute("UPDATE consultation_slots SET is_available = FALSE WHERE id = %s", (slot_id,))

            # 5. Create in-app notification for the lecturer
            cursor.execute("SELECT user_id FROM lecturer_profiles WHERE id = %s", (lecturer_profile_id,))
            lecturer_user = cursor.fetchone()
            if lecturer_user:
                cursor.execute("""
                    INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                    VALUES (%s, %s, %s, 'BOOKING', %s, 'consultation')
                """, (
                    lecturer_user['user_id'],
                    "New Consultation Request",
                    f"Student {g.current_user['full_name']} requested a consultation on {consultation_date} ({title}).",
                    consultation_id
                ))

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="consultation.created",
                section="consultations",
                entity_id=consultation_id,
                data={
                    "status": "PENDING",
                    "title": title,
                    "consultation_date": str(consultation_date),
                    "student_name": g.current_user.get('full_name')
                }
            )

            return success_response(
                data={"id": consultation_id, "status": "PENDING", "title": title, "consultation_date": consultation_date},
                message="Consultation booking submitted successfully. Awaiting lecturer approval.",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error during booking: {str(e)}", "SERVER_ERROR", 500)


@consultation_bp.route('/student', methods=['GET'])
@require_roles('STUDENT')
def get_student_consultations():
    """
    Student retrieves their consultation bookings with status and lecturer details.
    """
    user_id = g.current_user['id']
    status_filter = request.args.get('status')
    db_connected, _ = check_db_connection()

    if not db_connected:
        mock_consultations = [
            {
                "id": 101,
                "title": "Flutter Architecture Review",
                "description": "Review state management and API client structuring for FYP.",
                "consultation_date": "2026-08-16",
                "start_time": "10:00:00",
                "end_time": "11:00:00",
                "status": "APPROVED",
                "mode": "PHYSICAL",
                "meeting_link_or_venue": "Block B, Room 302",
                "lecturer_name": "Dr. Sarah Tan",
                "category_name": "Programming & Software Engineering"
            },
            {
                "id": 102,
                "title": "FYP Methodology Discussion",
                "description": "Discuss rule-based recommendation weighted scoring formula.",
                "consultation_date": "2026-08-18",
                "start_time": "14:00:00",
                "end_time": "15:00:00",
                "status": "PENDING",
                "mode": "ONLINE",
                "meeting_link_or_venue": "https://meet.google.com/xyz-demo",
                "lecturer_name": "Assoc. Prof. Ahmad Razak",
                "category_name": "Final Year Project (FYP) Mentorship"
            }
        ]
        return success_response(data={"consultations": mock_consultations}, message="Consultations retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (user_id,))
            sp = cursor.fetchone()
            if not sp:
                return error_response("Student profile not found", "NOT_FOUND", 404)

            query = """
                SELECT c.id, c.title, c.description, c.consultation_date, c.start_time, c.end_time,
                       c.mode, c.meeting_link_or_venue, c.status, c.rejection_reason, c.cancellation_reason,
                       c.created_at,
                       u.full_name AS lecturer_name, u.email AS lecturer_email,
                       lp.title AS lecturer_title, lp.office_location,
                       cat.name AS category_name
                FROM consultations c
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                JOIN users u ON lp.user_id = u.id
                LEFT JOIN categories cat ON c.category_id = cat.id
                WHERE c.student_profile_id = %s
            """
            params = [sp['id']]
            if status_filter:
                query += " AND c.status = %s"
                params.append(status_filter.upper())

            query += " ORDER BY c.consultation_date DESC, c.start_time DESC"
            cursor.execute(query, params)
            consultations = cursor.fetchall()
            return success_response(data={"consultations": consultations}, message="Consultations retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@consultation_bp.route('/lecturer', methods=['GET'])
@require_roles('LECTURER')
def get_lecturer_consultations():
    """
    Lecturer retrieves consultation requests and appointments.
    """
    user_id = g.current_user['id']
    status_filter = request.args.get('status')
    db_connected, _ = check_db_connection()

    if not db_connected:
        mock_consultations = [
            {
                "id": 101,
                "title": "Flutter Architecture Review",
                "description": "Review state management and API client structuring for FYP.",
                "consultation_date": "2026-08-16",
                "start_time": "10:00:00",
                "end_time": "11:00:00",
                "status": "APPROVED",
                "mode": "PHYSICAL",
                "meeting_link_or_venue": "Block B, Room 302",
                "student_name": "John Doe",
                "student_id_number": "STU-2023-0101",
                "category_name": "Programming & Software Engineering"
            },
            {
                "id": 103,
                "title": "Database Normalization Question",
                "description": "Need guidance on 3NF normalization for FYP schema.",
                "consultation_date": "2026-08-17",
                "start_time": "11:00:00",
                "end_time": "12:00:00",
                "status": "PENDING",
                "mode": "PHYSICAL",
                "meeting_link_or_venue": "Block B, Room 302",
                "student_name": "Jane Smith",
                "student_id_number": "STU-2023-0102",
                "category_name": "Programming & Software Engineering"
            }
        ]
        return success_response(data={"consultations": mock_consultations}, message="Consultations retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            query = """
                SELECT c.id, c.title, c.description, c.consultation_date, c.start_time, c.end_time,
                       c.mode, c.meeting_link_or_venue, c.status, c.rejection_reason, c.cancellation_reason,
                       c.created_at,
                       u.full_name AS student_name, u.email AS student_email,
                       sp.student_id_number, sp.program, sp.faculty,
                       cat.name AS category_name
                FROM consultations c
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN users u ON sp.user_id = u.id
                LEFT JOIN categories cat ON c.category_id = cat.id
                WHERE c.lecturer_profile_id = %s
            """
            params = [lp['id']]
            if status_filter:
                query += " AND c.status = %s"
                params.append(status_filter.upper())

            query += " ORDER BY c.consultation_date DESC, c.start_time DESC"
            cursor.execute(query, params)
            consultations = cursor.fetchall()
            return success_response(data={"consultations": consultations}, message="Consultations retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@consultation_bp.route('/<int:consultation_id>/status', methods=['PUT'])
@require_roles('LECTURER')
def update_consultation_status(consultation_id):
    """
    Lecturer approves or rejects a consultation request (rejection requires reason).
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}
    new_status = (data.get('status') or '').upper()
    rejection_reason = data.get('rejection_reason')
    meeting_link_or_venue = data.get('meeting_link_or_venue')

    if new_status not in ['APPROVED', 'REJECTED', 'COMPLETED', 'NO_SHOW']:
        return error_response("Invalid status value", "VALIDATION_ERROR", 400)

    if new_status == 'REJECTED' and not rejection_reason:
        return error_response("Rejection reason is required when rejecting a consultation request", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message=f"Consultation updated to {new_status} (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            # Get consultation details
            cursor.execute("""
                SELECT c.*, sp.user_id AS student_user_id
                FROM consultations c
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                WHERE c.id = %s AND c.lecturer_profile_id = %s
            """, (consultation_id, lp['id']))
            consultation = cursor.fetchone()

            if not consultation:
                return error_response("Consultation not found or unauthorized", "NOT_FOUND", 404)

            # Conflict validation if approving
            if new_status == 'APPROVED':
                has_conflict, conflict_reason = check_booking_conflict(
                    lecturer_profile_id=lp['id'],
                    student_profile_id=consultation['student_profile_id'],
                    consultation_date=consultation['consultation_date'],
                    start_time=consultation['start_time'],
                    end_time=consultation['end_time'],
                    exclude_consultation_id=consultation_id
                )
                if has_conflict:
                    return error_response(f"Cannot approve: {conflict_reason}", "SCHEDULE_CONFLICT", 409)

            # Update status
            cursor.execute("""
                UPDATE consultations
                SET status = %s,
                    rejection_reason = %s,
                    meeting_link_or_venue = COALESCE(%s, meeting_link_or_venue)
                WHERE id = %s
            """, (new_status, rejection_reason, meeting_link_or_venue, consultation_id))

            # If rejected, release the slot
            if new_status == 'REJECTED' and consultation.get('slot_id'):
                cursor.execute("UPDATE consultation_slots SET is_available = TRUE WHERE id = %s", (consultation['slot_id'],))

            # Send Notification to Student
            cursor.execute("""
                INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                VALUES (%s, %s, %s, 'BOOKING', %s, 'consultation')
            """, (
                consultation['student_user_id'],
                f"Consultation {new_status.title()}",
                f"Your consultation '{consultation['title']}' on {consultation['consultation_date']} was {new_status.lower()}."
                + (f" Reason: {rejection_reason}" if rejection_reason else ""),
                consultation_id
            ))

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="consultation.updated",
                section="consultations",
                entity_id=consultation_id,
                data={
                    "status": new_status,
                    "title": consultation.get('title'),
                    "consultation_date": str(consultation.get('consultation_date'))
                }
            )

            return success_response(message=f"Consultation status updated to {new_status}")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@consultation_bp.route('/<int:consultation_id>/cancel', methods=['PUT'])
@token_required
def cancel_consultation(consultation_id):
    """
    Student or Lecturer cancels a consultation with a reason.
    Frees up the slot for other students.
    """
    user_id = g.current_user['id']
    role_name = g.current_user['role_name']
    data = request.get_json() or {}
    cancellation_reason = (data.get('cancellation_reason') or '').strip()

    if not cancellation_reason:
        return error_response("Cancellation reason is required", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Consultation cancelled successfully (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT c.*, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id
                FROM consultations c
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                WHERE c.id = %s
            """, (consultation_id,))
            consultation = cursor.fetchone()

            if not consultation:
                return error_response("Consultation not found", "NOT_FOUND", 404)

            # Authorization check
            if role_name == 'STUDENT' and consultation['student_user_id'] != user_id:
                return error_response("Unauthorized to cancel this consultation", "FORBIDDEN", 403)
            elif role_name == 'LECTURER' and consultation['lecturer_user_id'] != user_id:
                return error_response("Unauthorized to cancel this consultation", "FORBIDDEN", 403)

            # Update status to CANCELLED
            cursor.execute("""
                UPDATE consultations
                SET status = 'CANCELLED',
                    cancellation_reason = %s
                WHERE id = %s
            """, (cancellation_reason, consultation_id))

            # Free up slot if exists
            if consultation.get('slot_id'):
                cursor.execute("UPDATE consultation_slots SET is_available = TRUE WHERE id = %s", (consultation['slot_id'],))

            # Notify the other party
            notify_user_id = consultation['lecturer_user_id'] if role_name == 'STUDENT' else consultation['student_user_id']
            cursor.execute("""
                INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                VALUES (%s, %s, %s, 'BOOKING', %s, 'consultation')
            """, (
                notify_user_id,
                "Consultation Cancelled",
                f"Consultation '{consultation['title']}' on {consultation['consultation_date']} was cancelled by {g.current_user['full_name']}. Reason: {cancellation_reason}",
                consultation_id
            ))

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="consultation.updated",
                section="consultations",
                entity_id=consultation_id,
                data={
                    "status": "CANCELLED",
                    "title": consultation.get('title'),
                    "reason": cancellation_reason
                }
            )

            return success_response(message="Consultation cancelled successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# -----------------------------------------------------------------------------
# ADMIN CONSULTATION MANAGEMENT
# -----------------------------------------------------------------------------
@consultation_bp.route('/admin/all', methods=['GET'])
@require_roles('ADMIN')
def admin_list_all_consultations():
    """
    Admin endpoint to view and filter all consultations system-wide.
    """
    status_filter = request.args.get('status')
    mode_filter = request.args.get('mode')
    search = request.args.get('search', '').strip()

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"consultations": [], "total": 0}, message="Consultations retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT c.id, c.title, c.description, c.consultation_date, c.start_time, c.end_time,
                       c.mode, c.meeting_link_or_venue, c.status, c.rejection_reason, c.cancellation_reason,
                       c.created_at,
                       u_stu.full_name AS student_name, u_stu.email AS student_email,
                       sp.student_id_number, sp.program, sp.faculty,
                       u_lec.full_name AS lecturer_name, u_lec.email AS lecturer_email,
                       lp.title AS lecturer_title, lp.department,
                       cat.name AS category_name,
                       att.status AS attendance_status
                FROM consultations c
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                JOIN users u_lec ON lp.user_id = u_lec.id
                LEFT JOIN categories cat ON c.category_id = cat.id
                LEFT JOIN attendance att ON att.consultation_id = c.id
                WHERE 1=1
            """
            params = []

            if status_filter:
                query += " AND c.status = %s"
                params.append(status_filter.upper())
            if mode_filter:
                query += " AND c.mode = %s"
                params.append(mode_filter.upper())
            if search:
                query += " AND (c.title LIKE %s OR u_stu.full_name LIKE %s OR u_lec.full_name LIKE %s OR sp.student_id_number LIKE %s)"
                params.extend([f"%{search}%", f"%{search}%", f"%{search}%", f"%{search}%"])

            query += " ORDER BY c.consultation_date DESC, c.start_time DESC"
            cursor.execute(query, params)
            consultations = cursor.fetchall()
            return success_response(data={"consultations": consultations, "total": len(consultations)}, message="All consultations retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

