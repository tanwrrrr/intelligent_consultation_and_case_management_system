-- =======================================================
-- Intelligent Consultation & Case Management System
-- Comprehensive Seed Data for FYP Demonstration & Reports
-- =======================================================

USE `consultation_management_db`;

-- Disable Foreign Key checks for clean insertion
SET FOREIGN_KEY_CHECKS = 0;

-- 1. ROLES
INSERT INTO `roles` (`id`, `name`, `description`) VALUES
(1, 'STUDENT', 'University Student seeking consultations'),
(2, 'LECTURER', 'Academic staff / Lecturer providing consultations and managing cases'),
(3, 'ADMIN', 'System Administrator with analytics and user management access')
ON DUPLICATE KEY UPDATE `name`=VALUES(`name`);

-- 2. CATEGORIES
INSERT INTO `categories` (`id`, `name`, `description`) VALUES
(1, 'Programming & Software Engineering', 'Assistance with algorithms, OOP, Flutter, Python, Web & Mobile development'),
(2, 'Final Year Project (FYP) Mentorship', 'Guidance on project proposal, methodology, literature review, and defense preparation'),
(3, 'Data Science & Analytics', 'Statistical analysis, machine learning concepts, data visualization, and SQL'),
(4, 'Academic Advising & Course Planning', 'Degree requirements, credit transfers, course selection, and academic improvement'),
(5, 'Career & Industry Readiness', 'Resume review, internship preparation, technical interview guidance, and portfolio critique')
ON DUPLICATE KEY UPDATE `name`=VALUES(`name`);

-- 3. USERS (Admin, 5 Lecturers, 7 Students)
INSERT INTO `users` (`id`, `firebase_uid`, `email`, `role_id`, `full_name`, `phone_number`, `status`) VALUES
-- Admin
(1, 'demo_admin_uid_001', 'admin@consultation.edu', 3, 'System Administrator', '+60120000001', 'ACTIVE'),
-- Lecturers
(2, 'demo_lecturer_uid_001', 'dr.sarah.tan@consultation.edu', 2, 'Dr. Sarah Tan', '+60120000002', 'ACTIVE'),
(3, 'demo_lecturer_uid_002', 'prof.ahmad.razak@consultation.edu', 2, 'Assoc. Prof. Ahmad Razak', '+60120000003', 'ACTIVE'),
(4, 'demo_lecturer_uid_003', 'dr.kavita.nair@consultation.edu', 2, 'Dr. Kavita Nair', '+60120000004', 'ACTIVE'),
(5, 'demo_lecturer_uid_004', 'dr.marcus.lee@consultation.edu', 2, 'Dr. Marcus Lee', '+60120000005', 'ACTIVE'),
(6, 'demo_lecturer_uid_005', 'dr.rachel.lim@consultation.edu', 2, 'Dr. Rachel Lim', '+60120000006', 'ACTIVE'),
-- Students
(7, 'demo_student_uid_001', 'john.doe@student.edu', 1, 'John Doe', '+60120000007', 'ACTIVE'),
(8, 'demo_student_uid_002', 'jane.smith@student.edu', 1, 'Jane Smith', '+60120000008', 'ACTIVE'),
(9, 'demo_student_uid_003', 'alex.wong@student.edu', 1, 'Alex Wong', '+60120000009', 'ACTIVE'),
(10, 'demo_student_uid_004', 'priya.sharma@student.edu', 1, 'Priya Sharma', '+60120000010', 'ACTIVE'),
(11, 'demo_student_uid_005', 'michael.tan@student.edu', 1, 'Michael Tan', '+60120000011', 'ACTIVE'),
(12, 'demo_student_uid_006', 'emily.chen@student.edu', 1, 'Emily Chen', '+60120000012', 'ACTIVE'),
(13, 'demo_student_uid_007', 'david.kumar@student.edu', 1, 'David Kumar', '+60120000013', 'INACTIVE')
ON DUPLICATE KEY UPDATE `email`=VALUES(`email`), `full_name`=VALUES(`full_name`), `status`=VALUES(`status`);

