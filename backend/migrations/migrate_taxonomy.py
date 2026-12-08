"""
Migration script: create academic_topics table, update categories with faculty_code and academic_field,
and populate the complete multi-faculty taxonomy for all 8 TAR UMT faculties.
"""
import pymysql

CATEGORIES_DATA = [
    # FOCS
    {'id': 1, 'name': 'Programming & Software Engineering', 'faculty_code': 'FOCS', 'academic_field': 'Technology & Computing', 'desc': 'Assistance with algorithms, OOP, Flutter, Python, Web & Mobile development'},
    {'id': 2, 'name': 'Final Year Project (FYP) Mentorship', 'faculty_code': 'GENERAL', 'academic_field': 'Interdisciplinary & Research', 'desc': 'Guidance on project proposal, methodology, literature review, and defense preparation'},
    {'id': 3, 'name': 'Data Science & Artificial Intelligence', 'faculty_code': 'FOCS', 'academic_field': 'Data & Artificial Intelligence', 'desc': 'Machine learning, deep learning, statistical modeling, data visualization, and SQL'},
    {'id': 4, 'name': 'Academic Advising & Course Planning', 'faculty_code': 'GENERAL', 'academic_field': 'Academic Affairs', 'desc': 'Degree requirements, credit transfers, course selection, and academic improvement'},
    {'id': 5, 'name': 'Career & Industry Readiness', 'faculty_code': 'GENERAL', 'academic_field': 'Career Development', 'desc': 'Resume review, internship preparation, technical interview guidance, and portfolio critique'},
    # FAFB
    {'id': 6, 'name': 'Financial Accounting & Reporting', 'faculty_code': 'FAFB', 'academic_field': 'Accounting & Financial Reporting', 'desc': 'MFRS/IFRS accounting standards, company financial statements, consolidation, and audit preparation'},
    {'id': 7, 'name': 'Corporate & Personal Taxation', 'faculty_code': 'FAFB', 'academic_field': 'Taxation & Fiscal Policy', 'desc': 'Malaysian corporate tax computations, SST, personal tax relief, withholding tax, and tax planning'},
    {'id': 8, 'name': 'Management Accounting & Costing', 'faculty_code': 'FAFB', 'academic_field': 'Management Accounting', 'desc': 'Cost-volume-profit analysis, budgeting, variance analysis, capital investment appraisal, and performance management'},
    {'id': 9, 'name': 'Banking, Corporate Finance & Investment', 'faculty_code': 'FAFB', 'academic_field': 'Finance & Banking', 'desc': 'Financial market analysis, equity and bond valuation, portfolio theory, corporate restructuring, and fintech'},
    {'id': 10, 'name': 'Business Strategy & Marketing Management', 'faculty_code': 'FAFB', 'academic_field': 'Business & Marketing', 'desc': 'Strategic management models, consumer behaviour analysis, digital marketing campaigns, and market research'},
    # FOET
    {'id': 11, 'name': 'Robotics, Automation & Mechatronics', 'faculty_code': 'FOET', 'academic_field': 'Robotics & Automation', 'desc': 'Robotics, PLC automation, mechatronics systems, embedded controllers, and IoT'},
    {'id': 12, 'name': 'Mechanical, Electrical & Electronics Engineering', 'faculty_code': 'FOET', 'academic_field': 'Core Engineering', 'desc': 'Circuit analysis, power distribution, mechanical CAD, thermodynamics, and renewable energy'},
    # FOAS
    {'id': 13, 'name': 'Biotechnology & Food Science', 'faculty_code': 'FOAS', 'academic_field': 'Life & Food Sciences', 'desc': 'Biotechnology techniques, food safety, nutrition analysis, microbiology, and lab methods'},
    {'id': 14, 'name': 'Applied Mathematics, Physics & Statistics', 'faculty_code': 'FOAS', 'academic_field': 'Applied Sciences', 'desc': 'Applied mathematical modeling, statistics, calculus, classical mechanics, and scientific methods'},
    # FOBE
    {'id': 15, 'name': 'Architecture, Interior & Sustainable Design', 'faculty_code': 'FOBE', 'academic_field': 'Architecture & Design', 'desc': 'Architectural design, interior architecture, BIM, environmental sustainability, and drawing'},
    {'id': 16, 'name': 'Quantity Surveying & Construction Management', 'faculty_code': 'FOBE', 'academic_field': 'Built Environment', 'desc': 'Cost estimation, tender documentation, construction contracts, site management, and procurement'},
    # FCCI
    {'id': 17, 'name': 'Digital Media, Animation & Visual Design', 'faculty_code': 'FCCI', 'academic_field': 'Creative Media & Design', 'desc': 'Graphic design, 2D/3D animation, digital video production, UX/UI visual assets, and illustration'},
    {'id': 18, 'name': 'Strategic Communication, Advertising & Public Relations', 'faculty_code': 'FCCI', 'academic_field': 'Communication Studies', 'desc': 'Public relations strategy, corporate communication, advertising campaigns, journalism, and broadcasting'},
    # FSSH
    {'id': 19, 'name': 'Psychology & Counselling Guidance', 'faculty_code': 'FSSH', 'academic_field': 'Behavioral Sciences', 'desc': 'Cognitive and educational psychology, counselling interventions, mental health, and social research'},
    {'id': 20, 'name': 'Hospitality, Tourism & Social Studies', 'faculty_code': 'FSSH', 'academic_field': 'Hospitality & Social Studies', 'desc': 'Hotel management, sustainable tourism, event planning, sociology, and language studies'},
    # CPUS
    {'id': 21, 'name': 'Pre-University Foundation Studies & Exam Prep', 'faculty_code': 'CPUS', 'academic_field': 'Pre-University Studies', 'desc': 'Foundation mathematics, physics, chemistry, biology, academic English, and study strategies'},
]

