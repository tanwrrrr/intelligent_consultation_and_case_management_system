import os
import pymysql
from pathlib import Path
from dotenv import load_dotenv

# Load .env variables
BASE_DIR = Path(__file__).resolve().parent
load_dotenv(BASE_DIR / '.env')

DB_HOST = os.getenv('DB_HOST', 'localhost')
DB_PORT = int(os.getenv('DB_PORT', 3306))
DB_USER = os.getenv('DB_USER', 'root')
DB_PASSWORD = os.getenv('DB_PASSWORD', 'root')
DB_NAME = os.getenv('DB_NAME', 'consultation_management_db')

SCHEMA_PATH = BASE_DIR.parent / 'database' / 'schema.sql'
SEED_PATH = BASE_DIR.parent / 'database' / 'seed.sql'

def init_mysql_database():
    print(f"[*] Attempting connection to MySQL server at {DB_HOST}:{DB_PORT} as user '{DB_USER}'...")
    try:
        # 1. Connect to MySQL server (without specific DB initially)
        conn = pymysql.connect(
            host=DB_HOST,
            port=DB_PORT,
            user=DB_USER,
            password=DB_PASSWORD,
            charset='utf8mb4',
            autocommit=True
        )
        print(f"[+] Connected to MySQL successfully!")

        with conn.cursor() as cursor:
            # 2. Create database if not exists
            print(f"[*] Ensuring database `{DB_NAME}` exists...")
            cursor.execute(f"CREATE DATABASE IF NOT EXISTS `{DB_NAME}` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;")
            cursor.execute(f"USE `{DB_NAME}`;")
            print(f"[+] Using database `{DB_NAME}`.")

            # 3. Read and execute schema.sql
            if SCHEMA_PATH.exists():
                print(f"[*] Executing schema from: {SCHEMA_PATH}...")
                with open(SCHEMA_PATH, 'r', encoding='utf-8') as f:
                    schema_sql = f.read()

                # Split statements by semicolon (ignoring comments/empty lines)
                statements = [s.strip() for s in schema_sql.split(';') if s.strip()]
                for idx, stmt in enumerate(statements, 1):
                    # Filter out purely comment blocks if any
                    clean_stmt = "\n".join([line for line in stmt.splitlines() if not line.strip().startswith('--')])
                    if clean_stmt.strip():
                        cursor.execute(clean_stmt)
                print(f"[+] Schema initialized: {len(statements)} statements executed.")
            else:
                print(f"[!] Warning: Schema file not found at {SCHEMA_PATH}")

            # 4. Read and execute seed.sql
            if SEED_PATH.exists():
                print(f"[*] Executing seed data from: {SEED_PATH}...")
                with open(SEED_PATH, 'r', encoding='utf-8') as f:
                    seed_sql = f.read()

                statements = [s.strip() for s in seed_sql.split(';') if s.strip()]
                for stmt in statements:
                    clean_stmt = "\n".join([line for line in stmt.splitlines() if not line.strip().startswith('--')])
                    if clean_stmt.strip():
                        try:
                            cursor.execute(clean_stmt)
                        except Exception as e:
                            # Ignore duplicate entry errors if re-running seed
                            if "Duplicate entry" not in str(e):
                                print(f"[!] Note on seed statement: {e}")
                print(f"[+] Seed data executed successfully.")

        conn.close()
        print("\n========================================================")
        print("  MySQL Database Initialized Successfully for FYP System!")
        print("========================================================\n")
        return True

    except pymysql.MySQLError as e:
        print(f"\n[!] MySQL Connection / Execution Error: {e}")
        print("\n[Tip] Please make sure your MySQL password in `backend/.env` matches your local MySQL root password.")
        print(f"      Current settings: DB_USER='{DB_USER}', DB_PASSWORD='{DB_PASSWORD}'")
        return False

if __name__ == '__main__':
    init_mysql_database()
