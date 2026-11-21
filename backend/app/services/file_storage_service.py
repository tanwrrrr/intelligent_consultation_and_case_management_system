"""
Flask-Managed Local File Storage Service
=========================================
Replaces Firebase Storage for Student–Lecturer message attachments and
consultation documents.  All files are stored under UPLOAD_FOLDER on the
server filesystem; access is controlled by the existing Firebase Auth +
MySQL RBAC middleware — no Firebase Storage or Blaze plan required.

Allowed MIME types and maximum file size are enforced here to prevent
malicious uploads.  The original `firebase_storage_path` and
`download_url` columns are kept intact (now nullable) for backward
compatibility with any existing records.
"""

import os
import uuid
import logging
import mimetypes
from pathlib import Path
from datetime import datetime
from werkzeug.utils import secure_filename

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Configuration — override via Flask app.config or environment variables
# ---------------------------------------------------------------------------
# Default upload root: backend/uploads/   (created automatically)
_DEFAULT_UPLOAD_FOLDER = str(Path(__file__).resolve().parent.parent.parent / "uploads")

# Maximum per-file upload size: 50 MB
MAX_CONTENT_LENGTH = 50 * 1024 * 1024  # bytes

# Allowed MIME types — expand as needed
ALLOWED_MIME_TYPES = {
    # Documents
    "application/pdf",
    "application/msword",
    "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    "application/vnd.ms-excel",
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "application/vnd.ms-powerpoint",
    "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    "text/plain",
    "text/csv",
    # Images
    "image/jpeg",
    "image/png",
    "image/gif",
    "image/webp",
    "image/svg+xml",
    # Videos
    "video/mp4",
    "video/quicktime",
    "video/x-msvideo",
    "video/webm",
    "video/3gpp",
    "video/x-matroska",
    # Audio
    "audio/mpeg",
    "audio/wav",
    "audio/ogg",
    "audio/mp4",
    # Archives
    "application/zip",
    "application/x-zip-compressed",
}

# Sub-directory strategy: files/{context_type}/{context_id}/{uuid_filename}
# context_type: 'consultations' | 'cases' | 'messages'


def get_upload_folder(app=None):
    """Return the absolute upload folder path, creating it if needed."""
    folder = _DEFAULT_UPLOAD_FOLDER
    if app:
        folder = app.config.get("UPLOAD_FOLDER", _DEFAULT_UPLOAD_FOLDER)
    Path(folder).mkdir(parents=True, exist_ok=True)
    return folder


def is_allowed_file(file_storage_obj):
    """
    Validate the uploaded file against the allowed MIME type whitelist.
    Uses both the browser-provided content-type and a fallback magic-byte
    guess from the extension for robustness.
    Returns (ok: bool, mime_type: str, error_msg: str | None)
    """
    if not file_storage_obj or not file_storage_obj.filename:
        return False, "", "No file provided"

    # Check file size by seeking to end
    file_storage_obj.seek(0, 2)  # seek to end
    size = file_storage_obj.tell()
    file_storage_obj.seek(0)  # reset

    if size == 0:
        return False, "", "Empty file is not allowed"

    if size > MAX_CONTENT_LENGTH:
        mb = MAX_CONTENT_LENGTH // (1024 * 1024)
        return False, "", f"File too large. Maximum size is {mb} MB"

    # Determine MIME type
    provided_mime = (file_storage_obj.mimetype or "").lower().split(";")[0].strip()
    ext_mime = (
        mimetypes.guess_type(file_storage_obj.filename or "")[0] or ""
    ).lower()
    mime_type = provided_mime if provided_mime in ALLOWED_MIME_TYPES else ext_mime

    if mime_type not in ALLOWED_MIME_TYPES:
        return False, mime_type, f"File type '{mime_type}' is not permitted"

    return True, mime_type, None


def save_file(file_storage_obj, context_type: str, context_id, app=None):
    """
    Persist an uploaded file to local storage.

    Parameters
    ----------
    file_storage_obj : werkzeug.datastructures.FileStorage
        The uploaded file from request.files.
    context_type : str
        One of 'consultations', 'cases', or 'messages'.
    context_id : int | str
        ID of the linked consultation / case / message.
    app : Flask app instance (optional, used to read UPLOAD_FOLDER config)

    Returns
    -------
    dict with keys:
        local_file_path  — relative path stored in DB  e.g. messages/42/abc.pdf
        abs_path         — full filesystem path
        file_name        — original sanitised filename
        file_type        — MIME type string
        file_size        — integer bytes
        local_serve_url  — API URL for download  e.g. /api/files/messages/42/abc.pdf
    Raises ValueError on validation failure.
    """
    ok, mime_type, err = is_allowed_file(file_storage_obj)
    if not ok:
        raise ValueError(err)

    # Sanitise filename and generate unique name to avoid collisions
    original_name = secure_filename(file_storage_obj.filename or "upload")
    ext = Path(original_name).suffix.lower()
    unique_name = f"{uuid.uuid4().hex}{ext}"

    # Build directory: uploads/<context_type>/<context_id>/
    upload_root = get_upload_folder(app)
    sub_dir = Path(upload_root) / context_type / str(context_id)
    sub_dir.mkdir(parents=True, exist_ok=True)

    abs_path = sub_dir / unique_name
    file_storage_obj.save(str(abs_path))

    # Record the size after save (authoritative)
    file_size = abs_path.stat().st_size

    # Relative path used in DB and serve URL
    rel_path = f"{context_type}/{context_id}/{unique_name}"
    serve_url = f"/api/files/{rel_path}"

    logger.info(
        f"[FileStorage] Saved '{original_name}' → '{rel_path}' "
        f"({file_size} bytes, {mime_type})"
    )

    return {
        "local_file_path": rel_path,
        "abs_path": str(abs_path),
        "file_name": original_name,
        "file_type": mime_type,
        "file_size": file_size,
        "local_serve_url": serve_url,
    }


def delete_file(local_file_path: str, app=None):
    """
    Remove a file from local storage.  Silently ignores missing files.
    """
    if not local_file_path:
        return False
    upload_root = get_upload_folder(app)
    abs_path = Path(upload_root) / local_file_path
    try:
        abs_path.unlink(missing_ok=True)
        logger.info(f"[FileStorage] Deleted '{local_file_path}'")
        return True
    except Exception as e:
        logger.warning(f"[FileStorage] Could not delete '{local_file_path}': {e}")
        return False


def get_absolute_path(local_file_path: str, app=None):
    """
    Resolve the absolute path of a stored file for send_file().
    Returns None if the file does not exist.
    """
    if not local_file_path:
        return None
    upload_root = get_upload_folder(app)
    abs_path = Path(upload_root) / local_file_path
    return str(abs_path) if abs_path.exists() else None
