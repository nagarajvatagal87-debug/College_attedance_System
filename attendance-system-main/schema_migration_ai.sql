-- SmartAttend AI Face Recognition & Session Architecture Migration
-- Non-destructive & idempotent: works on both fresh cloud MySQL databases and existing instances.

-- Ensure base multi-department & alert tables exist when bootstrapping a fresh cloud MySQL DB
CREATE TABLE IF NOT EXISTS departments (
    id INT AUTO_INCREMENT PRIMARY KEY,
    dept_code VARCHAR(20) NOT NULL UNIQUE,
    dept_name VARCHAR(120) NOT NULL UNIQUE,
    hod_name VARCHAR(100) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO departments (dept_code, dept_name, hod_name) VALUES
('MCA', 'Master of Computer Applications', 'Dr. Manjula Sanjay Koti');

CREATE TABLE IF NOT EXISTS parent_notifications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    student_id INT NULL,
    student_name VARCHAR(100) NULL,
    roll_no INT NULL,
    division VARCHAR(10) NULL,
    department VARCHAR(100) NOT NULL DEFAULT 'Master of Computer Applications',
    parent_name VARCHAR(100) NULL,
    parent_email VARCHAR(100) NULL,
    parent_phone VARCHAR(20) NULL,
    language VARCHAR(20) DEFAULT 'English',
    subject VARCHAR(100) NULL,
    date DATE NULL,
    email_subject VARCHAR(255) NULL,
    message_body TEXT NULL,
    channel VARCHAR(30) DEFAULT 'Email & SMS',
    status VARCHAR(255) DEFAULT 'Dispatched',
    email_status VARCHAR(255) DEFAULT 'Queued',
    sms_status VARCHAR(255) DEFAULT 'Queued',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS faculty_attendance (
    id INT AUTO_INCREMENT PRIMARY KEY,
    faculty_id INT NOT NULL,
    faculty_username VARCHAR(50) NOT NULL,
    faculty_name VARCHAR(100) NOT NULL,
    department VARCHAR(100) DEFAULT 'Master of Computer Applications',
    date DATE NOT NULL,
    status ENUM('P','A','L','OD') DEFAULT 'P',
    remarks VARCHAR(255) NULL,
    marked_by VARCHAR(50) DEFAULT 'manjula',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uk_fac_date (faculty_id, date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS faculty_notifications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    faculty_id INT NOT NULL,
    faculty_name VARCHAR(100) NOT NULL,
    faculty_email VARCHAR(120) NOT NULL,
    department VARCHAR(100) NOT NULL,
    date DATE NOT NULL,
    status_marked VARCHAR(10) NOT NULL,
    remarks VARCHAR(255) NULL,
    email_subject VARCHAR(255) NOT NULL,
    message_body TEXT NOT NULL,
    status VARCHAR(255) DEFAULT 'Queued',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Ensure optional extended columns on students & users & attendance exist for fresh DBs
SET @c_stu_dept = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'students' AND COLUMN_NAME = 'department');
SET @s_stu_dept = IF(@c_stu_dept = 0, 'ALTER TABLE students ADD COLUMN parent_name VARCHAR(100) NULL, ADD COLUMN parent_email VARCHAR(100) NULL, ADD COLUMN parent_phone VARCHAR(20) NULL, ADD COLUMN preferred_language VARCHAR(20) DEFAULT ''English'', ADD COLUMN department VARCHAR(100) NOT NULL DEFAULT ''Master of Computer Applications'', ADD COLUMN face_photo LONGTEXT NULL, ADD COLUMN face_descriptor TEXT NULL', 'SELECT 1');
PREPARE stmt FROM @s_stu_dept; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @c_usr_email = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND COLUMN_NAME = 'email');
SET @s_usr_email = IF(@c_usr_email = 0, 'ALTER TABLE users ADD COLUMN email VARCHAR(120) NULL, ADD COLUMN is_super_admin TINYINT(1) NOT NULL DEFAULT 0', 'SELECT 1');
PREPARE stmt FROM @s_usr_email; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @c_att_cap = (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'attendance' AND COLUMN_NAME = 'capture_mode');
SET @s_att_cap = IF(@c_att_cap = 0, 'ALTER TABLE attendance ADD COLUMN capture_mode VARCHAR(30) NOT NULL DEFAULT ''Manual'', ADD COLUMN captured_photo LONGTEXT NULL', 'SELECT 1');
PREPARE stmt FROM @s_att_cap; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 1. Extend existing students table with semester (safe conditional check)
SET @col_stu_sem = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'students' AND COLUMN_NAME = 'semester'
);
SET @sql_stu_sem = IF(@col_stu_sem = 0,
    'ALTER TABLE students ADD COLUMN semester VARCHAR(20) NOT NULL DEFAULT ''Sem 1'' AFTER division',
    'SELECT 1');
