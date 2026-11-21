import re
import datetime
import logging
from typing import Tuple, Optional, Dict, Any, List

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# TAR UMT Programme Code Mapping (Authoritative Official Codes)
# ---------------------------------------------------------------------------
PROGRAMME_CODE_MAPPING = {
    # FOCS
    "RSW": "Bachelor of Software Engineering (Honours)",
    "RSD": "Bachelor of Computer Science (Honours) in Software Systems Development",
    "RDS": "Bachelor of Computer Science (Honours) in Data Science",
    "RST": "Bachelor of Computer Science (Honours) in Interactive Software Technology",
    "RIS": "Bachelor of Information Technology (Honours) in Information Security",
    "RIT": "Bachelor of Information Technology (Honours) in Internet Technology",
    "REI": "Bachelor of Information Systems (Honours) in Enterprise Information Systems",
    "DCS": "Diploma in Computer Science",
    "DFT": "Diploma in Information Technology",
    "DIT": "Diploma in Information Technology",
    "DIS": "Diploma in Information Systems",
    # FOAS
    "RAC": "Bachelor of Science (Honours) in Analytical Chemistry",
    "RBC": "Bachelor of Science (Honours) in Bioscience with Chemistry",
    "RAP": "Bachelor of Science (Honours) in Applied Physics",
    "RFS": "Bachelor of Science (Honours) in Food Science",
    "RSE": "Bachelor of Science (Honours) in Sports and Exercise Science",
    "DAC": "Diploma in Science (Chemistry and Biology)",
    "DFS": "Diploma in Food Science",
    # FAFB
    "RAC_FAFB": "Bachelor of Accounting (Honours)",
    "RAE": "Bachelor of Accounting (Honours)",
    "RBF": "Bachelor of Business (Honours) in Banking and Finance",
    "RFI": "Bachelor of Finance and Investment (Honours)",
    "RMK": "Bachelor of Business (Honours) in Marketing",
    "RCA": "Bachelor of Corporate Administration (Honours)",
    "RIB": "Bachelor of Business (Honours) in International Business",
    "RHR": "Bachelor of Business (Honours) in Human Resource Management",
    "REC": "Bachelor of Business (Honours) in Economics",
    "DBS": "Diploma in Business Studies",
    "DMK": "Diploma in Marketing",
    "DBF": "Diploma in Banking and Finance",
    # FOET
    "REE": "Bachelor of Electrical and Electronics Engineering with Honours",
    "RME": "Bachelor of Mechanical Engineering with Honours",
    "RMC": "Bachelor of Mechatronics Engineering with Honours",
    "RTT": "Bachelor of Telecommunication Engineering with Honours",
    "DEE": "Diploma in Electrical and Electronic Engineering",
    "DME": "Diploma in Mechanical Engineering",
    "DMC": "Diploma in Mechatronics Engineering",
    # FOBE
    "RQS": "Bachelor of Quantity Surveying (Honours)",
    "RRE": "Bachelor of Science in Real Estate Management (Honours)",
    "RCM": "Bachelor of Construction Management and Economics (Honours)",
    "RAR": "Bachelor of Science in Architecture (Honours)",
    "DQS": "Diploma in Quantity Surveying",
    "DAR": "Diploma in Architecture",
    "DBT": "Diploma in Building Technology",
    # FCCI
    "RPR": "Bachelor of Communication (Honours) in Public Relations",
    "RMD": "Bachelor of Communication (Honours) in Media Studies",
    "RJN": "Bachelor of Communication (Honours) in Journalism",
    "RBR": "Bachelor of Communication (Honours) in Broadcasting",
    "RGD": "Bachelor of Creative Arts (Honours) in Graphic Design",
    "RFT": "Bachelor of Creative Arts (Honours) in Fashion Design",
    "DPR": "Diploma in Communication (Public Relations)",
    "DBR": "Diploma in Communication (Broadcasting)",
    "DGD": "Diploma in Graphic Design",
    # FSSH
    "RPS": "Bachelor of Social Science (Honours) in Psychology",
    "RHM": "Bachelor of Hospitality Management (Honours)",
    "RTM": "Bachelor of Tourism Management (Honours)",
    "REC": "Bachelor of Early Childhood Education (Honours)",
    "RES": "Bachelor of Arts (Honours) in English with Study Skills",
    "DHM": "Diploma in Hospitality Management (Hotel Management)",
    "DTM": "Diploma in Tourism Management",
    "DEC": "Diploma in Early Childhood Education",
    "DCL": "Diploma in Culinary Arts",
    # CPUS
    "FSC": "Foundation in Science",
    "FAR": "Foundation in Arts",
    "FAC": "Foundation in Accounting",
    "FBA": "Foundation in Business",
}

