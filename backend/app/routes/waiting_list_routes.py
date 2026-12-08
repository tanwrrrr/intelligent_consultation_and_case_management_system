from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.booking_service import check_booking_conflict
from app.services.sse_service import sse_manager
from app.services.notification_service import create_notification, notify_admins
from app.services.waiting_list_service import (
    MYT,
    now_myt,
    format_time_str,
    expire_past_waiting_list,
    resequence_waiting_queue,
    offer_slot_to_waiting_list,
)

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
    Student joins the waiting list for a lecturer, date, and preferred time window when slots are full.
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

    from datetime import date as dt_date, time as dt_time
    try:
        pref_d = dt_date.fromisoformat(str(preferred_date)[:10])
        s_parts = str(preferred_time_start).strip().split(':')
        e_parts = str(preferred_time_end).strip().split(':')
        s_t = dt_time(int(s_parts[0]), int(s_parts[1]), int(s_parts[2]) if len(s_parts) > 2 else 0)
        e_t = dt_time(int(e_parts[0]), int(e_parts[1]), int(e_parts[2]) if len(e_parts) > 2 else 0)
        if s_t >= e_t:
            return error_response("Preferred start time must be earlier than end time.", "INVALID_TIME_RANGE", 400)
        cur_myt = now_myt()
        if pref_d < cur_myt.date() or (pref_d == cur_myt.date() and s_t <= cur_myt.time()):
            return error_response(
                "Cannot join waiting list for a date or start time that has already passed.",
                "PAST_DATE_NOT_ALLOWED",
                400,
            )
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

    lec_row = None
    try:
        with get_db_cursor(commit=True) as cursor:
            # 0. Expire any past waiting list entries first so stale rows from earlier today never block re-joining
            expire_past_waiting_list(cursor)

            # 1. Get student_profile_id
            cursor.execute("SELECT id FROM student_profiles WHERE user_id = %s", (user_id,))
            student_row = cursor.fetchone()
            if not student_row:
                return error_response("Student profile not found", "NOT_FOUND", 404)
            student_profile_id = student_row['id']

            # 2. Check if already waiting/offered for same lecturer on overlapping time window
            cursor.execute("""
                SELECT id, preferred_time_start, preferred_time_end, status
                FROM waiting_list
                WHERE student_profile_id = %s
                  AND lecturer_profile_id = %s
                  AND preferred_date = %s
                  AND status IN ('WAITING', 'OFFERED')
                  AND preferred_time_start < %s AND preferred_time_end > %s
                LIMIT 1
            """, (student_profile_id, lecturer_profile_id, preferred_date, preferred_time_end, preferred_time_start))
            existing_wl = cursor.fetchone()
            if existing_wl:
                ex_s = format_time_str(existing_wl['preferred_time_start'])[:5]
                ex_e = format_time_str(existing_wl['preferred_time_end'])[:5]
                return error_response(
                    f"You already have an active waiting list request ({ex_s} - {ex_e}) for this lecturer that overlaps with the selected time.",
                    "CONFLICT",
                    409,
                )

            # 3. Check if the student already has a PENDING/APPROVED consultation overlapping this time window
            cursor.execute("""
                SELECT id, start_time, end_time, status
                FROM consultations
                WHERE student_profile_id = %s
                  AND consultation_date = %s
                  AND status IN ('PENDING', 'APPROVED')
                  AND start_time < %s AND end_time > %s
                LIMIT 1
            """, (student_profile_id, preferred_date, preferred_time_end, preferred_time_start))
            stu_conflict = cursor.fetchone()
            if stu_conflict:
                cs = format_time_str(stu_conflict['start_time'])[:5]
                ce = format_time_str(stu_conflict['end_time'])[:5]
                return error_response(
                    f"You already have a {stu_conflict['status'].lower()} consultation scheduled from {cs} to {ce} on {preferred_date}.",
                    "SCHEDULE_CONFLICT",
                    409,
                )

            # 4. Calculate clean contiguous queue position
            resequence_waiting_queue(cursor, lecturer_profile_id, preferred_date)
            cursor.execute("""
                SELECT COALESCE(MAX(queue_position), 0) + 1 AS next_pos
                FROM waiting_list
                WHERE lecturer_profile_id = %s AND preferred_date = %s AND status = 'WAITING'
            """, (lecturer_profile_id, preferred_date))
            next_pos = cursor.fetchone()['next_pos']

            # 5. Insert waiting list record
            cursor.execute("""
                INSERT INTO waiting_list (
                    student_profile_id, lecturer_profile_id, preferred_date,
                    preferred_time_start, preferred_time_end, category_id, reason, status, queue_position
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, 'WAITING', %s)
            """, (student_profile_id, lecturer_profile_id, preferred_date, preferred_time_start, preferred_time_end, category_id, reason, next_pos))
            waitlist_id = cursor.lastrowid

            # 6. Fetch lecturer user_id for notification after commit
            cursor.execute("""
                SELECT lp.user_id, u.full_name
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                WHERE lp.id = %s
            """, (lecturer_profile_id,))
            lec_row = cursor.fetchone()
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    # Notify lecturer (in-app + FCM push) & Admin SSE after commit
    if lec_row:
        create_notification(
            user_id=lec_row['user_id'],
            title="New Student on Waiting List",
            body=f"{g.current_user['full_name']} joined waiting list (Position #{next_pos}) for {preferred_date} ({preferred_time_start[:5]} - {preferred_time_end[:5]}).",
            notif_type="WAITING_LIST",
            reference_id=waitlist_id,
            reference_type="waiting_list"
        )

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


