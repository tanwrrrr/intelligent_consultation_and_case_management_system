from flask import Blueprint, request, g
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles
from app.services.sse_service import sse_manager
from app.services.notification_service import create_notification, notify_admins

feedback_bp = Blueprint('feedback', __name__, url_prefix='/api/feedback')

# ---------------------------------------------------------------------------
# MOCK DATA (dev fallback)
# ---------------------------------------------------------------------------
MOCK_REVIEWS = [
    {
        "id": 1,
        "consultation_id": 101,
        "consultation_title": "FYP Chapter 2 Architecture Review",
        "student_profile_id": 1,
        "student_name": "John Doe",
        "lecturer_profile_id": 1,
        "lecturer_name": "Dr. Sarah Tan",
        "rating": 5,
        "comments": "Dr. Sarah was extremely helpful in guiding our system database schema design and explaining weighted formula parameters.",
        "created_at": "2026-08-15T14:30:00"
    }
]


# ---------------------------------------------------------------------------
# 1. SUBMIT FEEDBACK (Student Only)
# ---------------------------------------------------------------------------
@feedback_bp.route('', methods=['POST'])
@require_roles('STUDENT')
def submit_feedback():
    """
    Student submits a 1-5 star rating and optional comments for a COMPLETED consultation.
    Automatically updates the lecturer's average_rating and total_reviews.
    """
    user_id = g.current_user['id']
    data = request.get_json() or {}

    consultation_id = data.get('consultation_id')
    rating = data.get('rating')
    comments = (data.get('comments') or '').strip()

    if not consultation_id or rating is None:
        return error_response("consultation_id and rating are required", "VALIDATION_ERROR", 400)

    try:
        rating = int(rating)
        if rating < 1 or rating > 5:
            return error_response("Rating must be an integer between 1 and 5 stars", "VALIDATION_ERROR", 400)
    except (ValueError, TypeError):
        return error_response("Rating must be an integer between 1 and 5", "VALIDATION_ERROR", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(
            data={
                "id": 99,
                "consultation_id": consultation_id,
                "rating": rating,
                "comments": comments,
                "created_at": "2026-08-16T00:40:00"
            },
            message="Feedback submitted successfully (dev mode)",
            status_code=201
        )

    try:
        with get_db_cursor(commit=True) as cursor:
            # 1. Verify consultation belongs to this student and is COMPLETED
            cursor.execute("""
                SELECT c.id, c.student_profile_id, c.lecturer_profile_id, c.status, c.title,
                       lp.user_id AS lecturer_user_id, u_stu.full_name AS student_name
                FROM consultations c
                JOIN student_profiles sp ON c.student_profile_id = sp.id
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                WHERE c.id = %s AND sp.user_id = %s
            """, (consultation_id, user_id))
            consult = cursor.fetchone()

            if not consult:
                return error_response("Consultation not found or unauthorized", "NOT_FOUND", 404)

            if consult['status'] != 'COMPLETED':
                return error_response("Feedback can only be submitted for COMPLETED consultations", "INVALID_STATE", 400)

            student_profile_id = consult['student_profile_id']
            lecturer_profile_id = consult['lecturer_profile_id']

            # 2. Check if feedback already submitted
            cursor.execute("SELECT id FROM feedback WHERE consultation_id = %s", (consultation_id,))
            if cursor.fetchone():
                return error_response("Feedback has already been submitted for this consultation", "CONFLICT", 409)

            # 3. Insert feedback
            cursor.execute("""
                INSERT INTO feedback (consultation_id, student_profile_id, lecturer_profile_id, rating, comments)
                VALUES (%s, %s, %s, %s, %s)
            """, (consultation_id, student_profile_id, lecturer_profile_id, rating, comments if comments else None))
            feedback_id = cursor.lastrowid

            # 4. Recalculate lecturer's average_rating and total_reviews
            cursor.execute("""
                SELECT COUNT(*) AS total_count, AVG(rating) AS avg_rating
                FROM feedback
                WHERE lecturer_profile_id = %s
            """, (lecturer_profile_id,))
            agg = cursor.fetchone()
            total_reviews = agg['total_count']
            avg_rating = round(float(agg['avg_rating']), 2) if agg['avg_rating'] is not None else 5.0

            cursor.execute("""
                UPDATE lecturer_profiles
                SET average_rating = %s, total_reviews = %s
                WHERE id = %s
            """, (avg_rating, total_reviews, lecturer_profile_id))

            # 5. Notify lecturer (in-app + FCM push)
            notif_body = f"{consult['student_name']} rated your session '{consult['title']}' with {rating} stars."
            if comments:
                notif_body += f' Review: "{comments[:80]}..."' if len(comments) > 80 else f' Review: "{comments}"'

            create_notification(
                user_id=consult['lecturer_user_id'],
                title="New Student Review Received",
                body=notif_body,
                notif_type="SYSTEM",
                reference_id=feedback_id,
                reference_type="feedback"
            )

            # 6. Notify Administrators of new feedback & rating
            notify_admins(
                title="New Feedback & Rating",
                body=f"Student {consult['student_name']} submitted a {rating}-star rating for '{consult['title']}'.",
                notif_type="SYSTEM",
                reference_id=feedback_id,
                reference_type="feedback"
            )

            # Publish real-time event to Admin Dashboard after successful commit
            sse_manager.publish(
                event_name="feedback.created",
                section="feedback",
                entity_id=feedback_id,
                data={
                    "consultation_id": consultation_id,
                    "rating": rating,
                    "lecturer_new_average_rating": avg_rating,
                    "lecturer_total_reviews": total_reviews
                }
            )

            return success_response(
                data={
                    "id": feedback_id,
                    "consultation_id": consultation_id,
                    "rating": rating,
                    "comments": comments,
                    "lecturer_new_average_rating": avg_rating,
                    "lecturer_total_reviews": total_reviews
                },
                message="Thank you! Your feedback has been submitted successfully.",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 2. GET FEEDBACK FOR A CONSULTATION
# ---------------------------------------------------------------------------
@feedback_bp.route('/consultation/<int:consultation_id>', methods=['GET'])
@token_required
def get_consultation_feedback(consultation_id):
    """
    Checks and retrieves existing feedback for a consultation.
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"feedback": MOCK_REVIEWS[0]}, message="Feedback retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT f.id, f.consultation_id, f.rating, f.comments, f.created_at,
                       u_stu.full_name AS student_name,
                       u_lec.full_name AS lecturer_name, lp.title AS lecturer_title
                FROM feedback f
                JOIN student_profiles sp ON f.student_profile_id = sp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                JOIN lecturer_profiles lp ON f.lecturer_profile_id = lp.id
                JOIN users u_lec ON lp.user_id = u_lec.id
                WHERE f.consultation_id = %s
            """, (consultation_id,))
            fb = cursor.fetchone()

            return success_response(data={"feedback": fb}, message="Feedback retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 3. GET REVIEWS FOR A LECTURER
# ---------------------------------------------------------------------------
@feedback_bp.route('/lecturer/<int:lecturer_profile_id>', methods=['GET'])
@token_required
def get_lecturer_reviews(lecturer_profile_id):
    """
    Retrieves all student reviews and rating breakdown for a specific lecturer.
    """
    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(
            data={
                "reviews": MOCK_REVIEWS,
                "summary": {
                    "average_rating": 5.0,
                    "total_reviews": 1,
                    "distribution": {5: 1, 4: 0, 3: 0, 2: 0, 1: 0}
                }
            },
            message="Lecturer reviews retrieved (dev mode)"
        )

    try:
        with get_db_cursor() as cursor:
            # 1. Fetch reviews
            cursor.execute("""
                SELECT f.id, f.consultation_id, f.rating, f.comments, f.created_at,
                       u_stu.full_name AS student_name, sp.program AS student_program,
                       c.title AS consultation_title
                FROM feedback f
                JOIN student_profiles sp ON f.student_profile_id = sp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                JOIN consultations c ON f.consultation_id = c.id
                WHERE f.lecturer_profile_id = %s
                ORDER BY f.created_at DESC
            """, (lecturer_profile_id,))
            reviews = cursor.fetchall()

            # 2. Compute rating distribution breakdown
            distribution = {5: 0, 4: 0, 3: 0, 2: 0, 1: 0}
            total_stars = 0
            for r in reviews:
                star = r['rating']
                if star in distribution:
                    distribution[star] += 1
                total_stars += star

            total_count = len(reviews)
            avg = round(total_stars / total_count, 2) if total_count > 0 else 5.0

            return success_response(
                data={
                    "reviews": reviews,
                    "summary": {
                        "average_rating": avg,
                        "total_reviews": total_count,
                        "distribution": distribution
                    }
                },
                message="Lecturer reviews retrieved"
            )
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 4. GET MY REVIEWS / FEEDBACK HISTORY
# ---------------------------------------------------------------------------
@feedback_bp.route('/my-reviews', methods=['GET'])
@token_required
def get_my_reviews():
    """
    Retrieves feedback history for the authenticated user.
    Students see reviews they wrote; Lecturers see reviews they received.
    """
    user_id = g.current_user['id']
    role = g.current_role or g.current_user.get('role_name')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"reviews": MOCK_REVIEWS}, message="My reviews retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            if role == 'STUDENT':
                cursor.execute("""
                    SELECT f.id, f.consultation_id, f.rating, f.comments, f.created_at,
                           c.title AS consultation_title, c.consultation_date,
                           u_lec.full_name AS lecturer_name, lp.title AS lecturer_title, lp.department
                    FROM feedback f
                    JOIN student_profiles sp ON f.student_profile_id = sp.id
                    JOIN lecturer_profiles lp ON f.lecturer_profile_id = lp.id
                    JOIN users u_lec ON lp.user_id = u_lec.id
                    JOIN consultations c ON f.consultation_id = c.id
                    WHERE sp.user_id = %s
                    ORDER BY f.created_at DESC
                """, (user_id,))
            else: # LECTURER
                cursor.execute("""
                    SELECT f.id, f.consultation_id, f.rating, f.comments, f.created_at,
                           c.title AS consultation_title, c.consultation_date,
                           u_stu.full_name AS student_name, sp.program AS student_program
                    FROM feedback f
                    JOIN lecturer_profiles lp ON f.lecturer_profile_id = lp.id
                    JOIN student_profiles sp ON f.student_profile_id = sp.id
                    JOIN users u_stu ON sp.user_id = u_stu.id
                    JOIN consultations c ON f.consultation_id = c.id
                    WHERE lp.user_id = %s
                    ORDER BY f.created_at DESC
                """, (user_id,))

            reviews = cursor.fetchall()
            return success_response(data={"reviews": reviews}, message="Reviews retrieved")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)


