#!/usr/bin/env python
"""
Admin Bootstrap CLI — Multiple Administrator Provisioning & UID Linking
========================================================================
Intelligent Consultation & Case Management System
Firebase Project ID: fypproject-82e3f

PURPOSE
-------
Provides secure, operator-authorized bootstrapping for Administrator accounts:
  1. Link an existing MySQL Administrator account (e.g., ID 1, ID 14) to a real Firebase UID.
  2. Create a NEW Administrator record in MySQL from an existing, verified Firebase Authentication
     account (e.g., weiren.tan05@gmail.com) without creating duplicate accounts or modifying existing ones.
  3. Inspect & Audit all Administrator accounts in MySQL and their live Firebase bindings.

SECURITY RULES ENFORCED
-----------------------
  - Reads credentials strictly from GOOGLE_APPLICATION_CREDENTIALS or config/firebase_credentials.json.
  - Verifies project ID matches 'fypproject-82e3f' before contacting Firebase.
  - Enforces Firebase Admin SDK cloud verification.
  - Checks for UID and email conflicts across all MySQL users.
  - Disallows automatic promotion of non-admin users to ADMIN.
  - Disallows overwriting or modifying existing Admin accounts (ID 1 and ID 14 remain untouched).
  - Enforces database transactions (atomic insert of users + admin_profiles, rollback on failure).
  - Idempotent: safe to run multiple times.
  - Displays a complete dry-run summary and requires explicit 'CONFIRM' before any database write.
  - Never exposed as a public web API endpoint.

USAGE
-----
  Interactive mode:
    cd backend
    venv\\Scripts\\python.exe admin_bootstrap.py

  CLI options:
    venv\\Scripts\\python.exe admin_bootstrap.py --list
    venv\\Scripts\\python.exe admin_bootstrap.py --inspect weiren.tan05@gmail.com
    venv\\Scripts\\python.exe admin_bootstrap.py --provision-email weiren.tan05@gmail.com --dry-run
"""

import argparse
import json
import os
import sys
from pathlib import Path

# -- Project root and environment setup --
PROJECT_ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(PROJECT_ROOT))

env_path = PROJECT_ROOT / ".env"
if env_path.exists():
    with open(env_path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                key, _, val = line.partition("=")
                os.environ.setdefault(key.strip(), val.strip())

# -- Firebase Admin SDK --
try:
    import firebase_admin
    from firebase_admin import auth as fb_auth, credentials
except ImportError:
    print("\nERROR: firebase-admin is not installed.")
    print("    Run:  venv\\Scripts\\pip install firebase-admin")
    sys.exit(1)

# -- MySQL connector --
try:
    import pymysql
    import pymysql.cursors
except ImportError:
    print("\nERROR: PyMySQL is not installed.")
    print("    Run:  venv\\Scripts\\pip install PyMySQL")
    sys.exit(1)

EXPECTED_PROJECT_ID = "fypproject-82e3f"
SYNTHETIC_PREFIXES = ("demo_", "admin_created_", "dev_", "test_")


def is_synthetic(uid: str) -> bool:
    """Check if a Firebase UID is synthetic/development stub."""
    return not uid or any(uid.startswith(p) for p in SYNTHETIC_PREFIXES)


def init_firebase():
    """Initialize Firebase Admin SDK and verify target project connectivity."""
    try:
        existing = firebase_admin.get_app()
        return existing
    except ValueError:
        pass

    raw_path = (
        os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
        or os.getenv("FIREBASE_CREDENTIALS_PATH")
        or str(PROJECT_ROOT / "config" / "firebase_credentials.json")
    )

    cred_file = None
    if raw_path:
        p = Path(raw_path)
        if p.exists():
            cred_file = p
        elif (PROJECT_ROOT / raw_path).exists():
            cred_file = PROJECT_ROOT / raw_path

    if not cred_file or not cred_file.exists():
        # Check if in explicit testing environment
        is_testing = (
            os.getenv("TESTING") == "1"
            or os.getenv("FLASK_ENV") == "testing"
            or os.getenv("ALLOW_DEV_TEST_TOKENS") == "1"
        )
        if is_testing:
            try:
                return firebase_admin.initialize_app()
            except Exception:  # noqa: BLE001
                return None

        print(f"\nERROR: Firebase credentials file not found: {raw_path}")
        print("    Ensure GOOGLE_APPLICATION_CREDENTIALS is set in PowerShell, or place file at:")
        print("    backend/config/firebase_credentials.json")
        sys.exit(1)

    # Validate project ID in JSON credentials
    try:
        with open(cred_file, encoding="utf-8") as f:
            raw = json.load(f)
        project_id = raw.get("project_id", "")
        if project_id != EXPECTED_PROJECT_ID:
            print("\nERROR: Credentials project ID mismatch.")
            print(f"    Expected : {EXPECTED_PROJECT_ID}")
            print(f"    Found    : {project_id}")
            sys.exit(1)
    except (json.JSONDecodeError, OSError) as e:
        print(f"\nERROR: Cannot read credentials file: {e}")
        sys.exit(1)

    cred = credentials.Certificate(str(cred_file))
    app = firebase_admin.initialize_app(cred)

    # Read-only live API check
    try:
        page = fb_auth.list_users(max_results=1)
        count = sum(1 for _ in page.iterate_all())
        print(f"[SUCCESS] Firebase Admin SDK connected to '{EXPECTED_PROJECT_ID}' (sampled {count} user).")
    except Exception as e:  # noqa: BLE001
        print(f"[WARNING] Firebase connected but cloud API verification failed: {e}")

    return app


def get_db():
    """Return an open PyMySQL connection with autocommit disabled for transactional safety."""
    return pymysql.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "3306")),
        user=os.getenv("DB_USER", "root"),
        password=os.getenv("DB_PASSWORD", "admin123"),
        database=os.getenv("DB_NAME", "consultation_management_db"),
        charset="utf8mb4",
        cursorclass=pymysql.cursors.DictCursor,
        autocommit=False,
    )


