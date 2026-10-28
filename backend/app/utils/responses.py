from flask import jsonify
import datetime
import decimal

def _sanitize_data(obj):
    """
    Recursively converts non-JSON serializable objects (date, time, timedelta, Decimal, bytes)
    returned from PyMySQL / DB drivers to JSON-compliant primitives.
    """
    if obj is None:
        return None
    elif isinstance(obj, (datetime.datetime, datetime.date)):
        return obj.isoformat()
    elif isinstance(obj, datetime.timedelta):
        total_seconds = int(obj.total_seconds())
        hours = total_seconds // 3600
        minutes = (total_seconds % 3600) // 60
        seconds = total_seconds % 60
        return f"{hours:02d}:{minutes:02d}:{seconds:02d}"
    elif isinstance(obj, datetime.time):
        return obj.strftime("%H:%M:%S")
    elif isinstance(obj, decimal.Decimal):
        return float(obj)
    elif isinstance(obj, bytes):
        return obj.decode('utf-8', errors='ignore')
    elif isinstance(obj, dict):
        return {k: _sanitize_data(v) for k, v in obj.items()}
    elif isinstance(obj, (list, tuple, set)):
        return [_sanitize_data(item) for item in obj]
    return obj

def success_response(data=None, message="Operation completed successfully", status_code=200):
    """
    Standard format for successful responses.
    """
    sanitized = _sanitize_data(data) if data is not None else {}
    payload = {
        "success": True,
        "message": message,
        "data": sanitized
    }
    return jsonify(payload), status_code

def error_response(message="An error occurred", error_code="BAD_REQUEST", status_code=400, details=None):
    """
    Standard format for error responses.
    """
    sanitized_details = _sanitize_data(details) if details is not None else {}
    payload = {
        "success": False,
        "error": {
            "code": error_code,
            "message": message,
            "details": sanitized_details
        }
    }
    return jsonify(payload), status_code