# Authoritative TAR UMT Academic Structure Data (7 Faculties + CPUS, 6 Campuses)
TAR_UMT_ACADEMIC_STRUCTURE = {
    "faculties": [
        {
            "code": "FOCS",
            "name": "Faculty of Computing and Information Technology (FOCS)",
            "short_name": "Faculty of Computing and Information Technology",
            "programmes": [
                "Bachelor of Software Engineering (Honours)",
                "Bachelor of Computer Science (Honours) in Software Systems Development",
                "Bachelor of Computer Science (Honours) in Data Science",
                "Bachelor of Computer Science (Honours) in Interactive Software Technology",
                "Bachelor of Information Technology (Honours) in Information Security",
                "Bachelor of Information Technology (Honours) in Internet Technology",
                "Bachelor of Information Systems (Honours) in Enterprise Information Systems",
                "Diploma in Computer Science",
                "Diploma in Information Technology",
                "Diploma in Information Systems"
            ],
            "programme_codes": {
                "RSW": "Bachelor of Software Engineering (Honours)",
                "RSD": "Bachelor of Computer Science (Honours) in Software Systems Development",
                "RDS": "Bachelor of Computer Science (Honours) in Data Science",
                "RST": "Bachelor of Computer Science (Honours) in Interactive Software Technology",
                "RIS": "Bachelor of Information Technology (Honours) in Information Security",
                "RIT": "Bachelor of Information Technology (Honours) in Internet Technology",
                "REI": "Bachelor of Information Systems (Honours) in Enterprise Information Systems",
                "DCS": "Diploma in Computer Science",
                "DFT": "Diploma in Information Technology",
                "DIT": "Diploma in Information Technology",
                "DIS": "Diploma in Information Systems"
            },
            "departments": [
                "Department of Computer Science",
                "Department of Software Engineering",
                "Department of Information and Communication Technology",
                "Department of Mathematical and Data Science"
            ]
        },
        {
            "code": "FOAS",
            "name": "Faculty of Applied Sciences (FOAS)",
            "short_name": "Faculty of Applied Sciences",
            "programmes": [
                "Bachelor of Science (Honours) in Analytical Chemistry",
                "Bachelor of Science (Honours) in Bioscience with Chemistry",
                "Bachelor of Science (Honours) in Applied Physics",
                "Bachelor of Science (Honours) in Food Science",
                "Bachelor of Science (Honours) in Sports and Exercise Science",
                "Diploma in Science (Chemistry and Biology)",
                "Diploma in Food Science"
            ],
            "programme_codes": {
                "RAC": "Bachelor of Science (Honours) in Analytical Chemistry",
                "RBC": "Bachelor of Science (Honours) in Bioscience with Chemistry",
                "RAP": "Bachelor of Science (Honours) in Applied Physics",
                "RFS": "Bachelor of Science (Honours) in Food Science",
                "RSE": "Bachelor of Science (Honours) in Sports and Exercise Science",
                "DAC": "Diploma in Science (Chemistry and Biology)",
                "DFS": "Diploma in Food Science"
            },
            "departments": [
                "Department of Physical and Mathematical Science",
                "Department of Biological Science",
                "Department of Sports and Exercise Science"
            ]
        },
        {
            "code": "FAFB",
            "name": "Faculty of Accountancy, Finance and Business (FAFB)",
            "short_name": "Faculty of Accountancy, Finance and Business",
            "programmes": [
                "Bachelor of Accounting (Honours)",
                "Bachelor of Business (Honours) in Banking and Finance",
                "Bachelor of Finance and Investment (Honours)",
                "Bachelor of Business (Honours) in Marketing",
                "Bachelor of Corporate Administration (Honours)",
                "Bachelor of Business (Honours) in International Business",
                "Bachelor of Business (Honours) in Human Resource Management",
                "Bachelor of Business (Honours) in Economics",
                "Diploma in Accounting",
                "Diploma in Banking and Finance",
                "Diploma in Business Studies",
                "Diploma in Marketing"
            ],
            "programme_codes": {
                "RAC": "Bachelor of Accounting (Honours)",
                "RAE": "Bachelor of Accounting (Honours)",
                "RBF": "Bachelor of Business (Honours) in Banking and Finance",
                "RFI": "Bachelor of Finance and Investment (Honours)",
                "RMK": "Bachelor of Business (Honours) in Marketing",
                "RCA": "Bachelor of Corporate Administration (Honours)",
                "RIB": "Bachelor of Business (Honours) in International Business",
                "RHR": "Bachelor of Business (Honours) in Human Resource Management",
                "REC": "Bachelor of Business (Honours) in Economics",
                "DAC": "Diploma in Accounting",
                "DBF": "Diploma in Banking and Finance",
                "DBS": "Diploma in Business Studies",
                "DMK": "Diploma in Marketing"
            },
            "departments": [
                "Department of Accountancy",
                "Department of Finance",
                "Department of Business Studies",
                "Department of Marketing",
                "Department of Economics"
            ]
        },
        {
            "code": "FOET",
            "name": "Faculty of Engineering and Technology (FOET)",
            "short_name": "Faculty of Engineering and Technology",
            "programmes": [
                "Bachelor of Electrical and Electronics Engineering with Honours",
                "Bachelor of Mechanical Engineering with Honours",
                "Bachelor of Mechatronics Engineering with Honours",
                "Bachelor of Telecommunication Engineering with Honours",
                "Diploma in Electrical and Electronic Engineering",
                "Diploma in Mechanical Engineering",
                "Diploma in Mechatronics Engineering"
            ],
            "programme_codes": {
                "REE": "Bachelor of Electrical and Electronics Engineering with Honours",
                "RME": "Bachelor of Mechanical Engineering with Honours",
                "RMC": "Bachelor of Mechatronics Engineering with Honours",
                "RTT": "Bachelor of Telecommunication Engineering with Honours",
                "DEE": "Diploma in Electrical and Electronic Engineering",
                "DME": "Diploma in Mechanical Engineering",
                "DMC": "Diploma in Mechatronics Engineering"
            },
            "departments": [
                "Department of Electrical and Electronics Engineering",
                "Department of Mechanical Engineering",
                "Department of Materials and Manufacturing Engineering",
                "Department of Mechatronics Engineering"
            ]
        },
        {
            "code": "FOBE",
            "name": "Faculty of Built Environment (FOBE)",
            "short_name": "Faculty of Built Environment",
            "programmes": [
                "Bachelor of Quantity Surveying (Honours)",
                "Bachelor of Science in Real Estate Management (Honours)",
                "Bachelor of Construction Management and Economics (Honours)",
                "Bachelor of Science in Architecture (Honours)",
                "Diploma in Quantity Surveying",
                "Diploma in Architecture",
                "Diploma in Building Technology"
            ],
            "programme_codes": {
                "RQS": "Bachelor of Quantity Surveying (Honours)",
                "RRE": "Bachelor of Science in Real Estate Management (Honours)",
                "RCM": "Bachelor of Construction Management and Economics (Honours)",
                "RAR": "Bachelor of Science in Architecture (Honours)",
                "DQS": "Diploma in Quantity Surveying",
                "DAR": "Diploma in Architecture",
                "DBT": "Diploma in Building Technology"
            },
            "departments": [
                "Department of Built Environment",
                "Department of Architecture"
            ]
        },
        {
            "code": "FCCI",
            "name": "Faculty of Communication and Creative Industries (FCCI)",
            "short_name": "Faculty of Communication and Creative Industries",
            "programmes": [
                "Bachelor of Communication (Honours) in Journalism",
                "Bachelor of Communication (Honours) in Media Studies",
                "Bachelor of Communication (Honours) in Public Relations",
                "Bachelor of Communication (Honours) in Broadcasting",
                "Bachelor of Creative Arts (Honours) in Graphic Design",
                "Bachelor of Creative Arts (Honours) in Fashion Design",
                "Diploma in Communication (Public Relations)",
                "Diploma in Communication (Broadcasting)",
                "Diploma in Graphic Design"
            ],
            "programme_codes": {
                "RJN": "Bachelor of Communication (Honours) in Journalism",
                "RMD": "Bachelor of Communication (Honours) in Media Studies",
                "RPR": "Bachelor of Communication (Honours) in Public Relations",
                "RBR": "Bachelor of Communication (Honours) in Broadcasting",
                "RGD": "Bachelor of Creative Arts (Honours) in Graphic Design",
                "RFT": "Bachelor of Creative Arts (Honours) in Fashion Design",
                "DPR": "Diploma in Communication (Public Relations)",
                "DBR": "Diploma in Communication (Broadcasting)",
                "DGD": "Diploma in Graphic Design"
            },
            "departments": [
                "Department of Communication",
                "Department of Creative Arts"
            ]
        },
        {
            "code": "FSSH",
            "name": "Faculty of Social Science and Humanities (FSSH)",
            "short_name": "Faculty of Social Science and Humanities",
            "programmes": [
                "Bachelor of Social Science (Honours) in Psychology",
                "Bachelor of Hospitality Management (Honours)",
                "Bachelor of Tourism Management (Honours)",
                "Bachelor of Early Childhood Education (Honours)",
                "Bachelor of Arts (Honours) in English with Study Skills",
                "Diploma in Hospitality Management (Hotel Management)",
                "Diploma in Tourism Management",
                "Diploma in Early Childhood Education",
                "Diploma in Culinary Arts"
            ],
            "programme_codes": {
                "RPS": "Bachelor of Social Science (Honours) in Psychology",
                "RHM": "Bachelor of Hospitality Management (Honours)",
                "RTM": "Bachelor of Tourism Management (Honours)",
                "REC": "Bachelor of Early Childhood Education (Honours)",
                "RES": "Bachelor of Arts (Honours) in English with Study Skills",
                "DHM": "Diploma in Hospitality Management (Hotel Management)",
                "DTM": "Diploma in Tourism Management",
                "DEC": "Diploma in Early Childhood Education",
                "DCL": "Diploma in Culinary Arts"
            },
            "departments": [
                "Department of Social Science",
                "Department of Hospitality Management",
                "Department of Humanities"
            ]
        },
        {
            "code": "CPUS",
            "name": "Centre for Pre-University Studies (CPUS)",
            "short_name": "Centre for Pre-University Studies",
            "programmes": [
                "Foundation in Science",
                "Foundation in Arts",
                "Foundation in Accounting",
                "Foundation in Business"
            ],
            "programme_codes": {
                "FSC": "Foundation in Science",
                "FAR": "Foundation in Arts",
                "FAC": "Foundation in Accounting",
                "FBA": "Foundation in Business"
            },
            "departments": [
                "Department of Pre-University Studies"
            ]
        }
    ],
    "campuses": [
        "Main Campus (Kuala Lumpur)",
        "Penang Branch",
        "Perak Branch",
        "Johor Branch",
        "Pahang Branch",
        "Sabah Branch"
    ],
    "campus_offerings": {
        "Main Campus (Kuala Lumpur)": {
            "faculties": ["FOCS", "FOAS", "FAFB", "FOET", "FOBE", "FCCI", "FSSH", "CPUS"]
        },
        "Penang Branch": {
            "faculties": ["FOCS", "FAFB", "FOET", "FOBE", "FCCI", "FSSH", "CPUS"],
            "programmes_by_faculty": {
                "FOCS": [
                    "Bachelor of Software Engineering (Honours)",
                    "Bachelor of Computer Science (Honours) in Data Science",
                    "Bachelor of Information Technology (Honours) in Internet Technology",
                    "Diploma in Computer Science",
                    "Diploma in Information Technology"
                ],
                "FAFB": [
                    "Bachelor of Accounting (Honours)",
                    "Bachelor of Business (Honours) in Banking and Finance",
                    "Bachelor of Business (Honours) in Marketing",
                    "Bachelor of Business (Honours) in International Business",
                    "Diploma in Accounting",
                    "Diploma in Business Studies"
                ],
                "FOET": [
                    "Bachelor of Electrical and Electronics Engineering with Honours",
                    "Bachelor of Mechatronics Engineering with Honours",
                    "Diploma in Electrical and Electronic Engineering",
                    "Diploma in Mechanical Engineering"
                ],
                "FOBE": [
                    "Diploma in Building Technology",
                    "Diploma in Quantity Surveying"
                ],
                "FCCI": [
                    "Bachelor of Communication (Honours) in Public Relations",
                    "Diploma in Communication (Public Relations)",
                    "Diploma in Graphic Design"
                ],
                "FSSH": [
                    "Diploma in Hospitality Management (Hotel Management)",
                    "Diploma in Tourism Management",
                    "Diploma in Culinary Arts"
                ],
                "CPUS": [
                    "Foundation in Science",
                    "Foundation in Arts",
                    "Foundation in Business"
                ]
            }
        },
        "Perak Branch": {
            "faculties": ["FOCS", "FAFB", "FCCI", "FSSH", "CPUS"],
            "programmes_by_faculty": {
                "FOCS": [
                    "Bachelor of Information Technology (Honours) in Internet Technology",
                    "Diploma in Computer Science",
                    "Diploma in Information Technology"
                ],
                "FAFB": [
                    "Bachelor of Accounting (Honours)",
                    "Bachelor of Business (Honours) in Banking and Finance",
                    "Bachelor of Business (Honours) in Marketing",
                    "Diploma in Accounting",
                    "Diploma in Business Studies"
                ],
                "FCCI": [
                    "Bachelor of Communication (Honours) in Public Relations",
                    "Diploma in Communication (Public Relations)"
                ],
                "FSSH": [
                    "Bachelor of Social Science (Honours) in Psychology",
                    "Bachelor of Early Childhood Education (Honours)",
                    "Diploma in Hospitality Management (Hotel Management)",
                    "Diploma in Tourism Management",
                    "Diploma in Early Childhood Education"
                ],
                "CPUS": [
                    "Foundation in Arts",
                    "Foundation in Business"
                ]
            }
        },
        "Johor Branch": {
            "faculties": ["FOCS", "FOAS", "FAFB", "FSSH", "CPUS"],
            "programmes_by_faculty": {
                "FOCS": [
                    "Bachelor of Information Technology (Honours) in Internet Technology",
                    "Diploma in Computer Science",
                    "Diploma in Information Technology"
                ],
                "FOAS": [
                    "Bachelor of Science (Honours) in Bioscience with Chemistry",
                    "Diploma in Science (Chemistry and Biology)"
                ],
                "FAFB": [
                    "Bachelor of Accounting (Honours)",
                    "Bachelor of Business (Honours) in Banking and Finance",
                    "Diploma in Accounting",
                    "Diploma in Business Studies"
                ],
                "FSSH": [
                    "Diploma in Hospitality Management (Hotel Management)",
                    "Diploma in Tourism Management"
                ],
                "CPUS": [
                    "Foundation in Arts",
                    "Foundation in Business"
                ]
            }
        },
        "Pahang Branch": {
            "faculties": ["FOCS", "FAFB", "CPUS"],
            "programmes_by_faculty": {
                "FOCS": [
                    "Diploma in Information Technology"
                ],
                "FAFB": [
                    "Bachelor of Accounting (Honours)",
                    "Diploma in Accounting",
                    "Diploma in Business Studies"
                ],
                "CPUS": [
                    "Foundation in Business"
                ]
            }
        },
        "Sabah Branch": {
            "faculties": ["FOCS", "FAFB", "FSSH", "CPUS"],
            "programmes_by_faculty": {
                "FOCS": [
                    "Bachelor of Information Technology (Honours) in Internet Technology",
                    "Diploma in Information Technology"
                ],
                "FAFB": [
                    "Bachelor of Accounting (Honours)",
                    "Bachelor of Business (Honours) in International Business",
                    "Diploma in Accounting",
                    "Diploma in Business Studies"
                ],
                "FSSH": [
                    "Diploma in Hospitality Management (Hotel Management)"
                ],
                "CPUS": [
                    "Foundation in Business"
                ]
            }
        }
    }
}