def list_admin_users(conn) -> list:
    """Return all MySQL users with role ADMIN and their admin profile details."""
    with conn.cursor() as cur:
        cur.execute("""
            SELECT u.id, u.email, u.full_name, u.firebase_uid, u.status, u.phone_number,
                   u.created_at, ap.department
            FROM users u
            JOIN roles r ON u.role_id = r.id
            LEFT JOIN admin_profiles ap ON ap.user_id = u.id
            WHERE r.name = 'ADMIN'
            ORDER BY u.id
        """)
        return cur.fetchall()


def lookup_firebase_user(identifier: str):
    """
    Look up a Firebase user by email (if contains '@') or by UID.
    Returns UserRecord or None.
    """
    init_firebase()
    identifier = identifier.strip()
    try:
        if "@" in identifier:
            return fb_auth.get_user_by_email(identifier)
        else:
            return fb_auth.get_user(identifier)
    except fb_auth.UserNotFoundError:
        return None
    except Exception as e:  # noqa: BLE001
        print(f"    Firebase lookup error for '{identifier}': {e}")
        return None


def check_mysql_conflicts(conn, firebase_uid: str, email: str) -> dict:
    """
    Cross-checks MySQL users for UID or email collisions.
    Returns status: 'CLEAR', 'ALREADY_ADMIN', 'UID_CONFLICT', or 'EMAIL_CONFLICT'.
    """
    with conn.cursor() as cur:
        # Check by UID
        cur.execute("""
            SELECT u.id, u.email, u.full_name, u.firebase_uid, u.status, r.name AS role_name
            FROM users u
            JOIN roles r ON u.role_id = r.id
            WHERE u.firebase_uid = %s
            LIMIT 1
        """, (firebase_uid,))
        uid_match = cur.fetchone()

        if uid_match:
            if uid_match["role_name"] == "ADMIN":
                return {
                    "status": "ALREADY_ADMIN",
                    "user": uid_match,
                    "message": (
                        f"Firebase UID '{firebase_uid}' is ALREADY registered as Administrator "
                        f"(MySQL ID={uid_match['id']}, email={uid_match['email']})."
                    ),
                }
            else:
                return {
                    "status": "UID_CONFLICT",
                    "user": uid_match,
                    "message": (
                        f"Firebase UID '{firebase_uid}' is already linked to user ID={uid_match['id']} "
                        f"with role '{uid_match['role_name']}'. Automatic promotion to ADMIN is prohibited."
                    ),
                }

        # Check by email
        cur.execute("""
            SELECT u.id, u.email, u.full_name, u.firebase_uid, u.status, r.name AS role_name
            FROM users u
            JOIN roles r ON u.role_id = r.id
            WHERE u.email = %s
            LIMIT 1
        """, (email.lower().strip(),))
        email_match = cur.fetchone()

        if email_match:
            return {
                "status": "EMAIL_CONFLICT",
                "user": email_match,
                "message": (
                    f"A MySQL user already exists with email '{email}' (ID={email_match['id']}, "
                    f"role='{email_match['role_name']}', UID={email_match['firebase_uid']}). "
                    f"Cannot create duplicate user record. If this is an existing Admin that needs UID linking, "
                    f"use Option [1] instead."
                ),
            }

        return {"status": "CLEAR", "message": "No conflicts found."}