# ---------------------------------------------------------------------------
# 5. ADMIN: GET ALL FEEDBACK & RATINGS
# ---------------------------------------------------------------------------
@feedback_bp.route('/admin/all', methods=['GET'])
@require_roles('ADMIN')
def admin_list_all_feedback():
    """
    Admin endpoint to view and filter all student feedback and ratings system-wide.
    """
    rating_filter = request.args.get('rating')
    search = request.args.get('search', '').strip()

    db_connected, _ = check_db_connection()
    if not db_connected:
        return success_response(data={"feedback": [], "total": 0}, message="Feedback list retrieved (dev mode)")

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT f.id, f.consultation_id, f.rating, f.comments, f.created_at,
                       c.title AS consultation_title, c.consultation_date,
                       u_stu.full_name AS student_name, sp.student_id_number,
                       u_lec.full_name AS lecturer_name, lp.title AS lecturer_title, lp.department
                FROM feedback f
                JOIN student_profiles sp ON f.student_profile_id = sp.id
                JOIN users u_stu ON sp.user_id = u_stu.id
                JOIN lecturer_profiles lp ON f.lecturer_profile_id = lp.id
                JOIN users u_lec ON lp.user_id = u_lec.id
                JOIN consultations c ON f.consultation_id = c.id
                WHERE 1=1
            """
            params = []

            if rating_filter:
                try:
                    r_val = int(rating_filter)
                    query += " AND f.rating = %s"
                    params.append(r_val)
                except ValueError:
                    pass

            if search:
                query += " AND (c.title LIKE %s OR u_stu.full_name LIKE %s OR u_lec.full_name LIKE %s OR f.comments LIKE %s)"
                params.extend([f"%{search}%", f"%{search}%", f"%{search}%", f"%{search}%"])

            query += " ORDER BY f.created_at DESC"
            cursor.execute(query, params)
            feedback_list = cursor.fetchall()
            return success_response(data={"feedback": feedback_list, "total": len(feedback_list)}, message="All feedback retrieved successfully")
    except Exception as e:
        return error_response(f"Database error: {str(e)}", "SERVER_ERROR", 500)

