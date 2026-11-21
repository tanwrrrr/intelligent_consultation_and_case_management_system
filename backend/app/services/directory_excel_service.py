import io
import openpyxl
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.workbook.defined_name import DefinedName
from app.services.directory_service import TAR_UMT_ACADEMIC_STRUCTURE

NAVY_BLUE = "0D2040"
ACCENT_BLUE = "2563EB"
LIGHT_GRAY = "F8FAFC"
BORDER_GRAY = "CBD5E1"
WHITE = "FFFFFF"

def _create_header_style():
    return Font(name="Arial", size=11, bold=True, color=WHITE)

def _create_header_fill(color=NAVY_BLUE):
    return PatternFill(start_color=color, end_color=color, fill_type="solid")

def _thin_border():
    thin = Side(border_style="thin", color=BORDER_GRAY)
    return Border(top=thin, left=thin, right=thin, bottom=thin)

CAMPUSES = TAR_UMT_ACADEMIC_STRUCTURE["campuses"]
FACULTIES_DATA = TAR_UMT_ACADEMIC_STRUCTURE["faculties"]
INTAKE_YEARS = [2026, 2025, 2024, 2023, 2022]
YEARS_OF_STUDY = [1, 2, 3]
ELIGIBILITY_STATUSES = ["ELIGIBLE", "DISABLED"]


def _populate_student_ref_data(wb):
    """
    Populates hidden RefData worksheet with faculties, faculty codes,
    faculty-specific programmes, intake years, campuses, years of study, and statuses.
    Creates named ranges for each faculty code so INDIRECT can resolve programmes by faculty.
    """
    ws_ref = wb.create_sheet(title="RefData")
    ws_ref.sheet_state = "hidden"

    # Columns A..H: Programmes for each faculty
    # Row 1 has the Faculty Code, Rows 2..N have the programmes (prefixed with short codes e.g. RSW, DFT)
    for col_idx, fac in enumerate(FACULTIES_DATA, start=1):
        col_letter = get_column_letter(col_idx)
        code = fac["code"]
        ws_ref.cell(row=1, column=col_idx, value=code)

        code_map = fac.get("programme_codes", {})
        rev_map = {name: c for c, name in code_map.items()}

        formatted_progs = []
        # First add all programme_codes entries
        for c, name in code_map.items():
            entry = f"{c} - {name}"
            if entry not in formatted_progs:
                formatted_progs.append(entry)

        # Then add any other programmes in fac["programmes"]
        for prog in fac["programmes"]:
            c = rev_map.get(prog)
            entry = f"{c} - {prog}" if c else prog
            if entry not in formatted_progs:
                formatted_progs.append(entry)

        for r_idx, prog in enumerate(formatted_progs, start=2):
            ws_ref.cell(row=r_idx, column=col_idx, value=prog)

        # Create Defined Name for this faculty code (e.g. FOCS -> RefData!$A$2:$A$13)
        end_row = max(2, len(formatted_progs) + 1)
        dn = DefinedName(code, attr_text=f"RefData!${col_letter}$2:${col_letter}${end_row}")
        wb.defined_names.add(dn)

    num_faculties = len(FACULTIES_DATA)

    # Col J: Full Faculty Names
    # Col K: Faculty Codes
    for idx, fac in enumerate(FACULTIES_DATA, start=1):
        ws_ref.cell(row=idx, column=10, value=fac["name"])
        ws_ref.cell(row=idx, column=11, value=fac["code"])

    # Defined Name for Faculties List (Col J)
    dn_fac = DefinedName("FacultiesList", attr_text=f"RefData!$J$1:$J${num_faculties}")
    wb.defined_names.add(dn_fac)

    # Col M: Intake Years
    for idx, val in enumerate(INTAKE_YEARS, start=1):
        ws_ref.cell(row=idx, column=13, value=val)

    # Col N: Campuses
    for idx, val in enumerate(CAMPUSES, start=1):
        ws_ref.cell(row=idx, column=14, value=val)

    # Col O: Years of Study
    for idx, val in enumerate(YEARS_OF_STUDY, start=1):
        ws_ref.cell(row=idx, column=15, value=val)

    # Col P: Eligibility Statuses
    for idx, val in enumerate(ELIGIBILITY_STATUSES, start=1):
        ws_ref.cell(row=idx, column=16, value=val)

    return ws_ref