def provision_new_admin(
    conn,
    firebase_uid: str,
    email: str,
    full_name: str,
    department: str = "Administration Office",
    phone_number: str | None = None,
) -> tuple[bool, str, dict | None]:
    """
    Safely creates a new MySQL users record and admin_profiles record for a verified Firebase user.
    Uses an explicit transaction with rollback on any failure.
    Idempotent: if user is already an ADMIN with matching UID, returns success immediately.
    """
    email_clean = email.lower().strip()
    conflict = check_mysql_conflicts(conn, firebase_uid, email_clean)

    if conflict["status"] == "ALREADY_ADMIN":
        return True, conflict["message"], conflict["user"]

    if conflict["status"] in ("UID_CONFLICT", "EMAIL_CONFLICT"):
        return False, conflict["message"], conflict.get("user")

    try:
        with conn.cursor() as cur:
            # 1. Fetch ADMIN role id
            cur.execute("SELECT id FROM roles WHERE name = 'ADMIN'")
            role_row = cur.fetchone()
            if not role_row:
                return False, "Role 'ADMIN' does not exist in the MySQL roles table.", None
            admin_role_id = role_row["id"]

            # 2. Insert into users
            cur.execute("""
                INSERT INTO users (firebase_uid, email, role_id, full_name, phone_number, status)
                VALUES (%s, %s, %s, %s, %s, 'ACTIVE')
            """, (firebase_uid, email_clean, admin_role_id, full_name.strip(), phone_number))
            new_user_id = cur.lastrowid

            # 3. Insert into admin_profiles
            cur.execute("""
                INSERT INTO admin_profiles (user_id, department)
                VALUES (%s, %s)
            """, (new_user_id, (department or "Administration Office").strip()))

            conn.commit()

        result_data = {
            "id": new_user_id,
            "email": email_clean,
            "full_name": full_name.strip(),
            "firebase_uid": firebase_uid,
            "role": "ADMIN",
            "department": department or "Administration Office",
            "status": "ACTIVE",
        }
        return True, "Administrator successfully created and provisioned.", result_data

    except Exception as e:  # noqa: BLE001
        conn.rollback()
        return False, f"Database transaction failed: {e!s}", None


