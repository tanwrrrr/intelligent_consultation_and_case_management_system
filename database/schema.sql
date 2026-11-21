-- =======================================================
-- Intelligent Consultation & Case Management System
-- Database Schema (MySQL 8.0+)
-- =======================================================

CREATE DATABASE IF NOT EXISTS `consultation_management_db`
CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE `consultation_management_db`;

SET FOREIGN_KEY_CHECKS = 0;

-- Drop existing tables if re-creating
DROP TABLE IF EXISTS `notifications`;
DROP TABLE IF EXISTS `waiting_list`;
DROP TABLE IF EXISTS `feedback`;
DROP TABLE IF EXISTS `attendance`;
DROP TABLE IF EXISTS `message_files`;
DROP TABLE IF EXISTS `messages`;
DROP TABLE IF EXISTS `case_followups`;
DROP TABLE IF EXISTS `consultation_cases`;
DROP TABLE IF EXISTS `consultations`;
DROP TABLE IF EXISTS `consultation_slots`;
DROP TABLE IF EXISTS `lecturer_expertise`;
DROP TABLE IF EXISTS `categories`;
DROP TABLE IF EXISTS `admin_profiles`;
DROP TABLE IF EXISTS `lecturer_profiles`;
DROP TABLE IF EXISTS `student_profiles`;
DROP TABLE IF EXISTS `users`;
DROP TABLE IF EXISTS `roles`;

SET FOREIGN_KEY_CHECKS = 1;

-- -------------------------------------------------------
-- 1. ROLES TABLE
-- -------------------------------------------------------
CREATE TABLE `roles` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `name` VARCHAR(50) NOT NULL UNIQUE,
    `description` VARCHAR(255) NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 2. USERS TABLE
-- Maps to Firebase Authentication UID (Passwords stored in Firebase)
-- -------------------------------------------------------
CREATE TABLE `users` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `firebase_uid` VARCHAR(128) NOT NULL UNIQUE,
    `email` VARCHAR(191) NOT NULL UNIQUE,
    `role_id` INT NOT NULL,
    `full_name` VARCHAR(150) NOT NULL,
    `phone_number` VARCHAR(30) NULL,
    `profile_picture_url` VARCHAR(500) NULL,
    `status` ENUM('ACTIVE', 'INACTIVE', 'SUSPENDED', 'PENDING_APPROVAL', 'REJECTED') DEFAULT 'ACTIVE',
    `fcm_token` VARCHAR(255) NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT `fk_users_role` FOREIGN KEY (`role_id`) REFERENCES `roles` (`id`) ON DELETE RESTRICT,
    INDEX `idx_users_role_id` (`role_id`),
    INDEX `idx_users_firebase_uid` (`firebase_uid`),
    INDEX `idx_users_email` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 3. STUDENT PROFILES TABLE
-- -------------------------------------------------------
CREATE TABLE `student_profiles` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `user_id` INT NOT NULL UNIQUE,
    `student_id_number` VARCHAR(50) NOT NULL UNIQUE,
    `faculty` VARCHAR(150) NULL,
    `program` VARCHAR(150) NULL,
    `year_of_study` INT DEFAULT 1,
    `academic_interests` TEXT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT `fk_student_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 4. LECTURER PROFILES TABLE
-- -------------------------------------------------------
CREATE TABLE `lecturer_profiles` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `user_id` INT NOT NULL UNIQUE,
    `staff_id_number` VARCHAR(50) NOT NULL UNIQUE,
    `title` VARCHAR(50) DEFAULT 'Dr.',
    `department` VARCHAR(150) NULL,
    `office_location` VARCHAR(150) NULL,
    `biography` TEXT NULL,
    `average_rating` DECIMAL(3,2) DEFAULT 5.00,
    `total_reviews` INT DEFAULT 0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT `fk_lecturer_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 5. ADMIN PROFILES TABLE
-- -------------------------------------------------------
CREATE TABLE `admin_profiles` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `user_id` INT NOT NULL UNIQUE,
    `department` VARCHAR(150) NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT `fk_admin_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 6. CATEGORIES TABLE (Consultation Topics / Domains)
-- -------------------------------------------------------
CREATE TABLE `categories` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `name` VARCHAR(100) NOT NULL UNIQUE,
    `description` VARCHAR(255) NULL,
    `is_active` BOOLEAN DEFAULT TRUE,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 7. LECTURER EXPERTISE TABLE
-- Used by the rule-based recommendation system
-- -------------------------------------------------------
CREATE TABLE `lecturer_expertise` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `lecturer_profile_id` INT NOT NULL,
    `category_id` INT NOT NULL,
    `expertise_name` VARCHAR(150) NOT NULL,
    `proficiency_level` ENUM('BEGINNER', 'INTERMEDIATE', 'ADVANCED', 'EXPERT') DEFAULT 'EXPERT',
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_expertise_lecturer` FOREIGN KEY (`lecturer_profile_id`) REFERENCES `lecturer_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_expertise_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON DELETE CASCADE,
    UNIQUE KEY `uk_lecturer_category_expertise` (`lecturer_profile_id`, `category_id`, `expertise_name`),
    INDEX `idx_expertise_category` (`category_id`),
    INDEX `idx_expertise_name` (`expertise_name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 8. CONSULTATION SLOTS TABLE (Lecturer Availability)