-- 4. ADMIN PROFILE
INSERT INTO `admin_profiles` (`id`, `user_id`, `department`) VALUES
(1, 1, 'Faculty of Computing & Information Technology')
ON DUPLICATE KEY UPDATE `department`=VALUES(`department`);

-- 5. LECTURER PROFILES
INSERT INTO `lecturer_profiles` (`id`, `user_id`, `staff_id_number`, `title`, `department`, `office_location`, `biography`, `average_rating`, `total_reviews`) VALUES
(1, 2, 'STF-1001', 'Dr.', 'Department of Computer Science', 'Block B, Level 3, Room 302', 'Senior Lecturer specializing in Software Engineering, Mobile Applications, and Distributed Systems with 10+ years academic experience.', 4.88, 25),
(2, 3, 'STF-1002', 'Assoc. Prof.', 'Department of Artificial Intelligence', 'Block B, Level 4, Room 410', 'Head of AI Research Group focusing on Data Analytics, Recommendation Systems, and Database Architectures.', 4.75, 18),
(3, 4, 'STF-1003', 'Dr.', 'Department of Information Systems', 'Block A, Level 2, Room 205', 'Academic advisor and FYP Coordinator specializing in Web Technologies, Cloud Solutions, and Career Mentorship.', 4.92, 22),
(4, 5, 'STF-1004', 'Dr.', 'Department of Network & Security', 'Block C, Level 1, Room 108', 'Cybersecurity researcher specializing in Penetration Testing, Threat Modeling, and Secure Architecture.', 4.80, 14),
(5, 6, 'STF-1005', 'Dr.', 'Department of Data Science', 'Block B, Level 2, Room 215', 'Cloud Solutions Architect and Machine Learning lecturer with industry experience at AWS and Microsoft.', 4.85, 16)
ON DUPLICATE KEY UPDATE `staff_id_number`=VALUES(`staff_id_number`), `average_rating`=VALUES(`average_rating`), `total_reviews`=VALUES(`total_reviews`);

-- 6. STUDENT PROFILES
INSERT INTO `student_profiles` (`id`, `user_id`, `student_id_number`, `faculty`, `program`, `year_of_study`, `academic_interests`) VALUES
(1, 7, 'STU-2023-0101', 'Faculty of Computing', 'Bachelor of Computer Science (Software Engineering)', 3, 'Full-stack development, Flutter, Python, Distributed Systems'),
(2, 8, 'STU-2023-0102', 'Faculty of Computing', 'Bachelor of Information Technology (Data Science)', 2, 'Data visualization, SQL analytics, Machine Learning'),
(3, 9, 'STU-2022-0045', 'Faculty of Computing', 'Bachelor of Computer Science (Software Engineering)', 4, 'FYP Capstone, Microservices, Cloud Native Systems'),
(4, 10, 'STU-2023-0210', 'Faculty of Computing', 'Bachelor of Computer Science (Cybersecurity)', 3, 'Ethical hacking, Cryptography, Secure Software Design'),
(5, 11, 'STU-2024-0088', 'Faculty of Computing', 'Bachelor of Information Systems', 2, 'Enterprise Systems, Database Management, Business Analysis'),
(6, 12, 'STU-2025-0312', 'Faculty of Computing', 'Bachelor of Computer Science (AI & Robotics)', 1, 'Object-Oriented Programming, Data Structures, Mathematics'),
(7, 13, 'STU-2023-0999', 'Faculty of Computing', 'Bachelor of Information Technology', 3, 'Web Development, UI/UX Design')
ON DUPLICATE KEY UPDATE `student_id_number`=VALUES(`student_id_number`);