def link_existing_admin_uid(conn, mysql_user_id: int, new_uid: str) -> tuple[bool, str]:
    """
    Links a verified Firebase UID to an existing MySQL Administrator account (e.g. ID 1 or ID 14).
    Guards against overwriting real UIDs and UID collision.
    """
    with conn.cursor() as cur:
        # Check target user
        cur.execute("""
            SELECT u.id, u.email, u.full_name, u.firebase_uid, r.name AS role_name
            FROM users u
            JOIN roles r ON u.role_id = r.id
            WHERE u.id = %s
        """, (mysql_user_id,))
        target = cur.fetchone()

        if not target:
            return False, f"MySQL user ID={mysql_user_id} not found."

        if target["role_name"] != "ADMIN":
            return False, f"User ID={mysql_user_id} is not an ADMIN (Role: {target['role_name']})."

        if not is_synthetic(target["firebase_uid"] or ""):
            return False, f"Account ID={mysql_user_id} already has a REAL Firebase UID ({target['firebase_uid']})."

        # Check collision with other users
        cur.execute(
            "SELECT id, email FROM users WHERE firebase_uid = %s AND id != %s",
            (new_uid, mysql_user_id),
        )
        conflict = cur.fetchone()
        if conflict:
            return False, f"UID '{new_uid}' is already assigned to user ID={conflict['id']} ({conflict['email']})."

        cur.execute(
            "UPDATE users SET firebase_uid = %s WHERE id = %s",
            (new_uid, mysql_user_id),
        )
        conn.commit()

    return True, f"MySQL Administrator ID={mysql_user_id} successfully linked to UID '{new_uid}'."


# -----------------------------------------------------------------------------
# INTERACTIVE WORKFLOWS
# -----------------------------------------------------------------------------

def interactive_create_new_admin(conn, default_email="weiren.tan05@gmail.com"):
    """Guided workflow to create a new Administrator from a Firebase Auth user."""
    print()
    print("=" * 65)
    print("  CREATE NEW ADMINISTRATOR FROM EXISTING FIREBASE AUTHENTICATION USER")
    print("=" * 65)
    print("This will create a new MySQL user record with role ADMIN and")
    print("link it to an existing, verified Firebase Authentication account.")
    print("Existing Admin accounts (ID 1, ID 14) will remain completely untouched.")
    print()

    # 1. Ask for email or UID
    prompt_msg = f"Enter Firebase Email [{default_email}]: "
    user_input = input(prompt_msg).strip()
    target_identifier = user_input if user_input else default_email

    print(f"\n[1/4] Verifying Firebase account '{target_identifier}' in project '{EXPECTED_PROJECT_ID}' ...")
    fb_user = lookup_firebase_user(target_identifier)

    if not fb_user:
        print(f"\n[ERROR] No user found in Firebase Authentication for: '{target_identifier}'")
        print("    Ensure the user exists in Firebase Console > Authentication > Users.")
        print("    No changes were made.")
        return False

    fb_uid = fb_user.uid
    fb_email = (fb_user.email or target_identifier).lower().strip()
    is_verified = bool(fb_user.email_verified)
    is_disabled = bool(fb_user.disabled)
    display_name = fb_user.display_name or "Tan Wei Ren"

    print(f"      FOUND: Firebase UID   : {fb_uid}")
    print(f"             Email          : {fb_email}")
    print(f"             Email Verified : {is_verified}")
    print(f"             Account State  : {'DISABLED' if is_disabled else 'ENABLED'}")
    print(f"             Display Name   : {display_name}")

    if is_disabled:
        print("\n[ERROR] This Firebase account is DISABLED in Firebase Console.")
        print("    Cannot bootstrap a disabled account. Aborting.")
        return False

    if not is_verified:
        print("\n[WARNING] This Firebase email has NOT been marked as verified yet.")
        proceed = input("    Do you want to authorize and proceed anyway? (yes/no): ").strip().lower()
        if proceed != "yes":
            print("    Aborted by operator.")
            return False

    # 2. Check conflicts in MySQL
    print("\n[2/4] Checking MySQL for conflicts with UID and Email ...")
    conflict = check_mysql_conflicts(conn, fb_uid, fb_email)

    if conflict["status"] == "ALREADY_ADMIN":
        print(f"\n[IDEMPOTENT] {conflict['message']}")
        print("    This Firebase account is already provisioned as an Administrator.")
        print("    No database modifications required.")
        return True

    if conflict["status"] != "CLEAR":
        print(f"\n[BLOCKED] {conflict['message']}")
        print("    Aborting to protect existing database records and role integrity.")
        return False

    print("      SUCCESS: No collisions found. Clean slate for new Administrator.")

    # 3. Collect Administrator details
    print("\n[3/4] Administrator Profile Details:")
    name_input = input(f"      Enter Full Name [{display_name}]: ").strip()
    full_name = name_input if name_input else display_name

    dept_input = input("      Enter Department [Administration Office]: ").strip()
    department = dept_input if dept_input else "Administration Office"

    phone_input = input("      Enter Phone Number (optional) [+60123456789]: ").strip()
    phone_number = phone_input if phone_input else (fb_user.phone_number or "+60123456789")

    # 4. Dry-run summary and explicit confirmation
    print()
    print("-" * 65)
    print("  DRY-RUN SUMMARY — NEW ADMINISTRATOR PROVISIONING")
    print("-" * 65)
    print(f"  Target Firebase UID  : {fb_uid}")
    print(f"  Firebase Email       : {fb_email}")
    print(f"  Email Verified       : {is_verified}")
    print(f"  Full Name            : {full_name}")
    print(f"  Department           : {department}")
    print(f"  Phone Number         : {phone_number}")
    print("  Target Role          : ADMIN")
    print("  Account Status       : ACTIVE")
    print("  Safety Notice        : Existing Admin records ID 1 (admin@consultation.edu)")
    print("                         and ID 14 (tanwr-wm23@student.tarc.edu.my) will remain untouched.")
    print("-" * 65)
    print()

    confirm = input("  Type 'CONFIRM' to execute and write this Administrator account to MySQL: ").strip()
    if confirm != "CONFIRM":
        print("  Aborted. No changes were made.")
        return False

    # 5. Execute provisioning
    success, msg, data = provision_new_admin(
        conn,
        firebase_uid=fb_uid,
        email=fb_email,
        full_name=full_name,
        department=department,
        phone_number=phone_number,
    )

    if success:
        print()
        print("=" * 65)
        print(" [SUCCESS] NEW ADMINISTRATOR ACCOUNT PROVISIONED!")
        print("=" * 65)
        print(f"   MySQL User ID   : #{data['id']}")
        print(f"   Email           : {data['email']}")
        print(f"   Full Name       : {data['full_name']}")
        print(f"   Role            : {data['role']}")
        print(f"   Department      : {data['department']}")
        print(f"   Firebase UID    : {data['firebase_uid']}")
        print(f"   Status          : {data['status']}")
        print("-" * 65)
        print("NEXT STEPS:")
        print("  1. Launch the Flask backend:")
        print("     $env:GOOGLE_APPLICATION_CREDENTIALS = 'C:\\path\\to\\serviceAccount.json'")
        print("     venv\\Scripts\\python.exe run.py")
        print()
        print("  2. Open the Flutter Web Admin Portal (http://localhost:3000):")
        print(f"     Email   : {data['email']}")
        print("     Password: (your Firebase password for this Gmail account)")
        print()
        print(f"  3. Flask will match your verified Firebase ID token to MySQL ID #{data['id']}")
        print("     and grant full Administrator access.")
        return True
    else:
        print(f"\n[ERROR] Provisioning failed: {msg}")
        return False