def _populate_lecturer_ref_data(wb):
    """
    Populates hidden RefData worksheet with faculties, faculty codes,
    faculty-specific departments, campuses, and eligibility statuses.
    Creates named ranges (e.g. FOCS_Dept) for each faculty department list.
    """
    ws_ref = wb.create_sheet(title="RefData")
    ws_ref.sheet_state = "hidden"

    # Columns A..H: Departments for each faculty
    # Row 1 has the Faculty Code, Rows 2..N have the departments
    for col_idx, fac in enumerate(FACULTIES_DATA, start=1):
        col_letter = get_column_letter(col_idx)
        code = fac["code"]
        ws_ref.cell(row=1, column=col_idx, value=code)
        depts = fac.get("departments", [])
        for r_idx, dept in enumerate(depts, start=2):
            ws_ref.cell(row=r_idx, column=col_idx, value=dept)

        end_row = max(2, len(depts) + 1)
        dept_name_id = f"{code}_Dept"
        dn = DefinedName(dept_name_id, attr_text=f"RefData!${col_letter}$2:${col_letter}${end_row}")
        wb.defined_names.add(dn)

    num_faculties = len(FACULTIES_DATA)

    # Col J: Full Faculty Names
    # Col K: Faculty Codes (for INDIRECT lookup)
    for idx, fac in enumerate(FACULTIES_DATA, start=1):
        ws_ref.cell(row=idx, column=10, value=fac["name"])
        ws_ref.cell(row=idx, column=11, value=fac["code"])

    dn_fac = DefinedName("FacultiesList", attr_text=f"RefData!$J$1:$J${num_faculties}")
    wb.defined_names.add(dn_fac)

    # Col N: Campuses
    for idx, val in enumerate(CAMPUSES, start=1):
        ws_ref.cell(row=idx, column=14, value=val)

    # Col P: Eligibility Statuses
    for idx, val in enumerate(ELIGIBILITY_STATUSES, start=1):
        ws_ref.cell(row=idx, column=16, value=val)

    return ws_ref


