from flask import Blueprint, request, g, current_app
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required
from app.services.file_storage_service import save_file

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
    Returns distinct conversation threads with the latest message and unread count.
    """
    user_id = g.current_user['id']
    db_connected, _ = check_db_connection()

    if not db_connected:
        return success_response(data={"conversations": MOCK_CONVERSATIONS}, message="Conversations retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            # Query all distinct users this user has interacted with
            query = """
                SELECT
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
                    (
                        SELECT COUNT(*)
                        FROM messages unread_m
                        WHERE unread_m.sender_id = (CASE WHEN m.sender_id = %s THEN m.receiver_id ELSE m.sender_id END)
                          AND unread_m.receiver_id = %s
                          AND unread_m.is_read = FALSE
                    ) AS unread_count
                FROM messages m
                JOIN (
                    SELECT
                        MAX(id) AS max_id
                    FROM messages
                    WHERE sender_id = %s OR receiver_id = %s
                    GROUP BY
                        CASE WHEN sender_id = %s THEN receiver_id ELSE sender_id END
                ) latest ON m.id = latest.max_id
                JOIN users u ON u.id = (CASE WHEN m.sender_id = %s THEN m.receiver_id ELSE m.sender_id END)
                JOIN roles r ON u.role_id = r.id
                LEFT JOIN lecturer_profiles lp ON lp.user_id = u.id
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
    Retrieves message history between current user and other_user_id.
    Automatically marks incoming unread messages as read.
    """
    user_id = g.current_user['id']
    consultation_id = request.args.get('consultation_id')
    case_id = request.args.get('case_id')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"messages": MOCK_MESSAGES}, message="Messages retrieved (dev mode)")

    try:
        with get_db_cursor(commit=True) as cursor:
            # Mark messages received by current user from other_user as read
            cursor.execute("""
                UPDATE messages
                SET is_read = TRUE
                WHERE sender_id = %s AND receiver_id = %s AND is_read = FALSE
            """, (other_user_id, user_id))

            # Fetch messages
            query = """
                SELECT m.id, m.sender_id, m.receiver_id, m.message_text,
                       m.has_attachment, m.is_read, m.consultation_id, m.case_id, m.created_at,
                       u_sender.full_name AS sender_name,
                       u_recv.full_name AS receiver_name
                FROM messages m
                JOIN users u_sender ON m.sender_id = u_sender.id
                JOIN users u_recv ON m.receiver_id = u_recv.id
                WHERE (m.sender_id = %s AND m.receiver_id = %s)
                   OR (m.sender_id = %s AND m.receiver_id = %s)
            """
            params = [user_id, other_user_id, other_user_id, user_id]

            if consultation_id:
                query += " AND m.consultation_id = %s"
                params.append(consultation_id)
            if case_id:
                query += " AND m.case_id = %s"
                params.append(case_id)

            query += " ORDER BY m.created_at ASC"
            cursor.execute(query, params)
            messages = cursor.fetchall()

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
    File uploads happen via Firebase Storage on the client, and metadata is stored in MySQL.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    receiver_id = data.get('receiver_id')
    message_text = (data.get('message_text') or '').strip()
    consultation_id = data.get('consultation_id')
    case_id = data.get('case_id')
    attachments = data.get('attachments') or []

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

            # Validate optional consultation_id and case_id
            if consultation_id:
                cursor.execute("SELECT id FROM consultations WHERE id = %s", (consultation_id,))
                if not cursor.fetchone():
                    consultation_id = None

            if case_id:
                cursor.execute("SELECT id FROM consultation_cases WHERE id = %s", (case_id,))
                if not cursor.fetchone():
                    case_id = None

            # 2. Insert message
            cursor.execute("""
                INSERT INTO messages (sender_id, receiver_id, consultation_id, case_id, message_text, has_attachment, is_read)
                VALUES (%s, %s, %s, %s, %s, %s, FALSE)
            """, (user_id, receiver_id, consultation_id, case_id, message_text, has_attachment))
            message_id = cursor.lastrowid

            # 3. Insert file attachments metadata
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

            # 4. In-App Notification for receiver
            cursor.execute("""
                INSERT INTO notifications (user_id, title, body, type, reference_id, reference_type)
                VALUES (%s, %s, %s, 'MESSAGE', %s, 'message')
            """, (
                receiver_id,
                f"New Message from {g.current_user['full_name']}",
                message_text if message_text else "Sent an attachment",
                message_id
            ))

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
    consultation_id = request.args.get('consultation_id')
    case_id = request.args.get('case_id')

    if not consultation_id and not case_id:
        return error_response("Either consultation_id or case_id is required", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        mock_files = [
            {
                "id": 1,
                "file_name": "FYP_Chapter2_Draft_v1.pdf",
                "file_type": "application/pdf",
                "file_size": 2457600,
                "firebase_storage_path": None,
                "download_url": "/api/files/consultations/101/FYP_Chapter2_Draft_v1.pdf",
                "local_file_path": "consultations/101/FYP_Chapter2_Draft_v1.pdf",
                "local_serve_url": "/api/files/consultations/101/FYP_Chapter2_Draft_v1.pdf",
                "effective_download_url": "/api/files/consultations/101/FYP_Chapter2_Draft_v1.pdf",
                "sender_name": "John Doe",
                "created_at": "2026-08-14T10:15:00"
            }
        ]
        return success_response(data={"files": mock_files}, message="Shared files retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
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

            if consultation_id:
                query += " AND m.consultation_id = %s"
                params.append(consultation_id)
            if case_id:
                query += " AND m.case_id = %s"
                params.append(case_id)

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

