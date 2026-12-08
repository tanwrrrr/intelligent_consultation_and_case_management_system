from flask import Blueprint, request, current_app
from app.utils.responses import success_response, error_response
from app.services.recommendation_service import calculate_recommendations
from app.services.firebase_service import verify_firebase_token
from app.middlewares.auth_middleware import token_required, require_roles
from app.database import get_db_cursor, check_db_connection

recommendation_bp = Blueprint('recommendations', __name__, url_prefix='/api/recommendations')

@recommendation_bp.route('/lecturers', methods=['POST', 'GET'])
def get_lecturer_recommendations():
    """
    Computes rule-based ranked lecturer recommendations for a student consultation request.
    Mathematical formula:
    Final Score = (w_exp * ExpertiseMatch) + (w_avail * AvailabilityScore) + (w_rating * RatingScore)
    """
    if request.method == 'POST':
        data = request.get_json() or {}
        category_id = data.get('category_id')
        topic_id = data.get('topic_id')
        faculty_code = data.get('faculty_code')
        keywords_str = data.get('description') or data.get('keywords') or ''
        preferred_date = data.get('preferred_date')
        preferred_time_start = data.get('preferred_time_start')
        preferred_time_end = data.get('preferred_time_end')
        mode = data.get('mode')
        client_student_id = data.get('student_user_id') or data.get('student_id')
    else:
        category_id = request.args.get('category_id')
        topic_id = request.args.get('topic_id')
        faculty_code = request.args.get('faculty_code')
        keywords_str = request.args.get('keywords') or request.args.get('description') or ''
        preferred_date = request.args.get('preferred_date')
        preferred_time_start = request.args.get('preferred_time_start')
        preferred_time_end = request.args.get('preferred_time_end')
        mode = request.args.get('mode')
        client_student_id = request.args.get('student_user_id') or request.args.get('student_id')

    # Security: Resolve student identity from verified Firebase ID Token rather than trusting client-supplied ID
    effective_student_id = None
    auth_header = request.headers.get('Authorization')
    token_was_invalid = False
    if auth_header and auth_header.startswith('Bearer '):
        token = auth_header.split(' ', 1)[1]
        decoded = verify_firebase_token(token)
        if decoded:
            uid = decoded.get('uid')
            db_ok, _ = check_db_connection()
            if db_ok:
                try:
                    with get_db_cursor() as cursor:
                        cursor.execute("SELECT id FROM users WHERE firebase_uid = %s", (uid,))
                        auth_user = cursor.fetchone()
                        if auth_user:
                            effective_student_id = auth_user['id']
                except Exception:
                    pass
        else:
            token_was_invalid = True

    # If caller explicitly sent an expired/invalid Bearer token for personalized INTERESTS mode,
    # return 401 so ApiClient can refresh the Firebase ID token and retry cleanly.
    if token_was_invalid and (mode or '').upper() == 'INTERESTS':
        return error_response(
            "Invalid or expired authentication token",
            "INVALID_TOKEN",
            401
        )

    # Fall back to client ID only when unauthenticated (e.g. mock test tokens or public discovery)
    if not effective_student_id and client_student_id:
        effective_student_id = client_student_id

    try:
        ranked_lecturers = calculate_recommendations(
            category_id=category_id,
            topic_id=topic_id,
            faculty_code=faculty_code,
            keywords_str=keywords_str,
            preferred_date=preferred_date,
            preferred_time_start=preferred_time_start,
            preferred_time_end=preferred_time_end,
            mode=mode,
            student_user_id=effective_student_id
        )

        return success_response(
            data={
                "recommendations": ranked_lecturers,
                "total_matched": len(ranked_lecturers),
                "formula": "Score = (w_exp * ExpertiseMatch) + (w_avail * AvailabilityScore) + (w_rating * RatingScore)",
                "weights": {
                    "expertise": current_app.config.get('REC_WEIGHT_EXPERTISE', 0.50),
                    "availability": current_app.config.get('REC_WEIGHT_AVAILABILITY', 0.30),
                    "rating": current_app.config.get('REC_WEIGHT_RATING', 0.20)
                }
            },
            message="Lecturer recommendations calculated successfully"
        )
    except Exception as e:
        return error_response(f"Error calculating recommendations: {str(e)}", "SERVER_ERROR", 500)


@recommendation_bp.route('/weights', methods=['GET'])
def get_recommendation_weights():
    """
    Returns the current backend configurable scoring weights and formula description.
    """
    return success_response(
        data={
            "weights": {
                "expertise_weight": current_app.config.get('REC_WEIGHT_EXPERTISE', 0.50),
                "availability_weight": current_app.config.get('REC_WEIGHT_AVAILABILITY', 0.30),
                "rating_weight": current_app.config.get('REC_WEIGHT_RATING', 0.20)
            },
            "formula": "Final Score = (w_exp * ExpertiseMatch) + (w_avail * AvailabilityScore) + (w_rating * RatingScore)",
            "description": "Rule-based multi-criteria weighted scoring algorithm."
        },
        message="Recommendation configuration retrieved"
    )


@recommendation_bp.route('/weights', methods=['PUT'])
@token_required
@require_roles('ADMIN')
def update_recommendation_weights():
    """
    Admin updates the scoring weights in runtime configuration.
    Weights must sum to 1.0 (or close to 1.0).
    """
    data = request.get_json() or {}
    w_exp = data.get('expertise_weight')
    w_avail = data.get('availability_weight')
    w_rating = data.get('rating_weight')

    if w_exp is None or w_avail is None or w_rating is None:
        return error_response("Missing required weights: expertise_weight, availability_weight, rating_weight", "VALIDATION_ERROR", 400)

    try:
        w_exp = float(w_exp)
        w_avail = float(w_avail)
        w_rating = float(w_rating)

        total = round(w_exp + w_avail + w_rating, 2)
        if total != 1.0:
            return error_response(f"Weights must sum to 1.0 (current sum: {total})", "VALIDATION_ERROR", 400)

        current_app.config['REC_WEIGHT_EXPERTISE'] = w_exp
        current_app.config['REC_WEIGHT_AVAILABILITY'] = w_avail
        current_app.config['REC_WEIGHT_RATING'] = w_rating

        return success_response(
            data={
                "weights": {
                    "expertise_weight": w_exp,
                    "availability_weight": w_avail,
                    "rating_weight": w_rating
                }
            },
            message="Recommendation weights updated successfully"
        )
    except (ValueError, TypeError) as e:
        return error_response(f"Invalid weight format: {str(e)}", "VALIDATION_ERROR", 400)