PREPARE stmt FROM @sql_stu_sem; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 2. Extend existing subjects table with semester
SET @col_sub_sem = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'attendance_db' AND TABLE_NAME = 'subjects' AND COLUMN_NAME = 'semester'
);
SET @sql_sub_sem = IF(@col_sub_sem = 0,
    'ALTER TABLE subjects ADD COLUMN semester VARCHAR(20) NOT NULL DEFAULT ''Sem 1'' AFTER department',
    'SELECT 1');
PREPARE stmt FROM @sql_sub_sem; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 3. Extend existing users table with is_active and phone (for HOD faculty deactivation & faculty SMS)
SET @col_usr_act = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'attendance_db' AND TABLE_NAME = 'users' AND COLUMN_NAME = 'is_active'
);
SET @sql_usr_act = IF(@col_usr_act = 0,
    'ALTER TABLE users ADD COLUMN is_active TINYINT(1) NOT NULL DEFAULT 1 AFTER is_super_admin',
    'SELECT 1');
PREPARE stmt FROM @sql_usr_act; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @col_usr_ph = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'attendance_db' AND TABLE_NAME = 'users' AND COLUMN_NAME = 'phone'
);
SET @sql_usr_ph = IF(@col_usr_ph = 0,
    'ALTER TABLE users ADD COLUMN phone VARCHAR(20) NULL AFTER email',
    'SELECT 1');