TOPICS_DATA = [
    # Category 1: Programming & Software Engineering (FOCS)
    (1, 'FOCS', 'Software Engineering & Architecture'),
    (1, 'FOCS', 'Mobile Application Development (Flutter / Android)'),
    (1, 'FOCS', 'Full-Stack Web Engineering (Python / JavaScript)'),
    (1, 'FOCS', 'Object-Oriented Programming (Java / C++)'),
    (1, 'FOCS', 'Database Systems & SQL Optimization'),
    (1, 'FOCS', 'Cloud Computing & Distributed Systems'),
    (1, 'FOCS', 'DevOps, CI/CD & Containerization (Docker)'),
    (1, 'FOCS', 'Cybersecurity & Secure Software Design'),

    # Category 3: Data Science & Artificial Intelligence (FOCS)
    (3, 'FOCS', 'Artificial Intelligence & Intelligent Agents'),
    (3, 'FOCS', 'Machine Learning & Predictive Modeling'),
    (3, 'FOCS', 'Deep Learning & Neural Networks'),
    (3, 'FOCS', 'Computer Vision & Image Processing'),
    (3, 'FOCS', 'Natural Language Processing (NLP)'),
    (3, 'FOCS', 'Data Analytics & Big Data Visualization'),

    # Category 6: Financial Accounting & Reporting (FAFB)
    (6, 'FAFB', 'Financial Accounting (MFRS/IFRS Standards)'),
    (6, 'FAFB', 'Company Financial Statements & Consolidation'),
    (6, 'FAFB', 'Auditing & Assurance Services'),
    (6, 'FAFB', 'Financial Statement Analysis & Ratio Analysis'),
    (6, 'FAFB', 'Forensic Accounting & Fraud Examination'),

    # Category 7: Corporate & Personal Taxation (FAFB)
    (7, 'FAFB', 'Corporate Income Tax Computations'),
    (7, 'FAFB', 'Personal Income Tax Reliefs & Deductions'),
    (7, 'FAFB', 'Sales and Services Tax (SST) & Withholding Tax'),
    (7, 'FAFB', 'Tax Planning & Transfer Pricing Fundamentals'),

    # Category 8: Management Accounting & Costing (FAFB)
    (8, 'FAFB', 'Cost Accounting & Standard Costing'),
    (8, 'FAFB', 'Budgetary Planning & Variance Analysis'),
    (8, 'FAFB', 'Cost-Volume-Profit (CVP) Decision Analysis'),
    (8, 'FAFB', 'Strategic Performance Management & KPIs'),

    # Category 9: Banking, Corporate Finance & Investment (FAFB)
    (9, 'FAFB', 'Corporate Finance & Capital Budgeting'),
    (9, 'FAFB', 'Investment Analysis & Portfolio Management'),
    (9, 'FAFB', 'Financial Markets & Commercial Banking'),
    (9, 'FAFB', 'Risk Management & Financial Derivatives'),
    (9, 'FAFB', 'Fintech, Digital Payments & Blockchain'),
    (9, 'FAFB', 'Business Valuation, Mergers & Acquisitions'),

    # Category 10: Business Strategy & Marketing Management (FAFB)
    (10, 'FAFB', 'Strategic Management & Competitive Advantage'),
    (10, 'FAFB', 'Digital Marketing & Social Media Strategy'),
    (10, 'FAFB', 'Brand Strategy & Consumer Behaviour'),
    (10, 'FAFB', 'Supply Chain Management & Logistics'),
    (10, 'FAFB', 'Human Resource Management & Organizational Behaviour'),
    (10, 'FAFB', 'Entrepreneurship & Startup Incubation'),
    (10, 'FAFB', 'Business Law & Corporate Governance'),

    # Category 11: Robotics, Automation & Mechatronics (FOET)
    (11, 'FOET', 'Robotics Kinematics & Motion Control'),
    (11, 'FOET', 'Industrial Automation & PLC Programming'),
    (11, 'FOET', 'Embedded Systems & Microcontroller Programming'),
    (11, 'FOET', 'Internet of Things (IoT) Sensor Networks'),
    (11, 'FOET', 'Mechatronic System Integration'),

    # Category 12: Mechanical, Electrical & Electronics (FOET)
    (12, 'FOET', 'Electrical Circuit Analysis & Power Systems'),
    (12, 'FOET', 'Electronic Device Design & PCB Layout'),
    (12, 'FOET', 'Mechanical CAD, Solid Mechanics & FEA'),
    (12, 'FOET', 'Thermodynamics & Fluid Mechanics'),
    (12, 'FOET', 'Renewable Energy & Solar Photovoltaic Systems'),
    (12, 'FOET', 'Engineering Project Management'),

    # Category 13: Biotechnology & Food Science (FOAS)
    (13, 'FOAS', 'Molecular Biology & Recombinant DNA Techniques'),
    (13, 'FOAS', 'Food Processing, Preservation & Packaging'),
    (13, 'FOAS', 'Food Safety, HACCP & Halal Certification'),
    (13, 'FOAS', 'Microbiology & Industrial Fermentation'),
    (13, 'FOAS', 'Nutritional Biochemistry & Food Analysis'),

    # Category 14: Applied Mathematics, Physics & Statistics (FOAS)
    (14, 'FOAS', 'Calculus, Linear Algebra & Differential Equations'),
    (14, 'FOAS', 'Probability & Inferential Statistics'),
    (14, 'FOAS', 'Applied Classical Mechanics & Electromagnetism'),
    (14, 'FOAS', 'Statistical Quality Control & R Programming'),
    (14, 'FOAS', 'Scientific Research Methodology'),

    # Category 15: Architecture, Interior & Sustainable Design (FOBE)
    (15, 'FOBE', 'Architectural Design Studio & Spatial Planning'),
    (15, 'FOBE', 'Interior Architecture & Material Specification'),
    (15, 'FOBE', 'Building Information Modelling (BIM / Revit)'),
    (15, 'FOBE', 'Sustainable Architecture & Green Building Index (GBI)'),
    (15, 'FOBE', 'Architectural History & Theory'),

    # Category 16: Quantity Surveying & Construction Management (FOBE)
    (16, 'FOBE', 'Quantity Surveying Measurement & Take-Off (SMM2)'),
    (16, 'FOBE', 'Construction Cost Estimation & Tendering'),
    (16, 'FOBE', 'Construction Contracts & PAM/FIDIC Conditions'),
    (16, 'FOBE', 'Construction Site Management & Safety'),
    (16, 'FOBE', 'Project Planning & Scheduling (Primavera / MS Project)'),

    # Category 17: Digital Media, Animation & Visual Design (FCCI)
    (17, 'FCCI', 'Graphic Design & Brand Identity Systems'),
    (17, 'FCCI', '2D & 3D Character Animation'),
    (17, 'FCCI', 'Digital Video Production & Non-Linear Editing'),
    (17, 'FCCI', 'UI/UX Visual Design & Interaction Prototyping'),
    (17, 'FCCI', 'Digital Photography & Lighting Techniques'),

    # Category 18: Strategic Communication, Advertising & PR (FCCI)
    (18, 'FCCI', 'Public Relations Strategy & Crisis Communication'),
    (18, 'FCCI', 'Integrated Advertising Campaigns & Copywriting'),
    (18, 'FCCI', 'Journalism, News Writing & Media Ethics'),
    (18, 'FCCI', 'Broadcasting & Audio/Podcast Production'),
    (18, 'FCCI', 'Social Media Analytics & Influencer Marketing'),

    # Category 19: Psychology & Counselling Guidance (FSSH)
    (19, 'FSSH', 'General Psychology & Cognitive Processes'),
    (19, 'FSSH', 'Counselling Theories & Basic Interviewing Skills'),
    (19, 'FSSH', 'Developmental Psychology (Child & Adolescent)'),
    (19, 'FSSH', 'Psychological Assessment & Ethics'),
    (19, 'FSSH', 'Stress Management & Mental Health Awareness'),

    # Category 20: Hospitality, Tourism & Social Studies (FSSH)
    (20, 'FSSH', 'Hotel & Resort Operations Management'),
    (20, 'FSSH', 'Sustainable Ecotourism & Destination Marketing'),
    (20, 'FSSH', 'Event Management & Conference Planning'),
    (20, 'FSSH', 'Food & Beverage Service Management'),
    (20, 'FSSH', 'Cross-Cultural Communication & Sociology'),

    # Category 21: Pre-University Foundation Studies & Exam Prep (CPUS)
    (21, 'CPUS', 'Foundation Mathematics & Calculus'),
    (21, 'CPUS', 'Pre-University Physics Principles'),
    (21, 'CPUS', 'Pre-University General Chemistry'),
    (21, 'CPUS', 'Academic English & Critical Reading'),
    (21, 'CPUS', 'University Transition & Study Skills'),

    # Category 2: Final Year Project (FYP) Mentorship (Interdisciplinary)
    (2, 'GENERAL', 'FYP Problem Statement & Research Proposal'),
    (2, 'GENERAL', 'Literature Review & Academic Referencing'),
    (2, 'GENERAL', 'System Design, Architecture & Methodology'),
    (2, 'GENERAL', 'Empirical Data Collection & Result Discussion'),
    (2, 'GENERAL', 'FYP Viva Voce & Presentation Preparation'),

    # Category 4: Academic Advising & Course Planning (Interdisciplinary)
    (4, 'GENERAL', 'Degree Audit, Prerequisite & Credit Transfers'),
    (4, 'GENERAL', 'Study Plan Optimization & Grade Improvement'),
    (4, 'GENERAL', 'Academic Probation Recovery Guidance'),

    # Category 5: Career & Industry Readiness (Interdisciplinary)
    (5, 'GENERAL', 'Professional Resume & Portfolio Critique'),
    (5, 'GENERAL', 'Internship Search & Industrial Placement Prep'),
    (5, 'GENERAL', 'Technical & Behavioral Interview Preparation'),
]

