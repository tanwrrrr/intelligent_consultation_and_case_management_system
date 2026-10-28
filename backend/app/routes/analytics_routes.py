import logging
from flask import Blueprint, request
from app.database import get_db_cursor
from app.middlewares.auth_middleware import require_roles
from app.utils.responses import success_response, error_response

logger = logging.getLogger(__name__)
analytics_bp = Blueprint('analytics', __name__)


@analytics_bp.route('/admin/summary', methods=['GET'])
@require_roles('ADMIN')
def get_admin_summary():
    """
    Admin dashboard: overall platform summary statistics.
    Returns user counts, consultation KPIs, case KPIs, and top lecturer ratings.
    """
    try:
        with get_db_cursor() as cursor:
            # --- User counts ---
            cursor.execute("""
                SELECT r.name AS role, COUNT(u.id) AS count
                FROM users u
                JOIN roles r ON u.role_id = r.id
                WHERE u.status = 'ACTIVE'
                GROUP BY r.name
            """)
            role_rows = cursor.fetchall()
            users_by_role = {row['role']: row['count'] for row in role_rows}
            total_users = sum(users_by_role.values())

            # --- Consultation KPIs ---
            cursor.execute("""
                SELECT
                    COUNT(*) AS total,
                    SUM(CASE WHEN status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed,
                    SUM(CASE WHEN status = 'PENDING'   THEN 1 ELSE 0 END) AS pending,
                    SUM(CASE WHEN status = 'APPROVED'  THEN 1 ELSE 0 END) AS approved,
                    SUM(CASE WHEN status = 'REJECTED'  THEN 1 ELSE 0 END) AS rejected,
                    SUM(CASE WHEN status = 'CANCELLED' THEN 1 ELSE 0 END) AS cancelled
                FROM consultations
            """)
            c_kpi = cursor.fetchone() or {}
            total_consultations = c_kpi.get('total', 0) or 0
            completed_consultations = c_kpi.get('completed', 0) or 0
            completion_rate = round(
                (completed_consultations / total_consultations * 100) if total_consultations > 0 else 0, 1
            )

            # --- Case KPIs ---
            cursor.execute("""
                SELECT
                    COUNT(*) AS total,
                    SUM(CASE WHEN status = 'RESOLVED' THEN 1 ELSE 0 END) AS resolved,
                    SUM(CASE WHEN status = 'OPEN'     THEN 1 ELSE 0 END) AS open_cases,
                    SUM(CASE WHEN status = 'IN_PROGRESS' THEN 1 ELSE 0 END) AS in_progress
                FROM consultation_cases
            """)
            case_kpi = cursor.fetchone() or {}

            # --- Consultation status breakdown (for donut chart) ---
            cursor.execute("""
                SELECT status, COUNT(*) AS count
                FROM consultations
                GROUP BY status
                ORDER BY count DESC
            """)
            status_breakdown = [
                {'label': row['status'], 'value': row['count']}
                for row in cursor.fetchall()
            ]

            # --- Weekly consultation trend (last 8 weeks) ---
            cursor.execute("""
                SELECT
                    YEARWEEK(created_at, 1) AS yw,
                    DATE_FORMAT(MIN(created_at), '%Y-%m-%d') AS week_start,
                    COUNT(*) AS count
                FROM consultations
                WHERE created_at >= DATE_SUB(NOW(), INTERVAL 8 WEEK)
                GROUP BY YEARWEEK(created_at, 1)
                ORDER BY yw ASC
            """)
            weekly_trend = [
                {'week': row['week_start'], 'count': row['count']}
                for row in cursor.fetchall()
            ]

            # --- Category breakdown ---
            cursor.execute("""
                SELECT cat.name AS category, COUNT(c.id) AS count
                FROM consultations c
                JOIN categories cat ON c.category_id = cat.id
                GROUP BY cat.name
                ORDER BY count DESC
                LIMIT 8
            """)
            category_breakdown = [
                {'label': row['category'], 'value': row['count']}
                for row in cursor.fetchall()
            ]

            # --- Mode breakdown (PHYSICAL vs ONLINE) ---
            cursor.execute("""
                SELECT mode, COUNT(*) AS count
                FROM consultations
                GROUP BY mode
            """)
            mode_breakdown = [
                {'label': row['mode'] or 'UNSPECIFIED', 'value': row['count']}
                for row in cursor.fetchall()
            ]

            # --- Top rated lecturers ---
            cursor.execute("""
                SELECT
                    u.full_name,
                    lp.department,
                    ROUND(AVG(f.rating), 2) AS avg_rating,
                    COUNT(f.id) AS review_count
                FROM feedback f
                JOIN consultations c ON f.consultation_id = c.id
                JOIN lecturer_profiles lp ON c.lecturer_profile_id = lp.id
                JOIN users u ON lp.user_id = u.id
                GROUP BY u.id, u.full_name, lp.department
                ORDER BY avg_rating DESC, review_count DESC
                LIMIT 5
            """)
            top_lecturers = [
                {
                    'name': row['full_name'],
                    'department': row['department'],
                    'avg_rating': float(row['avg_rating']) if row['avg_rating'] else 0.0,
                    'review_count': row['review_count'],
                }
                for row in cursor.fetchall()
            ]

            # --- Waiting list summary ---
            cursor.execute("""
                SELECT
                    COUNT(*) AS total,
                    SUM(CASE WHEN status = 'WAITING' THEN 1 ELSE 0 END) AS waiting,
                    SUM(CASE WHEN status = 'NOTIFIED' THEN 1 ELSE 0 END) AS notified
                FROM waiting_list
            """)
            wl = cursor.fetchone() or {}

            # --- Attendance breakdown ---
            cursor.execute("""
                SELECT status, COUNT(*) AS count
                FROM attendance
                GROUP BY status
            """)
            attendance_breakdown = [
                {'label': row['status'], 'value': row['count']}
                for row in cursor.fetchall()
            ]

            # --- Recent Activities ---
            cursor.execute("""
                (SELECT 'BOOKING' AS type, CONCAT('Consultation booked: ', title) AS description, created_at FROM consultations)
                UNION ALL
                (SELECT 'CASE' AS type, CONCAT('Case created: ', title) AS description, created_at FROM consultation_cases)
                UNION ALL
                (SELECT 'FEEDBACK' AS type, CONCAT('New feedback submitted (', rating, ' Stars)') AS description, created_at FROM feedback)
                UNION ALL
                (SELECT 'USER' AS type, CONCAT('User registered: ', full_name, ' (', (SELECT name FROM roles WHERE id = users.role_id), ')') AS description, created_at FROM users)
                ORDER BY created_at DESC
                LIMIT 8
            """)
            recent_activities = [
                {
                    'type': row['type'],
                    'description': row['description'],
                    'created_at': row['created_at'].strftime('%Y-%m-%d %H:%M') if row['created_at'] else '',
                }
                for row in cursor.fetchall()
            ]

            # --- Average feedback rating ---
            cursor.execute("SELECT ROUND(AVG(rating), 2) AS avg FROM feedback")
            avg_feedback_row = cursor.fetchone()
            avg_rating = float(avg_feedback_row['avg']) if avg_feedback_row and avg_feedback_row['avg'] else 0.0

        summary = {
            'users': {
                'total': total_users,
                'by_role': users_by_role,
            },
            'consultations': {
                'total': total_consultations,
                'completed': completed_consultations,
                'completion_rate_pct': completion_rate,
                'pending': int(c_kpi.get('pending', 0) or 0),
                'approved': int(c_kpi.get('approved', 0) or 0),
                'rejected': int(c_kpi.get('rejected', 0) or 0),
                'cancelled': int(c_kpi.get('cancelled', 0) or 0),
                'status_breakdown': status_breakdown,
                'weekly_trend': weekly_trend,
                'category_breakdown': category_breakdown,
                'mode_breakdown': mode_breakdown,
            },
            'attendance': {
                'breakdown': attendance_breakdown,
            },
            'cases': {
                'total': int(case_kpi.get('total', 0) or 0),
                'resolved': int(case_kpi.get('resolved', 0) or 0),
                'open': int(case_kpi.get('open_cases', 0) or 0),
                'in_progress': int(case_kpi.get('in_progress', 0) or 0),
            },
            'feedback': {
                'avg_platform_rating': avg_rating,
                'top_lecturers': top_lecturers,
            },
            'waiting_list': {
                'total': int(wl.get('total', 0) or 0),
                'waiting': int(wl.get('waiting', 0) or 0),
                'notified': int(wl.get('notified', 0) or 0),
            },
            'recent_activities': recent_activities,
        }

        return success_response(
            data=summary,
            message="Admin summary analytics retrieved successfully."
        )

    except Exception as e:
        logger.exception("Error in get_admin_summary")
        return error_response(
            message=str(e),
            error_code="ANALYTICS_ERROR",
            status_code=500
        )