def generate_student_excel_template() -> bytes:
    """
    Generates a genuine .xlsx Student Import Template with:
      - NO Role column (role is automatically determined by import type).
      - NO Academic Title column.
      - NO Student ID column (automatically generated by backend as 7 digits YYNNNNN).
      - Cascading Faculty -> Programme dropdowns via Excel Data Validation (INDIRECT + INDEX + MATCH).
      - Dropdowns for: Admission Year, Campus, Faculty, Programme, Year of Study, Eligibility Status.
      - Blank template ready for user input (supports 500 rows).
    """
    wb = openpyxl.Workbook()

    # Sheet 1: Instructions
    ws_info = wb.active
    ws_info.title = "Instructions"
    ws_info.views.sheetView[0].showGridLines = True

    title_font = Font(name="Arial", size=14, bold=True, color=NAVY_BLUE)
    section_font = Font(name="Arial", size=11, bold=True, color=ACCENT_BLUE)
    body_font = Font(name="Arial", size=10, color="334155")
    bold_body = Font(name="Arial", size=10, bold=True, color="1E293B")

    instructions = [
        ("TAR UMT Institutional Directory — Student Import Template", title_font),
        ("", body_font),
        ("IMPORTANT GUIDELINES FOR DATA ENTRY:", section_font),
        ("1. Required Identity Fields: Full Name and University Email must be typed manually.", bold_body),
        ("2. Automatic Student ID: Do NOT enter Student IDs manually. The system automatically assigns a unique 7-digit ID (YYNNNNN) based on the intake year upon successful import.", bold_body),
        ("3. Cascading Dropdowns: Selecting a Faculty updates the Programme dropdown to display ONLY programmes belonging to that Faculty.", bold_body),
        ("4. Controlled Dropdown Fields: Intake Year, Campus, Faculty, Programme, Year of Study, and Status MUST be selected from dropdowns.", bold_body),
        ("5. Email Domain: Must strictly end with '@student.tarc.edu.my'.", body_font),
        ("6. Phone Number: Optional Malaysian mobile number (e.g. 0123456789).", body_font),
        ("", body_font),
        ("HOW TO USE THIS TEMPLATE:", section_font),
        ("1. Switch to the 'Directory Template' tab below.", body_font),
        ("2. Row 1 contains the column headers; start entering data from Row 2.", body_font),
        ("3. First select the Faculty in Column E, then choose the appropriate Programme in Column F.", body_font),
        ("4. Save this file (.xlsx) and upload it via 'Import Users' -> 'Student' in UniConsult Admin Portal.", body_font),
    ]

    for r_idx, (text, font) in enumerate(instructions, start=2):
        cell = ws_info.cell(row=r_idx, column=2, value=text)
        cell.font = font

    ws_info.column_dimensions["B"].width = 105

    # Populate hidden RefData sheet with Defined Names
    _populate_student_ref_data(wb)

    # Sheet 2: Directory Template
    ws = wb.create_sheet(title="Directory Template")
    ws.views.sheetView[0].showGridLines = True
    ws.freeze_panes = "A2"

    # Columns:
    # A: Full Name *
    # B: University Email (@student.tarc.edu.my) *
    # C: Admission / Intake Year *
    # D: Campus *
    # E: Faculty *
    # F: Programme *
    # G: Year of Study *
    # H: Eligibility Status *
    # I: Phone Number (optional)
    headers = [
        ("full_name", "Full Name *", 28),
        ("email", "University Email (@student.tarc.edu.my) *", 38),
        ("registration_year", "Admission / Intake Year *", 24),
        ("campus", "Campus *", 30),
        ("faculty", "Faculty *", 48),
        ("program", "Programme *", 52),
        ("year_of_study", "Year of Study *", 18),
        ("status", "Eligibility Status *", 20),
        ("phone_number", "Phone Number (optional)", 24),
    ]

    header_font = _create_header_style()
    header_fill = _create_header_fill(NAVY_BLUE)
    border = _thin_border()

    for col_idx, (_, label, width) in enumerate(headers, start=1):
        cell = ws.cell(row=1, column=col_idx, value=label)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        cell.border = border
        col_letter = get_column_letter(col_idx)
        ws.column_dimensions[col_letter].width = width

    ws.row_dimensions[1].height = 30

    # Data Validations (supporting up to 500 rows)
    # Col C: Admission Year (RefData Col M)
    dv_year = DataValidation(type="list", formula1=f"=RefData!$M$1:$M${len(INTAKE_YEARS)}", allow_blank=False)
    ws.add_data_validation(dv_year)
    dv_year.add("C2:C500")

    # Col D: Campus (RefData Col N)
    dv_campus = DataValidation(type="list", formula1=f"=RefData!$N$1:$N${len(CAMPUSES)}", allow_blank=False)
    ws.add_data_validation(dv_campus)
    dv_campus.add("D2:D500")

    # Col E: Faculty (RefData Col J via =FacultiesList)
    dv_faculty = DataValidation(type="list", formula1="=FacultiesList", allow_blank=False)
    ws.add_data_validation(dv_faculty)
    dv_faculty.add("E2:E500")

    # Col F: Cascading Programme dependent on Faculty in Col E ($E2)
    # Uses INDIRECT + INDEX + MATCH to map full Faculty name to its named range identifier
    dv_prog = DataValidation(
        type="list",
        formula1=f"=INDIRECT(INDEX(RefData!$K$1:$K${len(FACULTIES_DATA)}, MATCH($E2, RefData!$J$1:$J${len(FACULTIES_DATA)}, 0)))",
        allow_blank=True
    )
    ws.add_data_validation(dv_prog)
    dv_prog.add("F2:F500")

    # Col G: Year of Study (RefData Col O)
    dv_yos = DataValidation(type="list", formula1=f"=RefData!$O$1:$O${len(YEARS_OF_STUDY)}", allow_blank=False)
    ws.add_data_validation(dv_yos)
    dv_yos.add("G2:G500")

    # Col H: Eligibility Status (RefData Col P)
    dv_status = DataValidation(type="list", formula1=f"=RefData!$P$1:$P${len(ELIGIBILITY_STATUSES)}", allow_blank=False)
    ws.add_data_validation(dv_status)
    dv_status.add("H2:H500")

    # Format empty rows with borders and default alignment for clean look
    data_font = Font(name="Arial", size=10)
    for r in range(2, 52):
        ws.row_dimensions[r].height = 22
        for c in range(1, len(headers) + 1):
            cell = ws.cell(row=r, column=c)
            cell.font = data_font
            cell.border = border
            if c in [3, 7, 8]:
                cell.alignment = Alignment(horizontal="center", vertical="center")
            else:
                cell.alignment = Alignment(horizontal="left", vertical="center")

    output = io.BytesIO()
    wb.save(output)
    return output.getvalue()


