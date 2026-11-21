import sys
from pathlib import Path
backend_dir = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(backend_dir))

from app import create_app
from app.database import get_db_cursor

def migrate(app_env='development'):
    app = create_app(app_env)
    with app.app_context():
        with get_db_cursor(commit=True) as cursor:
            # 1. Create institutional_directory table if not exists
            cursor.execute("""
                CREATE TABLE IF NOT EXISTS `institutional_directory` (
                    `id` INT AUTO_INCREMENT PRIMARY KEY,
                    `institutional_id` VARCHAR(50) NOT NULL UNIQUE,
                    `email` VARCHAR(191) NOT NULL UNIQUE,
                    `full_name` VARCHAR(150) NOT NULL,
                    `role_id` INT NOT NULL,
                    `registration_year` INT NULL,
                    `faculty` VARCHAR(150) NULL,
                    `program` VARCHAR(150) NULL,
                    `department` VARCHAR(150) NULL,
                    `campus` VARCHAR(100) DEFAULT 'Main Campus (Kuala Lumpur)',
                    `year_of_study` INT DEFAULT 1,
                    `academic_title` VARCHAR(50) DEFAULT 'Dr.',
                    `status` ENUM('ELIGIBLE', 'REGISTERED', 'DISABLED') DEFAULT 'ELIGIBLE',
                    `user_id` INT NULL,
                    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                    CONSTRAINT `fk_directory_role` FOREIGN KEY (`role_id`) REFERENCES `roles` (`id`) ON DELETE RESTRICT,
                    CONSTRAINT `fk_directory_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL,
                    INDEX `idx_directory_email` (`email`),
                    INDEX `idx_directory_inst_id` (`institutional_id`),
                    INDEX `idx_directory_status` (`status`),
                    INDEX `idx_directory_role` (`role_id`)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
            """)
            print(f"[{app_env}] Table institutional_directory checked/created.")

            # 2. Check if user 14 (Tan Wei Ren) exists in users and link them in directory
            cursor.execute("SELECT id, email, full_name, role_id FROM users WHERE id = 14 OR email = 'tanwr-wm23@student.tarc.edu.my'")
            user14 = cursor.fetchone()
            if user14:
                # Check student_profiles for user 14
                cursor.execute("SELECT student_id_number, faculty, program, year_of_study FROM student_profiles WHERE user_id = %s", (user14['id'],))
                sp = cursor.fetchone() or {}

                # Insert or update in institutional_directory
                cursor.execute("SELECT id FROM institutional_directory WHERE email = %s", (user14['email'],))
                dir_entry = cursor.fetchone()

                inst_id = sp.get('student_id_number') or '2500001'
                faculty = sp.get('faculty') or 'Faculty of Computing and Information Technology (FOCS)'
                program = sp.get('program') or 'Bachelor of Software Engineering (Honours)'
                year_of_study = sp.get('year_of_study') or 3

                if not dir_entry:
                    cursor.execute("""
                        INSERT INTO institutional_directory (
                            institutional_id, email, full_name, role_id, registration_year,
                            faculty, program, campus, year_of_study, status, user_id
                        ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                    """, (
                        inst_id, user14['email'], user14['full_name'], user14['role_id'],
                        2025, faculty, program, 'Main Campus (Kuala Lumpur)',
                        year_of_study, 'REGISTERED', user14['id']
                    ))
                    print(f"[{app_env}] User 14 added to institutional_directory as REGISTERED.")
                else:
                    cursor.execute("""
                        UPDATE institutional_directory
                        SET user_id = %s, status = 'REGISTERED'
                        WHERE id = %s
                    """, (user14['id'], dir_entry['id']))
                    print(f"[{app_env}] User 14 linked in institutional_directory as REGISTERED.")

if __name__ == '__main__':
    print("Migrating development database...")
    migrate('development')
    print("Migrating test database...")
    try:
        migrate('testing')
    except Exception as e:
        print(f"Test db migration note: {e}")