PREPARE stmt FROM @sql_usr_ph; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 4. Create Attendance Sessions table (supports individual AI scanning + manual fallback per lecture)
CREATE TABLE IF NOT EXISTS attendance_sessions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    department VARCHAR(100) NOT NULL,
    semester VARCHAR(20) NOT NULL DEFAULT 'Sem 1',
    division VARCHAR(10) NOT NULL DEFAULT 'A',
    subject VARCHAR(100) NOT NULL,
    faculty_username VARCHAR(50) NOT NULL,
    faculty_name VARCHAR(100) NULL,
    session_date DATE NOT NULL,
    status ENUM('ACTIVE', 'FINALIZED', 'CANCELLED') NOT NULL DEFAULT 'ACTIVE',
    total_eligible INT NOT NULL DEFAULT 0,
    present_count INT NOT NULL DEFAULT 0,
    absent_count INT NOT NULL DEFAULT 0,
    recognition_attempts INT NOT NULL DEFAULT 0,
    recognition_failures INT NOT NULL DEFAULT 0,
    started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    ended_at TIMESTAMP NULL,
    INDEX idx_sess_lookup (department, semester, division, subject, session_date),
    INDEX idx_sess_faculty (faculty_username, session_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 5. Create Student Biometric Face Data table (stores encrypted embeddings only, separate consent & lifecycle)
CREATE TABLE IF NOT EXISTS student_face_data (
    id INT AUTO_INCREMENT PRIMARY KEY,
    student_id INT NOT NULL,
    encrypted_embedding LONGTEXT NOT NULL,
    model_version VARCHAR(80) NOT NULL DEFAULT 'SFace-YuNet-OpenCV5',
    sample_count INT NOT NULL DEFAULT 1,
    quality_score DOUBLE NOT NULL DEFAULT 0.0,
    consent_given TINYINT(1) NOT NULL DEFAULT 1,
    consent_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    registered_by VARCHAR(50) NOT NULL,
    registered_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    UNIQUE KEY uk_student_face (student_id),
    CONSTRAINT fk_face_student FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 6. Create Per-Session Attendance Records table with unique (session_id, student_id) constraint
CREATE TABLE IF NOT EXISTS attendance_records (
    id INT AUTO_INCREMENT PRIMARY KEY,
    session_id INT NOT NULL,
    student_id INT NOT NULL,
    status ENUM('P', 'A', 'PENDING') NOT NULL DEFAULT 'PENDING',
    marking_method ENUM('FACE', 'MANUAL') NOT NULL DEFAULT 'MANUAL',
    liveness_verified TINYINT(1) NOT NULL DEFAULT 0,
    match_score DOUBLE NULL,
    marked_by VARCHAR(50) NULL,
    remarks VARCHAR(255) NULL,
    marked_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uk_session_student (session_id, student_id),
    CONSTRAINT fk_rec_session FOREIGN KEY (session_id) REFERENCES attendance_sessions(id) ON DELETE CASCADE,
    CONSTRAINT fk_rec_student FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 7. Extend existing attendance table cleanly to link session & marking method without dropping unique_attendance
SET @col_att_sess = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'attendance_db' AND TABLE_NAME = 'attendance' AND COLUMN_NAME = 'session_id'
);
SET @sql_att_sess = IF(@col_att_sess = 0,
    'ALTER TABLE attendance ADD COLUMN session_id INT NULL AFTER marked_by, ADD COLUMN marking_method VARCHAR(20) NOT NULL DEFAULT ''MANUAL'' AFTER capture_mode, ADD COLUMN confidence_score DOUBLE NULL AFTER marking_method',
    'SELECT 1');
PREPARE stmt FROM @sql_att_sess; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 8. Extend parent_notifications with session_id & retry_count
SET @col_pn_sess = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'attendance_db' AND TABLE_NAME = 'parent_notifications' AND COLUMN_NAME = 'session_id'
);
SET @sql_pn_sess = IF(@col_pn_sess = 0,
    'ALTER TABLE parent_notifications ADD COLUMN session_id INT NULL AFTER date, ADD COLUMN retry_count INT NOT NULL DEFAULT 0 AFTER sms_status',
    'SELECT 1');
PREPARE stmt FROM @sql_pn_sess; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 9. Extend faculty_notifications with phone & sms_status
SET @col_fn_sms = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'attendance_db' AND TABLE_NAME = 'faculty_notifications' AND COLUMN_NAME = 'sms_status'
);
SET @sql_fn_sms = IF(@col_fn_sms = 0,
    'ALTER TABLE faculty_notifications ADD COLUMN faculty_phone VARCHAR(20) NULL AFTER faculty_email, ADD COLUMN sms_status VARCHAR(255) DEFAULT ''Queued'' AFTER status',
    'SELECT 1');
PREPARE stmt FROM @sql_fn_sms; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 10. Create Attendance & Security Audit Logs table
CREATE TABLE IF NOT EXISTS attendance_audit_logs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    actor_username VARCHAR(50) NOT NULL,
    actor_role VARCHAR(30) NOT NULL,
    action_type VARCHAR(60) NOT NULL,
    target_entity VARCHAR(50) NOT NULL,
    target_id INT NULL,
    session_id INT NULL,
    details TEXT NULL,
    ip_address VARCHAR(45) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_audit_actor (actor_username, created_at),
    INDEX idx_audit_action (action_type, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 11. Configurable AI, Threshold & Notification settings (preserves existing values)
INSERT IGNORE INTO college_settings (setting_key, setting_value) VALUES
('min_attendance_pct', '75'),
('ai_service_url', 'http://127.0.0.1:5001'),
('face_match_threshold', '0.38'),
('sms_template_absent', 'Dear Parent, Your ward {student_name}, Roll Number {roll_no}, was marked ABSENT for {subject} on {date}. Please contact the respective faculty for further information.');