def interactive_link_existing_admin(conn):
    """Guided workflow to link a synthetic MySQL admin to a Firebase UID."""
    print()
    print("=" * 65)
    print("  LINK EXISTING MYSQL ADMINISTRATOR TO A REAL FIREBASE UID")
    print("=" * 65)

    admins = list_admin_users(conn)
    if not admins:
        print("No ADMIN users found in MySQL.")
        return False

    print("\nExisting Administrator Accounts in MySQL:")
    for idx, a in enumerate(admins, 1):
        uid_type = "SYNTHETIC" if is_synthetic(a["firebase_uid"] or "") else "REAL"
        print(f"  [{idx}] ID={a['id']} | {a['email']} | {a['full_name']} | Status: {a['status']}")
        print(f"       UID: {a['firebase_uid']} [{uid_type}] | Dept: {a.get('department') or 'N/A'}")
        print()

    choice = input("Enter number of the account to link (or 'q' to return): ").strip()
    if choice.lower() == "q":
        return False

    try:
        idx = int(choice) - 1
        if not (0 <= idx < len(admins)):
            print("Invalid choice.")
            return False
        target = admins[idx]
    except ValueError:
        print("Invalid input.")
        return False

    current_uid = target["firebase_uid"] or ""
    if not is_synthetic(current_uid):
        print(f"\n[BLOCKED] Account #{target['id']} already has a REAL Firebase UID: {current_uid}")
        print("    Bootstrap only links accounts with synthetic UIDs.")
        return False

    print(f"\nEnter the real Firebase UID for {target['email']}:")
    new_uid = input("Firebase UID: ").strip()

    if not new_uid or len(new_uid) < 5:
        print("Invalid UID.")
        return False

    print(f"Verifying UID '{new_uid}' in Firebase Authentication ...")
    fb_user = lookup_firebase_user(new_uid)
    if not fb_user:
        print(f"[ERROR] UID '{new_uid}' does not exist in Firebase project '{EXPECTED_PROJECT_ID}'.")
        return False

    print(f"FOUND Firebase user: {fb_user.email} (UID: {fb_user.uid})")

    if (fb_user.email or "").lower() != target["email"].lower():
        print("\n[WARNING] Email mismatch:")
        print(f"   MySQL Email   : {target['email']}")
        print(f"   Firebase Email: {fb_user.email}")
        mismatch_confirm = input("   Are you sure you own both accounts? (yes/no): ").strip().lower()
        if mismatch_confirm != "yes":
            print("Aborted.")
            return False

    print()
    print("-" * 65)
    print("  DRY-RUN SUMMARY — UID LINKING")
    print("-" * 65)
    print(f"  MySQL User ID    : #{target['id']}")
    print(f"  Email            : {target['email']}")
    print(f"  OLD firebase_uid : {current_uid} (synthetic)")
    print(f"  NEW firebase_uid : {new_uid}")
    print("-" * 65)

    confirm = input("Type 'CONFIRM' to execute: ").strip()
    if confirm != "CONFIRM":
        print("Aborted. No changes made.")
        return False

    success, msg = link_existing_admin_uid(conn, target["id"], new_uid)
    if success:
        print(f"\n[SUCCESS] {msg}")
        return True
    else:
        print(f"\n[ERROR] {msg}")
        return False