-- 7. LECTURER EXPERTISE
INSERT INTO `lecturer_expertise` (`lecturer_profile_id`, `category_id`, `expertise_name`, `proficiency_level`) VALUES
-- Dr. Sarah Tan (Profile 1)
(1, 1, 'Flutter & Dart Mobile Development', 'EXPERT'),
(1, 1, 'Python & Flask REST API Architecture', 'EXPERT'),
(1, 1, 'Object-Oriented Programming (OOP)', 'EXPERT'),
(1, 2, 'Final Year Project System Design', 'EXPERT'),
(1, 4, 'Software Engineering Degree Advising', 'INTERMEDIATE'),
-- Assoc. Prof. Ahmad Razak (Profile 2)
(2, 3, 'Relational Database Design & MySQL', 'EXPERT'),
(2, 3, 'Data Analytics & Predictive Modeling', 'EXPERT'),
(2, 1, 'Python Algorithm Optimization', 'EXPERT'),
(2, 2, 'FYP Research Methodology', 'EXPERT'),
-- Dr. Kavita Nair (Profile 3)
(3, 2, 'FYP Defense Preparation & Documentation', 'EXPERT'),
(3, 4, 'Course Planning & Credit Transfer', 'EXPERT'),
(3, 5, 'Tech Industry Resume & Portfolio Review', 'EXPERT'),
(3, 5, 'Technical Interview Preparation', 'EXPERT'),
(3, 1, 'RESTful Web Services', 'INTERMEDIATE'),
-- Dr. Marcus Lee (Profile 4)
(4, 1, 'Secure Coding Practices', 'EXPERT'),
(4, 2, 'Cybersecurity FYP Mentorship', 'EXPERT'),
(4, 5, 'InfoSec Career Pathways', 'INTERMEDIATE'),
-- Dr. Rachel Lim (Profile 5)
(5, 3, 'Cloud Big Data & Data Warehousing', 'EXPERT'),
(5, 3, 'Machine Learning Pipelines', 'EXPERT'),
(5, 1, 'Cloud Deployment & DevOps', 'INTERMEDIATE')
ON DUPLICATE KEY UPDATE `proficiency_level`=VALUES(`proficiency_level`);

-- 8. CONSULTATION SLOTS
INSERT INTO `consultation_slots` (`id`, `lecturer_profile_id`, `slot_date`, `start_time`, `end_time`, `is_available`, `recurrence_type`) VALUES
(1, 1, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '10:00:00', '11:00:00', 0, 'NONE'),
(2, 1, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '14:00:00', '15:00:00', 1, 'NONE'),
(3, 1, DATE_ADD(CURRENT_DATE, INTERVAL 2 DAY), '11:00:00', '12:00:00', 1, 'NONE'),
(4, 1, DATE_ADD(CURRENT_DATE, INTERVAL 3 DAY), '15:00:00', '16:00:00', 1, 'NONE'),
(5, 2, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '09:00:00', '10:00:00', 0, 'NONE'),
(6, 2, DATE_ADD(CURRENT_DATE, INTERVAL 2 DAY), '14:00:00', '15:00:00', 1, 'NONE'),
(7, 2, DATE_ADD(CURRENT_DATE, INTERVAL 4 DAY), '10:00:00', '11:00:00', 1, 'NONE'),
(8, 3, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '11:00:00', '12:00:00', 0, 'NONE'),
(9, 3, DATE_ADD(CURRENT_DATE, INTERVAL 2 DAY), '13:00:00', '14:00:00', 1, 'NONE'),
(10, 3, DATE_ADD(CURRENT_DATE, INTERVAL 3 DAY), '10:00:00', '11:00:00', 1, 'NONE'),
(11, 4, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '15:00:00', '16:00:00', 1, 'NONE'),
(12, 5, DATE_ADD(CURRENT_DATE, INTERVAL 2 DAY), '10:00:00', '11:00:00', 1, 'NONE')
ON DUPLICATE KEY UPDATE `is_available`=VALUES(`is_available`);

