import logging
from datetime import datetime, date, time, timedelta, timezone

from app.services.booking_service import check_booking_conflict

logger = logging.getLogger(__name__)

MYT = timezone(timedelta(hours=8))


def now_myt():
    return datetime.now(MYT)


def format_time_str(val):
    """Normalizes a MySQL TIME / timedelta / time / string value into HH:MM:SS."""
    if val is None:
        return None
    if hasattr(val, 'total_seconds'):
        tot = int(val.total_seconds())
        h, rem = divmod(tot, 3600)
        m, s = divmod(rem, 60)
        return f"{h:02d}:{m:02d}:{s:02d}"
    if isinstance(val, time):
        return val.strftime("%H:%M:%S")
    s = str(val).strip()
    parts = s.split(':')
    if len(parts) == 2:
        return f"{int(parts[0]):02d}:{int(parts[1]):02d}:00"
    if len(parts) >= 3:
        return f"{int(parts[0]):02d}:{int(parts[1]):02d}:{int(parts[2][:2]):02d}"
    return s


def is_slot_in_future_myt(slot_date, start_time_val):
    """Returns True if (slot_date, start_time) is strictly in the future in MYT (UTC+8)."""
    try:
        d_str = str(slot_date)[:10]
        t_str = format_time_str(start_time_val)
        dt = datetime.strptime(f"{d_str} {t_str[:8]}", "%Y-%m-%d %H:%M:%S").replace(tzinfo=MYT)
        return dt > now_myt()
    except Exception:
        return True


def resequence_waiting_queue(cursor, lecturer_profile_id, preferred_date):
    """
    Re-numbers active WAITING entries for a given (lecturer_profile_id, preferred_date)
    into contiguous 1, 2, 3... positions ordered by existing queue_position, created_at, id.
    """
    cursor.execute("""
        SELECT id
        FROM waiting_list
        WHERE lecturer_profile_id = %s
          AND preferred_date = %s
          AND status = 'WAITING'
        ORDER BY queue_position ASC, created_at ASC, id ASC
        FOR UPDATE
    """, (lecturer_profile_id, str(preferred_date)[:10]))
    rows = cursor.fetchall()
    for idx, row in enumerate(rows, start=1):
        cursor.execute(
            "UPDATE waiting_list SET queue_position = %s WHERE id = %s",
            (idx, row['id']),
        )


def expire_past_waiting_list(cursor):
    """
    Marks any WAITING or OFFERED entry whose preferred date/time has already passed in MYT
    as EXPIRED, and re-sequences affected lecturer/date queues.
    """
    cur = now_myt()
    today_str = cur.strftime("%Y-%m-%d")
    time_str = cur.strftime("%H:%M:%S")

    cursor.execute("""
        SELECT DISTINCT lecturer_profile_id, preferred_date
        FROM waiting_list
        WHERE status IN ('WAITING', 'OFFERED')
          AND (
              preferred_date < %s
              OR (preferred_date = %s AND preferred_time_end <= %s)
          )
    """, (today_str, today_str, time_str))
    affected_pairs = cursor.fetchall()

    if not affected_pairs:
        return 0

    cursor.execute("""
        UPDATE waiting_list
        SET status = 'EXPIRED'
        WHERE status IN ('WAITING', 'OFFERED')
          AND (
              preferred_date < %s
              OR (preferred_date = %s AND preferred_time_end <= %s)
          )
    """, (today_str, today_str, time_str))
    expired_count = cursor.rowcount

    for pair in affected_pairs:
        resequence_waiting_queue(cursor, pair['lecturer_profile_id'], pair['preferred_date'])

    return expired_count


