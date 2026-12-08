import csv
import io
import datetime
from flask import Blueprint, request, g, current_app, Response, send_file
from app.utils.responses import success_response, error_response
from app.database import get_db_cursor, check_db_connection
from app.middlewares.auth_middleware import token_required, require_roles as role_required
from app.services.directory_service import (
    TAR_UMT_ACADEMIC_STRUCTURE,
    validate_institutional_email,
    validate_student_id_format,
    generate_next_student_id,
    validate_academic_combination
)
from app.services.directory_excel_service import (
    generate_student_excel_template,
    generate_lecturer_excel_template,
    parse_excel_directory_file
)
from app.services.notification_service import notify_admins

directory_bp = Blueprint('directory', __name__, url_prefix='/api')

@directory_bp.route('/directory/academic-structure', methods=['GET'])
def get_academic_structure():
    """
    Returns verified TAR UMT Academic Structure (Faculties, Programmes, Departments, Campuses).
    Publicly accessible to populate UI dropdowns.
    """
    return success_response(
        data=TAR_UMT_ACADEMIC_STRUCTURE,
        message="Academic structure retrieved successfully"
    )

@directory_bp.route('/admin/directory', methods=['GET'])
@token_required
@role_required('ADMIN')
def list_directory():
    """
    Lists pre-registered institutional directory entries with filtering and search.
    """
    role_filter = request.args.get('role') # STUDENT, LECTURER, ALL
    status_filter = request.args.get('status') # ELIGIBLE, REGISTERED, DISABLED, LINKED, ALL
    search = request.args.get('search', '').strip().lower()

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT d.id, d.institutional_id, d.email, d.full_name, d.role_id,
                       r.name AS role_name, d.registration_year, d.faculty, d.program,
                       d.department, d.campus, d.year_of_study, d.academic_title,
                       d.status, d.user_id, d.created_at, d.updated_at,
                       u.firebase_uid, u.status as user_account_status
                FROM institutional_directory d
                JOIN roles r ON d.role_id = r.id
                LEFT JOIN users u ON d.user_id = u.id
                WHERE 1=1
            """
            params = []

            if role_filter and role_filter.upper() != 'ALL':
                query += " AND r.name = %s"
                params.append(role_filter.upper())

            if status_filter and status_filter.upper() != 'ALL':
                query += " AND d.status = %s"
                params.append(status_filter.upper())

            if search:
                query += " AND (LOWER(d.full_name) LIKE %s OR LOWER(d.email) LIKE %s OR LOWER(d.institutional_id) LIKE %s)"
                term = f"%{search}%"
                params.extend([term, term, term])

            query += " ORDER BY d.id DESC"
            cursor.execute(query, tuple(params))
            entries = cursor.fetchall()

            return success_response(
                data={"directory": entries, "count": len(entries)},
                message="Directory records retrieved successfully"
            )
    except Exception as e:
        return error_response(f"Failed to fetch directory: {str(e)}", "SERVER_ERROR", 500)

@directory_bp.route('/admin/directory/student', methods=['POST'])
@token_required
@role_required('ADMIN')
def add_directory_student():
    """
    Pre-registers a student in the institutional directory.
    Validates institutional email domain (@student.tarc.edu.my).
    Either accepts a verified Student ID or automatically generates the next sequential ID.
    """
    data = request.get_json() or {}
    email = (data.get('email') or '').strip().lower()
    full_name = (data.get('full_name') or '').strip()
    registration_year = data.get('registration_year') or datetime.date.today().year
    try:
        registration_year = int(registration_year)
    except (ValueError, TypeError):
        return error_response("Registration year must be a valid 4-digit year (e.g. 2025).", "VALIDATION_ERROR", 400)

    faculty = (data.get('faculty') or 'Faculty of Computing and Information Technology (FOCS)').strip()
    program = (data.get('program') or 'Bachelor of Software Engineering (Honours)').strip()
    campus = (data.get('campus') or 'Main Campus (Kuala Lumpur)').strip()
    year_of_study = int(data.get('year_of_study') or 1)
    if year_of_study < 1 or year_of_study > 3:
        year_of_study = 1
    custom_id = (data.get('student_id') or '').strip()

    if not email or not full_name:
        return error_response("Missing required fields: email, full_name", "VALIDATION_ERROR", 400)

    # Validate TAR UMT academic combination
    valid_acad, acad_err = validate_academic_combination(campus, faculty, programme=program)
    if not valid_acad:
        return error_response(acad_err, "INVALID_ACADEMIC_COMBINATION", 400)

    # Validate email (students must strictly use @student.tarc.edu.my)
    is_valid_email, domain_type, err_msg = validate_institutional_email(email, expected_role='STUDENT')
    if not is_valid_email or domain_type != 'STUDENT':
        return error_response(
            err_msg or "Student university email must end with '@student.tarc.edu.my'.",
            "INVALID_EMAIL_DOMAIN",
            400
        )

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    try:
        with get_db_cursor(commit=True) as cursor:
            # Check duplicate email across users and directory (Part 2)
            cursor.execute("SELECT id FROM users WHERE email = %s", (email,))
            if cursor.fetchone():
                return error_response("This email is already registered. Please sign in instead.", "USER_EXISTS", 409)

            cursor.execute("SELECT id FROM institutional_directory WHERE email = %s", (email,))
            if cursor.fetchone():
                return error_response("An institutional record with this email already exists.", "DUPLICATE_EMAIL", 409)

            cursor.execute("SELECT id FROM roles WHERE name = 'STUDENT'")
            role_row = cursor.fetchone()
            role_id = role_row['id']

            # Mandatory automatic 7-digit Student ID (YYNNNNN) - Part 3 & 5
            student_id = generate_next_student_id(registration_year, cursor)

            cursor.execute("""
                INSERT INTO institutional_directory (
                    institutional_id, email, full_name, role_id, registration_year,
                    faculty, program, campus, year_of_study, status
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, 'ELIGIBLE')
            """, (
                student_id, email, full_name, role_id, registration_year,
                faculty, program, campus, year_of_study
            ))
            new_id = cursor.lastrowid

            return success_response(
                data={
                    "id": new_id,
                    "student_id": student_id,
                    "institutional_id": student_id,
                    "email": email,
                    "full_name": full_name,
                    "role": "STUDENT",
                    "registration_year": registration_year,
                    "faculty": faculty,
                    "program": program,
                    "status": "ELIGIBLE"
                },
                message=f"Student pre-registered successfully with Student ID: {student_id}",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Failed to add student to directory: {str(e)}", "SERVER_ERROR", 500)

@directory_bp.route('/admin/directory/lecturer', methods=['POST'])
@token_required
@role_required('ADMIN')
def add_directory_lecturer():
    """
    Pre-registers a lecturer in the institutional directory.
    Validates institutional email domain (@tarc.edu.my).
    """
    data = request.get_json() or {}
    email = (data.get('email') or '').strip().lower()
    full_name = (data.get('full_name') or '').strip()
    staff_id = (data.get('staff_id') or '').strip()
    faculty = (data.get('faculty') or 'Faculty of Computing and Information Technology (FOCS)').strip()
    department = (data.get('department') or 'Department of Computer Science').strip()
    campus = (data.get('campus') or 'Main Campus (Kuala Lumpur)').strip()
    academic_title = (data.get('academic_title') or '').strip() or None

    if not email or not full_name or not staff_id:
        return error_response("Missing required fields: email, full_name, staff_id", "VALIDATION_ERROR", 400)

    # Validate TAR UMT academic combination
    valid_acad, acad_err = validate_academic_combination(campus, faculty, department=department)
    if not valid_acad:
        return error_response(acad_err, "INVALID_ACADEMIC_COMBINATION", 400)

    # Validate email (allows @tarc.edu.my and authorized @gmail.com)
    is_valid_email, domain_type, err_msg = validate_institutional_email(email, expected_role='LECTURER')
    if not is_valid_email or domain_type != 'STAFF':
        return error_response(
            err_msg or "Lecturer email must be an official staff email (@tarc.edu.my) or an authorized email (@gmail.com).",
            "INVALID_EMAIL_DOMAIN",
            400
        )

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    try:
        with get_db_cursor(commit=True) as cursor:
            # Check duplicate email
            cursor.execute("SELECT id FROM institutional_directory WHERE email = %s", (email,))
            if cursor.fetchone():
                return error_response("An institutional record with this email already exists.", "DUPLICATE_EMAIL", 409)

            # Check duplicate staff_id
            cursor.execute("SELECT id FROM institutional_directory WHERE institutional_id = %s", (staff_id,))
            if cursor.fetchone():
                return error_response(f"Staff ID '{staff_id}' is already registered in the directory.", "DUPLICATE_ID", 409)

            cursor.execute("SELECT id FROM roles WHERE name = 'LECTURER'")
            role_row = cursor.fetchone()
            role_id = role_row['id']

            cursor.execute("""
                INSERT INTO institutional_directory (
                    institutional_id, email, full_name, role_id,
                    faculty, department, campus, academic_title, status
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, 'ELIGIBLE')
            """, (
                staff_id, email, full_name, role_id,
                faculty, department, campus, academic_title
            ))
            new_id = cursor.lastrowid

            return success_response(
                data={
                    "id": new_id,
                    "staff_id": staff_id,
                    "institutional_id": staff_id,
                    "email": email,
                    "full_name": full_name,
                    "role": "LECTURER",
                    "faculty": faculty,
                    "department": department,
                    "academic_title": academic_title,
                    "status": "ELIGIBLE"
                },
                message=f"Lecturer pre-registered successfully with Staff ID: {staff_id}",
                status_code=201
            )
    except Exception as e:
        return error_response(f"Failed to add lecturer to directory: {str(e)}", "SERVER_ERROR", 500)

@directory_bp.route('/admin/directory/template', methods=['GET'])
@token_required
@role_required('ADMIN')
def download_csv_template():
    """
    Returns CSV template for Institutional Directory imports.
    role = STUDENT or LECTURER.
    """
    role = (request.args.get('role') or 'STUDENT').strip().upper()

    output = io.StringIO()
    writer = csv.writer(output)

    if role == 'LECTURER':
        headers = [
            "full_name", "university_email", "staff_id",
            "campus", "faculty", "department",
            "eligibility_status", "phone_number", "office_location"
        ]
        sample_row = [
            "Sarah Tan Mei Ling", "sarahtan@tarc.edu.my", "STF0891",
            "Main Campus (Kuala Lumpur)", "Faculty of Computing and Information Technology (FOCS)",
            "Department of Computer Science", "ELIGIBLE",
            "+60123456789", "Block A, Level 3"
        ]
        filename = "TAR_UMT_Lecturer_Directory_Template.csv"
    else:
        headers = [
            "full_name", "university_email", "admission_year",
            "campus", "faculty", "programme",
            "year_of_study", "eligibility_status", "phone_number"
        ]
        sample_row = [
            "Tan Wei Ren", "tanwr-wm23@student.tarc.edu.my", "2025",
            "Main Campus (Kuala Lumpur)", "Faculty of Computing and Information Technology (FOCS)",
            "Bachelor of Software Engineering (Honours)",
            "3", "ELIGIBLE", "+60123456780"
        ]
        filename = "TAR_UMT_Student_Directory_Template.csv"

    writer.writerow(headers)
    writer.writerow(sample_row)

    return Response(
        output.getvalue(),
        mimetype="text/csv",
        headers={"Content-Disposition": f"attachment; filename={filename}"}
    )

@directory_bp.route('/admin/directory/template-excel', methods=['GET'])
@token_required
@role_required('ADMIN')
def download_directory_excel_template():
    """
    Downloads a professionally styled Excel (.xlsx) template for bulk directory import.
    Query param: ?role=STUDENT (default) or ?role=LECTURER
    """
    role = (request.args.get('role') or 'STUDENT').strip().upper()
    try:
        if role == 'LECTURER':
            xlsx_bytes = generate_lecturer_excel_template()
            filename = "TAR_UMT_Lecturer_Directory_Template.xlsx"
        else:
            xlsx_bytes = generate_student_excel_template()
            filename = "TAR_UMT_Student_Directory_Template.xlsx"

        return Response(
            xlsx_bytes,
            mimetype="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            headers={
                "Content-Disposition": f'attachment; filename="{filename}"',
                "Access-Control-Expose-Headers": "Content-Disposition",
            }
        )
    except Exception as e:
        return error_response(f"Failed to generate Excel template: {str(e)}", "TEMPLATE_ERROR", 500)

@directory_bp.route('/admin/directory/export', methods=['GET'])
@token_required
@role_required('ADMIN')
def export_directory_csv():
    """
    Exports filtered or full institutional directory entries as a downloadable CSV.
    """
    role_filter = request.args.get('role')
    status_filter = request.args.get('status')
    faculty_filter = request.args.get('faculty')
    programme_filter = request.args.get('programme')
    search = request.args.get('search', '').strip().lower()

    try:
        with get_db_cursor() as cursor:
            query = """
                SELECT d.institutional_id, d.email, d.full_name, r.name AS role_name,
                       d.academic_title, d.faculty, d.program, d.department, d.campus,
                       d.year_of_study, d.registration_year, d.status
                FROM institutional_directory d
                JOIN roles r ON d.role_id = r.id
                WHERE 1=1
            """
            params = []
            if role_filter and role_filter.upper() != 'ALL':
                query += " AND r.name = %s"
                params.append(role_filter.upper())
            if status_filter and status_filter.upper() != 'ALL':
                query += " AND d.status = %s"
                params.append(status_filter.upper())
            if faculty_filter and faculty_filter.upper() != 'ALL':
                query += " AND (d.faculty LIKE %s OR d.faculty = %s)"
                params.extend([f"%{faculty_filter}%", faculty_filter])
            if programme_filter and programme_filter.upper() != 'ALL':
                query += " AND (d.program LIKE %s OR d.department LIKE %s)"
                params.extend([f"%{programme_filter}%", f"%{programme_filter}%"])
            if search:
                query += " AND (LOWER(d.full_name) LIKE %s OR LOWER(d.email) LIKE %s OR LOWER(d.institutional_id) LIKE %s)"
                term = f"%{search}%"
                params.extend([term, term, term])

            query += " ORDER BY d.id DESC"
            cursor.execute(query, tuple(params))
            rows = cursor.fetchall()

            output = io.StringIO()
            writer = csv.writer(output)
            writer.writerow([
                "role", "institutional_id", "email", "full_name",
                "faculty", "program", "department", "campus", "year_of_study",
                "registration_year", "status"
            ])

            for r in rows:
                writer.writerow([
                    r['role_name'], r['institutional_id'], r['email'], r['full_name'],
                    r['faculty'] or '', r['program'] or '',
                    r['department'] or '', r['campus'] or '', r['year_of_study'] or '',
                    r['registration_year'] or '', r['status']
                ])

            filename = f"TAR_UMT_Directory_Export_{datetime.date.today().strftime('%Y%m%d')}.csv"
            return Response(
                output.getvalue(),
                mimetype="text/csv",
                headers={"Content-Disposition": f"attachment; filename={filename}"}
            )
    except Exception as e:
        return error_response(f"Directory export failed: {str(e)}", "EXPORT_ERROR", 500)

@directory_bp.route('/admin/directory/import-csv', methods=['POST'])
@token_required
@role_required('ADMIN')
def import_csv_directory():
    """
    Bulk imports pre-registered Student or Lecturer institutional records from CSV or Excel (.xlsx).
    Supports:
      - Multi-part file upload (.csv or .xlsx)
      - Pasted CSV content (csv_content form field or JSON body)
    Returns comprehensive Import Summary: total_rows, successful_rows, failed_rows, row_level_errors.
    """
    target_role = (request.form.get('role') or request.args.get('role') or 'STUDENT').strip().upper()

    reader = None
    if 'file' in request.files:
        uploaded_file = request.files['file']
        filename = (uploaded_file.filename or '').lower()
        file_bytes = uploaded_file.stream.read()

        if filename.endswith('.xlsx'):
            # Parse Excel file
            try:
                excel_rows = parse_excel_directory_file(file_bytes)
            except Exception as e:
                return error_response(f"Failed to parse Excel file: {str(e)}", "XLSX_PARSE_ERROR", 400)
            if not excel_rows:
                return error_response("The Excel file contains no data rows.", "EMPTY_FILE", 400)
            # Normalise Excel dicts: map 'email' key (which may be 'university_email' column) consistently
            reader = excel_rows
        else:
            # Treat as CSV
            try:
                content = file_bytes.decode('utf-8-sig', errors='ignore')
                reader = list(csv.DictReader(io.StringIO(content)))
            except Exception as e:
                return error_response(f"Failed to read CSV file: {str(e)}", "CSV_PARSE_ERROR", 400)
    else:
        content = None
        if request.is_json and request.get_json().get('csv_content'):
            content = request.get_json().get('csv_content')
        elif request.form.get('csv_content'):
            content = request.form.get('csv_content')

        if not content or not content.strip():
            return error_response("A CSV or Excel file is required.", "MISSING_FILE", 400)

        try:
            reader = list(csv.DictReader(io.StringIO(content)))
        except Exception as e:
            return error_response(f"Failed to parse CSV format: {str(e)}", "CSV_PARSE_ERROR", 400)

    if not reader:
        return error_response("The file contains no data rows.", "EMPTY_FILE", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    total_rows = len(reader)
    successful_rows = 0
    row_level_errors = []
    imported_records = []

    try:
        with get_db_cursor(commit=True) as cursor:
            # Load role IDs
            cursor.execute("SELECT id, name FROM roles")
            role_map = {r['name'].upper(): r['id'] for r in cursor.fetchall()}

            for row_idx, raw_row in enumerate(reader, start=2):
                # Normalise keys to lower and stripped
                # Excel parser adds '_row_number'; use it for accurate error reporting
                actual_row_num = raw_row.get('_row_number', row_idx)
                clean_row = {
                    k.strip().lower().replace(' ', '_'): (str(v) if v is not None else '').strip()
                    for k, v in raw_row.items()
                    if k and not k.startswith('_')
                }

                # Smart role detection: default to target_role, but auto-switch if the uploaded
                # template columns unambiguously belong to Lecturer (staff_id/department) or Student
                row_role = target_role if target_role in ['STUDENT', 'LECTURER'] else 'STUDENT'
                has_lecturer_cols = any(k in clean_row for k in ('staff_id', 'department', 'department_name'))
                has_student_cols = any(k in clean_row for k in ('student_id', 'programme', 'program', 'program_name', 'admission_year', 'intake_year', 'registration_year', 'year_of_study'))
                if has_lecturer_cols and not has_student_cols:
                    row_role = 'LECTURER'
                elif has_student_cols and not has_lecturer_cols:
                    row_role = 'STUDENT'

                role_id = role_map.get(row_role)
                if not role_id:
                    row_level_errors.append({
                        "row": actual_row_num,
                        "email": clean_row.get('university_email') or clean_row.get('email', '—'),
                        "reason": f"Unknown target role '{row_role}'."
                    })
                    continue

                email = (clean_row.get('university_email') or clean_row.get('email') or '').lower()
                full_name = clean_row.get('full_name') or clean_row.get('name', '')

                if not email or not full_name:
                    row_level_errors.append({
                        "row": actual_row_num,
                        "email": email or '—',
                        "reason": "Missing required fields (full_name and email)."
                    })
                    continue

                # Email domain check
                expected_type = 'STUDENT' if row_role == 'STUDENT' else 'STAFF'
                is_valid, domain_type, err_msg = validate_institutional_email(email, expected_role=row_role)
                if not is_valid or domain_type != expected_type:
                    row_level_errors.append({
                        "row": actual_row_num,
                        "email": email,
                        "reason": err_msg or f"Invalid email domain for {row_role}."
                    })
                    continue

                # Check duplicate email in directory
                cursor.execute("SELECT id FROM institutional_directory WHERE email = %s", (email,))
                if cursor.fetchone():
                    row_level_errors.append({
                        "row": actual_row_num,
                        "email": email,
                        "reason": f"University email '{email}' is already registered in the directory."
                    })
                    continue

                campus = (clean_row.get('campus') or '').strip()
                if not campus:
                    row_level_errors.append({
                        "row": actual_row_num,
                        "email": email,
                        "reason": "Missing required field: Campus."
                    })
                    continue

                faculty_name = (
                    clean_row.get('faculty_name') or
                    clean_row.get('faculty') or
                    clean_row.get('faculty_code') or
                    ''
                ).strip()
                if not faculty_name:
                    row_level_errors.append({
                        "row": actual_row_num,
                        "email": email,
                        "reason": "Missing required field: Faculty."
                    })
                    continue

                if row_role == 'STUDENT':
                    reg_year_raw = (
                        clean_row.get('admission_year') or
                        clean_row.get('intake_year') or
                        clean_row.get('registration_year') or
                        ''
                    ).strip()
                    if not reg_year_raw:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": "Missing required field: Admission / Intake Year."
                        })
                        continue

                    try:
                        reg_year = int(reg_year_raw)
                        if reg_year < 2000 or reg_year > 2050:
                            raise ValueError()
                    except ValueError:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": f"Invalid Admission Year '{reg_year_raw}'. Must be a 4-digit year (e.g. 2025)."
                        })
                        continue

                    program_name = (
                        clean_row.get('programme') or
                        clean_row.get('program_name') or
                        clean_row.get('program') or
                        clean_row.get('program_code') or
                        ''
                    ).strip()
                    if not program_name:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": "Missing required field: Programme."
                        })
                        continue

                    # Validate Faculty and Programme combination
                    valid_combo, combo_err = validate_academic_combination(
                        campus=campus,
                        faculty=faculty_name,
                        programme=program_name
                    )
                    if not valid_combo:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": combo_err or f"Programme '{program_name}' does not match faculty '{faculty_name}'."
                        })
                        continue

                    yos_raw = (clean_row.get('year_of_study') or '').strip()
                    if not yos_raw:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": "Missing required field: Year of Study."
                        })
                        continue

                    try:
                        year_of_study = int(yos_raw)
                        if year_of_study < 1 or year_of_study > 3:
                            row_level_errors.append({
                                "row": actual_row_num,
                                "email": email,
                                "reason": f"Invalid year_of_study ({year_of_study}). Must be between 1 and 3."
                            })
                            continue
                    except ValueError:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": f"Invalid year_of_study '{yos_raw}'. Must be a number (1, 2, or 3)."
                        })
                        continue

                    custom_id = clean_row.get('student_id') or clean_row.get('institutional_id') or ''
                    if custom_id:
                        valid_id, id_err = validate_student_id_format(custom_id, reg_year)
                        if not valid_id:
                            row_level_errors.append({"row": actual_row_num, "email": email, "reason": id_err})
                            continue
                        student_id = custom_id
                        cursor.execute("SELECT id FROM institutional_directory WHERE institutional_id = %s", (student_id,))
                        if cursor.fetchone():
                            row_level_errors.append({
                                "row": actual_row_num,
                                "email": email,
                                "reason": f"Student ID '{student_id}' is already in use."
                            })
                            continue
                    else:
                        student_id = generate_next_student_id(reg_year, cursor)

                    cursor.execute("""
                        INSERT INTO institutional_directory (
                            institutional_id, email, full_name, role_id, registration_year,
                            faculty, program, campus, year_of_study, status
                        ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, 'ELIGIBLE')
                    """, (student_id, email, full_name, role_id, reg_year, faculty_name, program_name, campus, year_of_study))
                    successful_rows += 1
                    imported_records.append({
                        "institutional_id": student_id,
                        "email": email,
                        "full_name": full_name,
                        "role": "STUDENT",
                        "faculty": faculty_name,
                        "program": program_name,
                        "campus": campus,
                        "year_of_study": year_of_study,
                        "status": "ELIGIBLE"
                    })

                elif row_role == 'LECTURER':
                    staff_id = (clean_row.get('staff_id') or clean_row.get('institutional_id') or '').strip()
                    if not staff_id:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": "Missing required field: Staff ID."
                        })
                        continue

                    cursor.execute("SELECT id FROM institutional_directory WHERE institutional_id = %s", (staff_id,))
                    if cursor.fetchone():
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": f"Staff ID '{staff_id}' is already in use."
                        })
                        continue

                    department_name = (
                        clean_row.get('department_name') or
                        clean_row.get('department') or
                        ''
                    ).strip()
                    if not department_name:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": "Missing required field: Department."
                        })
                        continue

                    # Validate Faculty and Department combination
                    valid_combo, combo_err = validate_academic_combination(
                        campus=campus,
                        faculty=faculty_name,
                        department=department_name
                    )
                    if not valid_combo:
                        row_level_errors.append({
                            "row": actual_row_num,
                            "email": email,
                            "reason": combo_err or f"Department '{department_name}' does not match faculty '{faculty_name}'."
                        })
                        continue

                    cursor.execute("""
                        INSERT INTO institutional_directory (
                            institutional_id, email, full_name, role_id,
                            faculty, department, campus, academic_title, status
                        ) VALUES (%s, %s, %s, %s, %s, %s, %s, NULL, 'ELIGIBLE')
                    """, (staff_id, email, full_name, role_id, faculty_name, department_name, campus))
                    successful_rows += 1
                    imported_records.append({
                        "institutional_id": staff_id,
                        "email": email,
                        "full_name": full_name,
                        "role": "LECTURER",
                        "faculty": faculty_name,
                        "department": department_name,
                        "campus": campus,
                        "status": "ELIGIBLE"
                    })

            failed_rows = len(row_level_errors)
            msg = f"Import completed: {successful_rows} successful, {failed_rows} failed."
            return success_response(
                data={
                    "total_rows": total_rows,
                    "successful_rows": successful_rows,
                    "failed_rows": failed_rows,
                    "imported_count": successful_rows,
                    "skipped_count": failed_rows,
                    "row_level_errors": row_level_errors,
                    "skipped_records": row_level_errors,
                    "imported": imported_records
                },
                message=msg
            )
    except Exception as e:
        return error_response(f"CSV import failed: {str(e)}", "IMPORT_ERROR", 500)

@directory_bp.route('/admin/directory/<int:entry_id>', methods=['PUT'])
@token_required
@role_required('ADMIN')
def edit_directory_entry(entry_id):
    """
    Edits institutional directory details (e.g. name, faculty, programme/department, year).
    """
    data = request.get_json() or {}
    full_name = data.get('full_name')
    faculty = data.get('faculty')
    program = data.get('program')
    department = data.get('department')
    campus = data.get('campus')
    year_of_study = data.get('year_of_study')
    academic_title = data.get('academic_title')
    status = data.get('status')
    role = data.get('role')

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT * FROM institutional_directory WHERE id = %s", (entry_id,))
            entry = cursor.fetchone()
            if not entry:
                return error_response("Directory entry not found.", "NOT_FOUND", 404)

            updates = []
            params = []
            if full_name:
                updates.append("full_name = %s")
                params.append(full_name.strip())
            if faculty is not None:
                updates.append("faculty = %s")
                params.append(faculty.strip())
            if program is not None:
                updates.append("program = %s")
                params.append(program.strip())
            if department is not None:
                updates.append("department = %s")
                params.append(department.strip())
            if campus is not None:
                updates.append("campus = %s")
                params.append(campus.strip())
            if year_of_study is not None:
                try:
                    updates.append("year_of_study = %s")
                    params.append(int(year_of_study))
                except (ValueError, TypeError):
                    pass
            if academic_title is not None:
                updates.append("academic_title = %s")
                params.append(academic_title.strip())
            if status is not None:
                norm_status = status.strip().upper()
                if norm_status == 'INACTIVE':
                    norm_status = 'DISABLED'
                if norm_status in ['ELIGIBLE', 'REGISTERED', 'DISABLED']:
                    updates.append("status = %s")
                    params.append(norm_status)
            if role is not None:
                role_str = str(role).strip().upper()
                if role_str in ['STUDENT', '1']:
                    updates.append("role_id = %s")
                    params.append(1)
                elif role_str in ['LECTURER', '2']:
                    updates.append("role_id = %s")
                    params.append(2)
                elif role_str in ['ADMIN', '3']:
                    updates.append("role_id = %s")
                    params.append(3)

            if updates:
                params.append(entry_id)
                cursor.execute(f"UPDATE institutional_directory SET {', '.join(updates)} WHERE id = %s", tuple(params))

                # If already linked to a user, sync full_name to users table
                if entry.get('user_id') and full_name:
                    cursor.execute("UPDATE users SET full_name = %s WHERE id = %s", (full_name.strip(), entry['user_id']))

            try:
                from app.services.sse_service import sse_manager
                sse_manager.publish(event_name="user.updated", section="users", entity_id=entry_id, data={"entry_id": entry_id})
            except Exception:
                pass

            return success_response(message="Directory entry updated successfully")
    except Exception as e:
        return error_response(f"Failed to update directory entry: {str(e)}", "SERVER_ERROR", 500)

@directory_bp.route('/admin/directory/<int:entry_id>/status', methods=['PATCH'])
@token_required
@role_required('ADMIN')
def toggle_directory_status(entry_id):
    """
    Toggles directory eligibility status between ELIGIBLE and DISABLED.
    Cannot disable an already REGISTERED account from here (use user management to deactivate).
    """
    data = request.get_json() or {}
    new_status = (data.get('status') or '').strip().upper()

    if new_status not in ['ELIGIBLE', 'DISABLED']:
        return error_response("Status must be ELIGIBLE or DISABLED.", "INVALID_STATUS", 400)

    db_connected, _ = check_db_connection()
    if not db_connected:
        return error_response("Database connection unavailable", "DATABASE_ERROR", 503)

    try:
        with get_db_cursor(commit=True) as cursor:
            cursor.execute("SELECT id, status, email, user_id, full_name FROM institutional_directory WHERE id = %s", (entry_id,))
            entry = cursor.fetchone()
            if not entry:
                return error_response("Directory entry not found.", "NOT_FOUND", 404)

            if entry['status'] in ['REGISTERED', 'LINKED'] and new_status == 'DISABLED':
                return error_response(
                    "This institutional record is already linked to an active user account. "
                    "To disable access, please deactivate the user in Registered Accounts.",
                    "ALREADY_REGISTERED",
                    400
                )

            cursor.execute("UPDATE institutional_directory SET status = %s WHERE id = %s", (new_status, entry_id))

            # Notify Administrators of eligibility change (excluding the acting admin)
            actor_id = getattr(g, 'current_user', {}).get('id')
            entry_name = entry.get('full_name') or entry.get('email')
            notify_admins(
                title="Institutional Eligibility Changed",
                body=f"Sign-up eligibility for '{entry_name}' was changed to {new_status}.",
                notif_type="SYSTEM",
                reference_id=entry_id,
                reference_type="directory",
                exclude_user_id=actor_id
            )

            return success_response(
                data={"id": entry_id, "status": new_status},
                message=f"Institutional eligibility changed to {new_status}"
            )
    except Exception as e:
        return error_response(f"Failed to toggle status: {str(e)}", "SERVER_ERROR", 500)