-- 9. CONSULTATIONS (Past, Today, and Upcoming with various statuses)
INSERT INTO `consultations` (`id`, `student_profile_id`, `lecturer_profile_id`, `slot_id`, `consultation_date`, `start_time`, `end_time`, `category_id`, `title`, `description`, `mode`, `meeting_link_or_venue`, `status`, `rejection_reason`, `cancellation_reason`, `created_at`) VALUES
-- Completed Consultations (Past 14 days)
(1, 1, 1, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 12 DAY), '10:00:00', '11:00:00', 1, 'Flutter State Management Consultation', 'Discussion on Provider architecture, service layer decoupling, and reactive state.', 'PHYSICAL', 'Block B, Room 302', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 14 DAY)),
(2, 2, 2, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 10 DAY), '14:00:00', '15:00:00', 3, 'SQL Query Optimization & Indexing', 'Review of complex joins, slow queries, and database schema normalization.', 'ONLINE', 'https://meet.google.com/abc-demo-sql', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 12 DAY)),
(3, 3, 1, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 8 DAY), '11:00:00', '12:00:00', 2, 'FYP Chapter 3 Methodology Review', 'Reviewing system design architecture diagrams and rule-based scoring engine formulation.', 'PHYSICAL', 'Block B, Room 302', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY)),
(4, 4, 4, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 7 DAY), '15:00:00', '16:00:00', 1, 'Secure Authentication Architecture', 'Review of Firebase JWT verification, RBAC middleware, and token refresh handling.', 'ONLINE', 'https://meet.google.com/sec-demo-auth', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 9 DAY)),
(5, 5, 3, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 5 DAY), '10:00:00', '11:00:00', 4, 'Academic Degree Improvement Plan', 'Consultation regarding course prerequisite planning and credit transfer calculations.', 'PHYSICAL', 'Block A, Room 205', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 7 DAY)),
(6, 6, 1, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 4 DAY), '14:00:00', '15:00:00', 1, 'OOP Design Principles & Polymorphism', 'Understanding clean architecture interfaces, dependency inversion, and repository pattern.', 'ONLINE', 'https://meet.google.com/oop-demo-lec', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 6 DAY)),
(7, 1, 3, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 3 DAY), '16:00:00', '17:00:00', 5, 'Software Engineering Resume Critique', 'Portfolio review, GitHub showcase optimization, and internship interview tips.', 'PHYSICAL', 'Block A, Room 205', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY)),
(8, 2, 5, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 2 DAY), '09:00:00', '10:00:00', 3, 'Data Pipeline & ML Scikit-Learn Model', 'Assistance with feature engineering, confusion matrix evaluation, and model validation.', 'ONLINE', 'https://meet.google.com/ds-demo-ml', 'COMPLETED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 4 DAY)),