STUDENT_EMAIL_DOMAIN = "@student.tarc.edu.my"
STAFF_EMAIL_DOMAIN = "@tarc.edu.my"
ALLOWED_LECTURER_DOMAINS = ("@tarc.edu.my", "@gmail.com")

def validate_institutional_email(email: str, expected_role: Optional[str] = None) -> Tuple[bool, Optional[str], Optional[str]]:
    """
    Validates email domain and returns (is_valid, domain_type, error_message).
    Allowed domains:
      - @student.tarc.edu.my (Student)
      - @tarc.edu.my or authorized @gmail.com (Staff / Lecturer)
    """
    if not email:
        return False, None, "Email address is required."

    cleaned = email.strip().lower()

    # Basic RFC-compliant email structure check
    email_regex = r'^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+$'
    if not re.match(email_regex, cleaned):
        return False, None, "Please enter a valid email address format."

    if cleaned.endswith(STUDENT_EMAIL_DOMAIN):
        if expected_role and expected_role.upper() in ('LECTURER', 'STAFF'):
            return False, None, "Student email (@student.tarc.edu.my) cannot be used for a lecturer account."
        return True, "STUDENT", None
    elif cleaned.endswith(STAFF_EMAIL_DOMAIN):
        if expected_role and expected_role.upper() == 'STUDENT':
            return False, None, "Student university email must end with '@student.tarc.edu.my'."
        return True, "STAFF", None
    elif cleaned.endswith("@gmail.com") and expected_role and expected_role.upper() in ('LECTURER', 'STAFF'):
        return True, "STAFF", None
    else:
        return False, None, (
            "Please use your official TAR UMT email address "
            "(@student.tarc.edu.my or @tarc.edu.my)."
        )