def offer_slot_to_waiting_list(
    cursor,
    lecturer_profile_id,
    slot_date,
    start_time_val,
    end_time_val,
    recurrence_type='NONE',
    exclude_waitlist_id=None,
):
    """
    Finds the best eligible, conflict-free WAITING student for a newly opened or freed slot,
    transitions that entry to OFFERED with the exact offered slot's time window,
    and re-sequences the remaining queue.

    Returns a dict with offered entry details (id, student_profile_id, student_user_id,
    preferred_date, offered_start_time, offered_end_time) or None if no eligible student.
    """
    slot_date_str = str(slot_date)[:10]
    start_str = format_time_str(start_time_val)
    end_str = format_time_str(end_time_val)
    rec = (recurrence_type or 'NONE').upper()

    # Do not offer slots that have already started/passed
    if not is_slot_in_future_myt(slot_date_str, start_str):
        return None

    # First expire stale waiting list entries so past rows never steal an offer
    expire_past_waiting_list(cursor)

    # Fetch candidate WAITING students ordered by time overlap first, then date & queue position
    exclude_sql = " AND wl.id != %s" if exclude_waitlist_id else ""
    if rec == 'WEEKLY':
        sql = f"""
            SELECT wl.id, wl.student_profile_id, wl.preferred_date,
                   wl.preferred_time_start, wl.preferred_time_end,
                   sp.user_id AS student_user_id
            FROM waiting_list wl
            JOIN student_profiles sp ON wl.student_profile_id = sp.id
            WHERE wl.lecturer_profile_id = %s
              AND wl.status = 'WAITING'
              AND wl.preferred_date >= %s
              AND DAYOFWEEK(wl.preferred_date) = DAYOFWEEK(%s)
              {exclude_sql}
            ORDER BY (wl.preferred_time_start < %s AND wl.preferred_time_end > %s) DESC,
                     wl.preferred_date ASC,
                     wl.queue_position ASC,
                     wl.created_at ASC
            FOR UPDATE
        """
        params = [lecturer_profile_id, slot_date_str, slot_date_str]
        if exclude_waitlist_id:
            params.append(exclude_waitlist_id)
        params.extend([end_str, start_str])
    elif rec == 'DAILY':
        sql = f"""
            SELECT wl.id, wl.student_profile_id, wl.preferred_date,
                   wl.preferred_time_start, wl.preferred_time_end,
                   sp.user_id AS student_user_id
            FROM waiting_list wl
            JOIN student_profiles sp ON wl.student_profile_id = sp.id
            WHERE wl.lecturer_profile_id = %s
              AND wl.status = 'WAITING'
              AND wl.preferred_date >= %s
              {exclude_sql}
            ORDER BY (wl.preferred_time_start < %s AND wl.preferred_time_end > %s) DESC,
                     wl.preferred_date ASC,
                     wl.queue_position ASC,
                     wl.created_at ASC
            FOR UPDATE
        """
        params = [lecturer_profile_id, slot_date_str]
        if exclude_waitlist_id:
            params.append(exclude_waitlist_id)
        params.extend([end_str, start_str])
    else:
        sql = f"""
            SELECT wl.id, wl.student_profile_id, wl.preferred_date,
                   wl.preferred_time_start, wl.preferred_time_end,
                   sp.user_id AS student_user_id
            FROM waiting_list wl
            JOIN student_profiles sp ON wl.student_profile_id = sp.id
            WHERE wl.lecturer_profile_id = %s
              AND wl.status = 'WAITING'
              AND wl.preferred_date = %s
              {exclude_sql}
            ORDER BY (wl.preferred_time_start < %s AND wl.preferred_time_end > %s) DESC,
                     wl.queue_position ASC,
                     wl.created_at ASC
            FOR UPDATE
        """
        params = [lecturer_profile_id, slot_date_str]
        if exclude_waitlist_id:
            params.append(exclude_waitlist_id)
        params.extend([end_str, start_str])

    cursor.execute(sql, tuple(params))
    candidates = cursor.fetchall()

    for cand in candidates:
        cand_date_str = str(cand['preferred_date'])[:10]
        if not is_slot_in_future_myt(cand_date_str, start_str):
            continue

        has_conflict, _ = check_booking_conflict(
            cursor,
            lecturer_profile_id=lecturer_profile_id,
            student_profile_id=cand['student_profile_id'],
            consultation_date=cand_date_str,
            start_time=start_str,
            end_time=end_str,
        )
        if has_conflict:
            continue

        cursor.execute("""
            UPDATE waiting_list
            SET status = 'OFFERED',
                preferred_time_start = %s,
                preferred_time_end = %s
            WHERE id = %s AND status = 'WAITING'
        """, (start_str, end_str, cand['id']))

        if cursor.rowcount > 0:
            resequence_waiting_queue(cursor, lecturer_profile_id, cand_date_str)
            return {
                "id": cand['id'],
                "student_profile_id": cand['student_profile_id'],
                "student_user_id": cand['student_user_id'],
                "preferred_date": cand_date_str,
                "offered_start_time": start_str,
                "offered_end_time": end_str,
            }

    return None