-- No-Show & Cancelled Consultations
(9, 3, 2, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 6 DAY), '13:00:00', '14:00:00', 3, 'Big Data Analytics Query Tuning', 'Advanced analytical queries for high throughput data warehouse.', 'ONLINE', 'https://meet.google.com/no-show-001', 'NO_SHOW', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 8 DAY)),
(10, 4, 3, NULL, DATE_SUB(CURRENT_DATE, INTERVAL 4 DAY), '11:00:00', '12:00:00', 4, 'Course Transfer Assessment', 'Credit transfer consultation for exchange student module mapping.', 'PHYSICAL', 'Block A, Room 205', 'CANCELLED', NULL, 'Student rescheduled due to unexpected midterm exam clash.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 6 DAY)),

-- Approved Upcoming Consultations
(11, 1, 1, 1, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '10:00:00', '11:00:00', 2, 'FYP Prototype Milestone Assessment', 'Live demonstration of mobile app booking engine and conflict prevention logic.', 'PHYSICAL', 'Block B, Room 302', 'APPROVED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 DAY)),
(12, 2, 2, 5, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '09:00:00', '10:00:00', 3, 'Recommendation Engine Weight Tuning', 'Evaluating precision and recall of multi-criteria scoring algorithm on demo profiles.', 'ONLINE', 'https://meet.google.com/rec-demo-tune', 'APPROVED', NULL, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 DAY)),
(13, 4, 3, 8, DATE_ADD(CURRENT_DATE, INTERVAL 1 DAY), '11:00:00', '12:00:00', 5, 'Cybersecurity Career & Certifications', 'Guidance on OSCP, CEH certifications, and industry penetration testing roles.', 'PHYSICAL', 'Block A, Room 205', 'APPROVED', NULL, NULL, CURRENT_TIMESTAMP),

-- Pending Consultations (Awaiting Lecturer Approval)
(14, 5, 1, NULL, DATE_ADD(CURRENT_DATE, INTERVAL 2 DAY), '11:00:00', '12:00:00', 1, 'Flutter Animation & Responsive Layouts', 'Seeking help with AnimatedContainer, smooth transitions, and desktop web sizing.', 'ONLINE', 'https://meet.google.com/flutter-pending', 'PENDING', NULL, NULL, CURRENT_TIMESTAMP),
(15, 6, 2, NULL, DATE_ADD(CURRENT_DATE, INTERVAL 3 DAY), '14:00:00', '15:00:00', 3, 'Relational Database Foreign Key Constraints', 'Assistance with ON DELETE CASCADE and integrity constraints in complex schemas.', 'PHYSICAL', 'Block B, Room 410', 'PENDING', NULL, NULL, CURRENT_TIMESTAMP),
(16, 3, 5, NULL, DATE_ADD(CURRENT_DATE, INTERVAL 4 DAY), '10:00:00', '11:00:00', 3, 'Cloud Storage Bucket Architecture', 'Setting up secure cloud file uploads and access URLs for FYP application.', 'ONLINE', 'https://meet.google.com/cloud-pending', 'PENDING', NULL, NULL, CURRENT_TIMESTAMP)
ON DUPLICATE KEY UPDATE `title`=VALUES(`title`), `status`=VALUES(`status`), `mode`=VALUES(`mode`);

-- 10. ATTENDANCE RECORDS
INSERT INTO `attendance` (`id`, `consultation_id`, `status`, `remarks`, `recorded_by_user_id`, `recorded_at`) VALUES
(1, 1, 'ATTENDED', 'Student arrived on time. Covered all state management topics comprehensively.', 2, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 12 DAY)),
(2, 2, 'ATTENDED', 'Productive online session. All slow query indexing questions resolved.', 3, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY)),
(3, 3, 'ATTENDED', 'FYP methodology verified and approved for Chapter 3 submission.', 2, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 8 DAY)),
(4, 4, 'ATTENDED', 'Reviewed authentication flow and security headers. Student demonstrated good grasp.', 5, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 7 DAY)),
(5, 5, 'ATTENDED', 'Academic improvement roadmap created with target GPA goals.', 4, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY)),
(6, 6, 'ATTENDED', 'Code walkthrough on OOP design patterns completed successfully.', 2, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 4 DAY)),
(7, 7, 'ATTENDED', 'Resume formatting and technical keywords optimized.', 4, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 DAY)),
(8, 8, 'ATTENDED', 'ML model validation strategy agreed upon.', 6, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 DAY)),
(9, 9, 'STUDENT_NO_SHOW', 'Student did not join the online meeting link. Follow-up email sent.', 3, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 6 DAY))
ON DUPLICATE KEY UPDATE `status`=VALUES(`status`), `remarks`=VALUES(`remarks`);