-- -------------------------------------------------------
CREATE TABLE `consultation_slots` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `lecturer_profile_id` INT NOT NULL,
    `slot_date` DATE NOT NULL,
    `start_time` TIME NOT NULL,
    `end_time` TIME NOT NULL,
    `is_available` BOOLEAN DEFAULT TRUE,
    `recurrence_type` ENUM('NONE', 'WEEKLY') DEFAULT 'NONE',
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_slots_lecturer` FOREIGN KEY (`lecturer_profile_id`) REFERENCES `lecturer_profiles` (`id`) ON DELETE CASCADE,
    INDEX `idx_slots_lecturer_date` (`lecturer_profile_id`, `slot_date`),
    INDEX `idx_slots_availability` (`is_available`, `slot_date`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 9. CONSULTATIONS TABLE (Booking Lifecycle)
-- -------------------------------------------------------
CREATE TABLE `consultations` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `student_profile_id` INT NOT NULL,
    `lecturer_profile_id` INT NOT NULL,
    `slot_id` INT NULL,
    `consultation_date` DATE NOT NULL,
    `start_time` TIME NOT NULL,
    `end_time` TIME NOT NULL,
    `category_id` INT NULL,
    `title` VARCHAR(200) NOT NULL,
    `description` TEXT NOT NULL,
    `mode` ENUM('PHYSICAL', 'ONLINE') DEFAULT 'PHYSICAL',
    `meeting_link_or_venue` VARCHAR(255) NULL,
    `status` ENUM('PENDING', 'APPROVED', 'REJECTED', 'RESCHEDULED', 'CANCELLED', 'COMPLETED', 'NO_SHOW') DEFAULT 'PENDING',
    `rejection_reason` TEXT NULL,
    `cancellation_reason` TEXT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT `fk_consultation_student` FOREIGN KEY (`student_profile_id`) REFERENCES `student_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_consultation_lecturer` FOREIGN KEY (`lecturer_profile_id`) REFERENCES `lecturer_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_consultation_slot` FOREIGN KEY (`slot_id`) REFERENCES `consultation_slots` (`id`) ON DELETE SET NULL,
    CONSTRAINT `fk_consultation_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON DELETE SET NULL,
    INDEX `idx_consultation_student` (`student_profile_id`),
    INDEX `idx_consultation_lecturer` (`lecturer_profile_id`),
    INDEX `idx_consultation_date_status` (`consultation_date`, `status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 10. CONSULTATION CASES TABLE (Ongoing Multi-session Issues)
-- -------------------------------------------------------
CREATE TABLE `consultation_cases` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `case_number` VARCHAR(50) NOT NULL UNIQUE,
    `title` VARCHAR(200) NOT NULL,
    `description` TEXT NOT NULL,
    `student_profile_id` INT NOT NULL,
    `lecturer_profile_id` INT NOT NULL,
    `initial_consultation_id` INT NULL,
    `status` ENUM('OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED') DEFAULT 'OPEN',
    `priority` ENUM('LOW', 'MEDIUM', 'HIGH', 'CRITICAL') DEFAULT 'MEDIUM',
    `resolution_summary` TEXT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT `fk_case_student` FOREIGN KEY (`student_profile_id`) REFERENCES `student_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_case_lecturer` FOREIGN KEY (`lecturer_profile_id`) REFERENCES `lecturer_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_case_initial_consultation` FOREIGN KEY (`initial_consultation_id`) REFERENCES `consultations` (`id`) ON DELETE SET NULL,
    INDEX `idx_case_student` (`student_profile_id`),
    INDEX `idx_case_lecturer` (`lecturer_profile_id`),
    INDEX `idx_case_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 11. CASE FOLLOW-UPS TABLE
-- -------------------------------------------------------
CREATE TABLE `case_followups` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `case_id` INT NOT NULL,
    `consultation_id` INT NULL,
    `lecturer_profile_id` INT NOT NULL,
    `title` VARCHAR(200) NOT NULL,
    `notes` TEXT NOT NULL,
    `action_items` TEXT NULL,
    `progress_percentage` INT DEFAULT 0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_followup_case` FOREIGN KEY (`case_id`) REFERENCES `consultation_cases` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_followup_consultation` FOREIGN KEY (`consultation_id`) REFERENCES `consultations` (`id`) ON DELETE SET NULL,
    CONSTRAINT `fk_followup_lecturer` FOREIGN KEY (`lecturer_profile_id`) REFERENCES `lecturer_profiles` (`id`) ON DELETE CASCADE,
    INDEX `idx_followup_case` (`case_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 12. MESSAGES TABLE (Student <-> Lecturer Communication)
-- -------------------------------------------------------
CREATE TABLE `messages` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `consultation_id` INT NULL,
    `case_id` INT NULL,
    `sender_id` INT NOT NULL,
    `receiver_id` INT NOT NULL,
    `message_text` TEXT NOT NULL,
    `has_attachment` BOOLEAN DEFAULT FALSE,
    `is_read` BOOLEAN DEFAULT FALSE,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_msg_consultation` FOREIGN KEY (`consultation_id`) REFERENCES `consultations` (`id`) ON DELETE SET NULL,
    CONSTRAINT `fk_msg_case` FOREIGN KEY (`case_id`) REFERENCES `consultation_cases` (`id`) ON DELETE SET NULL,
    CONSTRAINT `fk_msg_sender` FOREIGN KEY (`sender_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_msg_receiver` FOREIGN KEY (`receiver_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
    INDEX `idx_msg_users` (`sender_id`, `receiver_id`),
    INDEX `idx_msg_consultation` (`consultation_id`),
    INDEX `idx_msg_case` (`case_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 13. MESSAGE FILES TABLE (Metadata for Firebase Storage uploads)
-- -------------------------------------------------------
CREATE TABLE `message_files` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `message_id` INT NOT NULL,
    `file_name` VARCHAR(255) NOT NULL,
    `file_type` VARCHAR(100) NOT NULL,
    `file_size` INT NOT NULL,
    `firebase_storage_path` VARCHAR(500) NULL,
    `download_url` VARCHAR(1000) NULL,
    `local_file_path` VARCHAR(500) NULL,
    `local_serve_url` VARCHAR(500) NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_msg_file` FOREIGN KEY (`message_id`) REFERENCES `messages` (`id`) ON DELETE CASCADE,
    INDEX `idx_msg_file_message` (`message_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 14. ATTENDANCE TABLE
-- -------------------------------------------------------
CREATE TABLE `attendance` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `consultation_id` INT NOT NULL UNIQUE,
    `status` ENUM('ATTENDED', 'STUDENT_NO_SHOW', 'LECTURER_NO_SHOW', 'CANCELLED') NOT NULL,
    `remarks` VARCHAR(255) NULL,
    `recorded_by_user_id` INT NOT NULL,
    `recorded_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_attendance_consultation` FOREIGN KEY (`consultation_id`) REFERENCES `consultations` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_attendance_recorder` FOREIGN KEY (`recorded_by_user_id`) REFERENCES `users` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 15. FEEDBACK & RATINGS TABLE
-- -------------------------------------------------------
CREATE TABLE `feedback` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `consultation_id` INT NOT NULL UNIQUE,
    `student_profile_id` INT NOT NULL,
    `lecturer_profile_id` INT NOT NULL,
    `rating` INT NOT NULL CHECK (`rating` >= 1 AND `rating` <= 5),
    `comments` TEXT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_feedback_consultation` FOREIGN KEY (`consultation_id`) REFERENCES `consultations` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_feedback_student` FOREIGN KEY (`student_profile_id`) REFERENCES `student_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_feedback_lecturer` FOREIGN KEY (`lecturer_profile_id`) REFERENCES `lecturer_profiles` (`id`) ON DELETE CASCADE,
    INDEX `idx_feedback_lecturer` (`lecturer_profile_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 16. WAITING LIST TABLE
-- -------------------------------------------------------
CREATE TABLE `waiting_list` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `student_profile_id` INT NOT NULL,
    `lecturer_profile_id` INT NOT NULL,
    `preferred_date` DATE NOT NULL,
    `preferred_time_start` TIME NOT NULL,
    `preferred_time_end` TIME NOT NULL,
    `category_id` INT NULL,
    `reason` TEXT NOT NULL,
    `status` ENUM('WAITING', 'OFFERED', 'ACCEPTED', 'REMOVED', 'EXPIRED') DEFAULT 'WAITING',
    `queue_position` INT DEFAULT 1,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT `fk_waitlist_student` FOREIGN KEY (`student_profile_id`) REFERENCES `student_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_waitlist_lecturer` FOREIGN KEY (`lecturer_profile_id`) REFERENCES `lecturer_profiles` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_waitlist_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON DELETE SET NULL,
    INDEX `idx_waitlist_lecturer_date` (`lecturer_profile_id`, `preferred_date`, `status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 17. NOTIFICATIONS TABLE (In-App History)
-- -------------------------------------------------------
CREATE TABLE `notifications` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `user_id` INT NOT NULL,
    `title` VARCHAR(200) NOT NULL,
    `body` TEXT NOT NULL,
    `type` ENUM('BOOKING', 'CASE', 'MESSAGE', 'WAITING_LIST', 'ATTENDANCE', 'SYSTEM') DEFAULT 'SYSTEM',
    `reference_id` INT NULL,
    `reference_type` VARCHAR(50) NULL,
    `is_read` BOOLEAN DEFAULT FALSE,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `fk_notification_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
    INDEX `idx_notification_user_unread` (`user_id`, `is_read`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -------------------------------------------------------
-- 18. INSTITUTIONAL DIRECTORY TABLE (Pre-Registered Users)
-- Authorized TAR UMT Student & Lecturer Institutional Records
-- -------------------------------------------------------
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