# ---------------------------------------------------------------------------
# 2. LIST WAITING LIST (Role Based)
# ---------------------------------------------------------------------------
@waiting_list_bp.route('', methods=['GET'])
@token_required
def list_waiting_list():
    """
    Lists waiting list entries. Students see their own; Lecturers see requests for their slots.
    Active OFFERED & WAITING entries are prioritized at the top.
    """
    user_id = g.current_user['id']
    role = g.current_role or g.current_user.get('role_name')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"waiting_list": MOCK_WAITING_LIST}, message="Waiting list retrieved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # Lazy expiry + queue re-sequencing in MYT (UTC+8)
            expire_past_waiting_list(cursor)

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
                    ORDER BY FIELD(wl.status, 'OFFERED', 'WAITING', 'ACCEPTED', 'REMOVED', 'EXPIRED'),
                             wl.preferred_date ASC, wl.created_at DESC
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
                    ORDER BY FIELD(wl.status, 'OFFERED', 'WAITING', 'ACCEPTED', 'REMOVED', 'EXPIRED'),
                             wl.preferred_date ASC, wl.queue_position ASC
                """
                params = (user_id,)
            else:  # ADMIN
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
    If the entry is currently OFFERED, gracefully declines it and forwards the offer to the next eligible student.
    """
    user_id = g.current_user['id']

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Removed from waiting list (dev mode)")

    next_offered = None
    try:
        with get_db_cursor(commit=True) as cursor:
            expire_past_waiting_list(cursor)

            # Verify ownership
            cursor.execute("""
                SELECT wl.id, wl.lecturer_profile_id, wl.preferred_date,
                       wl.preferred_time_start, wl.preferred_time_end,
                       wl.queue_position, wl.status
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                WHERE wl.id = %s AND sp.user_id = %s
                FOR UPDATE
            """, (waitlist_id, user_id))
            item = cursor.fetchone()

            if not item:
                return error_response("Waiting list entry not found", "NOT_FOUND", 404)

            if item['status'] == 'EXPIRED':
                return error_response("Cannot leave queue for an expired consultation time.", "INVALID_STATE", 400)

            if item['status'] not in ('WAITING', 'OFFERED'):
                return error_response(f"Cannot leave queue with status {item['status']}.", "INVALID_STATE", 400)

            was_offered = (item['status'] == 'OFFERED')

            # Update status to REMOVED
            cursor.execute("UPDATE waiting_list SET status = 'REMOVED' WHERE id = %s", (waitlist_id,))

            # Re-sequence remaining WAITING queue cleanly
            resequence_waiting_queue(cursor, item['lecturer_profile_id'], item['preferred_date'])

            # If this was an OFFERED slot, pass the exact slot offer to the next eligible student
            if was_offered:
                next_offered = offer_slot_to_waiting_list(
                    cursor,
                    lecturer_profile_id=item['lecturer_profile_id'],
                    slot_date=item['preferred_date'],
                    start_time_val=item['preferred_time_start'],
                    end_time_val=item['preferred_time_end'],
                    exclude_waitlist_id=waitlist_id,
                )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    # Notify next student if offer was forwarded + publish SSE after commit
    sse_manager.publish(
        event_name="waiting_list.updated",
        section="waiting_list",
        entity_id=waitlist_id,
        data={"status": "REMOVED"}
    )
    if next_offered:
        create_notification(
            user_id=next_offered['student_user_id'],
            title="Consultation Slot Available!",
            body=(
                f"A consultation slot on {next_offered['preferred_date']} "
                f"({next_offered['offered_start_time'][:5]} - {next_offered['offered_end_time'][:5]}) "
                f"has opened up. Please review and accept your offer."
            ),
            notif_type="WAITING_LIST",
            reference_id=next_offered['id'],
            reference_type="waiting_list"
        )
        sse_manager.publish(
            event_name="waiting_list.updated",
            section="waiting_list",
            entity_id=next_offered['id'],
            data={"status": "OFFERED", "preferred_date": next_offered['preferred_date']}
        )

    return success_response(message="Removed from waiting list successfully")