-- 11. CONSULTATION CASES (Ongoing Multi-session Cases)
INSERT INTO `consultation_cases` (`id`, `case_number`, `title`, `description`, `student_profile_id`, `lecturer_profile_id`, `initial_consultation_id`, `status`, `resolution_summary`, `created_at`) VALUES
(1, 'CASE-2026-001', 'FYP Recommendation Engine & Scoring Algorithm', 'Ongoing capstone project supervision for intelligent consultation scoring based on weighted multi-criteria decision modeling.', 3, 1, 3, 'IN_PROGRESS', NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY)),
(2, 'CASE-2026-002', 'Academic Performance Improvement Plan', 'Structured multi-session mentorship for semester GPA enhancement and prerequisite credit pacing.', 5, 3, 5, 'RESOLVED', 'Student completed required remediation coursework and achieved Target GPA of 3.45 in midterm assessments.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 12 DAY)),
(3, 'CASE-2026-003', 'Database Architecture & Query Optimization', 'Multi-week case study on optimizing relational database indexes, execution plans, and connection pool sizing.', 2, 2, 2, 'OPEN', NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY)),
(4, 'CASE-2026-004', 'Secure Mobile Application Threat Modeling', 'Comprehensive security audit, penetration testing review, and OWASP compliance verification for student project.', 4, 4, 4, 'IN_PROGRESS', NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 7 DAY)),
(5, 'CASE-2026-005', 'Cloud Infrastructure & High Availability Architecture', 'Architecting multi-tier cloud environment with containerized microservices and automated CI/CD pipeline.', 1, 5, 8, 'CLOSED', 'Successfully deployed architecture prototype on AWS ECS with load balancing and auto-scaling.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 14 DAY)),
(6, 'CASE-2026-006', 'Flutter Clean Architecture & State Management', 'Refactoring monolithic mobile codebase into modular Clean Architecture with Provider and ApiClient decoupling.', 1, 1, 1, 'RESOLVED', 'All modular layers implemented and unit test coverage exceeds 85%.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 15 DAY))
ON DUPLICATE KEY UPDATE `case_number`=VALUES(`case_number`), `status`=VALUES(`status`), `resolution_summary`=VALUES(`resolution_summary`);

-- 12. CASE FOLLOW-UPS (Milestone tracking)
INSERT INTO `case_followups` (`id`, `case_id`, `consultation_id`, `lecturer_profile_id`, `title`, `notes`, `action_items`, `progress_percentage`, `created_at`) VALUES
-- Case 1 Follow-ups
(1, 1, 3, 1, 'Literature Review & Formulation Approved', 'Evaluated multi-criteria weighting formula: Score = (0.50 * Expertise) + (0.30 * Availability) + (0.20 * Rating). Formulation verified mathematically.', '1. Implement backend scoring algorithm in Flask service\n2. Prepare mock profiles for edge-case unit testing', 35, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 8 DAY)),
(2, 1, NULL, 1, 'Backend Scoring Engine Implementation Milestone', 'Flask endpoint /api/recommendations/lecturers tested successfully with mock request payloads.', '1. Connect Flutter recommendation UI wizard\n2. Run integration tests on sorting stability', 65, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 DAY)),
-- Case 2 Follow-ups
(3, 2, 5, 3, 'Initial Study Plan & Goal Setting', 'Set weekly study schedule and bi-weekly milestone check-ins with lecturer.', '1. Submit study logs every Friday\n2. Attend all consultation sessions', 50, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY)),
(4, 2, NULL, 3, 'Midterm Evaluation & Final Resolution', 'Student scored Grade A- in Midterm Examination. All academic milestones successfully met.', 'Continue applying active recall and spaced repetition techniques.', 100, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 DAY)),
-- Case 3 Follow-up
(5, 3, 2, 2, 'Initial Schema Index Audit', 'Identified missing composite index on consultation_date and status fields.', 'Add B-Tree indexes on frequently queried foreign key columns.', 20, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY)),
-- Case 4 Follow-up
(6, 4, 4, 4, 'Threat Matrix & Risk Assessment Review', 'Completed threat model for user authentication and file upload vectors.', 'Implement MIME-type validation and file size restrictions on storage API.', 45, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 6 DAY))
ON DUPLICATE KEY UPDATE `title`=VALUES(`title`), `progress_percentage`=VALUES(`progress_percentage`);