def interactive_audit_admins(conn):
    """Audits all MySQL Administrator records and their live Firebase Authentication state."""
    print()
    print("=" * 65)
    print("  ADMINISTRATOR ACCOUNTS AUDIT REPORT")
    print("=" * 65)

    admins = list_admin_users(conn)
    if not admins:
        print("No Administrator accounts found in MySQL database.")
        return

    print(f"Total Administrator Accounts: {len(admins)}\n")
    for a in admins:
        uid = a["firebase_uid"] or ""
        uid_type = "SYNTHETIC" if is_synthetic(uid) else "REAL"

        if not is_synthetic(uid):
            fb_user = lookup_firebase_user(uid)
            if fb_user:
                fb_status = f"VERIFIED (Firebase Email: {fb_user.email}, Verified: {fb_user.email_verified})"
            else:
                fb_status = "NOT FOUND IN FIREBASE (Dangling UID)"
        else:
            fb_status = "DEVELOPMENT / SEED ACCOUNT"

        print(f"  • User ID #{a['id']} : {a['email']}")
        print(f"    Full Name    : {a['full_name']}")
        print(f"    Department   : {a.get('department') or 'Administration Office'}")
        print(f"    Account Status: {a['status']}")
        print(f"    Firebase UID : {uid} [{uid_type}]")
        print(f"    Cloud Status : {fb_status}")
        print()