# ---------------------------------------------------------------------------
# 4. DECLINE OFFERED SLOT (Student Only)
# ---------------------------------------------------------------------------
@waiting_list_bp.route('/<int:waitlist_id>/decline', methods=['POST'])
@token_required
@require_roles('STUDENT')
def decline_offered_slot(waitlist_id):
    """Student declines an offered slot -> marks REMOVED and offers the exact slot to the next eligible student."""
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(message="Offer declined (dev mode)")

    next_offered = None
    try:
        with get_db_cursor(commit=True) as cursor:
            expire_past_waiting_list(cursor)

            cursor.execute("""
                SELECT wl.id, wl.lecturer_profile_id, wl.preferred_date,
                       wl.preferred_time_start, wl.preferred_time_end
                FROM waiting_list wl
                JOIN student_profiles sp ON wl.student_profile_id = sp.id
                WHERE wl.id = %s AND sp.user_id = %s AND wl.status = 'OFFERED'
                FOR UPDATE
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

            resequence_waiting_queue(cursor, offer['lecturer_profile_id'], offer['preferred_date'])

            next_offered = offer_slot_to_waiting_list(
                cursor,
                lecturer_profile_id=offer['lecturer_profile_id'],
                slot_date=offer['preferred_date'],
                start_time_val=offer['preferred_time_start'],
                end_time_val=offer['preferred_time_end'],
                exclude_waitlist_id=waitlist_id,
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    sse_manager.publish(
        event_name="waiting_list.updated",
        section="waiting_list",
        entity_id=waitlist_id,
        data={"status": "REMOVED"}
    )
    if next_offered:
        create_notification(
            user_id=next_offered['student_user_id'],
            title="Consultation Slot Available!",
            body=(
                f"A consultation slot on {next_offered['preferred_date']} "
                f"({next_offered['offered_start_time'][:5]} - {next_offered['offered_end_time'][:5]}) "
                f"has opened up. Please review and accept your offer."
            ),
            notif_type="WAITING_LIST",
            reference_id=next_offered['id'],
            reference_type="waiting_list"
        )
        sse_manager.publish(
            event_name="waiting_list.updated",
            section="waiting_list",
            entity_id=next_offered['id'],
            data={"status": "OFFERED", "preferred_date": next_offered['preferred_date']}
        )

    return success_response(message="Offer declined successfully.")


# ---------------------------------------------------------------------------
# 5. ACCEPT OFFERED SLOT (Student Only)
# ---------------------------------------------------------------------------
@waiting_list_bp.route('/<int:waitlist_id>/accept', methods=['POST'])
@token_required
@require_roles('STUDENT')
def accept_offered_slot(waitlist_id=None):
    """
    Student accepts an offered slot from the waiting list -> creates a confirmed booking,
    links & marks the matching consultation_slot unavailable, and notifies the lecturer + admin.
    """
    from datetime import datetime as dt_datetime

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
        cur_myt = now_myt()
        offer_date_str = str(offer['preferred_date'])[:10]
        start_t_str = format_time_str(offer['preferred_time_start'])
        end_t_str = format_time_str(offer['preferred_time_end'])
        offer_end_dt = dt_datetime.strptime(f"{offer_date_str} {end_t_str[:8]}", "%Y-%m-%d %H:%M:%S").replace(tzinfo=MYT)
        if cur_myt >= offer_end_dt:
            with get_db_cursor(commit=True) as cursor:
                cursor.execute("UPDATE waiting_list SET status = 'EXPIRED' WHERE id = %s", (waitlist_id,))
                resequence_waiting_queue(cursor, offer['lecturer_profile_id'], offer_date_str)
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
                offer_date_str, start_t_str, end_t_str,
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
            """, (offer['lecturer_profile_id'], offer_date_str, end_t_str, start_t_str))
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
                offer['student_profile_id'], offer['lecturer_profile_id'], matched_slot_id, offer_date_str,
                start_t_str, end_t_str, offer['category_id'],
                "Consultation (Claimed from Waiting List)", offer['reason'], venue
            ))
            consult_id = cursor.lastrowid

            if matched_slot_id:
                cursor.execute("UPDATE consultation_slots SET is_available = FALSE WHERE id = %s", (matched_slot_id,))

            # Update waiting list status & re-sequence remaining queue
            cursor.execute("UPDATE waiting_list SET status = 'ACCEPTED' WHERE id = %s", (waitlist_id,))
            resequence_waiting_queue(cursor, offer['lecturer_profile_id'], offer_date_str)
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

    # Notify lecturer & admins after commit
    student_name = g.current_user.get('full_name', 'A student')
    create_notification(
        user_id=offer['lecturer_user_id'],
        title="Waiting List Slot Claimed",
        body=f"{student_name} accepted the offered consultation slot on {offer_date_str} ({start_t_str[:5]} - {end_t_str[:5]}).",
        notif_type="BOOKING",
        reference_id=consult_id,
        reference_type="consultation"
    )
    notify_admins(
        title="Waiting List Slot Claimed",
        body=f"{student_name} claimed a waiting list slot on {offer_date_str} ({start_t_str[:5]} - {end_t_str[:5]}).",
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
