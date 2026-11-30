-- SmartAttend MCA Database Schema & Initial Data
-- Department of Master of Computer Applications (MCA)
-- Academic Year 2026-2027

CREATE DATABASE IF NOT EXISTS attendance_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE attendance_db;

-- 1. Users Table (Roles: principal, teacher, student)
CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(100) NOT NULL,
    role ENUM('teacher', 'student', 'principal') NOT NULL,
    full_name VARCHAR(100),
    department VARCHAR(100) DEFAULT 'Master of Computer Applications'
);

-- 2. Subjects Table with Faculty Allocation
CREATE TABLE IF NOT EXISTS subjects (
    id INT AUTO_INCREMENT PRIMARY KEY,
    subject_name VARCHAR(100) NOT NULL UNIQUE,
    faculty_name VARCHAR(100),
    faculty_username VARCHAR(50),
    department VARCHAR(100) DEFAULT 'Master of Computer Applications'
);

-- 3. Students Table
CREATE TABLE IF NOT EXISTS students (
    id INT AUTO_INCREMENT PRIMARY KEY,
    roll_no INT NOT NULL,
    name VARCHAR(100) NOT NULL,
    division VARCHAR(10) NOT NULL DEFAULT 'A'
);

-- 4. Attendance Table
CREATE TABLE IF NOT EXISTS attendance (
    id INT AUTO_INCREMENT PRIMARY KEY,
    student_id INT NOT NULL,
    date DATE NOT NULL,
    subject VARCHAR(100) NOT NULL,
    status ENUM('P', 'A') NOT NULL,
    marked_by VARCHAR(50),
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE
);

-- 5. College Settings Table
CREATE TABLE IF NOT EXISTS college_settings (
    setting_key VARCHAR(50) PRIMARY KEY,
    setting_value TEXT
);

-- -------------------------------------------------------------
-- Seed Institutional Data: Admin & MCA Faculty
-- -------------------------------------------------------------
INSERT INTO college_settings (setting_key, setting_value) VALUES
('department_name', 'Master of Computer Applications'),
('department_code', 'MCA'),
('institution_name', 'Department of Master of Computer Applications'),
('admin_name', 'Dr. Manjula Sanjay Koti'),
('admin_role', 'Dean & Principal, Dept. of MCA'),
('academic_session', '2026 – 2027')
ON DUPLICATE KEY UPDATE setting_value=VALUES(setting_value);

-- Admin Accounts (Dr. Manjula Sanjay Koti)
INSERT INTO users (username, password, role, full_name, department) VALUES
('manjula', 'manjula123', 'principal', 'Dr. Manjula Sanjay Koti', 'Master of Computer Applications'),
('principal', '54321', 'principal', 'Dr. Manjula Sanjay Koti', 'Master of Computer Applications')
ON DUPLICATE KEY UPDATE full_name=VALUES(full_name);

-- 8 MCA Faculty Accounts
INSERT INTO users (username, password, role, full_name, department) VALUES
('priya', '12345', 'teacher', 'Prof. Priya', 'Master of Computer Applications'),
('pushpanjali', '12345', 'teacher', 'Prof. Pushpanjali', 'Master of Computer Applications'),
('ushashree', '12345', 'teacher', 'Prof. Ushashree', 'Master of Computer Applications'),
('indupriya', '12345', 'teacher', 'Prof. Indupriya', 'Master of Computer Applications'),
('enoch', '12345', 'teacher', 'Prof. Enoch', 'Master of Computer Applications'),
('aruna', '12345', 'teacher', 'Prof. Aruna', 'Master of Computer Applications'),
('bharath', '12345', 'teacher', 'Prof. Bharath', 'Master of Computer Applications'),
('chitra', '12345', 'teacher', 'Prof. Chitra', 'Master of Computer Applications')
ON DUPLICATE KEY UPDATE full_name=VALUES(full_name);

-- 8 MCA Core Subjects with Assigned Faculty
INSERT INTO subjects (subject_name, faculty_name, faculty_username, department) VALUES
('Deep Learning', 'Prof. Priya', 'priya', 'Master of Computer Applications'),
('Generative AI', 'Prof. Pushpanjali', 'pushpanjali', 'Master of Computer Applications'),
('DevOps', 'Prof. Ushashree', 'ushashree', 'Master of Computer Applications'),
('Software Testing', 'Prof. Indupriya', 'indupriya', 'Master of Computer Applications'),
('Ethical Hacking', 'Prof. Enoch', 'enoch', 'Master of Computer Applications'),
('Cyber Security', 'Prof. Aruna', 'aruna', 'Master of Computer Applications'),
('Full Stack Development', 'Prof. Bharath', 'bharath', 'Master of Computer Applications'),
('Cloud Essentials', 'Prof. Chitra', 'chitra', 'Master of Computer Applications')
ON DUPLICATE KEY UPDATE faculty_name=VALUES(faculty_name), faculty_username=VALUES(faculty_username);