def get_faculties_for_campus(campus: str) -> List[Dict[str, Any]]:
    """Returns the list of faculties available at a given campus."""
    campus_cfg = TAR_UMT_ACADEMIC_STRUCTURE.get("campus_offerings", {}).get(campus)
    if not campus_cfg:
        # Default to all faculties if campus not specifically mapped
        return TAR_UMT_ACADEMIC_STRUCTURE["faculties"]

    allowed_codes = campus_cfg.get("faculties", [])
    return [f for f in TAR_UMT_ACADEMIC_STRUCTURE["faculties"] if f["code"] in allowed_codes]


def get_programmes_for_campus_and_faculty(campus: str, faculty_name_or_code: str) -> List[str]:
    """Returns valid programmes for a specific campus and faculty."""
    campus_cfg = TAR_UMT_ACADEMIC_STRUCTURE.get("campus_offerings", {}).get(campus)
    
    # Resolve faculty code
    f_code = faculty_name_or_code
    for f in TAR_UMT_ACADEMIC_STRUCTURE["faculties"]:
        if f["name"] == faculty_name_or_code or f["code"] == faculty_name_or_code:
            f_code = f["code"]
            break

    if campus_cfg and "programmes_by_faculty" in campus_cfg:
        branch_progs = campus_cfg["programmes_by_faculty"].get(f_code)
        if branch_progs is not None:
            return branch_progs

    # Fallback to general faculty programmes
    for f in TAR_UMT_ACADEMIC_STRUCTURE["faculties"]:
        if f["code"] == f_code:
            return f["programmes"]

    return []