def run_migration(host, port, user, password, database):
    print(f"\n=======================================================")
    print(f" Migrating Taxonomy for {host}:{port}/{database}")
    print(f"=======================================================")
    conn = pymysql.connect(
        host=host, port=port, user=user, password=password, database=database,
        autocommit=False, cursorclass=pymysql.cursors.DictCursor
    )

    try:
        with conn.cursor() as cur:
            # 1. Update categories table schema
            print("--> [1] Checking categories columns...")
            cur.execute("SHOW COLUMNS FROM categories LIKE 'faculty_code'")
            if not cur.fetchone():
                print("    Adding faculty_code column to categories...")
                cur.execute("ALTER TABLE categories ADD COLUMN faculty_code VARCHAR(10) NOT NULL DEFAULT 'GENERAL' AFTER name")
            
            cur.execute("SHOW COLUMNS FROM categories LIKE 'academic_field'")
            if not cur.fetchone():
                print("    Adding academic_field column to categories...")
                cur.execute("ALTER TABLE categories ADD COLUMN academic_field VARCHAR(100) NOT NULL DEFAULT 'General' AFTER faculty_code")

            # 2. Create academic_topics table
            print("--> [2] Ensuring academic_topics table exists...")
            cur.execute("""
                CREATE TABLE IF NOT EXISTS academic_topics (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    category_id INT NOT NULL,
                    faculty_code VARCHAR(10) NOT NULL DEFAULT 'GENERAL',
                    topic_name VARCHAR(150) NOT NULL,
                    description VARCHAR(255) NULL,
                    is_active TINYINT(1) DEFAULT 1,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    INDEX idx_topic_category (category_id),
                    INDEX idx_topic_faculty (faculty_code),
                    UNIQUE KEY uq_cat_topic (category_id, topic_name),
                    FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
            """)

            # 3. Add topic_id to lecturer_expertise if missing
            print("--> [3] Checking lecturer_expertise topic_id column...")
            cur.execute("SHOW COLUMNS FROM lecturer_expertise LIKE 'topic_id'")
            if not cur.fetchone():
                print("    Adding topic_id column to lecturer_expertise...")
                cur.execute("ALTER TABLE lecturer_expertise ADD COLUMN topic_id INT NULL AFTER category_id")
                cur.execute("ALTER TABLE lecturer_expertise ADD CONSTRAINT fk_lexp_topic FOREIGN KEY (topic_id) REFERENCES academic_topics(id) ON DELETE SET NULL")

            # 4. Upsert all 21 categories
            print("--> [4] Upserting 21 Consultation Categories across all 8 faculties...")
            for cat in CATEGORIES_DATA:
                cur.execute("""
                    INSERT INTO categories (id, name, faculty_code, academic_field, description, is_active)
                    VALUES (%s, %s, %s, %s, %s, 1)
                    ON DUPLICATE KEY UPDATE
                        name = VALUES(name),
                        faculty_code = VALUES(faculty_code),
                        academic_field = VALUES(academic_field),
                        description = VALUES(description),
                        is_active = 1
                """, (cat['id'], cat['name'], cat['faculty_code'], cat['academic_field'], cat['desc']))
            print(f"    ✓ {len(CATEGORIES_DATA)} categories configured.")

            # 5. Upsert topics
            print("--> [5] Upserting canonical academic topics...")
            topic_count = 0
            for cat_id, fac_code, tname in TOPICS_DATA:
                cur.execute("""
                    INSERT INTO academic_topics (category_id, faculty_code, topic_name, is_active)
                    VALUES (%s, %s, %s, 1)
                    ON DUPLICATE KEY UPDATE
                        faculty_code = VALUES(faculty_code),
                        is_active = 1
                """, (cat_id, fac_code, tname))
                topic_count += 1
            print(f"    ✓ {topic_count} topics configured.")

            # 6. Backfill existing lecturer_expertise.topic_id by fuzzy name match
            print("--> [6] Linking existing lecturer_expertise to canonical topic_id...")
            cur.execute("""
                SELECT le.id, le.category_id, le.expertise_name
                FROM lecturer_expertise le
                WHERE le.topic_id IS NULL
            """)
            unlinked = cur.fetchall()
            linked_count = 0
            for item in unlinked:
                exp_name = item['expertise_name'].strip().lower()
                # Find matching topic in academic_topics
                cur.execute("""
                    SELECT id FROM academic_topics
                    WHERE category_id = %s
                      AND (LOWER(topic_name) = %s OR LOWER(topic_name) LIKE %s OR %s LIKE CONCAT('%%', LOWER(topic_name), '%%'))
                    LIMIT 1
                """, (item['category_id'], exp_name, f"%{exp_name}%", exp_name))
                matched_topic = cur.fetchone()
                if matched_topic:
                    cur.execute("UPDATE lecturer_expertise SET topic_id = %s WHERE id = %s", (matched_topic['id'], item['id']))
                    linked_count += 1

            print(f"    ✓ Linked {linked_count}/{len(unlinked)} unlinked expertise records to canonical topic IDs.")

        conn.commit()
        print("\n>>> Migration completed and committed successfully!")
    except Exception as e:
        conn.rollback()
        print(f"\n[ERROR] Migration failed: {e}")
        raise
    finally:
        conn.close()

if __name__ == '__main__':
    import argparse
    import os
    from dotenv import load_dotenv

    load_dotenv(os.path.join(os.path.dirname(__file__), '..', '.env'))
    parser = argparse.ArgumentParser()
    parser.add_argument('--host', default=os.getenv('DB_HOST', '127.0.0.1'))
    parser.add_argument('--port', type=int, default=int(os.getenv('DB_PORT', '3306')))
    parser.add_argument('--user', default=os.getenv('DB_USER', 'root'))
    parser.add_argument('--password', default=os.getenv('DB_PASSWORD', ''))
    parser.add_argument('--database', default=os.getenv('DB_NAME', 'consultation_management_db'))
    args = parser.parse_args()

    run_migration(args.host, args.port, args.user, args.password, args.database)
