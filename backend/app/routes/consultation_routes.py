import logging
from datetime import date, time, datetime, timedelta, timezone

from flask import Blueprint, current_app, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.booking_service import check_booking_conflict
from app.services.firebase_service import send_push_notification
from app.services.sse_service import sse_manager
from app.services.notification_service import create_notification, notify_admins
from app.services.waiting_list_service import (
    offer_slot_to_waiting_list,
    cleanup_orphaned_offers_for_slot,
)

logger = logging.getLogger(__name__)

consultation_bp = Blueprint('consultations', __name__, url_prefix='/api/consultations')

# Student cancellation cutoff before consultation start (in minutes).
# Default: 120 minutes (= 2 hours). Change this single value (e.g. 2) for live demo testing.
CANCEL_CUTOFF_MINUTES = 120


def _get_cancel_cutoff_minutes():
    try:
        val = current_app.config.get('CANCEL_CUTOFF_MINUTES')
        if val is not None:
            return int(val)
    except Exception:
        pass
    return CANCEL_CUTOFF_MINUTES


def auto_cancel_past_pending_consultations(cursor):
    """
    Auto-cancels any PENDING consultation whose scheduled appointment date and time
    have passed according to Asia/Kuala_Lumpur (MYT) local time.
    Frees up any reserved consultation_slots and makes them available again.
    """
    try:
        myt = timezone(timedelta(hours=8))
        now_myt = datetime.now(myt)
        today_date = now_myt.strftime("%Y-%m-%d")
        current_time = now_myt.strftime("%H:%M:%S")

        cursor.execute("""
            SELECT id, slot_id
            FROM consultations
            WHERE status = 'PENDING'
              AND (
                  consultation_date < %s
                  OR (consultation_date = %s AND end_time <= %s)
              )
            FOR UPDATE
        """, (today_date, today_date, current_time))
        expired_rows = cursor.fetchall()

        if expired_rows:
            expired_ids = [r['id'] for r in expired_rows]
            slot_ids = [r['slot_id'] for r in expired_rows if r.get('slot_id')]
            format_ids = ','.join(['%s'] * len(expired_ids))

            cursor.execute(f"""
                UPDATE consultations
                SET status = 'CANCELLED',
                    cancellation_reason = 'System auto-cancelled: Scheduled appointment date and time expired without confirmation.'
                WHERE id IN ({format_ids})
            """, tuple(expired_ids))

            if slot_ids:
                format_slots = ','.join(['%s'] * len(slot_ids))
                cursor.execute(f"""
                    UPDATE consultation_slots
                    SET is_available = TRUE
                    WHERE id IN ({format_slots})
                """, tuple(slot_ids))
            logger.info(f"Auto-cancelled {len(expired_ids)} expired PENDING consultations: {expired_ids}")
    except Exception as e:
        logger.warning(f"auto_cancel_past_pending_consultations warning: {e}")