def generate_lecturer_excel_template() -> bytes:
    """
    Generates a genuine .xlsx Lecturer Import Template with:
      - NO Role column (role is automatically determined by import type).
      - NO Academic Title column (academic titles removed system-wide).
      - Cascading Faculty -> Department dropdowns via Excel Data Validation (INDIRECT + INDEX + MATCH).
      - Dropdowns for: Campus, Faculty, Department, Eligibility Status.
      - Blank template ready for administrative entry (supports 500 rows).
    """
    wb = openpyxl.Workbook()

    # Sheet 1: Instructions
    ws_info = wb.active
    ws_info.title = "Instructions"
    ws_info.views.sheetView[0].showGridLines = True

    title_font = Font(name="Arial", size=14, bold=True, color=NAVY_BLUE)
    section_font = Font(name="Arial", size=11, bold=True, color=ACCENT_BLUE)
    body_font = Font(name="Arial", size=10, color="334155")
    bold_body = Font(name="Arial", size=10, bold=True, color="1E293B")

    instructions = [
        ("TAR UMT Institutional Directory — Lecturer Import Template", title_font),
        ("", body_font),
        ("IMPORTANT GUIDELINES FOR DATA ENTRY:", section_font),
        ("1. Required Identity Fields: Full Name, University Email, and Staff ID are mandatory.", bold_body),
        ("2. Cascading Dropdowns: Selecting a Faculty updates the Department dropdown to display ONLY departments belonging to that Faculty.", bold_body),
        ("3. Controlled Dropdown Fields: Campus, Faculty, Department, and Status MUST be selected via dropdowns.", bold_body),
        ("4. Email Domain: Must strictly use official staff email (@tarc.edu.my) or authorized Gmail.", body_font),
        ("5. Academic Titles: Not required. Names will be displayed cleanly as Full Name without honorific prefixes.", body_font),
        ("6. Optional Fields: Phone Number and Office Location (e.g. Block A, Room A3-14).", body_font),
        ("", body_font),
        ("HOW TO USE THIS TEMPLATE:", section_font),
        ("1. Switch to the 'Directory Template' tab below.", body_font),
        ("2. Row 1 contains column headers; start entering lecturer data from Row 2.", body_font),
        ("3. First select the Faculty in Column E, then choose the Department in Column F.", body_font),
        ("4. Save this file (.xlsx) and upload it via 'Import Users' -> 'Lecturer' in UniConsult Admin Portal.", body_font),
    ]

    for r_idx, (text, font) in enumerate(instructions, start=2):
        cell = ws_info.cell(row=r_idx, column=2, value=text)
        cell.font = font

    ws_info.column_dimensions["B"].width = 105

    # Populate hidden RefData sheet with Defined Names for departments
    _populate_lecturer_ref_data(wb)

    # Sheet 2: Directory Template
    ws = wb.create_sheet(title="Directory Template")
    ws.views.sheetView[0].showGridLines = True
    ws.freeze_panes = "A2"

    # Columns:
    # A: Full Name *
    # B: University Email (@tarc.edu.my) *
    # C: Staff ID *
    # D: Campus *
    # E: Faculty *
    # F: Department *
    # G: Eligibility Status *
    # H: Phone Number (optional)
    # I: Office Location (optional)
    headers = [
        ("full_name", "Full Name *", 28),
        ("email", "University Email (@tarc.edu.my) *", 36),
        ("staff_id", "Staff ID *", 18),
        ("campus", "Campus *", 30),
        ("faculty", "Faculty *", 48),
        ("department", "Department *", 46),
        ("status", "Eligibility Status *", 20),
        ("phone_number", "Phone Number (optional)", 24),
        ("office_location", "Office Location (optional)", 28),
    ]

    header_font = _create_header_style()
    header_fill = _create_header_fill(NAVY_BLUE)
    border = _thin_border()

    for col_idx, (_, label, width) in enumerate(headers, start=1):
        cell = ws.cell(row=1, column=col_idx, value=label)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        cell.border = border
        col_letter = get_column_letter(col_idx)
        ws.column_dimensions[col_letter].width = width

    ws.row_dimensions[1].height = 30

    num_faculties = len(FACULTIES_DATA)

    # Data Validations (supporting up to 500 rows)
    # Col D: Campus (RefData Col N)
    dv_campus = DataValidation(type="list", formula1=f"=RefData!$N$1:$N${len(CAMPUSES)}", allow_blank=False)
    ws.add_data_validation(dv_campus)
    dv_campus.add("D2:D500")

    # Col E: Faculty (RefData Col J via =FacultiesList)
    dv_faculty = DataValidation(type="list", formula1="=FacultiesList", allow_blank=False)
    ws.add_data_validation(dv_faculty)
    dv_faculty.add("E2:E500")

    # Hidden helper column J: Faculty Code resolved from full faculty name in col E
    # Formula: =IFERROR(INDEX(RefData!$K$1:$K$8, MATCH(E2, RefData!$J$1:$J$8, 0)), "")
    # This maps the full faculty name back to its short code (FOCS, FAFB, etc.)
    for r in range(2, 501):
        cell = ws.cell(row=r, column=10)  # Column J
        cell.value = f"=IFERROR(INDEX(RefData!$K$1:$K${num_faculties},MATCH(E{r},RefData!$J$1:$J${num_faculties},0)),\"\")"
        cell.protection = None

    # Hide column J (helper column)
    ws.column_dimensions["J"].hidden = True
    ws.column_dimensions["J"].width = 12

    # Col F: Cascading Department dependent on Faculty Code in helper Col J
    # INDIRECT(J2 & "_Dept") resolves to the named range like FOCS_Dept, FAFB_Dept, etc.
    dv_dept = DataValidation(
        type="list",
        formula1='=INDIRECT(J2&"_Dept")',
        allow_blank=True
    )
    ws.add_data_validation(dv_dept)
    dv_dept.add("F2:F500")

    # Col G: Eligibility Status (RefData Col P)
    dv_status = DataValidation(type="list", formula1=f"=RefData!$P$1:$P${len(ELIGIBILITY_STATUSES)}", allow_blank=False)
    ws.add_data_validation(dv_status)
    dv_status.add("G2:G500")

    # Format empty rows with borders and default alignment for clean look
    data_font = Font(name="Arial", size=10)
    for r in range(2, 52):
        ws.row_dimensions[r].height = 22
        for c in range(1, len(headers) + 1):
            cell = ws.cell(row=r, column=c)
            cell.font = data_font
            cell.border = border
            if c in [3, 7]:
                cell.alignment = Alignment(horizontal="center", vertical="center")
            else:
                cell.alignment = Alignment(horizontal="left", vertical="center")

    output = io.BytesIO()
    wb.save(output)
    return output.getvalue()


