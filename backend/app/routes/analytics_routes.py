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
                    SUM(CASE WHEN status = 'CANCELLED' THEN 1 ELSE 0 END) AS cancelled,
                    SUM(CASE WHEN status = 'NO_SHOW'   THEN 1 ELSE 0 END) AS no_show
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
                    SUM(CASE WHEN status = 'CLOSED' THEN 1 ELSE 0 END) AS closed,
                    SUM(CASE WHEN status IN ('IN_PROGRESS', 'OPEN') THEN 1 ELSE 0 END) AS open_cases,
                    SUM(CASE WHEN status IN ('IN_PROGRESS', 'OPEN') THEN 1 ELSE 0 END) AS in_progress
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

            # --- Weekly consultation trend (last 8 weeks in Malaysia Time UTC+8) ---
            from datetime import datetime as dt_datetime, timezone, timedelta
            today_myt = dt_datetime.now(timezone(timedelta(hours=8))).date()
            eight_weeks_ago_myt = today_myt - timedelta(weeks=8)
            cursor.execute("""
                SELECT
                    YEARWEEK(consultation_date, 1) AS yw,
                    DATE_FORMAT(MIN(consultation_date), '%%Y-%%m-%%d') AS week_start,
                    COUNT(*) AS count
                FROM consultations
                WHERE consultation_date >= %s
                GROUP BY YEARWEEK(consultation_date, 1)
                ORDER BY yw ASC
            """, (eight_weeks_ago_myt,))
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
                    SUM(CASE WHEN status = 'OFFERED' THEN 1 ELSE 0 END) AS notified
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
                'no_show': int(c_kpi.get('no_show', 0) or 0),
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
                'closed': int(case_kpi.get('closed', 0) or 0),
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
                    COALESCE(c_agg.total_consultations, 0) AS total_consultations,
                    COALESCE(c_agg.completed, 0) AS completed,
                    COALESCE(c_agg.pending, 0) AS pending,
                    COALESCE(c_agg.approved, 0) AS approved,
                    COALESCE(cc_agg.total_cases, 0) AS total_cases,
                    COALESCE(cc_agg.active_cases, 0) AS active_cases,
                    COALESCE(fb_agg.avg_rating, 0.0) AS avg_rating,
                    COALESCE(fb_agg.review_count, 0) AS review_count
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                LEFT JOIN (
                    SELECT
                        lecturer_profile_id,
                        COUNT(*) AS total_consultations,
                        SUM(CASE WHEN status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed,
                        SUM(CASE WHEN status = 'PENDING'   THEN 1 ELSE 0 END) AS pending,
                        SUM(CASE WHEN status = 'APPROVED'  THEN 1 ELSE 0 END) AS approved
                    FROM consultations
                    GROUP BY lecturer_profile_id
                ) c_agg ON c_agg.lecturer_profile_id = lp.id
                LEFT JOIN (
                    SELECT
                        lecturer_profile_id,
                        COUNT(*) AS total_cases,
                        SUM(CASE WHEN status IN ('OPEN','IN_PROGRESS') THEN 1 ELSE 0 END) AS active_cases
                    FROM consultation_cases
                    GROUP BY lecturer_profile_id
                ) cc_agg ON cc_agg.lecturer_profile_id = lp.id
                LEFT JOIN (
                    SELECT
                        c.lecturer_profile_id,
                        ROUND(AVG(f.rating), 2) AS avg_rating,
                        COUNT(f.id) AS review_count
                    FROM feedback f
                    JOIN consultations c ON f.consultation_id = c.id
                    GROUP BY c.lecturer_profile_id
                ) fb_agg ON fb_agg.lecturer_profile_id = lp.id
                WHERE u.status = 'ACTIVE'
                ORDER BY total_consultations DESC
            """)
            rows = cursor.fetchall()

        lecturers = []
        for row in rows:
            total = int(row['total_consultations'] or 0)
            completed = int(row['completed'] or 0)
            if completed > total:
                total = completed
            completion_rate = round(min(100.0, (completed / total * 100)) if total > 0 else 0, 1)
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


def _generate_excel_response(filename, sheet_title, headers, rows):
    import io, openpyxl
    from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
    from openpyxl.utils import get_column_letter
    from flask import Response

    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = sheet_title[:31]
    ws.views.sheetView[0].showGridLines = True

    header_font = Font(name='Segoe UI', size=11, bold=True, color='FFFFFF')
    header_fill = PatternFill(start_color='1E3A8A', end_color='1E3A8A', fill_type='solid')
    header_align = Alignment(horizontal='center', vertical='center', wrap_text=True)

    thin_border = Border(
        left=Side(style='thin', color='CBD5E1'),
        right=Side(style='thin', color='CBD5E1'),
        top=Side(style='thin', color='CBD5E1'),
        bottom=Side(style='thin', color='CBD5E1')
    )

    data_font = Font(name='Segoe UI', size=10)
    data_align = Alignment(vertical='center')

    ws.append(headers)
    ws.row_dimensions[1].height = 28
    for col_num in range(1, len(headers) + 1):
        cell = ws.cell(row=1, column=col_num)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = header_align
        cell.border = thin_border

    for r_idx, row in enumerate(rows, start=2):
        ws.append(row)
        ws.row_dimensions[r_idx].height = 22
        for col_num in range(1, len(headers) + 1):
            cell = ws.cell(row=r_idx, column=col_num)
            cell.font = data_font
            cell.alignment = data_align
            cell.border = thin_border

    for col in ws.columns:
        max_len = 0
        for cell in col:
            val_str = str(cell.value or '')
            max_len = max(max_len, len(val_str))
        col_letter = get_column_letter(col[0].column)
        # Ensure at least width 20 so date YYYY-MM-DD and timestamps never show #######
        ws.column_dimensions[col_letter].width = max(max_len + 5, 20)

    buf = io.BytesIO()
    wb.save(buf)

    return Response(
        buf.getvalue(),
        mimetype='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        headers={'Content-Disposition': f'attachment; filename="{filename}"'}
    )


@analytics_bp.route('/export/excel', methods=['POST'])
@require_roles('ADMIN')
def export_analytics_excel():
    data = request.get_json() or {}
    report_type = data.get('report_type')
    headers = data.get('headers', [])
    rows = data.get('rows', [])
    filename = data.get('filename', f'UniConsult_{report_type or "Report"}.xlsx')

    if not filename.endswith('.xlsx'):
        filename = f"{filename}.xlsx"

    sheet_title = report_type or 'Report'
    return _generate_excel_response(filename, sheet_title, headers, rows)