def auto_delete_past_slots(cursor):
    """
    Deletes consultation_slots whose date/time have already passed (Asia/Kuala_Lumpur).
    Only deletes slots that have no active (non-CANCELLED) consultation linked to them,
    so historical booking records are preserved.
    """
    try:
        myt = timezone(timedelta(hours=8))
        now_myt = datetime.now(myt)
        today_date = now_myt.strftime("%Y-%m-%d")
        current_time = now_myt.strftime("%H:%M:%S")

        cursor.execute("""
            DELETE FROM consultation_slots
            WHERE (
                slot_date < %s
                OR (slot_date = %s AND end_time <= %s)
            )
            AND id NOT IN (
                SELECT DISTINCT slot_id FROM consultations
                WHERE slot_id IS NOT NULL AND status NOT IN ('CANCELLED')
            )
        """, (today_date, today_date, current_time))
        deleted = cursor.rowcount
        if deleted > 0:
            logger.info(f"Auto-deleted {deleted} past availability slots")
    except Exception as e:
        logger.warning(f"auto_delete_past_slots warning: {e}")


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
        myt = timezone(timedelta(hours=8))
        now_myt = datetime.now(myt)
        today_date = now_myt.strftime("%Y-%m-%d")
        current_time = now_myt.strftime("%H:%M:%S")

        with get_db_cursor() as cursor:
            query = """
                SELECT id, lecturer_profile_id, slot_date, start_time, end_time, is_available, recurrence_type
                FROM consultation_slots
                WHERE lecturer_profile_id = %s
                  AND is_available = TRUE
                  AND (slot_date > %s OR (slot_date = %s AND start_time > %s))
            """
            params = [lecturer_profile_id, today_date, today_date, current_time]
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
        with get_db_cursor(commit=True) as cursor:
            # Auto-cancel any PENDING consultation whose appointment datetime has passed
            auto_cancel_past_pending_consultations(cursor)
            # Auto-delete past availability slots (preserves slots with active consultations)
            auto_delete_past_slots(cursor)

            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            myt = timezone(timedelta(hours=8))
            now_myt = datetime.now(myt)
            today_date = now_myt.strftime("%Y-%m-%d")
            current_time = now_myt.strftime("%H:%M:%S")

            cursor.execute("""
                SELECT id, slot_date, start_time, end_time, is_available, recurrence_type, created_at
                FROM consultation_slots
                WHERE lecturer_profile_id = %s
                  AND (slot_date > %s OR (slot_date = %s AND end_time > %s))
                ORDER BY slot_date ASC, start_time ASC
            """, (lp['id'], today_date, today_date, current_time))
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

    if recurrence_type not in ('NONE', 'DAILY', 'WEEKLY'):
        return error_response("Invalid recurrence_type. Must be NONE, DAILY, or WEEKLY.", "VALIDATION_ERROR", 400)

    # 1. Validate & normalize time sequence: start_time < end_time
    def _parse_hms(raw_t):
        s = str(raw_t).strip()
        parts = s.split(':')
        if len(parts) == 2:
            s = f"{int(parts[0]):02d}:{int(parts[1]):02d}:00"
        elif len(parts) == 3:
            s = f"{int(parts[0]):02d}:{int(parts[1]):02d}:{int(parts[2]):02d}"
        return time.fromisoformat(s)

    try:
        start_t = _parse_hms(start_time)
        end_t = _parse_hms(end_time)
    except (ValueError, TypeError):
        return error_response("Invalid time format. Expected HH:MM or HH:MM:SS.", "VALIDATION_ERROR", 400)

    if start_t >= end_t:
        return error_response("Start time must be strictly earlier than end time.", "INVALID_TIME_RANGE", 400)

    start_time = start_t.isoformat()
    end_time = end_t.isoformat()

    # 2. Check no past dates/times in Malaysia Time (UTC+8) (relaxed in test mode)
    from datetime import datetime as dt_datetime
    try:
        slot_dt = dt_datetime.strptime(str(slot_date)[:10], '%Y-%m-%d').date()
        is_testing = False
        try:
            from flask import current_app
            is_testing = bool(current_app and current_app.config.get('TESTING'))
        except Exception:
            pass
        if not is_testing:
            import os
            is_testing = (
                os.getenv('FLASK_ENV') == 'testing' or
                os.getenv('TESTING') == '1' or
                os.getenv('ALLOW_DEV_TEST_TOKENS') == '1'
            )
        if not is_testing:
            myt = timezone(timedelta(hours=8))
            now_myt = datetime.now(myt)
            if slot_dt < now_myt.date():
                return error_response("Cannot create consultation availability slots for past dates.", "PAST_DATE_NOT_ALLOWED", 400)
            if slot_dt == now_myt.date() and start_t <= now_myt.time():
                return error_response("Cannot create a slot for a time that has already passed today.", "PAST_TIME_NOT_ALLOWED", 400)
    except ValueError:
        return error_response("Invalid date format. Expected YYYY-MM-DD.", "VALIDATION_ERROR", 400)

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

            # Clean up expired unbooked slots first so past slots from earlier today never cause false overlap
            auto_delete_past_slots(cursor)

            # 3. Interval-overlap validation against existing slots:
            # Overlap condition between [s1, e1] and [s2, e2]: s1 < e2 AND e1 > s2
            # Check A: Same date overlap (both one-time and recurring slots defined for this date)
            cursor.execute("""
                SELECT id, slot_date, start_time, end_time, recurrence_type
                FROM consultation_slots
                WHERE lecturer_profile_id = %s
                  AND slot_date = %s
                  AND start_time < %s AND end_time > %s
                LIMIT 1
            """, (lp['id'], slot_date, end_time, start_time))
            direct_overlap = cursor.fetchone()
            if direct_overlap:
                return error_response(
                    f"Availability slot ({start_time} - {end_time}) overlaps with an existing slot ({direct_overlap['start_time']} - {direct_overlap['end_time']}) on {slot_date}.",
                    "SLOT_OVERLAP",
                    409
                )

            # Check B: Weekly recurring rule overlap on matching day of week (only against active/future slots)
            cursor.execute("""
                SELECT id, slot_date, start_time, end_time, recurrence_type
                FROM consultation_slots
                WHERE lecturer_profile_id = %s
                  AND (
                      (recurrence_type = 'WEEKLY' AND DAYOFWEEK(slot_date) = DAYOFWEEK(%s))
                      OR (%s = 'WEEKLY' AND slot_date >= %s AND DAYOFWEEK(slot_date) = DAYOFWEEK(%s))
                  )
                  AND start_time < %s AND end_time > %s
                LIMIT 1
            """, (lp['id'], slot_date, recurrence_type, slot_date, slot_date, end_time, start_time))
            recurring_overlap = cursor.fetchone()
            if recurring_overlap:
                return error_response(
                    f"Availability slot overlaps with a recurring slot on {slot_date} ({recurring_overlap['start_time']} - {recurring_overlap['end_time']}).",
                    "SLOT_OVERLAP",
                    409
                )

            # Check C: Overlap with active confirmed or pending consultations on this date
            cursor.execute("""
                SELECT id, title, start_time, end_time
                FROM consultations
                WHERE lecturer_profile_id = %s
                  AND consultation_date = %s
                  AND status IN ('PENDING', 'APPROVED', 'IN_PROGRESS')
                  AND start_time < %s AND end_time > %s
                LIMIT 1
            """, (lp['id'], slot_date, end_time, start_time))
            active_booking = cursor.fetchone()
            if active_booking:
                return error_response(
                    f"Availability slot overlaps with an active consultation booking: '{active_booking['title']}' ({active_booking['start_time']} - {active_booking['end_time']}).",
                    "SCHEDULE_CONFLICT",
                    409
                )

            cursor.execute("""
                INSERT INTO consultation_slots (lecturer_profile_id, slot_date, start_time, end_time, is_available, recurrence_type)
                VALUES (%s, %s, %s, %s, TRUE, %s)
            """, (lp['id'], slot_date, start_time, end_time, recurrence_type))
            new_slot_id = cursor.lastrowid

            # Check waiting_list: auto-offer this newly created slot to the best conflict-free WAITING student
            slot_offered_entry = offer_slot_to_waiting_list(
                cursor,
                lecturer_profile_id=lp['id'],
                slot_date=slot_date,
                start_time_val=start_time,
                end_time_val=end_time,
                recurrence_type=recurrence_type,
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    # Notify offered waiting-list student (in-app + FCM push) & Admin SSE after commit
    if slot_offered_entry:
        lecturer_name = g.current_user.get('full_name') or 'Your lecturer'
        offer_date = slot_offered_entry['preferred_date']
        offer_s = slot_offered_entry['offered_start_time'][:5]
        offer_e = slot_offered_entry['offered_end_time'][:5]
        create_notification(
            user_id=slot_offered_entry['student_user_id'],
            title="Consultation Slot Available!",
            body=f"{lecturer_name} opened a new consultation slot on {offer_date} ({offer_s} - {offer_e}). Review and accept your offer!",
            notif_type="WAITING_LIST",
            reference_id=slot_offered_entry['id'],
            reference_type="waiting_list"
        )
        sse_manager.publish(
            event_name="waiting_list.updated",
            section="waiting_list",
            entity_id=slot_offered_entry['id'],
            data={"status": "OFFERED", "preferred_date": offer_date}
        )

    return success_response(
        data={
            "id": new_slot_id,
            "slot_date": slot_date,
            "start_time": start_time,
            "end_time": end_time,
            "recurrence_type": recurrence_type,
            "offered_waitlist_id": slot_offered_entry['id'] if slot_offered_entry else None
        },
        message="Consultation slot added successfully",
        status_code=201
    )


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

            # Prevent deleting a slot that currently has an active PENDING/APPROVED consultation
            cursor.execute("""
                SELECT id, status FROM consultations
                WHERE slot_id = %s AND status IN ('PENDING', 'APPROVED')
                LIMIT 1
            """, (slot_id,))
            active_booking = cursor.fetchone()
            if active_booking:
                return error_response(
                    "Cannot delete a slot with an active consultation booking. Please cancel or reject the booking first.",
                    "SLOT_HAS_ACTIVE_BOOKING",
                    409
                )

            # Fetch slot details before deletion so any orphaned OFFERED waiting-list entries can be cleaned up
            cursor.execute("""
                SELECT id, slot_date, start_time, end_time
                FROM consultation_slots
                WHERE id = %s AND lecturer_profile_id = %s
                FOR UPDATE
            """, (slot_id, lp['id']))
            slot_row = cursor.fetchone()
            if not slot_row:
                return error_response("Slot not found or not owned by you", "NOT_FOUND", 404)

            cursor.execute("""
                DELETE FROM consultation_slots
                WHERE id = %s AND lecturer_profile_id = %s
            """, (slot_id, lp['id']))

            reverted_offers = cleanup_orphaned_offers_for_slot(
                cursor,
                lecturer_profile_id=lp['id'],
                slot_date=slot_row['slot_date'],
                start_time_val=slot_row['start_time'],
                end_time_val=slot_row['end_time'],
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    for rev in reverted_offers:
        create_notification(
            user_id=rev['student_user_id'],
            title="Waiting List Offer Updated",
            body=f"The offered slot on {rev['preferred_date']} is no longer available. You remain at the front of the waiting list.",
            notif_type="WAITING_LIST",
            reference_id=rev['id'],
            reference_type="waiting_list"
        )
        sse_manager.publish(
            event_name="waiting_list.updated",
            section="waiting_list",
            entity_id=rev['id'],
            data={"status": "WAITING"}
        )

    return success_response(message="Slot deleted successfully")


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
        return error_response("Booking is temporarily unavailable", "DATABASE_UNAVAILABLE", 503)

    try:
        consultation_date = date.fromisoformat(consultation_date).isoformat()
        start = time.fromisoformat(start_time)
        end = time.fromisoformat(end_time)
        if start.tzinfo or end.tzinfo or start >= end:
            raise ValueError
    except (TypeError, ValueError):
        return error_response("Invalid date or time range", "VALIDATION_ERROR", 400)

    start_time = start.isoformat()
    end_time = end.isoformat()

    # Block booking slots in the past (Malaysia Time UTC+8; relaxed in test mode)
    import os
    is_testing_env = bool(
        (current_app and current_app.config.get('TESTING')) or
        os.getenv('FLASK_ENV') == 'testing' or
        os.getenv('TESTING') == '1' or
        os.getenv('ALLOW_DEV_TEST_TOKENS') == '1'
    )
    if not is_testing_env:
        myt = timezone(timedelta(hours=8))
        now_myt = datetime.now(myt)
        consult_date_obj = date.fromisoformat(consultation_date)
        if consult_date_obj < now_myt.date() or (consult_date_obj == now_myt.date() and start <= now_myt.time()):
            return error_response("Cannot book a consultation in the past.", "PAST_BOOKING_NOT_ALLOWED", 400)

    try:
        with get_db_cursor(commit=True) as cursor:
            # Serialize bookings for either participant. Always lock the lecturer first.
            cursor.execute(
                "SELECT id, office_location FROM lecturer_profiles WHERE id = %s FOR UPDATE",
                (lecturer_profile_id,),
            )
            lecturer = cursor.fetchone()
            if not lecturer:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s FOR UPDATE", (user_id,))
            student = cursor.fetchone()
            if not student:
                return error_response("Student profile not found", "NOT_FOUND", 404)
            student_profile_id = student['id']

            if slot_id is not None:
                cursor.execute("""
                    SELECT id
                    FROM consultation_slots
                    WHERE id = %s AND lecturer_profile_id = %s AND is_available = TRUE
                      AND slot_date = %s AND start_time = %s AND end_time = %s
                    FOR UPDATE
                """, (slot_id, lecturer_profile_id, consultation_date, start_time, end_time))
                if not cursor.fetchone():
                    return error_response("The selected slot is no longer available for this booking", "SLOT_UNAVAILABLE", 409)
            else:
                # Auto-link matching available slot so it is marked unavailable upon booking
                cursor.execute("""
                    SELECT id
                    FROM consultation_slots
                    WHERE lecturer_profile_id = %s AND is_available = TRUE
                      AND slot_date = %s AND start_time = %s AND end_time = %s
                    LIMIT 1
                    FOR UPDATE
                """, (lecturer_profile_id, consultation_date, start_time, end_time))
                matched_slot = cursor.fetchone()
                if matched_slot:
                    slot_id = matched_slot['id']

            # 2. Check conflict prevention
            has_conflict, conflict_reason = check_booking_conflict(
                cursor,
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

            if not venue_or_link:
                if mode == 'PHYSICAL':
                    venue_or_link = lecturer['office_location'] or 'To be confirmed by lecturer'
                else:
                    venue_or_link = None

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
            if slot_id is not None:
                cursor.execute("UPDATE consultation_slots SET is_available = FALSE WHERE id = %s", (slot_id,))

            # 4b. Clean up any matching waiting list entries (mark booking student's own entry ACCEPTED; revert other orphaned offers)
            reverted_waitlist_offers = cleanup_orphaned_offers_for_slot(
                cursor,
                lecturer_profile_id=lecturer_profile_id,
                slot_date=consultation_date,
                start_time_val=start_time,
                end_time_val=end_time,
                booked_by_student_profile_id=student_profile_id,
            )

            # 5. Create in-app notification for the lecturer
            cursor.execute("""
                SELECT lp.user_id, u.full_name as lecturer_name, u.fcm_token
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                WHERE lp.id = %s
            """, (lecturer_profile_id,))
            lecturer_user = cursor.fetchone()
            lecturer_name = lecturer_user['lecturer_name'] if lecturer_user else "Lecturer"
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
                if lecturer_user.get('fcm_token'):
                    try:
                        send_push_notification(
                            lecturer_user['fcm_token'],
                            "New Consultation Request",
                            f"Student {g.current_user['full_name']} requested a consultation on {consultation_date} ({title}).",
                            data={'type': 'BOOKING', 'reference_id': str(consultation_id), 'reference_type': 'consultation'}
                        )
                    except Exception as push_err:
                        logger.warning(f"FCM push notification failed: {push_err}")
    except Exception:
        current_app.logger.exception("Consultation booking failed")
        return error_response("Could not save the consultation booking", "SERVER_ERROR", 500)

    # Notify any other waiting-list student whose offer was taken by a direct booking
    for rev in reverted_waitlist_offers:
        create_notification(
            user_id=rev['student_user_id'],
            title="Waiting List Offer Updated",
            body=f"The offered slot on {rev['preferred_date']} was booked by another student. You remain at the front of the waiting list.",
            notif_type="WAITING_LIST",
            reference_id=rev['id'],
            reference_type="waiting_list"
        )
        sse_manager.publish(
            event_name="waiting_list.updated",
            section="waiting_list",
            entity_id=rev['id'],
            data={"status": "WAITING"}
        )

    # Send admin notifications only after the booking has committed.
    notify_admins(
        title="New Consultation Booking",
        body=f"Student {g.current_user.get('full_name')} booked a consultation with {lecturer_name} on {consultation_date} ({title}).",
        notif_type="BOOKING",
        reference_id=consultation_id,
        reference_type="consultation"
    )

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
        with get_db_cursor(commit=True) as cursor:
            # Auto-cancel any PENDING consultation whose appointment datetime has passed
            auto_cancel_past_pending_consultations(cursor)
            # Auto-delete past availability slots (preserves slots with active consultations)
            auto_delete_past_slots(cursor)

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
                       cat.name AS category_name,
                       f.id AS feedback_id,
                       (CASE WHEN f.id IS NOT NULL THEN TRUE ELSE FALSE END) AS has_feedback,
                       f.rating AS feedback_rating,
                       f.comments AS feedback_comments
                FROM consultations c
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                JOIN users u ON lp.user_id = u.id
                LEFT JOIN categories cat ON c.category_id = cat.id
                LEFT JOIN feedback f ON f.consultation_id = c.id
                WHERE c.student_profile_id = %s
            """
            params = [sp['id']]
            if status_filter:
                query += " AND c.status = %s"
                params.append(status_filter.upper())

            query += " ORDER BY c.consultation_date DESC, c.start_time DESC"
            cursor.execute(query, params)
            consultations = cursor.fetchall()

            # Decorate each consultation with derived status and cancellation lifecycle rules
            # timezone helper
            from datetime import datetime, timedelta, timezone
            from flask import current_app
            myt = timezone(timedelta(hours=8))
            now_myt = datetime.now(myt)
            cutoff_minutes = _get_cancel_cutoff_minutes()

            for c in consultations:
                raw_status = c.get('status', 'PENDING')
                can_cancel = False
                derived_status = raw_status
                cancellation_blocked_reason = None

                try:
                    date_str = str(c['consultation_date']).split('T')[0]
                    time_val = c['start_time']
                    if hasattr(time_val, 'total_seconds'):
                        total_sec = int(time_val.total_seconds())
                        h, rem = divmod(total_sec, 3600)
                        m = rem // 60
                        time_str = f"{h:02d}:{m:02d}:00"
                    else:
                        time_str = str(time_val).strip()
                        if len(time_str) == 5:
                            time_str += ":00"
                        else:
                            time_str = time_str[:8]
                    consult_dt_naive = datetime.strptime(f"{date_str} {time_str}", "%Y-%m-%d %H:%M:%S")
                    consult_dt_myt = consult_dt_naive.replace(tzinfo=myt)
                    cutoff_dt = consult_dt_myt - timedelta(minutes=cutoff_minutes)

                    is_past = (now_myt >= consult_dt_myt)
                    is_past_cutoff = (now_myt >= cutoff_dt)

                    if raw_status == 'APPROVED':
                        if is_past:
                            derived_status = "APPROVED"
                            can_cancel = False
                            cancellation_blocked_reason = "This consultation has already taken place."
                        elif is_past_cutoff:
                            derived_status = "APPROVED"
                            can_cancel = False
                            cancellation_blocked_reason = "Cancellation is no longer available. Please contact your lecturer."
                        else:
                            derived_status = "APPROVED"
                            can_cancel = True
                    elif raw_status == 'PENDING':
                        if is_past:
                            derived_status = "EXPIRED"
                            can_cancel = False
                            cancellation_blocked_reason = "The appointment time has passed."
                        else:
                            derived_status = "PENDING"
                            can_cancel = True
                    elif raw_status == 'COMPLETED':
                        derived_status = "COMPLETED"
                        can_cancel = False
                        cancellation_blocked_reason = "Completed sessions cannot be cancelled."
                    else:
                        can_cancel = False
                except Exception as parse_err:
                    can_cancel = (raw_status in ('PENDING', 'APPROVED'))

                c['can_cancel'] = can_cancel
                c['derived_status'] = derived_status
                c['cancellation_blocked_reason'] = cancellation_blocked_reason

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
        with get_db_cursor(commit=True) as cursor:
            # Auto-cancel any PENDING consultation whose appointment datetime has passed
            auto_cancel_past_pending_consultations(cursor)
            # Auto-delete past availability slots (preserves slots with active consultations)
            auto_delete_past_slots(cursor)

            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            query = """
                SELECT c.id, c.title, c.description, c.consultation_date, c.start_time, c.end_time,
                       c.mode, c.meeting_link_or_venue, c.status, c.rejection_reason, c.cancellation_reason,
                       c.created_at,
                       u.id AS student_user_id, u.full_name AS student_name, u.email AS student_email,
                       sp.id AS student_profile_id, sp.student_id_number, sp.program, sp.faculty,
                       cat.name AS category_name
                FROM consultations c
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN users u ON sp.user_id = u.id
                LEFT JOIN categories cat ON c.category_id = cat.id
                WHERE c.lecturer_profile_id = %s
            """
            params = [lp['id']]
            if status_filter and status_filter.upper() != 'ALL':
                query += " AND c.status = %s"
                params.append(status_filter.upper())

            query += " ORDER BY c.consultation_date DESC, c.start_time DESC"
            cursor.execute(query, params)
            consultations = cursor.fetchall()

            # Decorate each consultation with derived status and cancellation lifecycle rules
            # timezone helper
            from datetime import datetime, timedelta, timezone
            from flask import current_app
            myt = timezone(timedelta(hours=8))
            now_myt = datetime.now(myt)
            cutoff_minutes = _get_cancel_cutoff_minutes()

            for c in consultations:
                raw_status = c.get('status', 'PENDING')
                can_cancel = False
                derived_status = raw_status
                cancellation_blocked_reason = None

                try:
                    date_str = str(c['consultation_date']).split('T')[0]
                    time_val = c['start_time']
                    if hasattr(time_val, 'total_seconds'):
                        total_sec = int(time_val.total_seconds())
                        h, rem = divmod(total_sec, 3600)
                        m = rem // 60
                        time_str = f"{h:02d}:{m:02d}:00"
                    else:
                        time_str = str(time_val).strip()
                        if len(time_str) == 5:
                            time_str += ":00"
                        else:
                            time_str = time_str[:8]
                    consult_dt_naive = datetime.strptime(f"{date_str} {time_str}", "%Y-%m-%d %H:%M:%S")
                    consult_dt_myt = consult_dt_naive.replace(tzinfo=myt)
                    cutoff_dt = consult_dt_myt - timedelta(minutes=cutoff_minutes)

                    is_past = (now_myt >= consult_dt_myt)
                    is_past_cutoff = (now_myt >= cutoff_dt)

                    if raw_status == 'APPROVED':
                        if is_past:
                            derived_status = "APPROVED"
                            can_cancel = False
                            cancellation_blocked_reason = "This consultation has already taken place."
                        elif is_past_cutoff:
                            derived_status = "APPROVED"
                            can_cancel = False
                            cancellation_blocked_reason = "Cancellation is no longer available. Please contact your lecturer."
                        else:
                            derived_status = "APPROVED"
                            can_cancel = True
                    elif raw_status == 'PENDING':
                        if is_past:
                            derived_status = "EXPIRED"
                            can_cancel = False
                            cancellation_blocked_reason = "The appointment time has passed."
                        else:
                            derived_status = "PENDING"
                            can_cancel = True
                    elif raw_status == 'COMPLETED':
                        derived_status = "COMPLETED"
                        can_cancel = False
                        cancellation_blocked_reason = "Completed sessions cannot be cancelled."
                    else:
                        can_cancel = False
                except Exception as parse_err:
                    can_cancel = (raw_status in ('PENDING', 'APPROVED'))

                c['can_cancel'] = can_cancel
                c['derived_status'] = derived_status
                c['cancellation_blocked_reason'] = cancellation_blocked_reason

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
        return error_response("Consultation updates are temporarily unavailable", "DATABASE_UNAVAILABLE", 503)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id FROM lecturer_profiles WHERE user_id = %s FOR UPDATE", (user_id,))
            lp = cursor.fetchone()
            if not lp:
                return error_response("Lecturer profile not found", "NOT_FOUND", 404)

            # Get consultation details
            cursor.execute("""
                SELECT c.*
                FROM consultations c
                WHERE c.id = %s AND c.lecturer_profile_id = %s
                FOR UPDATE
            """, (consultation_id, lp['id']))
            consultation = cursor.fetchone()

            if not consultation:
                return error_response("Consultation not found or unauthorized", "NOT_FOUND", 404)

            if new_status in ('APPROVED', 'REJECTED'):
                if consultation['status'] != 'PENDING':
                    return error_response("Only pending requests can be approved or rejected", "INVALID_STATE", 409)

                # Prevent approving or rejecting a consultation whose scheduled date/time has already passed
                try:
                    myt = timezone(timedelta(hours=8))
                    now_myt = datetime.now(myt)
                    date_str = str(consultation['consultation_date']).split('T')[0]
                    time_val = consultation.get('end_time') or consultation.get('start_time') or '23:59:59'
                    time_str = str(time_val)
                    if len(time_str.split(':')) == 2:
                        time_str += ':00'
                    consult_dt_myt = datetime.strptime(f"{date_str} {time_str}", "%Y-%m-%d %H:%M:%S").replace(tzinfo=myt)
                    if now_myt >= consult_dt_myt:
                        return error_response(
                            f"Cannot {new_status.lower()} this consultation because its scheduled appointment date ({date_str}) has already passed.",
                            "CONSULTATION_EXPIRED",
                            400
                        )
                except Exception as dt_err:
                    logger.warning(f"Failed to check consultation expiration: {dt_err}")
            elif new_status in ('COMPLETED', 'NO_SHOW'):
                if consultation['status'] != 'APPROVED':
                    return error_response(
                        f"Only approved consultations can be marked as {new_status}.",
                        "INVALID_STATE",
                        409
                    )

            cursor.execute(
                "SELECT user_id FROM student_profiles WHERE id = %s FOR UPDATE",
                (consultation['student_profile_id'],),
            )
            student = cursor.fetchone()

            # Conflict validation if approving
            if new_status == 'APPROVED':
                has_conflict, conflict_reason = check_booking_conflict(
                    cursor,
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

            # If rejected, release the slot (by slot_id or matching date/time) and offer to waiting list
            offered_waitlist_entry = None
            if new_status == 'REJECTED':
                if consultation.get('slot_id'):
                    cursor.execute("UPDATE consultation_slots SET is_available = TRUE WHERE id = %s", (consultation['slot_id'],))
                else:
                    cursor.execute("""
                        UPDATE consultation_slots
                        SET is_available = TRUE
                        WHERE lecturer_profile_id = %s AND slot_date = %s AND start_time = %s AND end_time = %s
                    """, (consultation['lecturer_profile_id'], consultation['consultation_date'], consultation['start_time'], consultation['end_time']))

                offered_waitlist_entry = offer_slot_to_waiting_list(
                    cursor,
                    lecturer_profile_id=consultation['lecturer_profile_id'],
                    slot_date=consultation['consultation_date'],
                    start_time_val=consultation['start_time'],
                    end_time_val=consultation['end_time'],
                )

            # Send Notification to Student
            cursor.execute("""
                SELECT u.fcm_token FROM users u WHERE u.id = %s
            """, (student['user_id'],))
            stu_fcm = cursor.fetchone()

            cursor.execute("""
                INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                VALUES (%s, %s, %s, 'BOOKING', %s, 'consultation')
            """, (
                student['user_id'],
                f"Consultation {new_status.title()}",
                f"Your consultation '{consultation['title']}' on {consultation['consultation_date']} was {new_status.lower()}."
                + (f" Reason: {rejection_reason}" if rejection_reason else ""),
                consultation_id
            ))
            if stu_fcm and stu_fcm.get('fcm_token'):
                try:
                    send_push_notification(
                        stu_fcm['fcm_token'],
                        f"Consultation {new_status.title()}",
                        f"Your consultation '{consultation['title']}' on {consultation['consultation_date']} was {new_status.lower()}.",
                        data={'type': 'BOOKING', 'reference_id': str(consultation_id), 'reference_type': 'consultation'}
                    )
                except Exception as push_err:
                    logger.warning(f"FCM push notification to student failed: {push_err}")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    # Notify waiting-list student (with FCM push) + Admin SSE after commit
    if offered_waitlist_entry:
        create_notification(
            user_id=offered_waitlist_entry['student_user_id'],
            title="Consultation Slot Available!",
            body=(
                f"A consultation slot on {offered_waitlist_entry['preferred_date']} "
                f"({offered_waitlist_entry['offered_start_time'][:5]} - {offered_waitlist_entry['offered_end_time'][:5]}) "
                f"has opened up. Please review and accept your offer."
            ),
            notif_type="WAITING_LIST",
            reference_id=offered_waitlist_entry['id'],
            reference_type="waiting_list"
        )
        sse_manager.publish(
            event_name="waiting_list.updated",
            section="waiting_list",
            entity_id=offered_waitlist_entry['id'],
            data={"status": "OFFERED", "preferred_date": offered_waitlist_entry['preferred_date']}
        )

    notify_admins(
        title=f"Consultation {new_status.title()}",
        body=f"{g.current_user.get('full_name', 'Lecturer')} updated consultation '{consultation.get('title')}' to {new_status}.",
        notif_type="BOOKING",
        reference_id=consultation_id,
        reference_type="consultation"
    )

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


@consultation_bp.route('/<int:consultation_id>/cancel', methods=['PUT'])
@token_required
def cancel_consultation(consultation_id):
    """
    Student or Lecturer cancels a consultation with a reason.
    Frees up the slot for other students.

    For students, enforces:
      - Ownership check (student owns the consultation)
      - Status check (only PENDING or APPROVED can be cancelled)
      - Cutoff check (must cancel at least CANCEL_CUTOFF_HOURS before start, MYT)
    """
    import os
    from datetime import datetime, timedelta, timezone
    # timezone helper

    user_id = g.current_user['id']
    role_name = g.current_user['role_name']
    data = request.get_json() or {}
    cancellation_reason = (data.get('cancellation_reason') or '').strip()

    if not cancellation_reason:
        return error_response("Cancellation reason is required", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Cancellation is temporarily unavailable", "DATABASE_UNAVAILABLE", 503)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT c.*, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id,
                       sp.id AS sp_id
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

            # Ownership check for students: verify student_profile_id matches
            if role_name == 'STUDENT':
                cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (user_id,))
                sp_row = cursor.fetchone()
                if not sp_row or sp_row['id'] != consultation['student_profile_id']:
                    return error_response("Unauthorized to cancel this consultation", "FORBIDDEN", 403)

            # Status check: only PENDING or APPROVED can be cancelled
            if consultation['status'] not in ('PENDING', 'APPROVED'):
                return error_response(
                    f"Cannot cancel a consultation that is already {consultation['status'].lower()}.",
                    "INVALID_STATE",
                    400
                )

            # Datetime / cutoff checks (applies to students; lecturers bypass cutoff)
            if role_name == 'STUDENT':
                try:
                    myt = timezone(timedelta(hours=8))
                    now_myt = datetime.now(myt)

                    # Build consultation start datetime in MYT
                    date_str = str(consultation['consultation_date'])
                    time_str = str(consultation['start_time'])
                    # Handle timedelta from MySQL TIME column
                    if hasattr(consultation['start_time'], 'total_seconds'):
                        total_sec = int(consultation['start_time'].total_seconds())
                        h, rem = divmod(total_sec, 3600)
                        m = rem // 60
                        time_str = f"{h:02d}:{m:02d}:00"
                    # Normalise date portion (strip any T part from ISO string)
                    date_part = date_str.split('T')[0] if 'T' in date_str else date_str
                    consult_dt_naive = datetime.strptime(f"{date_part} {time_str[:8]}", "%Y-%m-%d %H:%M:%S")
                    consult_dt_myt = consult_dt_naive.replace(tzinfo=myt)

                    # Fetch cutoff minutes (default 120 = 2 hours)
                    cutoff_minutes = _get_cancel_cutoff_minutes()

                    cutoff_dt = consult_dt_myt - timedelta(minutes=cutoff_minutes)

                    # If consultation has already started or ended
                    if now_myt >= consult_dt_myt:
                        return error_response(
                            "This consultation has already begun or ended.",
                            "CONSULTATION_STARTED",
                            422
                        )

                    # If past the cancellation cutoff window (enforced for APPROVED bookings; PENDING requests can be cancelled anytime before start)
                    if consultation['status'] == 'APPROVED' and now_myt >= cutoff_dt:
                        return error_response(
                            "Cancellation is no longer available. Please contact your lecturer.",
                            "CANCEL_CUTOFF_PASSED",
                            422
                        )
                except (ValueError, KeyError, TypeError) as dt_err:
                    # If datetime parsing fails, log and allow cancellation to proceed
                    import logging
                    logging.getLogger(__name__).warning(f"Datetime parse error in cancel: {dt_err}")

            # Update status to CANCELLED
            cursor.execute("""
                UPDATE consultations
                SET status = 'CANCELLED',
                    cancellation_reason = %s
                WHERE id = %s AND status IN ('PENDING', 'APPROVED')
            """, (cancellation_reason, consultation_id))
            if cursor.rowcount == 0:
                return error_response("The consultation has already changed", "INVALID_STATE", 409)

            # Free up slot (by slot_id or matching date/time) and offer to waiting list
            cancel_offered_entry = None
            if consultation.get('slot_id'):
                cursor.execute("UPDATE consultation_slots SET is_available = TRUE WHERE id = %s", (consultation['slot_id'],))
            else:
                cursor.execute("""
                    UPDATE consultation_slots
                    SET is_available = TRUE
                    WHERE lecturer_profile_id = %s AND slot_date = %s AND start_time = %s AND end_time = %s
                """, (consultation['lecturer_profile_id'], consultation['consultation_date'], consultation['start_time'], consultation['end_time']))

            # Check waiting list: offer the freed slot (with its exact time window) to the best conflict-free queued student
            cancel_offered_entry = offer_slot_to_waiting_list(
                cursor,
                lecturer_profile_id=consultation['lecturer_profile_id'],
                slot_date=consultation['consultation_date'],
                start_time_val=consultation['start_time'],
                end_time_val=consultation['end_time'],
            )

            # Notify the other party (or both if cancelled by ADMIN)
            notify_targets = (
                [consultation['lecturer_user_id']] if role_name == 'STUDENT'
                else [consultation['student_user_id']] if role_name == 'LECTURER'
                else [consultation['student_user_id'], consultation['lecturer_user_id']]
            )
            for notify_user_id in notify_targets:
                cursor.execute("SELECT u.fcm_token FROM users u WHERE u.id = %s", (notify_user_id,))
                target_fcm = cursor.fetchone()

                cursor.execute("""
                    INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                    VALUES (%s, %s, %s, 'BOOKING', %s, 'consultation')
                """, (
                    notify_user_id,
                    "Consultation Cancelled",
                    f"Consultation '{consultation['title']}' on {consultation['consultation_date']} was cancelled by {g.current_user['full_name']}. Reason: {cancellation_reason}",
                    consultation_id
                ))
                if target_fcm and target_fcm.get('fcm_token'):
                    try:
                        send_push_notification(
                            target_fcm['fcm_token'],
                            "Consultation Cancelled",
                            f"Consultation '{consultation['title']}' on {consultation['consultation_date']} was cancelled by {g.current_user['full_name']}.",
                            data={'type': 'BOOKING', 'reference_id': str(consultation_id), 'reference_type': 'consultation'}
                        )
                    except Exception as push_err:
                        logger.warning(f"FCM push notification for cancel failed: {push_err}")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    # Notify waiting-list student (in-app + FCM push) + Admin SSE if slot was offered
    if cancel_offered_entry:
        create_notification(
            user_id=cancel_offered_entry['student_user_id'],
            title="Consultation Slot Available!",
            body=(
                f"A consultation slot on {cancel_offered_entry['preferred_date']} "
                f"({cancel_offered_entry['offered_start_time'][:5]} - {cancel_offered_entry['offered_end_time'][:5]}) "
                f"has opened up. Please review and accept your offer."
            ),
            notif_type="WAITING_LIST",
            reference_id=cancel_offered_entry['id'],
            reference_type="waiting_list"
        )
        sse_manager.publish(
            event_name="waiting_list.updated",
            section="waiting_list",
            entity_id=cancel_offered_entry['id'],
            data={"status": "OFFERED", "preferred_date": cancel_offered_entry['preferred_date']}
        )

    # Notify Administrators of cancellation
    notify_admins(
        title="Consultation Cancelled",
        body=f"Consultation '{consultation['title']}' on {consultation['consultation_date']} was cancelled by {g.current_user['full_name']}. Reason: {cancellation_reason}",
        notif_type="BOOKING",
        reference_id=consultation_id,
        reference_type="consultation"
    )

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
        with get_db_cursor(commit=True) as cursor:
            # Auto-cancel any PENDING consultation whose appointment datetime has passed
            auto_cancel_past_pending_consultations(cursor)
            # Auto-delete past availability slots (preserves slots with active consultations)
            auto_delete_past_slots(cursor)

            query = """
                SELECT c.id, c.title, c.description, c.consultation_date, c.start_time, c.end_time,
                       c.mode, c.meeting_link_or_venue, c.status, c.rejection_reason, c.cancellation_reason,
                       c.created_at,
                       u_stu.full_name AS student_name, u_stu.email AS student_email,
                       sp.student_id_number, sp.program, sp.faculty,
                       u_lec.full_name AS lecturer_name, u_lec.email AS lecturer_email,
                       lp.title AS lecturer_title, lp.department,
                       cat.name AS category_name,
                       att.status AS attendance_status,
                       cc.case_number, cc.id AS case_id, cc.status AS case_status
                FROM consultations c
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                JOIN users u_lec ON lp.user_id = u_lec.id
                LEFT JOIN categories cat ON c.category_id = cat.id
                LEFT JOIN attendance att ON att.consultation_id = c.id
                LEFT JOIN consultation_cases cc ON cc.initial_consultation_id = c.id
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