def cleanup_orphaned_offers_for_slot(
    cursor,
    lecturer_profile_id,
    slot_date,
    start_time_val,
    end_time_val,
    booked_by_student_profile_id=None,
):
    """
    Maintains waiting list integrity when an availability slot is booked directly or deleted:
      1. If `booked_by_student_profile_id` had an active WAITING/OFFERED entry overlapping
         this slot, mark it ACCEPTED (since they booked directly) and re-sequence queue.
      2. If another student had an OFFERED entry overlapping this slot and NO other open
         availability slot still covers their offered window, revert them back to WAITING
         so they are never stuck with a dead Accept button.

    Returns a list of reverted offer dicts (id, student_user_id, preferred_date) for notification/SSE.
    """
    slot_date_str = str(slot_date)[:10]
    start_str = format_time_str(start_time_val)
    end_str = format_time_str(end_time_val)
    reverted = []

    # 1. Clean up booking student's own overlapping WAITING/OFFERED entry
    if booked_by_student_profile_id:
        cursor.execute("""
            SELECT id FROM waiting_list
            WHERE student_profile_id = %s
              AND lecturer_profile_id = %s
              AND preferred_date = %s
              AND status IN ('WAITING', 'OFFERED')
              AND preferred_time_start < %s AND preferred_time_end > %s
            FOR UPDATE
        """, (booked_by_student_profile_id, lecturer_profile_id, slot_date_str, end_str, start_str))
        own_rows = cursor.fetchall()
        for r in own_rows:
            cursor.execute("UPDATE waiting_list SET status = 'ACCEPTED' WHERE id = %s", (r['id'],))
        if own_rows:
            resequence_waiting_queue(cursor, lecturer_profile_id, slot_date_str)

    # 2. Check if any OTHER student has an OFFERED entry for this lecturer/date/time
    cursor.execute("""
        SELECT wl.id, wl.student_profile_id, wl.preferred_time_start, wl.preferred_time_end,
               sp.user_id AS student_user_id
        FROM waiting_list wl
        JOIN student_profiles sp ON wl.student_profile_id = sp.id
        WHERE wl.lecturer_profile_id = %s
          AND wl.preferred_date = %s
          AND wl.status = 'OFFERED'
          AND wl.preferred_time_start < %s AND wl.preferred_time_end > %s
        FOR UPDATE
    """, (lecturer_profile_id, slot_date_str, end_str, start_str))
    other_offers = cursor.fetchall()

    for off in other_offers:
        if booked_by_student_profile_id and off['student_profile_id'] == booked_by_student_profile_id:
            continue

        # Check if another available slot still exists covering this offer's window
        cursor.execute("""
            SELECT id FROM consultation_slots
            WHERE lecturer_profile_id = %s
              AND slot_date = %s
              AND is_available = TRUE
              AND start_time < %s AND end_time > %s
            LIMIT 1
        """, (
            lecturer_profile_id,
            slot_date_str,
            format_time_str(off['preferred_time_end']),
            format_time_str(off['preferred_time_start']),
        ))
        still_covered = cursor.fetchone()
        if not still_covered:
            # Revert to front of WAITING queue so they stay priority #1
            cursor.execute("""
                UPDATE waiting_list
                SET status = 'WAITING', queue_position = 0
                WHERE id = %s AND status = 'OFFERED'
            """, (off['id'],))
            reverted.append({
                "id": off['id'],
                "student_user_id": off['student_user_id'],
                "preferred_date": slot_date_str,
            })

    if reverted:
        resequence_waiting_queue(cursor, lecturer_profile_id, slot_date_str)

    return reverted
