-- ========================================================
-- EduTrack Pro: Database Schema & Real Academic Dataset
-- ========================================================

CREATE DATABASE IF NOT EXISTS attendance_db;
USE attendance_db;

-- 1. Users table (Teachers, HODs, Principal)
CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(100) NOT NULL,
    role ENUM('teacher', 'student', 'principal') NOT NULL
);

-- 2. Students table (Division A and Division B)
CREATE TABLE IF NOT EXISTS students (
    id INT AUTO_INCREMENT PRIMARY KEY,
    roll_no INT NOT NULL,
    name VARCHAR(100) NOT NULL,
    division VARCHAR(10) NOT NULL,
    UNIQUE KEY unique_student (roll_no, division)
);

-- 3. Subjects table (Accredited College Curriculum)
CREATE TABLE IF NOT EXISTS subjects (
    id INT AUTO_INCREMENT PRIMARY KEY,
    subject_name VARCHAR(100) NOT NULL UNIQUE
);

-- 4. Attendance table
CREATE TABLE IF NOT EXISTS attendance (
    id INT AUTO_INCREMENT PRIMARY KEY,
    student_id INT NOT NULL,
    date DATE NOT NULL,
    subject VARCHAR(100) NOT NULL,
    status ENUM('P', 'A') NOT NULL,
    marked_by VARCHAR(50),
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    UNIQUE KEY unique_attendance (student_id, date, subject)
);

-- ========================================================
-- Seed Real Academic Data
-- ========================================================

-- Faculty Accounts
INSERT INTO users (id, username, password, role) VALUES
(1, 'teacher1', '12345', 'teacher'),
(2, 'teacher2', '12345', 'teacher'),
(3, 'principal', '54321', 'principal')
ON DUPLICATE KEY UPDATE role=VALUES(role);

-- Accredited Computer Science & Engineering Subjects
INSERT INTO subjects (id, subject_name) VALUES
(1, 'Data Structures & Algorithms'),
(2, 'Database Management Systems'),
(3, 'Computer Networks'),
(4, 'Java Programming'),
(5, 'Operating Systems'),
(6, 'Software Engineering')
ON DUPLICATE KEY UPDATE subject_name=VALUES(subject_name);

-- Division A Students (Roll 1 to 25)
INSERT INTO students (id, roll_no, name, division) VALUES
(1, 1, 'Aarav Patil', 'A'),
(2, 2, 'Aditya Kulkarni', 'A'),
(3, 3, 'Ananya Joshi', 'A'),
(4, 4, 'Ayush Deshmukh', 'A'),
(5, 5, 'Chetan Rao', 'A'),
(6, 6, 'Deepa Hegde', 'A'),
(7, 7, 'Divya Naik', 'A'),
(8, 8, 'Gaurav Shinde', 'A'),
(9, 9, 'Harish Shetty', 'A'),
(10, 10, 'Ishaan Bhat', 'A'),
(11, 11, 'Kavya Kulkarni', 'A'),
(12, 12, 'Manjunath Swamy', 'A'),
(13, 13, 'Megha Kamat', 'A'),
(14, 14, 'Neha Kulkarni', 'A'),
(15, 15, 'Nikhil Pujari', 'A'),
(16, 16, 'Pooja Nayak', 'A'),
(17, 17, 'Pradeep Angadi', 'A'),
(18, 18, 'Priya Dharwad', 'A'),
(19, 19, 'Rahul Mathad', 'A'),
(20, 20, 'Rakesh Hiremath', 'A'),
(21, 21, 'Rohit Desai', 'A'),
(22, 22, 'Sahana Biradar', 'A'),
(23, 23, 'Sneha Patil', 'A'),
(24, 24, 'Varun Joshi', 'A'),
(25, 25, 'Vinay Badiger', 'A')
ON DUPLICATE KEY UPDATE name=VALUES(name);

-- Division B Students (Roll 1 to 25)
INSERT INTO students (id, roll_no, name, division) VALUES
(26, 1, 'Abhishek Hiremath', 'B'),
(27, 2, 'Aishwarya Kori', 'B'),
(28, 3, 'Akash Patil', 'B'),
(29, 4, 'Amit Nadiger', 'B'),
(30, 5, 'Anjali Kalburgi', 'B'),
(31, 6, 'Chetan Hurali', 'B'),
(32, 7, 'Deepthi Bellary', 'B'),
(33, 8, 'Karthik Pujar', 'B'),
(34, 9, 'Keerti Patil', 'B'),
(35, 10, 'Manoj Ronad', 'B'),
(36, 11, 'Namrata Hukkeri', 'B'),
(37, 12, 'Naveen Goudar', 'B'),
(38, 13, 'Pallavi Shettar', 'B'),
(39, 14, 'Prashant Alur', 'B'),
(40, 15, 'Radhika Hubballi', 'B'),
(41, 16, 'Sachin Koti', 'B'),
(42, 17, 'Sagar Shirahatti', 'B'),
(43, 18, 'Shruti Byadagi', 'B'),
(44, 19, 'Shweta Gangavati', 'B'),
(45, 20, 'Soumya Ilkal', 'B'),
(46, 21, 'Sunil Shirhatti', 'B'),
(47, 22, 'Sushma Naragund', 'B'),
(48, 23, 'Vijayalakshmi Kabbur', 'B'),
(49, 24, 'Vikas Kerur', 'B'),
(50, 25, 'Vishal Mudhol', 'B')
ON DUPLICATE KEY UPDATE name=VALUES(name);
