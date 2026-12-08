-- =======================================================
-- Intelligent Consultation & Case Management System
-- System Seed Data (Essential Lookup Tables)
-- =======================================================
--
-- NOTE:
-- Demo users and demo consultation records have been removed.
-- Real user accounts (Student & Admin) are provisioned through
-- Firebase Authentication and authenticated sync endpoints.
-- =======================================================

USE `consultation_management_db`;

SET FOREIGN_KEY_CHECKS = 0;

-- 1. ROLES
INSERT INTO `roles` (`id`, `name`, `description`) VALUES
(1, 'STUDENT', 'University Student seeking consultations'),
(2, 'LECTURER', 'Academic staff / Lecturer providing consultations and managing cases'),
(3, 'ADMIN', 'System Administrator with analytics and user management access')
ON DUPLICATE KEY UPDATE `name`=VALUES(`name`), `description`=VALUES(`description`);

-- 2. CATEGORIES
INSERT INTO `categories` (`id`, `name`, `description`) VALUES
(1, 'Programming & Software Engineering', 'Assistance with algorithms, OOP, Flutter, Python, Web & Mobile development'),
(2, 'Final Year Project (FYP) Mentorship', 'Guidance on project proposal, methodology, literature review, and defense preparation'),
(3, 'Data Science & Analytics', 'Statistical analysis, machine learning concepts, data visualization, and SQL'),
(4, 'Academic Advising & Course Planning', 'Degree requirements, credit transfers, course selection, and academic improvement'),
(5, 'Career & Industry Readiness', 'Resume review, internship preparation, technical interview guidance, and portfolio critique')
ON DUPLICATE KEY UPDATE `name`=VALUES(`name`), `description`=VALUES(`description`);

-- 3. INSTITUTIONAL DIRECTORY (Demo records for FYP presentation)
-- NOTE: These are clearly synthetic demo entries for TAR UMT demonstration only.
-- Do NOT use real staff or student identity information.
INSERT INTO `institutional_directory`
  (`institutional_id`, `email`, `full_name`, `role_id`, `registration_year`,
   `faculty`, `program`, `department`, `campus`, `year_of_study`,
   `academic_title`, `status`)
VALUES
  -- Demo eligible student (not yet signed up)
  ('2500002', 'demo.student@student.tarc.edu.my', 'Demo Student (FYP)',
   1, 2025, 'Faculty of Computing and Information Technology (FOCS)',
   'Bachelor of Software Engineering (Honours)', NULL,
   'Main Campus (Kuala Lumpur)', 1, NULL, 'ELIGIBLE'),
  -- Demo eligible lecturer (not yet signed up)
  ('TAR-STF-DEMO1', 'demo.lecturer@tarc.edu.my', 'Dr. Demo Lecturer (FYP)',
   2, NULL, 'Faculty of Computing and Information Technology (FOCS)',
   NULL, 'Department of Software Engineering',
   'Main Campus (Kuala Lumpur)', NULL, 'Dr.', 'ELIGIBLE')
ON DUPLICATE KEY UPDATE `status`=VALUES(`status`), `full_name`=VALUES(`full_name`);

SET FOREIGN_KEY_CHECKS = 1;
