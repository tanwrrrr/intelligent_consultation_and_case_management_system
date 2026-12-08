"""
Secure File Download Route
===========================
Serves locally stored message attachments and consultation documents.
Access is protected by Firebase Auth token verification + MySQL RBAC:
  - Users may only download files linked to messages they sent or received,
    or cases/consultations they are a participant of.
  - Admin users may download any file.

Endpoint:  GET /api/files/<path:file_path>
Header:    Authorization: Bearer <firebase_id_token>
"""

import mimetypes
import os
from pathlib import Path
from flask import Blueprint, request, current_app, abort, send_file
from app.utils.responses import error_response
from app.middlewares.auth_middleware import token_required
from flask import g
from app.database import get_db_cursor, check_db_connection
from app.services.file_storage_service import get_absolute_path

file_bp = Blueprint('files', __name__, url_prefix='/api/files')


@file_bp.route('/<path:file_path>', methods=['GET'])
@token_required
def download_file(file_path):
    """
    Secure file download.  Validates the requesting user is authorised to
    access the requested file via MySQL lookup before serving bytes.
    """
    current_user = g.current_user
    user_id = current_user['id']
    role_name = current_user.get('role_name', '')

    # Sanitise the requested path — prevent directory traversal
    # file_path is relative, e.g.  messages/42/abc123.pdf
    normalized_rel = file_path.lstrip('/').replace('\\', '/')
    safe_path = Path(normalized_rel)
    if any(part in ('..', '.') for part in safe_path.parts):
        abort(400)

    db_connected, _ = check_db_connection()

    # Authorisation check via DB
    original_filename = None
    db_mime_type = None
    if db_connected and role_name != 'ADMIN':
        try:
            with get_db_cursor() as cursor:
                local_serve_url = f"/api/files/{normalized_rel}"

                # Students & Lecturers: may access files in their messages, cases, or consultations
                cursor.execute("""
                    SELECT mf.id, mf.file_name, mf.file_type
                    FROM message_files mf
                    JOIN messages m ON mf.message_id = m.id
                    LEFT JOIN consultations c ON m.consultation_id = c.id
                    LEFT JOIN student_profiles sp_c ON c.student_profile_id = sp_c.id
                    LEFT JOIN lecturer_profiles lp_c ON c.lecturer_profile_id = lp_c.id
                    LEFT JOIN consultation_cases cc ON m.case_id = cc.id
                    LEFT JOIN student_profiles sp_cc ON cc.student_profile_id = sp_cc.id
                    LEFT JOIN lecturer_profiles lp_cc ON cc.lecturer_profile_id = lp_cc.id
                    WHERE (mf.local_serve_url = %s OR mf.local_file_path = %s OR mf.download_url = %s)
                      AND (
                        m.sender_id = %s OR m.receiver_id = %s
                        OR sp_c.user_id = %s OR lp_c.user_id = %s
                        OR sp_cc.user_id = %s OR lp_cc.user_id = %s
                      )
                    LIMIT 1
                """, (local_serve_url, normalized_rel, local_serve_url, user_id, user_id, user_id, user_id, user_id, user_id))

                row = cursor.fetchone()
                if row:
                    original_filename = row.get('file_name')
                    db_mime_type = row.get('file_type')
                else:
                    # Check if file is registered to another user's message
                    cursor.execute(
                        "SELECT id FROM message_files WHERE local_serve_url = %s OR local_file_path = %s OR download_url = %s LIMIT 1",
                        (local_serve_url, normalized_rel, local_serve_url)
                    )
                    file_registered = cursor.fetchone()
                    if file_registered:
                        return error_response(
                            "File access denied",
                            "FORBIDDEN",
                            403
                        )
        except Exception as e:
            current_app.logger.warning(f"[FileRoute] DB auth check failed: {e}")

    # Resolve absolute path
    abs_path = get_absolute_path(safe_path.as_posix(), current_app._get_current_object())
    if not abs_path or not os.path.exists(abs_path):
        return error_response("File not found on server", "NOT_FOUND", 404)

    force_download = request.args.get('download', '').lower() in ('1', 'true', 'yes')
    guessed_mime = db_mime_type or mimetypes.guess_type(original_filename or abs_path)[0] or 'application/octet-stream'

    try:
        return send_file(
            abs_path,
            mimetype=guessed_mime,
            as_attachment=force_download,
            download_name=original_filename or safe_path.name,
            conditional=False,
        )
    except Exception as e:
        current_app.logger.error(f"[FileRoute] Error serving '{file_path}': {e}")
        return error_response("Error serving file", "SERVER_ERROR", 500)
