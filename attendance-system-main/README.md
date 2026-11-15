# SmartAttend - College Attendance Management System

**SmartAttend** is a modern, web-based college attendance management system built for academic institutions, engineering colleges, and universities.

---

## 🌟 Core Modules

* **Live Roll Call (Take Attendance)**: 1-click "Mark All Present", interactive toggle pills (P / A), instant live counters (Total, Present, Absent, Rate %), and in-class student search.
* **Student Roster Management**: Add, edit, or remove students across divisions with immediate attendance health indicators.
* **Faculty Dashboard**: Schedule sessions by subject and division, review today's lectures, and manage rosters.
* **Principal & Dean Portal**: Executive monthly bar charts (powered by Chart.js), subject-wise status (Recorded vs Pending), and whole-day absentee tracking with parent notifications.
* **Student Portal**: Live **75% Mandatory University Exam Eligibility** meter, personalized attendance transcript, and historical lecture logs.
* **Export & Print**: 1-click export to CSV for institutional recordkeeping and print-ready attendance reports.

---

## 🚀 Running the Project

### Standalone Tomcat:
Run `start-server.bat` in the root folder, then open your browser at:
```
http://localhost:8085/login.jsp
```

---

## 🔑 Login Credentials

| Role | Portal Link | Username / ID | Password |
| :--- | :--- | :--- | :--- |
| **Faculty / Teacher** | [login.jsp](http://localhost:8085/login.jsp) | `teacher1` *(or `teacher2`)* | `12345` |
| **Principal / Dean** | [login.jsp](http://localhost:8085/login.jsp) | `principal` | `54321` |
| **Student Portal** | [student_login.jsp](http://localhost:8085/student_login.jsp) | Roll No: `52` *(Nagaraj Vatagal)*, Div: `A` | *(None required)* |