def parse_directory_excel(file_bytes: bytes) -> list:
    """
    Parses an uploaded .xlsx file from either Student or Lecturer template.
    Robustly maps column headers regardless of formatting or legacy columns.
    Completely ignores academic_title and role columns from uploaded data.
    """
    wb = openpyxl.load_workbook(io.BytesIO(file_bytes), data_only=True)
    ws = None
    for name in ['Directory Template', 'Sheet1', 'Sheet 1', 'Data']:
        if name in wb.sheetnames:
            ws = wb[name]
            break
    if not ws:
        for sheetname in wb.sheetnames:
            if 'instruction' not in sheetname.lower() and 'ref' not in sheetname.lower():
                ws = wb[sheetname]
                break
    if not ws:
        ws = wb.active

    rows = list(ws.iter_rows(values_only=True))
    if not rows:
        return []

    header_idx = -1
    raw_headers = []
    for idx, row in enumerate(rows):
        if any(row):
            header_idx = idx
            raw_headers = [str(c or '').strip() for c in row]
            break

    if header_idx == -1 or not raw_headers:
        return []

    header_map = {}
    for col_idx, h in enumerate(raw_headers):
        if not h:
            continue
        h_lower = h.lower()
        if 'student id' in h_lower or h_lower == 'student_id':
            header_map[col_idx] = 'student_id'
        elif 'staff id' in h_lower or h_lower == 'staff_id':
            header_map[col_idx] = 'staff_id'
        elif 'institutional id' in h_lower or h_lower == 'institutional_id':
            header_map[col_idx] = 'institutional_id'
        elif 'email' in h_lower:
            header_map[col_idx] = 'email'
        elif 'name' in h_lower:
            header_map[col_idx] = 'full_name'
        elif 'faculty' in h_lower:
            header_map[col_idx] = 'faculty'
        elif 'program' in h_lower:
            header_map[col_idx] = 'program'
        elif 'department' in h_lower:
            header_map[col_idx] = 'department'
        elif 'year of study' in h_lower or h_lower == 'year_of_study':
            header_map[col_idx] = 'year_of_study'
        elif 'intake' in h_lower or 'admission' in h_lower or 'registration year' in h_lower or h_lower == 'registration_year':
            header_map[col_idx] = 'registration_year'
        elif 'campus' in h_lower:
            header_map[col_idx] = 'campus'
        elif 'office' in h_lower:
            header_map[col_idx] = 'office_location'
        elif 'phone' in h_lower:
            header_map[col_idx] = 'phone_number'
        elif 'status' in h_lower:
            header_map[col_idx] = 'status'
        # Intentionally ignore 'role' and 'academic_title' to fulfill PART 3 & PART 4
        elif 'role' in h_lower:
            header_map[col_idx] = '_ignored_role'
        elif 'title' in h_lower:
            header_map[col_idx] = '_ignored_title'
        else:
            cleaned = ''.join(c if c.isalnum() else '_' for c in h_lower).strip('_')
            header_map[col_idx] = cleaned

    parsed_rows = []
    for row_idx, row in enumerate(rows[header_idx + 1:], start=header_idx + 2):
        if not any(row):
            continue
        row_dict = {'_row_number': row_idx}
        has_content = False
        for c_idx, val in enumerate(row):
            key = header_map.get(c_idx)
            if key and not key.startswith('_ignored'):
                str_val = str(val).strip() if val is not None else ''
                row_dict[key] = str_val
                if str_val:
                    has_content = True
        if has_content:
            parsed_rows.append(row_dict)

    return parsed_rows

# Backward-compatible alias
parse_excel_directory_file = parse_directory_excel