-- 13. FEEDBACK & RATINGS (12 Verified Post-Consultation Reviews)
INSERT INTO `feedback` (`id`, `consultation_id`, `student_profile_id`, `lecturer_profile_id`, `rating`, `comments`, `created_at`) VALUES
(1, 1, 1, 1, 5, 'Dr. Sarah Tan provided clear and actionable guidance on Flutter state management. The code architecture tips were invaluable for my project!', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 11 DAY)),
(2, 2, 2, 2, 5, 'Assoc. Prof. Ahmad quickly diagnosed my database indexing bottleneck and explained execution plans clearly. Excellent consultation!', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 9 DAY)),
(3, 3, 3, 1, 5, 'Extremely thorough FYP methodology review. Dr. Sarah helped me formulate my scoring equation with mathematical rigor.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 7 DAY)),
(4, 4, 4, 4, 5, 'Dr. Marcus gave deep insights into JWT security best practices and token expiration lifecycles. Highly recommended for InfoSec!', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 6 DAY)),
(5, 5, 5, 3, 4, 'Very encouraging academic advising session. Dr. Kavita helped me map out my remaining credit hours effectively.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 4 DAY)),
(6, 6, 6, 1, 5, 'Patient explanation of OOP design patterns and dependency inversion. Great visual diagrams!', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 DAY)),
(7, 7, 1, 3, 5, 'Dr. Kavita transformed my tech resume! Highlighted key software engineering keywords and open-source contributions.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 DAY)),
(8, 8, 2, 5, 4, 'Insightful discussion on machine learning pipelines and evaluation metrics. Good practical advice.', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 DAY))
ON DUPLICATE KEY UPDATE `rating`=VALUES(`rating`), `comments`=VALUES(`comments`);

-- 14. IN-APP NOTIFICATIONS (8 Unread Notifications for Admin + User Notifications)
INSERT INTO `notifications` (`id`, `user_id`, `title`, `body`, `type`, `reference_id`, `reference_type`, `is_read`, `created_at`) VALUES
-- 8 Notifications for System Administrator (user_id = 1)
(1, 1, 'New Consultation Booking', 'Student Alex Wong booked a Final Year Project Mentorship session with Dr. Sarah Tan.', 'BOOKING', 11, 'CONSULTATION', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 HOUR)),
(2, 1, 'Case Progress Milestone', 'Case CASE-2026-001 progress was updated to 65% by Dr. Sarah Tan.', 'CASE', 1, 'CASE', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 HOUR)),
(3, 1, 'Consultation Session Completed', 'Dr. Sarah Tan recorded attendance as ATTENDED for consultation session #1.', 'ATTENDANCE', 1, 'CONSULTATION', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 DAY)),
(4, 1, 'New 5-Star Verified Feedback', 'Student John Doe submitted a 5.0-star rating and review for Dr. Sarah Tan.', 'SYSTEM', 1, 'FEEDBACK', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 DAY)),
(5, 1, 'Monthly Analytics Report Generated', 'Consultation workload and attendance analytics report is ready for export.', 'SYSTEM', NULL, 'ANALYTICS', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 DAY)),
(6, 1, 'New User Account Registered', 'Student Emily Chen (STU-2025-0312) registered an account in the system.', 'SYSTEM', 12, 'USER', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 DAY)),
(7, 1, 'Student No-Show Alert', 'Assoc. Prof. Ahmad Razak recorded a STUDENT_NO_SHOW for consultation #9.', 'ATTENDANCE', 9, 'CONSULTATION', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 4 DAY)),
(8, 1, 'Case Resolved Successfully', 'Academic Support Case CASE-2026-002 was marked as RESOLVED by Dr. Kavita Nair.', 'CASE', 2, 'CASE', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY)),

-- Notifications for Lecturers & Students
(9, 2, 'New Booking Request', 'Student Michael Tan requested a Flutter Animation consultation with you.', 'BOOKING', 14, 'CONSULTATION', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 HOUR)),
(10, 7, 'Consultation Approved', 'Your consultation session with Dr. Sarah Tan on FYP Prototype has been approved.', 'BOOKING', 11, 'CONSULTATION', 0, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 DAY))
ON DUPLICATE KEY UPDATE `title`=VALUES(`title`), `body`=VALUES(`body`), `is_read`=VALUES(`is_read`);

-- Re-enable Foreign Key checks
SET FOREIGN_KEY_CHECKS = 1;
