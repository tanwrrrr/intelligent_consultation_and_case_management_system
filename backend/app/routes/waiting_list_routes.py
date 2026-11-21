from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.booking_service import check_booking_conflict
from app.services.sse_service import sse_manager
from app.services.notification_service import create_notification, notify_admins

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

    from datetime import date as dt_date, time as dt_time, datetime as dt_datetime, timezone, timedelta
    try:
        pref_d = dt_date.fromisoformat(str(preferred_date)[:10])
        s_parts = str(preferred_time_start).strip().split(':')
        e_parts = str(preferred_time_end).strip().split(':')
        s_t = dt_time(int(s_parts[0]), int(s_parts[1]), int(s_parts[2]) if len(s_parts) > 2 else 0)
        e_t = dt_time(int(e_parts[0]), int(e_parts[1]), int(e_parts[2]) if len(e_parts) > 2 else 0)
        if s_t >= e_t:
            return error_response("Preferred start time must be earlier than end time.", "INVALID_TIME_RANGE", 400)
        myt = timezone(timedelta(hours=8))
        now_myt = dt_datetime.now(myt)
        if pref_d < now_myt.date() or (pref_d == now_myt.date() and e_t <= now_myt.time()):
            return error_response("Cannot join waiting list for a date or time that has already passed.", "PAST_DATE_NOT_ALLOWED", 400)
        preferred_date = pref_d.isoformat()
        preferred_time_start = s_t.isoformat()
        preferred_time_end = e_t.isoformat()
    except (ValueError, TypeError, IndexError):
        return error_response("Invalid preferred date or time format.", "VALIDATION_ERROR", 400)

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

            # 2. Check if already waiting/offered for same lecturer & date
            cursor.execute("""
                SELECT id FROM waiting_list
                WHERE student_profile_id = %s AND lecturer_profile_id = %s AND preferred_date = %s AND status IN ('WAITING', 'OFFERED')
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
                create_notification(
                    user_id=lec_row['user_id'],
                    title="New Student on Waiting List",
                    body=f"{g.current_user['full_name']} joined waiting list (Position #{next_pos}) for {preferred_date}.",
                    notif_type="WAITING_LIST",
                    reference_id=waitlist_id,
                    reference_type="waiting_list"
                )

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
        with get_db_cursor(commit=True) as cursor:
            # Lazy expiry: Auto-expire any past waiting list entries in Asia/Kuala_Lumpur
            # timezone helper
            from datetime import datetime, timezone, timedelta
            myt = timezone(timedelta(hours=8))
            now_myt = datetime.now(myt)
            today_date = now_myt.date()
            current_time = now_myt.time()

            cursor.execute('''
                UPDATE waiting_list
                SET status = 'EXPIRED'
                WHERE status IN ('WAITING', 'OFFERED')
                  AND (
                      preferred_date < %s
                      OR (preferred_date = %s AND preferred_time_end <= %s)
                  )
            ''', (today_date, today_date, current_time))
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
                SELECT wl.id, wl.lecturer_profile_id, wl.preferred_date, wl.queue_position, wl.status
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                WHERE wl.id = %s AND sp.user_id = %s
            """, (waitlist_id, user_id))
            item = cursor.fetchone()

            if not item:
                return error_response("Waiting list entry not found", "NOT_FOUND", 404)

            if item['status'] == 'EXPIRED':
                return error_response("Cannot leave queue for an expired consultation time.", "INVALID_STATE", 400)

            if item['status'] != 'WAITING':
                return error_response(f"Cannot leave queue with status {item['status']}.", "INVALID_STATE", 400)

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
@waiting_list_bp.route('/<int:waitlist_id>/decline', methods=['POST'])
@token_required
@require_roles('STUDENT')
def decline_offered_slot(waitlist_id):
    """Student declines an offered slot -> marks REMOVED and notifies next in queue."""
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Offer declined (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("""
                SELECT wl.id, wl.lecturer_profile_id, wl.preferred_date
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                WHERE wl.id = %s AND sp.user_id = %s AND wl.status = 'OFFERED'
            """, (waitlist_id, user_id))
            offer = cursor.fetchone()
            if not offer:
                return error_response("Offered slot not found or no longer active", "NOT_FOUND", 404)

            cursor.execute(
                "UPDATE waiting_list SET status = 'REMOVED' WHERE id = %s AND status = 'OFFERED'",
                (waitlist_id,),
            )
            if cursor.rowcount == 0:
                return error_response("Offered slot is no longer active", "INVALID_STATE", 409)

            cursor.execute("""
                SELECT wl.id, sp.user_id AS student_user_id
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                WHERE wl.lecturer_profile_id = %s
                  AND wl.preferred_date = %s
                  AND wl.status = 'WAITING'
                ORDER BY wl.queue_position ASC
                LIMIT 1
            """, (offer['lecturer_profile_id'], offer['preferred_date']))
            next_student = cursor.fetchone()
            if next_student:
                cursor.execute("UPDATE waiting_list SET status = 'OFFERED' WHERE id = %s", (next_student['id'],))
                create_notification(
                    user_id=next_student['student_user_id'],
                    title="Consultation Slot Available!",
                    body=f"A consultation slot on {offer['preferred_date']} has opened up. Please review and accept your offer.",
                    notif_type="WAITING_LIST",
                    reference_id=next_student['id'],
                    reference_type="waiting_list"
                )
            return success_response(message="Offer declined successfully.")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


@waiting_list_bp.route('/<int:waitlist_id>/accept', methods=['POST'])
@token_required
@require_roles('STUDENT')
def accept_offered_slot(waitlist_id=None):
    """
    Student accepts an offered slot from the waiting list -> creates a confirmed booking,
    links & marks the matching consultation_slot unavailable, and notifies the lecturer + admin.
    """
    from datetime import datetime as dt_datetime, timezone, timedelta

    user_id = g.current_user['id']
    data = request.get_json() or {}
    waitlist_id = waitlist_id or data.get('waitlist_id')

    if not waitlist_id:
        return error_response("waitlist_id is required", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Booking is temporarily unavailable", "DATABASE_UNAVAILABLE", 503)

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT wl.id, wl.student_profile_id, wl.lecturer_profile_id, wl.preferred_date,
                       wl.preferred_time_start, wl.preferred_time_end, wl.category_id, wl.reason,
                       lp.user_id AS lecturer_user_id, lp.office_location
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                JOIN lecturer_profiles lp ON wl.lecturer_profile_id = lp.id
                WHERE wl.id = %s AND sp.user_id = %s AND wl.status = 'OFFERED'
            """, (waitlist_id, user_id))
            offer = cursor.fetchone()

        if not offer:
            return error_response("Offered waiting list slot not found or expired", "NOT_FOUND", 404)

        # Verify offered slot has not expired in Malaysia Time (UTC+8)
        myt = timezone(timedelta(hours=8))
        now_myt = dt_datetime.now(myt)
        offer_date_str = str(offer['preferred_date'])[:10]
        end_t_str = str(offer['preferred_time_end'])
        if hasattr(offer['preferred_time_end'], 'total_seconds'):
            tot = int(offer['preferred_time_end'].total_seconds())
            h, rem = divmod(tot, 3600)
            end_t_str = f"{h:02d}:{rem // 60:02d}:{rem % 60:02d}"
        offer_end_dt = dt_datetime.strptime(f"{offer_date_str} {end_t_str[:8]}", "%Y-%m-%d %H:%M:%S").replace(tzinfo=myt)
        if now_myt >= offer_end_dt:
            with get_db_cursor(commit=True) as cursor:
                cursor.execute("UPDATE waiting_list SET status = 'EXPIRED' WHERE id = %s", (waitlist_id,))
            return error_response("This waiting list offer has expired.", "OFFER_EXPIRED", 400)

        with get_db_cursor(commit=True) as cursor:
            # Follow the same participant lock order as a standard booking.
            cursor.execute(
                "SELECT id FROM lecturer_profiles WHERE id = %s FOR UPDATE",
                (offer['lecturer_profile_id'],),
            )
            cursor.fetchone()
            cursor.execute(
                "SELECT id FROM student_profiles WHERE id = %s FOR UPDATE",
                (offer['student_profile_id'],),
            )
            cursor.fetchone()
            cursor.execute(
                "SELECT id FROM waiting_list WHERE id = %s AND status = 'OFFERED' FOR UPDATE",
                (waitlist_id,),
            )
            if not cursor.fetchone():
                return error_response("Offered waiting list slot is no longer active", "NOT_FOUND", 404)

            has_conflict, reason = check_booking_conflict(
                cursor, offer['lecturer_profile_id'], offer['student_profile_id'],
                offer['preferred_date'], offer['preferred_time_start'], offer['preferred_time_end'],
            )
            if has_conflict:
                return error_response(reason, "SCHEDULE_CONFLICT", 409)

            # Match and lock an available consultation_slot on that date/time (if any) so it disappears from open slots
            cursor.execute("""
                SELECT id FROM consultation_slots
                WHERE lecturer_profile_id = %s
                  AND slot_date = %s
                  AND is_available = TRUE
                  AND start_time < %s AND end_time > %s
                ORDER BY start_time ASC
                LIMIT 1
                FOR UPDATE
            """, (offer['lecturer_profile_id'], offer['preferred_date'], offer['preferred_time_end'], offer['preferred_time_start']))
            matched_slot = cursor.fetchone()
            matched_slot_id = matched_slot['id'] if matched_slot else None

            venue = offer.get('office_location') or 'To be confirmed by lecturer'

            # Create consultation
            cursor.execute("""
                INSERT INTO consultations (
                    student_profile_id, lecturer_profile_id, slot_id, consultation_date,
                    start_time, end_time, category_id, title, description, mode, meeting_link_or_venue, status
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, 'PHYSICAL', %s, 'APPROVED')
            """, (
                offer['student_profile_id'], offer['lecturer_profile_id'], matched_slot_id, offer['preferred_date'],
                offer['preferred_time_start'], offer['preferred_time_end'], offer['category_id'],
                "Consultation (Claimed from Waiting List)", offer['reason'], venue
            ))
            consult_id = cursor.lastrowid

            if matched_slot_id:
                cursor.execute("UPDATE consultation_slots SET is_available = FALSE WHERE id = %s", (matched_slot_id,))

            # Update waiting list status
            cursor.execute("UPDATE waiting_list SET status = 'ACCEPTED' WHERE id = %s", (waitlist_id,))
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    # Notify lecturer & admins after commit
    student_name = g.current_user.get('full_name', 'A student')
    create_notification(
        user_id=offer['lecturer_user_id'],
        title="Waiting List Slot Claimed",
        body=f"{student_name} accepted the offered consultation slot on {offer_date_str} ({offer['preferred_time_start']} - {offer['preferred_time_end']}).",
        notif_type="BOOKING",
        reference_id=consult_id,
        reference_type="consultation"
    )
    notify_admins(
        title="Waiting List Slot Claimed",
        body=f"{student_name} claimed a waiting list slot on {offer_date_str}.",
        notif_type="WAITING_LIST",
        reference_id=consult_id,
        reference_type="consultation"
    )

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
