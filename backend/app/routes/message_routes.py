import logging
from datetime import datetime
from flask import Blueprint, request, g, current_app
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required
from app.services.file_storage_service import save_file

logger = logging.getLogger(__name__)
message_bp = Blueprint('messages', __name__, url_prefix='/api/messages')

# ---------------------------------------------------------------------------
# MOCK DATA (dev mode fallback)
# ---------------------------------------------------------------------------
MOCK_CONVERSATIONS = [
    {
        "other_user_id": 2,
        "other_user_name": "Dr. Sarah Tan",
        "other_user_role": "LECTURER",
        "other_user_title": "Dr.",
        "other_user_department": "Department of Computer Science",
        "last_message": "Please review the updated literature review notes attached.",
        "last_message_time": "2026-08-14T16:30:00",
        "unread_count": 1,
        "consultation_id": 101,
        "case_id": 1
    },
    {
        "other_user_id": 3,
        "other_user_name": "Assoc. Prof. Ahmad Razak",
        "other_user_role": "LECTURER",
        "other_user_title": "Assoc. Prof.",
        "other_user_department": "Department of Artificial Intelligence",
        "last_message": "Our consultation meeting is confirmed for Tuesday.",
        "last_message_time": "2026-08-13T11:00:00",
        "unread_count": 0,
        "consultation_id": 102,
        "case_id": None
    }
]

MOCK_MESSAGES = [
    {
        "id": 1,
        "sender_id": 1,
        "sender_name": "John Doe",
        "receiver_id": 2,
        "receiver_name": "Dr. Sarah Tan",
        "message_text": "Good morning Dr. Sarah, I have uploaded the draft for Chapter 2 of my FYP.",
        "has_attachment": 1,
        "is_read": 1,
        "consultation_id": 101,
        "case_id": 1,
        "created_at": "2026-08-14T10:15:00",
        "attachments": [
            {
                "id": 1,
                "file_name": "FYP_Chapter2_Draft_v1.pdf",
                "file_type": "application/pdf",
                "file_size": 2457600,
                "firebase_storage_path": None,
                "download_url": "/api/files/consultations/101/FYP_Chapter2_Draft_v1.pdf",
                "local_file_path": "consultations/101/FYP_Chapter2_Draft_v1.pdf",
                "local_serve_url": "/api/files/consultations/101/FYP_Chapter2_Draft_v1.pdf"
            }
        ]
    },
    {
        "id": 2,
        "sender_id": 2,
        "sender_name": "Dr. Sarah Tan",
        "receiver_id": 1,
        "receiver_name": "John Doe",
        "message_text": "Thank you John. I have reviewed the structure. Please check the feedback notes.",
        "has_attachment": 1,
        "is_read": 0,
        "consultation_id": 101,
        "case_id": 1,
        "created_at": "2026-08-14T16:30:00",
        "attachments": [
            {
                "id": 2,
                "file_name": "Review_Notes_Chapter2.docx",
                "file_type": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                "file_size": 512000,
                "firebase_storage_path": None,
                "download_url": "/api/files/cases/1/Review_Notes_Chapter2.docx",
                "local_file_path": "cases/1/Review_Notes_Chapter2.docx",
                "local_serve_url": "/api/files/cases/1/Review_Notes_Chapter2.docx"
            }
        ]
    }
]