@analytics_bp.route('/lecturer/workload', methods=['GET'])
@require_roles('ADMIN')
def get_lecturer_workload():
    """
    Per-lecturer workload metrics for admin monitoring view.
    Returns consultation count, completion rate, active cases, and average rating.
    """
    try:
        with get_db_cursor() as cursor:
            cursor.execute("""
                SELECT
                    u.id AS lecturer_id,
                    u.full_name,
                    lp.department,
                    lp.title AS position,
                    COUNT(DISTINCT c.id) AS total_consultations,
                    SUM(CASE WHEN c.status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed,
                    SUM(CASE WHEN c.status = 'PENDING'   THEN 1 ELSE 0 END) AS pending,
                    SUM(CASE WHEN c.status = 'APPROVED'  THEN 1 ELSE 0 END) AS approved,
                    COUNT(DISTINCT cc.id) AS total_cases,
                    SUM(CASE WHEN cc.status IN ('OPEN','IN_PROGRESS') THEN 1 ELSE 0 END) AS active_cases,
                    ROUND(AVG(f.rating), 2) AS avg_rating,
                    COUNT(DISTINCT f.id) AS review_count
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                LEFT JOIN consultations c ON c.lecturer_profile_id = lp.id
                LEFT JOIN consultation_cases cc ON cc.lecturer_profile_id = lp.id
                LEFT JOIN feedback f ON f.consultation_id = c.id
                WHERE u.status = 'ACTIVE'
                GROUP BY u.id, u.full_name, lp.department, lp.title
                ORDER BY total_consultations DESC
            """)
            rows = cursor.fetchall()

        lecturers = []
        for row in rows:
            total = int(row['total_consultations'] or 0)
            completed = int(row['completed'] or 0)
            completion_rate = round((completed / total * 100) if total > 0 else 0, 1)
            lecturers.append({
                'lecturer_id': row['lecturer_id'],
                'name': row['full_name'],
                'department': row['department'],
                'position': row['position'],
                'total_consultations': total,
                'completed': completed,
                'pending': int(row['pending'] or 0),
                'approved': int(row['approved'] or 0),
                'completion_rate_pct': completion_rate,
                'total_cases': int(row['total_cases'] or 0),
                'active_cases': int(row['active_cases'] or 0),
                'avg_rating': float(row['avg_rating']) if row['avg_rating'] else 0.0,
                'review_count': int(row['review_count'] or 0),
            })

        return success_response(
            data={'lecturers': lecturers, 'total': len(lecturers)},
            message="Lecturer workload metrics retrieved successfully."
        )

    except Exception as e:
        logger.exception("Error in get_lecturer_workload")
        return error_response(
            message=str(e),
            error_code="ANALYTICS_ERROR",
            status_code=500
        )