def get_departments_for_faculty(faculty_name_or_code: str) -> List[str]:
    """Returns valid departments for a specific faculty."""
    for f in TAR_UMT_ACADEMIC_STRUCTURE["faculties"]:
        if f["name"] == faculty_name_or_code or f["code"] == faculty_name_or_code:
            return f.get("departments", [])
    return []


def validate_academic_combination(campus: str, faculty: str, programme: Optional[str] = None, department: Optional[str] = None) -> Tuple[bool, Optional[str]]:
    """
    Validates that a campus, faculty, and programme/department combination is valid according to TAR UMT structure.
    """
    if campus not in TAR_UMT_ACADEMIC_STRUCTURE["campuses"]:
        return False, f"Invalid campus: '{campus}'. Must be one of: {', '.join(TAR_UMT_ACADEMIC_STRUCTURE['campuses'])}"

    available_faculties = get_faculties_for_campus(campus)
    faculty_match = None
    for f in available_faculties:
        if f["name"] == faculty or f["code"] == faculty:
            faculty_match = f
            break

    if not faculty_match:
        return False, f"Faculty '{faculty}' is not offered at campus '{campus}'."

    if programme:
        valid_progs = get_programmes_for_campus_and_faculty(campus, faculty_match["code"])
        matched = False
        p_clean = programme.strip().lower()
        # Strip code prefix if present, e.g. "RSW - Bachelor..." -> "Bachelor..."
        p_stripped = p_clean.split(" - ", 1)[-1].strip() if " - " in p_clean else p_clean
        # Possible short code prefix
        p_code = p_clean.split(" - ", 1)[0].strip().upper()

        for vp in valid_progs:
            vp_clean = vp.strip().lower()
            vp_stripped = vp_clean.split(" - ", 1)[-1].strip() if " - " in vp_clean else vp_clean
            if p_clean == vp_clean or p_stripped == vp_stripped or p_clean == vp_stripped or p_stripped == vp_clean:
                matched = True
                break

        # Also check against faculty's registered programme_codes
        if not matched and faculty_match.get("programme_codes"):
            codes = faculty_match["programme_codes"]
            if p_code in codes or programme.strip().upper() in codes:
                matched = True
            elif any(name.strip().lower() == p_stripped for name in codes.values()):
                matched = True

        if not matched:
            return False, f"Programme '{programme}' is not offered under faculty '{faculty}' at campus '{campus}'."

    if department:
        valid_depts = get_departments_for_faculty(faculty_match["code"])
        matched_dept = False
        d_clean = department.strip().lower().replace("department of ", "").replace("dept. of ", "")
        for vd in valid_depts:
            vd_clean = vd.strip().lower().replace("department of ", "").replace("dept. of ", "")
            if d_clean == vd_clean or department.strip().lower() == vd.strip().lower():
                matched_dept = True
                break

        if valid_depts and not matched_dept:
            return False, f"Department '{department}' does not belong to faculty '{faculty}'."

    return True, None