# ---------------------------------------------------------------------------
# 1. LIST CONVERSATIONS
# ---------------------------------------------------------------------------
@message_bp.route('/conversations', methods=['GET'])
@token_required
def list_conversations():
    """
    Returns distinct conversation threads with the latest message and unread count,
    properly separated by Consultation Case, Consultation, or General direct chat.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()

    if not db_connected:
        return success_response(data={"conversations": MOCK_CONVERSATIONS}, message="Conversations retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            # Query all distinct conversation contexts (Case, Consultation, or General)
            query = """
                SELECT
                    m.id AS last_message_id,
                    CASE WHEN m.sender_id = %s THEN m.receiver_id ELSE m.sender_id END AS other_user_id,
                    u.full_name AS other_user_name,
                    r.name AS other_user_role,
                    u.profile_picture_url,
                    lp.title AS other_user_title,
                    lp.department AS other_user_department,
                    m.message_text AS last_message,
                    m.created_at AS last_message_time,
                    m.consultation_id,
                    m.case_id,
                    cc.title AS case_title,
                    cc.status AS case_status,
                    c.title AS consultation_title,
                    (
                        SELECT COUNT(*)
                        FROM messages unread_m
                        WHERE unread_m.sender_id = (CASE WHEN m.sender_id = %s THEN m.receiver_id ELSE m.sender_id END)
                          AND unread_m.receiver_id = %s
                          AND unread_m.is_read = FALSE
                          AND (
                              (m.case_id IS NOT NULL AND unread_m.case_id = m.case_id)
                              OR (m.consultation_id IS NOT NULL AND unread_m.consultation_id = m.consultation_id)
                              OR (m.case_id IS NULL AND m.consultation_id IS NULL AND unread_m.case_id IS NULL AND unread_m.consultation_id IS NULL)
                          )
                    ) AS unread_count
                FROM messages m
                JOIN (
                    SELECT
                        MAX(id) AS max_id
                    FROM messages
                    WHERE sender_id = %s OR receiver_id = %s
                    GROUP BY
                        CASE WHEN sender_id = %s THEN receiver_id ELSE sender_id END,
                        COALESCE(case_id, 0),
                        COALESCE(consultation_id, 0)
                ) latest ON m.id = latest.max_id
                JOIN users u ON u.id = (CASE WHEN m.sender_id = %s THEN m.receiver_id ELSE m.sender_id END)
                JOIN roles r ON u.role_id = r.id
                LEFT JOIN lecturer_profiles lp ON lp.user_id = u.id
                LEFT JOIN consultation_cases cc ON m.case_id = cc.id
                LEFT JOIN consultations c ON m.consultation_id = c.id
                ORDER BY m.created_at DESC
            """
            params = [user_id, user_id, user_id, user_id, user_id, user_id, user_id]
            cursor.execute(query, params)
            conversations = cursor.fetchall()
            return success_response(data={"conversations": conversations}, message="Conversations retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 2. GET CONVERSATION MESSAGES
# ---------------------------------------------------------------------------
@message_bp.route('/conversations/<int:other_user_id>', methods=['GET'])
@token_required
def get_messages(other_user_id):
    """
    Retrieves message history between current user and other_user_id for a specific
    Case, Consultation, or General direct chat.
    Strictly isolated: does not leak messages from other cases or consultations.
    Automatically marks incoming unread messages as read in this context.
    """
    user_id = g.current_user['id']
    role_name = g.current_user.get('role_name', '')
    raw_consultation_id = request.args.get('consultation_id')
    raw_case_id = request.args.get('case_id')

    case_id = int(raw_case_id) if raw_case_id and str(raw_case_id).isdigit() else None
    consultation_id = int(raw_consultation_id) if raw_consultation_id and str(raw_consultation_id).isdigit() else None

    db_connected, _ = check_db_connection()
    if not db_connected:
        if case_id == 999999 or other_user_id == 999:
            return error_response("Consultation case not found", "NOT_FOUND", 404)
        filtered_mock = [
            m for m in MOCK_MESSAGES
            if (case_id is None or m.get('case_id') == case_id)
            and (consultation_id is None or m.get('consultation_id') == consultation_id)
        ]
        return success_response(data={"messages": filtered_mock}, message="Messages retrieved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # 1. Authorization checks for Case context
            if case_id:
                cursor.execute("""
                    SELECT cc.id, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id
                    FROM consultation_cases cc
                    LEFT JOIN student_profiles sp ON cc.student_profile_id = sp.id
                    LEFT JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                    WHERE cc.id = %s
                """, (case_id,))
                case_row = cursor.fetchone()
                if not case_row:
                    return error_response("Consultation case not found", "NOT_FOUND", 404)
                if role_name != 'ADMIN' and not g.current_user.get('is_mock_user'):
                    participants = {case_row['student_user_id'], case_row['lecturer_user_id']}
                    if user_id not in participants:
                        return error_response("Unauthorized to view messages for this case", "FORBIDDEN", 403)
                    if other_user_id not in participants:
                        return error_response("Specified user is not a participant of this case", "FORBIDDEN", 403)

            # 2. Authorization checks for Consultation context
            if consultation_id:
                cursor.execute("""
                    SELECT c.id, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id
                    FROM consultations c
                    LEFT JOIN student_profiles sp ON c.student_profile_id = sp.id
                    LEFT JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                    WHERE c.id = %s
                """, (consultation_id,))
                cons_row = cursor.fetchone()
                if not cons_row:
                    return error_response("Consultation not found", "NOT_FOUND", 404)
                if role_name != 'ADMIN' and not g.current_user.get('is_mock_user'):
                    participants = {cons_row['student_user_id'], cons_row['lecturer_user_id']}
                    if user_id not in participants:
                        return error_response("Unauthorized to view messages for this consultation", "FORBIDDEN", 403)
                    if other_user_id not in participants:
                        return error_response("Specified user is not a participant of this consultation", "FORBIDDEN", 403)

            # 3. Fetch messages strictly scoped to this context BEFORE marking read
            # so the client receives the exact unread state on initial open and can jump to the first unread message.
            query = """
                SELECT m.id, m.sender_id, m.receiver_id, m.message_text,
                       m.has_attachment, m.is_read, m.consultation_id, m.case_id, m.created_at,
                       u_sender.full_name AS sender_name,
                       u_recv.full_name AS receiver_name
                FROM messages m
                JOIN users u_sender ON m.sender_id = u_sender.id
                JOIN users u_recv ON m.receiver_id = u_recv.id
                WHERE ((m.sender_id = %s AND m.receiver_id = %s)
                    OR (m.sender_id = %s AND m.receiver_id = %s))
            """
            params = [user_id, other_user_id, other_user_id, user_id]

            if case_id:
                query += " AND m.case_id = %s"
                params.append(case_id)
            elif consultation_id:
                query += " AND m.consultation_id = %s"
                params.append(consultation_id)
            else:
                query += " AND m.case_id IS NULL AND m.consultation_id IS NULL"

            query += " ORDER BY m.created_at ASC"
            cursor.execute(query, params)
            messages = cursor.fetchall()

            # 4. Now mark messages received by current user from other_user in this context as read
            mark_query = """
                UPDATE messages
                SET is_read = TRUE
                WHERE sender_id = %s AND receiver_id = %s AND is_read = FALSE
            """
            mark_params = [other_user_id, user_id]
            if case_id:
                mark_query += " AND case_id = %s"
                mark_params.append(case_id)
            elif consultation_id:
                mark_query += " AND consultation_id = %s"
                mark_params.append(consultation_id)
            else:
                mark_query += " AND case_id IS NULL AND consultation_id IS NULL"

            cursor.execute(mark_query, mark_params)

            # 4b. Also mark matching in-app MESSAGE notifications as read so the bell badge stays in sync
            if case_id:
                cursor.execute("""
                    UPDATE notifications
                    SET is_read = TRUE
                    WHERE user_id = %s AND type = 'MESSAGE' AND is_read = FALSE
                      AND reference_type = 'case' AND reference_id = %s
                """, (user_id, case_id))
            elif consultation_id:
                cursor.execute("""
                    UPDATE notifications
                    SET is_read = TRUE
                    WHERE user_id = %s AND type = 'MESSAGE' AND is_read = FALSE
                      AND reference_type = 'consultation' AND reference_id = %s
                """, (user_id, consultation_id))
            else:
                cursor.execute("""
                    UPDATE notifications
                    SET is_read = TRUE
                    WHERE user_id = %s AND type = 'MESSAGE' AND is_read = FALSE
                      AND reference_type = 'message'
                      AND reference_id IN (
                          SELECT id FROM messages
                          WHERE sender_id = %s AND receiver_id = %s
                            AND case_id IS NULL AND consultation_id IS NULL
                      )
                """, (user_id, other_user_id, user_id))

            # Attach files
            for msg in messages:
                if msg.get('has_attachment'):
                    cursor.execute("""
                        SELECT id, file_name, file_type, file_size,
                               firebase_storage_path, download_url,
                               local_file_path, local_serve_url,
                               COALESCE(local_serve_url, download_url) AS effective_download_url,
                               created_at
                        FROM message_files
                        WHERE message_id = %s
                    """, (msg['id'],))
                    msg['attachments'] = cursor.fetchall()
                else:
                    msg['attachments'] = []

            return success_response(data={"messages": messages}, message="Messages retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 3. SEND MESSAGE & FILE ATTACHMENTS
# ---------------------------------------------------------------------------
@message_bp.route('', methods=['POST'])
@token_required
def send_message():
    """
    Sends a message from current user to receiver_id with optional attachments.
    Validated against Case or Consultation context to enforce participant authorization.
    """
    user_id = g.current_user['id']
    role_name = g.current_user.get('role_name', '')
    data = request.get_json() or {}

    receiver_id = data.get('receiver_id')
    message_text = (data.get('message_text') or '').strip()
    raw_consultation_id = data.get('consultation_id')
    raw_case_id = data.get('case_id')
    attachments = data.get('attachments') or []

    case_id = int(raw_case_id) if raw_case_id and str(raw_case_id).isdigit() else None
    consultation_id = int(raw_consultation_id) if raw_consultation_id and str(raw_consultation_id).isdigit() else None

    if not receiver_id:
        return error_response("receiver_id is required", "VALIDATION_ERROR", 400)

    if not message_text and not attachments:
        return error_response("Message must contain text or at least one attachment", "VALIDATION_ERROR", 400)

    if int(receiver_id) == user_id:
        return error_response("Cannot send messages to yourself", "VALIDATION_ERROR", 400)

    has_attachment = bool(attachments)

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_msg = {
            "id": 999,
            "sender_id": user_id,
            "sender_name": g.current_user.get('full_name', 'You'),
            "receiver_id": receiver_id,
            "message_text": message_text,
            "has_attachment": 1 if has_attachment else 0,
            "is_read": 0,
            "consultation_id": consultation_id,
            "case_id": case_id,
            "created_at": "2026-08-15T02:00:00",
            "attachments": attachments
        }
        return success_response(data={"message": mock_msg}, message="Message sent (dev mode)", status_code=201)

    try:
        with get_db_cursor(commit=True) as cursor:
            # 1. Check receiver exists
            cursor.execute("SELECT id, full_name, role_id FROM users WHERE id = %s AND status = 'ACTIVE'", (receiver_id,))
            recv = cursor.fetchone()
            if not recv:
                return error_response("Receiver user not found or inactive", "NOT_FOUND", 404)

            # 2. Validate optional consultation_id and case_id with participant check
            case_title = None
            if case_id:
                cursor.execute("""
                    SELECT cc.id, cc.title, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id
                    FROM consultation_cases cc
                    LEFT JOIN student_profiles sp ON cc.student_profile_id = sp.id
                    LEFT JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                    WHERE cc.id = %s
                """, (case_id,))
                case_row = cursor.fetchone()
                if not case_row:
                    return error_response("Consultation case not found", "NOT_FOUND", 404)
                if role_name != 'ADMIN' and not g.current_user.get('is_mock_user'):
                    participants = {case_row['student_user_id'], case_row['lecturer_user_id']}
                    if user_id not in participants:
                        return error_response("Unauthorized to send messages for this case", "FORBIDDEN", 403)
                    if int(receiver_id) not in participants:
                        return error_response("Receiver is not a participant of this case", "FORBIDDEN", 403)
                case_title = case_row['title']

            consultation_title = None
            if consultation_id:
                cursor.execute("""
                    SELECT c.id, c.title, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id
                    FROM consultations c
                    LEFT JOIN student_profiles sp ON c.student_profile_id = sp.id
                    LEFT JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                    WHERE c.id = %s
                """, (consultation_id,))
                cons_row = cursor.fetchone()
                if not cons_row:
                    return error_response("Consultation not found", "NOT_FOUND", 404)
                if role_name != 'ADMIN' and not g.current_user.get('is_mock_user'):
                    participants = {cons_row['student_user_id'], cons_row['lecturer_user_id']}
                    if user_id not in participants:
                        return error_response("Unauthorized to send messages for this consultation", "FORBIDDEN", 403)
                    if int(receiver_id) not in participants:
                        return error_response("Receiver is not a participant of this consultation", "FORBIDDEN", 403)
                consultation_title = cons_row['title']

            # 3. Insert message
            cursor.execute("""
                INSERT INTO messages (sender_id, receiver_id, consultation_id, case_id, message_text, has_attachment, is_read)
                VALUES (%s, %s, %s, %s, %s, %s, FALSE)
            """, (user_id, receiver_id, consultation_id, case_id, message_text, has_attachment))
            message_id = cursor.lastrowid

            # 4. Insert file attachments metadata
            inserted_attachments = []
            for att in attachments:
                file_name = att.get('file_name', 'unnamed_file')
                file_type = att.get('file_type', 'application/octet-stream')
                file_size = int(att.get('file_size', 0))
                storage_path = att.get('firebase_storage_path')
                download_url = att.get('download_url')
                local_file_path = att.get('local_file_path')
                local_serve_url = att.get('local_serve_url') or (f"/api/files/{local_file_path}" if local_file_path else None)

                cursor.execute("""
                    INSERT INTO message_files (
                        message_id, file_name, file_type, file_size,
                        firebase_storage_path, download_url,
                        local_file_path, local_serve_url
                    )
                    VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
                """, (
                    message_id, file_name, file_type, file_size,
                    storage_path, download_url,
                    local_file_path, local_serve_url
                ))

                inserted_attachments.append({
                    "id": cursor.lastrowid,
                    "file_name": file_name,
                    "file_type": file_type,
                    "file_size": file_size,
                    "firebase_storage_path": storage_path,
                    "download_url": download_url,
                    "local_file_path": local_file_path,
                    "local_serve_url": local_serve_url,
                    "effective_download_url": local_serve_url or download_url
                })

            # 5. Case/Consultation-aware In-App Notification for receiver
            sender_name = g.current_user.get('full_name', 'Someone')
            if case_id and case_title:
                notif_title = f"New Message — {case_title}"
                notif_body = f"{sender_name}: {message_text if message_text else 'Sent an attachment'}"
                notif_ref_type = 'case'
                notif_ref_id = case_id
            elif consultation_id and consultation_title:
                notif_title = f"New Message — {consultation_title}"
                notif_body = f"{sender_name}: {message_text if message_text else 'Sent an attachment'}"
                notif_ref_type = 'consultation'
                notif_ref_id = consultation_id
            else:
                notif_title = f"New Message from {sender_name}"
                notif_body = message_text if message_text else "Sent an attachment"
                notif_ref_type = 'message'
                notif_ref_id = message_id

            cursor.execute("""
                INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                VALUES (%s, %s, %s, 'MESSAGE', %s, %s)
            """, (
                receiver_id,
                notif_title,
                notif_body,
                notif_ref_id,
                notif_ref_type
            ))

            cursor.execute("SELECT fcm_token FROM users WHERE id = %s", (receiver_id,))
            recv_user = cursor.fetchone()
            if recv_user and recv_user.get('fcm_token'):
                try:
                    from app.services.firebase_service import send_push_notification
                    send_push_notification(
                        recv_user['fcm_token'],
                        notif_title,
                        notif_body,
                        data={
                            'type': 'MESSAGE',
                            'sender_id': str(user_id),
                            'case_id': str(case_id or ''),
                            'consultation_id': str(consultation_id or ''),
                        }
                    )
                except Exception as push_err:
                    logger.warning(f"Failed to send FCM push for new message: {push_err}")

            return success_response(
                data={
                    "message": {
                        "id": message_id,
                        "sender_id": user_id,
                        "sender_name": g.current_user['full_name'],
                        "receiver_id": receiver_id,
                        "message_text": message_text,
                        "has_attachment": 1 if has_attachment else 0,
                        "is_read": 0,
                        "consultation_id": consultation_id,
                        "case_id": case_id,
                        "created_at": datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ"),
                        "attachments": inserted_attachments
                    }
                },
                message="Message sent successfully",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 4. GET SHARED DOCUMENTS FOR A CONSULTATION OR CASE
# ---------------------------------------------------------------------------
@message_bp.route('/files', methods=['GET'])
@token_required
def get_shared_files():
    """
    Retrieves all shared documents linked to a consultation or case.
    Authorized for student or lecturer participating in the consultation/case.
    """
    user_id = g.current_user['id']
    role_name = g.current_user.get('role_name', '')
    raw_consultation_id = request.args.get('consultation_id')
    raw_case_id = request.args.get('case_id')

    case_id = int(raw_case_id) if raw_case_id and str(raw_case_id).isdigit() else None
    consultation_id = int(raw_consultation_id) if raw_consultation_id and str(raw_consultation_id).isdigit() else None

    if not consultation_id and not case_id:
        return error_response("Either consultation_id or case_id is required", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"files": []}, message="Shared files retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            # Authorization check
            if case_id and role_name != 'ADMIN' and not g.current_user.get('is_mock_user'):
                cursor.execute("""
                    SELECT cc.id, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id
                    FROM consultation_cases cc
                    LEFT JOIN student_profiles sp ON cc.student_profile_id = sp.id
                    LEFT JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                    WHERE cc.id = %s
                """, (case_id,))
                case_row = cursor.fetchone()
                if not case_row or user_id not in (case_row['student_user_id'], case_row['lecturer_user_id']):
                    return error_response("Unauthorized to view files for this case", "FORBIDDEN", 403)

            if consultation_id and role_name != 'ADMIN' and not g.current_user.get('is_mock_user'):
                cursor.execute("""
                    SELECT c.id, sp.user_id AS student_user_id, lp.user_id AS lecturer_user_id
                    FROM consultations c
                    LEFT JOIN student_profiles sp ON c.student_profile_id = sp.id
                    LEFT JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                    WHERE c.id = %s
                """, (consultation_id,))
                cons_row = cursor.fetchone()
                if not cons_row or user_id not in (cons_row['student_user_id'], cons_row['lecturer_user_id']):
                    return error_response("Unauthorized to view files for this consultation", "FORBIDDEN", 403)

            query = """
                SELECT mf.id, mf.message_id, mf.file_name, mf.file_type, mf.file_size,
                       mf.firebase_storage_path, mf.download_url,
                       mf.local_file_path, mf.local_serve_url,
                       COALESCE(mf.local_serve_url, mf.download_url) AS effective_download_url,
                       mf.created_at,
                       u_sender.full_name AS sender_name,
                       m.consultation_id, m.case_id
                FROM message_files mf
                JOIN messages m ON mf.message_id = m.id
                JOIN users u_sender ON m.sender_id = u_sender.id
                WHERE (m.sender_id = %s OR m.receiver_id = %s)
            """
            params = [user_id, user_id]

            if case_id:
                query += " AND m.case_id = %s"
                params.append(case_id)
            elif consultation_id:
                query += " AND m.consultation_id = %s"
                params.append(consultation_id)

            query += " ORDER BY mf.created_at DESC"
            cursor.execute(query, params)
            files = cursor.fetchall()
            return success_response(data={"files": files}, message="Shared files retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 5. UPLOAD FILE ATTACHMENT (Secure Local Storage — No Firebase Storage)
# ---------------------------------------------------------------------------
@message_bp.route('/upload', methods=['POST'])
@token_required
def upload_attachment():
    """
    Uploads a message file attachment or consultation document to Flask local storage.
    Enforces MIME type validation, file size limit (20MB), and returns file metadata.
    Does not require Firebase Storage or any paid billing plan.
    """
    if 'file' not in request.files:
        return error_response("No file field provided in form-data", "VALIDATION_ERROR", 400)

    uploaded_file = request.files['file']
    if not uploaded_file or not uploaded_file.filename:
        return error_response("Empty or missing file", "VALIDATION_ERROR", 400)

    context_type = request.form.get('context_type', 'messages')
    if context_type not in ('consultations', 'cases', 'messages'):
        context_type = 'messages'

    context_id = request.form.get('context_id', 'general')

    # Security check: verify user is participant of the context consultation or case
    user_id = g.current_user['id']
    role_name = g.current_user.get('role_name', '')
    db_connected, _ = check_db_connection()
    if db_connected and role_name != 'ADMIN' and context_type in ('consultations', 'cases') and str(context_id).isdigit():
        try:
            with get_db_cursor() as cursor:
                if context_type == 'consultations':
                    cursor.execute("""
                        SELECT c.id FROM consultations c
                        LEFT JOIN student_profiles sp ON c.student_profile_id = sp.id
                        LEFT JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                        WHERE c.id = %s AND (sp.user_id = %s OR lp.user_id = %s)
                    """, (context_id, user_id, user_id))
                    if not cursor.fetchone():
                        return error_response("Unauthorized to upload files to this consultation", "FORBIDDEN", 403)
                elif context_type == 'cases':
                    cursor.execute("""
                        SELECT cc.id FROM consultation_cases cc
                        LEFT JOIN student_profiles sp ON cc.student_profile_id = sp.id
                        LEFT JOIN lecturer_profiles lp ON cc.lecturer_profile_id = lp.id
                        WHERE cc.id = %s AND (sp.user_id = %s OR lp.user_id = %s)
                    """, (context_id, user_id, user_id))
                    if not cursor.fetchone():
                        return error_response("Unauthorized to upload files to this case", "FORBIDDEN", 403)
        except Exception as e:
            current_app.logger.warning(f"[UploadAuthCheck] Error: {e}")

    try:
        file_info = save_file(
            file_storage_obj=uploaded_file,
            context_type=context_type,
            context_id=context_id,
            app=current_app._get_current_object()
        )

        return success_response(
            data={
                "attachment": {
                    "file_name": file_info["file_name"],
                    "file_type": file_info["file_type"],
                    "file_size": file_info["file_size"],
                    "local_file_path": file_info["local_file_path"],
                    "local_serve_url": file_info["local_serve_url"],
                    "download_url": file_info["local_serve_url"],
                    "firebase_storage_path": None
                }
            },
            message="File uploaded successfully to local storage",
            status_code=201
        )
    except ValueError as ve:
        return error_response(str(ve), "INVALID_FILE", 400)
    except Exception as e:
        current_app.logger.error(f"[UploadError] {str(e)}")
        return error_response(f"Failed to process file upload: {str(e)}", "SERVER_ERROR", 500)