@analytics_bp.route('/feedback/overview', methods=['GET'])
@require_roles('ADMIN')
def get_feedback_overview():
    """
    Feedback analytics: rating distribution and category-level averages.
    """
    try:
        with get_db_cursor() as cursor:
            # Rating distribution (1-5 stars)
            cursor.execute("""
                SELECT rating, COUNT(*) AS count
                FROM feedback
                GROUP BY rating
                ORDER BY rating ASC
            """)
            rating_dist = {str(row['rating']): row['count'] for row in cursor.fetchall()}
            distribution = [
                {'star': i, 'count': rating_dist.get(str(i), 0)}
                for i in range(1, 6)
            ]

            # Category average ratings
            cursor.execute("""
                SELECT cat.name AS category, ROUND(AVG(f.rating), 2) AS avg_rating, COUNT(f.id) AS count
                FROM feedback f
                JOIN consultations c ON f.consultation_id = c.id
                JOIN categories cat ON c.category_id = cat.id
                GROUP BY cat.name
                ORDER BY avg_rating DESC
            """)
            by_category = [
                {
                    'category': row['category'],
                    'avg_rating': float(row['avg_rating']) if row['avg_rating'] else 0.0,
                    'count': row['count'],
                }
                for row in cursor.fetchall()
            ]

            cursor.execute("SELECT COUNT(*) AS total FROM feedback")
            total_reviews = (cursor.fetchone() or {}).get('total', 0)

        return success_response(
            data={
                'total_reviews': total_reviews,
                'rating_distribution': distribution,
                'by_category': by_category,
            },
            message="Feedback overview retrieved successfully."
        )

    except Exception as e:
        logger.exception("Error in get_feedback_overview")
        return error_response(
            message=str(e),
            error_code="ANALYTICS_ERROR",
            status_code=500
        )