def validate_student_id_format(student_id: str, registration_year: Optional[int] = None) -> Tuple[bool, Optional[str]]:
    """
    Validates that student ID is strictly 7 numeric digits (YYNNNNN).
    YY = admission/intake year (e.g. 25 for 2025).
    NNNNN = unique 5-digit sequence within that intake year.
    """
    if not student_id:
        return False, "Student ID is required."

    cleaned = str(student_id).strip()

    if not re.match(r'^\d{7}$', cleaned):
        return False, "Student ID must be exactly 7 numeric digits (YYNNNNN, e.g. 2500001)."

    if registration_year is not None:
        expected_prefix = f"{registration_year % 100:02d}"
        if not cleaned.startswith(expected_prefix):
            return False, (
                f"Student ID prefix '{cleaned[:2]}' does not match registration year {registration_year} "
                f"(expected '{expected_prefix}NNNNN')."
            )

    return True, None

def generate_next_student_id(registration_year: int, cursor) -> str:
    """
    Generates the next sequential 7-digit Student ID (YYNNNNN) for a registration year.
    Uses transaction-safe row locking (FOR UPDATE) to prevent concurrency collisions.
    YY = last two digits of registration year (e.g. 25 for 2025).
    NNNNN = 5-digit zero-padded sequence (e.g. 00001).
    """
    yy_prefix = f"{registration_year % 100:02d}"

    # Check highest numeric 7-digit institutional_id in institutional_directory
    cursor.execute("""
        SELECT institutional_id FROM institutional_directory
        WHERE institutional_id REGEXP CONCAT('^', %s, '[0-9]{5}$')
        ORDER BY CAST(SUBSTRING(institutional_id, 3) AS UNSIGNED) DESC
        LIMIT 1 FOR UPDATE
    """, (yy_prefix,))
    row1 = cursor.fetchone()

    # Check highest numeric 7-digit student_id_number in student_profiles
    cursor.execute("""
        SELECT student_id_number FROM student_profiles
        WHERE student_id_number REGEXP CONCAT('^', %s, '[0-9]{5}$')
        ORDER BY CAST(SUBSTRING(student_id_number, 3) AS UNSIGNED) DESC
        LIMIT 1 FOR UPDATE
    """, (yy_prefix,))
    row2 = cursor.fetchone()

    highest_seq = 0

    for row, key in [(row1, 'institutional_id'), (row2, 'student_id_number')]:
        if row and row.get(key):
            val = str(row[key]).strip()
            if len(val) == 7 and val.startswith(yy_prefix) and val[2:].isdigit():
                seq_num = int(val[2:])
                if seq_num > highest_seq:
                    highest_seq = seq_num

    next_seq = highest_seq + 1
    if next_seq > 99999:
        raise ValueError(f"Student ID sequence limit exceeded for intake year {registration_year}.")

    return f"{yy_prefix}{next_seq:05d}"