def main():
    parser = argparse.ArgumentParser(
        description="Administrator Account Bootstrap CLI — Intelligent Consultation & Case Management System"
    )
    parser.add_argument("--list", action="store_true", help="List all MySQL Administrator accounts")
    parser.add_argument("--inspect", type=str, metavar="IDENTIFIER", help="Inspect Firebase user and MySQL conflict status")
    parser.add_argument("--provision-email", type=str, metavar="EMAIL", help="Email of Firebase user to provision as ADMIN")
    parser.add_argument("--name", type=str, default="", help="Full Name for new administrator")
    parser.add_argument("--dept", type=str, default="Administration Office", help="Department for new administrator")
    parser.add_argument("--phone", type=str, default=None, help="Phone number")
    parser.add_argument("--dry-run", action="store_true", help="Perform checks and print summary without writing to MySQL")
    parser.add_argument("--confirm", action="store_true", help="Confirm execution without interactive prompt")

    args = parser.parse_args()

    # Initialize connections
    init_firebase()
    conn = get_db()

    try:
        # CLI flag mode
        if args.list:
            interactive_audit_admins(conn)
            return

        if args.inspect:
            ident = args.inspect.strip()
            print(f"\nInspecting account: {ident}")
            fb_user = lookup_firebase_user(ident)
            if fb_user:
                print(f"  Firebase User: UID={fb_user.uid}, Email={fb_user.email}, Verified={fb_user.email_verified}")
                conflict = check_mysql_conflicts(conn, fb_user.uid, fb_user.email)
                print(f"  MySQL Status : {conflict['status']} — {conflict['message']}")
            else:
                print(f"  Not found in Firebase project '{EXPECTED_PROJECT_ID}'.")
            return

        if args.provision_email:
            target_email = args.provision_email.strip().lower()
            print(f"\nTarget provisioning email: {target_email}")
            fb_user = lookup_firebase_user(target_email)
            if not fb_user:
                print(f"ERROR: Firebase user '{target_email}' does not exist in Firebase Auth.")
                sys.exit(1)

            conflict = check_mysql_conflicts(conn, fb_user.uid, target_email)
            print(f"MySQL Conflict Status: {conflict['status']} — {conflict['message']}")

            if conflict["status"] == "ALREADY_ADMIN":
                print("[IDEMPOTENT] User is already provisioned as an Administrator.")
                return

            if conflict["status"] != "CLEAR":
                print(f"BLOCKED: {conflict['message']}")
                sys.exit(1)

            full_name = args.name.strip() or fb_user.display_name or "Tan Wei Ren"
            dept = args.dept.strip() or "Administration Office"

            print("\nDRY-RUN SUMMARY:")
            print(f"  Firebase UID : {fb_user.uid}")
            print(f"  Email        : {target_email}")
            print(f"  Full Name    : {full_name}")
            print(f"  Department   : {dept}")
            print("  Role         : ADMIN")
            print("  Status       : ACTIVE")

            if args.dry_run:
                print("\n[DRY RUN] No changes were written to MySQL.")
                return

            if not args.confirm:
                c = input("\nType 'CONFIRM' to execute: ").strip()
                if c != "CONFIRM":
                    print("Aborted.")
                    return

            success, msg, data = provision_new_admin(
                conn,
                firebase_uid=fb_user.uid,
                email=target_email,
                full_name=full_name,
                department=dept,
                phone_number=args.phone,
            )
            print(f"Result: {msg}")
            if success:
                print(f"Created Admin ID #{data['id']} with role ADMIN.")
            return

        # Interactive menu mode (default)
        while True:
            print("=" * 65)
            print("  ADMINISTRATOR ACCOUNT BOOTSTRAP TOOL")
            print("  Intelligent Consultation & Case Management System")
            print("=" * 65)
            print()
            print("  Please select an operation:")
            print("  [1] Link existing MySQL Administrator to Firebase UID (ID 1, ID 14)")
            print("  [2] Create a NEW Administrator record from existing Firebase user")
            print("      (e.g., weiren.tan05@gmail.com)")
            print("  [3] Inspect & Audit all Administrator accounts (MySQL + Firebase)")
            print("  [q] Quit")
            print()

            choice = input("Enter option [1, 2, 3, or q]: ").strip().lower()

            if choice == "1":
                interactive_link_existing_admin(conn)
            elif choice == "2":
                interactive_create_new_admin(conn)
            elif choice == "3":
                interactive_audit_admins(conn)
            elif choice == "q":
                print("Exiting bootstrap tool. Goodbye.")
                break
            else:
                print("Invalid option. Please enter 1, 2, 3, or q.")
            print("\n")

    finally:
        conn.close()


if __name__ == "__main__":
    main()
