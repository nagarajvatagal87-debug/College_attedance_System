<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, java.util.Date, java.util.Calendar, java.text.SimpleDateFormat" %>
<%@ page import="java.util.List, java.util.ArrayList, java.util.Map, java.util.HashMap" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }

    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");
    if (!"principal".equalsIgnoreCase(role)) {
        response.sendRedirect("teacher_home.jsp");
        return;
    }

    // Load logged-in HOD / Super-Admin identity & department
    String hodDisplayName = username;
    String loggedInDept = "Master of Computer Applications";
    boolean isSuperAdmin = false;
    try {
        PreparedStatement psMe = con.prepareStatement("SELECT full_name, department, is_super_admin FROM users WHERE username=?");
        psMe.setString(1, username);
        ResultSet rsMe = psMe.executeQuery();
        if (rsMe.next()) {
            if (rsMe.getString("full_name") != null) hodDisplayName = rsMe.getString("full_name");
            if (rsMe.getString("department") != null) loggedInDept = rsMe.getString("department");
            isSuperAdmin = rsMe.getInt("is_super_admin") == 1;
        }
        rsMe.close();
        psMe.close();
    } catch (Exception e) {}

    String successMsg = "";
    String errorMsg = "";
    if ("1".equals(request.getParameter("welcome"))) {
        successMsg = "Welcome, " + hodDisplayName + "! Department '" + loggedInDept + "' created. You can now add your faculty, courses, and students.";
    }

    // Handle HOD / Principal Administrative POST Actions
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        request.setCharacterEncoding("UTF-8");
        String action = request.getParameter("action");
        try {
            if ("save_college".equals(action) && isSuperAdmin) {
                String instName = request.getParameter("institution_name") != null ? request.getParameter("institution_name").trim() : "College Attendance ERP";
                String admName = request.getParameter("admin_name") != null ? request.getParameter("admin_name").trim() : "Head of Department";
                String admRole = request.getParameter("admin_role") != null ? request.getParameter("admin_role").trim() : "HOD & Principal";
                String minPct = request.getParameter("min_attendance_pct") != null ? request.getParameter("min_attendance_pct").trim() : "75";
                PreparedStatement psUpd = con.prepareStatement("INSERT INTO college_settings (setting_key, setting_value) VALUES (?, ?) ON DUPLICATE KEY UPDATE setting_value=VALUES(setting_value)");
                psUpd.setString(1, "institution_name"); psUpd.setString(2, instName); psUpd.executeUpdate();
                psUpd.setString(1, "admin_name"); psUpd.setString(2, admName); psUpd.executeUpdate();
                psUpd.setString(1, "admin_role"); psUpd.setString(2, admRole); psUpd.executeUpdate();
                psUpd.setString(1, "min_attendance_pct"); psUpd.setString(2, minPct); psUpd.executeUpdate();
                psUpd.close();
                successMsg = "College & Attendance Threshold settings updated successfully!";

            } else if ("toggle_faculty_active".equals(action)) {
                int fid = Integer.parseInt(request.getParameter("faculty_id"));
                PreparedStatement psT = isSuperAdmin
                    ? con.prepareStatement("UPDATE users SET is_active = 1 - COALESCE(is_active, 1) WHERE id=? AND role='teacher'")
                    : con.prepareStatement("UPDATE users SET is_active = 1 - COALESCE(is_active, 1) WHERE id=? AND role='teacher' AND department=?");
                psT.setInt(1, fid);
                if (!isSuperAdmin) psT.setString(2, loggedInDept);
                int chg = psT.executeUpdate();
                psT.close();
                if (chg > 0) successMsg = "Faculty account activation status updated.";
                else errorMsg = "Unable to update faculty status (check department permission).";

            } else if ("add_dept".equals(action) && isSuperAdmin) {
                String dCode = request.getParameter("dept_code").trim().toUpperCase();
                String dName = request.getParameter("dept_name").trim();
                String hodName = request.getParameter("hod_name") != null ? request.getParameter("hod_name").trim() : "";
                String hodUser = request.getParameter("hod_username") != null ? request.getParameter("hod_username").trim().toLowerCase() : "";
                String hodPass = request.getParameter("hod_password") != null ? request.getParameter("hod_password").trim() : "";
                String hodEmail = request.getParameter("hod_email") != null ? request.getParameter("hod_email").trim() : "";

                PreparedStatement psD = con.prepareStatement("INSERT INTO departments (dept_code, dept_name, hod_name) VALUES (?, ?, ?)");
                psD.setString(1, dCode);
                psD.setString(2, dName);
                psD.setString(3, hodName.isEmpty() ? null : hodName);
                psD.executeUpdate();
                psD.close();

                if (!hodUser.isEmpty() && !hodPass.isEmpty()) {
                    PreparedStatement psHU = con.prepareStatement("INSERT INTO users (username, password, role, full_name, department, email, is_super_admin) VALUES (?, ?, 'principal', ?, ?, ?, 0)");
                    psHU.setString(1, hodUser);
                    psHU.setString(2, hodPass);
                    psHU.setString(3, hodName.isEmpty() ? ("HOD " + dCode) : hodName);
                    psHU.setString(4, dName);
                    psHU.setString(5, hodEmail.isEmpty() ? null : hodEmail);
                    psHU.executeUpdate();
                    psHU.close();
                    successMsg = "Department '" + dName + " (" + dCode + ")' and HOD account '" + hodUser + "' created!";
                } else {
                    successMsg = "Department '" + dName + " (" + dCode + ")' added successfully!";
                }

            } else if ("delete_dept".equals(action) && isSuperAdmin) {
                int did = Integer.parseInt(request.getParameter("dept_id"));
                PreparedStatement psDelD = con.prepareStatement("DELETE FROM departments WHERE id=?");
                psDelD.setInt(1, did);
                psDelD.executeUpdate();
                psDelD.close();
                successMsg = "Department removed from directory.";

            } else if ("add_faculty".equals(action)) {
                String fFull = request.getParameter("full_name").trim();
                String fUser = request.getParameter("username").trim().toLowerCase();
                String fPass = request.getParameter("password").trim();
                String fEmail = request.getParameter("email") != null ? request.getParameter("email").trim() : "";
                String fDept = isSuperAdmin && request.getParameter("department") != null ? request.getParameter("department").trim() : loggedInDept;
                String initCourse = request.getParameter("initial_course") != null ? request.getParameter("initial_course").trim() : "";

                PreparedStatement psChk = con.prepareStatement("SELECT id FROM users WHERE username=?");
                psChk.setString(1, fUser);
                ResultSet rsChk = psChk.executeQuery();
                if (rsChk.next()) {
                    errorMsg = "Username '" + fUser + "' already exists. Choose a different username.";
                } else {
                    PreparedStatement psIns = con.prepareStatement("INSERT INTO users (username, password, role, full_name, department, email, is_super_admin) VALUES (?, ?, 'teacher', ?, ?, ?, 0)");
                    psIns.setString(1, fUser);
                    psIns.setString(2, fPass);
                    psIns.setString(3, fFull);
                    psIns.setString(4, fDept);
                    psIns.setString(5, fEmail.isEmpty() ? null : fEmail);
                    psIns.executeUpdate();
                    psIns.close();

                    if (!initCourse.isEmpty()) {
                        PreparedStatement psSub = con.prepareStatement(
                            "INSERT INTO subjects (subject_name, faculty_name, faculty_username, department) VALUES (?, ?, ?, ?) " +
                            "ON DUPLICATE KEY UPDATE faculty_name=VALUES(faculty_name), faculty_username=VALUES(faculty_username), department=VALUES(department)");
                        psSub.setString(1, initCourse);
                        psSub.setString(2, fFull);
                        psSub.setString(3, fUser);
                        psSub.setString(4, fDept);
                        psSub.executeUpdate();
                        psSub.close();
                    }
                    successMsg = "Faculty '" + fFull + "' (" + fUser + ") added to " + fDept + (!initCourse.isEmpty() ? " and assigned course '" + initCourse + "'" : "") + "!";
                }
                rsChk.close();
                psChk.close();

            } else if ("edit_faculty".equals(action)) {
                int fid = Integer.parseInt(request.getParameter("faculty_id"));
                String fFull = request.getParameter("full_name").trim();
                String fEmail = request.getParameter("email") != null ? request.getParameter("email").trim() : "";
                String fDept = isSuperAdmin && request.getParameter("department") != null ? request.getParameter("department").trim() : loggedInDept;
                String newPass = request.getParameter("password") != null ? request.getParameter("password").trim() : "";
                String oldUser = "";
                String existingDept = "";
                PreparedStatement psFind = con.prepareStatement("SELECT username, department FROM users WHERE id=?");
                psFind.setInt(1, fid);
                ResultSet rsFind = psFind.executeQuery();
                if (rsFind.next()) {
                    oldUser = rsFind.getString("username");
                    existingDept = rsFind.getString("department") != null ? rsFind.getString("department") : "";
                }
                rsFind.close();
                psFind.close();

                if (!isSuperAdmin && !loggedInDept.equalsIgnoreCase(existingDept)) {
                    errorMsg = "Access Denied: Cannot edit faculty from another department.";
                } else {
                    if (!newPass.isEmpty()) {
                        PreparedStatement psUpd = con.prepareStatement("UPDATE users SET full_name=?, email=?, department=?, password=? WHERE id=?");
                        psUpd.setString(1, fFull);
                        psUpd.setString(2, fEmail.isEmpty() ? null : fEmail);
                        psUpd.setString(3, fDept);
                        psUpd.setString(4, newPass);
                        psUpd.setInt(5, fid);
                        psUpd.executeUpdate();
                        psUpd.close();
                    } else {
                        PreparedStatement psUpd = con.prepareStatement("UPDATE users SET full_name=?, email=?, department=? WHERE id=?");
                        psUpd.setString(1, fFull);
                        psUpd.setString(2, fEmail.isEmpty() ? null : fEmail);
                        psUpd.setString(3, fDept);
                        psUpd.setInt(4, fid);
                        psUpd.executeUpdate();
                        psUpd.close();
                    }

                    if (!oldUser.isEmpty()) {
                        PreparedStatement psSyncSub = con.prepareStatement("UPDATE subjects SET faculty_name=? WHERE faculty_username=?");
                        psSyncSub.setString(1, fFull);
                        psSyncSub.setString(2, oldUser);
                        psSyncSub.executeUpdate();
                        psSyncSub.close();
                    }
                    successMsg = "Faculty profile for '" + fFull + "' updated successfully!";
                }

            } else if ("delete_faculty".equals(action)) {
                int fid = Integer.parseInt(request.getParameter("faculty_id"));
                String fUser = "";
                String existingDept = "";
                PreparedStatement psFind = con.prepareStatement("SELECT username, department FROM users WHERE id=? AND role='teacher'");
                psFind.setInt(1, fid);
                ResultSet rsFind = psFind.executeQuery();
                if (rsFind.next()) {
                    fUser = rsFind.getString("username");
                    existingDept = rsFind.getString("department") != null ? rsFind.getString("department") : "";
                }
                rsFind.close();
                psFind.close();

                if (!isSuperAdmin && !loggedInDept.equalsIgnoreCase(existingDept)) {
                    errorMsg = "Access Denied: Cannot delete faculty from another department.";
                } else if (!fUser.isEmpty()) {
                    PreparedStatement psClr = con.prepareStatement("UPDATE subjects SET faculty_username=NULL, faculty_name='Unassigned' WHERE faculty_username=?");
                    psClr.setString(1, fUser);
                    psClr.executeUpdate();
                    psClr.close();

                    PreparedStatement psDelFA = con.prepareStatement("DELETE FROM faculty_attendance WHERE faculty_id=?");
                    psDelFA.setInt(1, fid);
                    psDelFA.executeUpdate();
                    psDelFA.close();

                    PreparedStatement psDelU = con.prepareStatement("DELETE FROM users WHERE id=? AND role='teacher'");
                    psDelU.setInt(1, fid);
                    psDelU.executeUpdate();
                    psDelU.close();
                    successMsg = "Faculty member removed and courses marked unassigned.";
                }

            } else if ("add_course".equals(action)) {
                String cName = request.getParameter("subject_name").trim();
                String cDept = isSuperAdmin && request.getParameter("department") != null ? request.getParameter("department").trim() : loggedInDept;
                String cFacUser = request.getParameter("faculty_username") != null ? request.getParameter("faculty_username").trim() : "";
                String cFacName = "Unassigned";

                if (!cFacUser.isEmpty()) {
                    PreparedStatement psFN = con.prepareStatement("SELECT full_name FROM users WHERE username=?");
                    psFN.setString(1, cFacUser);
                    ResultSet rsFN = psFN.executeQuery();
                    if (rsFN.next() && rsFN.getString("full_name") != null) cFacName = rsFN.getString("full_name");
                    rsFN.close();
                    psFN.close();
                }

                PreparedStatement psC = con.prepareStatement("INSERT INTO subjects (subject_name, faculty_name, faculty_username, department) VALUES (?, ?, ?, ?)");
                psC.setString(1, cName);
                psC.setString(2, cFacName);
                psC.setString(3, cFacUser.isEmpty() ? null : cFacUser);
                psC.setString(4, cDept);
                psC.executeUpdate();
                psC.close();
                successMsg = "Course '" + cName + "' added to " + cDept + " and assigned to " + cFacName + "!";

            } else if ("edit_course".equals(action)) {
                int cid = Integer.parseInt(request.getParameter("course_id"));
                String cName = request.getParameter("subject_name").trim();
                String cDept = isSuperAdmin && request.getParameter("department") != null ? request.getParameter("department").trim() : loggedInDept;
                String cFacUser = request.getParameter("faculty_username") != null ? request.getParameter("faculty_username").trim() : "";
                String cFacName = "Unassigned";

                if (!cFacUser.isEmpty()) {
                    PreparedStatement psFN = con.prepareStatement("SELECT full_name FROM users WHERE username=?");
                    psFN.setString(1, cFacUser);
                    ResultSet rsFN = psFN.executeQuery();
                    if (rsFN.next() && rsFN.getString("full_name") != null) cFacName = rsFN.getString("full_name");
                    rsFN.close();
                    psFN.close();
                }

                String oldSubName = "";
                String oldCourseDept = "";
                PreparedStatement psOld = con.prepareStatement("SELECT subject_name, department FROM subjects WHERE id=?");
                psOld.setInt(1, cid);
                ResultSet rsOld = psOld.executeQuery();
                if (rsOld.next()) {
                    oldSubName = rsOld.getString("subject_name");
                    oldCourseDept = rsOld.getString("department") != null ? rsOld.getString("department") : "";
                }
                rsOld.close();
                psOld.close();

                if (!isSuperAdmin && !loggedInDept.equalsIgnoreCase(oldCourseDept)) {
                    errorMsg = "Access Denied: Cannot edit courses from another department.";
                } else {
                    PreparedStatement psUpdC = con.prepareStatement("UPDATE subjects SET subject_name=?, faculty_name=?, faculty_username=?, department=? WHERE id=?");
                    psUpdC.setString(1, cName);
                    psUpdC.setString(2, cFacName);
                    psUpdC.setString(3, cFacUser.isEmpty() ? null : cFacUser);
                    psUpdC.setString(4, cDept);
                    psUpdC.setInt(5, cid);
                    psUpdC.executeUpdate();
                    psUpdC.close();

                    if (!oldSubName.isEmpty() && !oldSubName.equals(cName)) {
                        PreparedStatement psSyncA = con.prepareStatement("UPDATE attendance SET subject=? WHERE subject=?");
                        psSyncA.setString(1, cName);
                        psSyncA.setString(2, oldSubName);
                        psSyncA.executeUpdate();
                        psSyncA.close();
                    }
                    successMsg = "Course '" + cName + "' updated and assigned to " + cFacName + "!";
                }

            } else if ("delete_course".equals(action)) {
                int cid = Integer.parseInt(request.getParameter("course_id"));
                PreparedStatement psDelC = isSuperAdmin
                    ? con.prepareStatement("DELETE FROM subjects WHERE id=?")
                    : con.prepareStatement("DELETE FROM subjects WHERE id=? AND department=?");
                psDelC.setInt(1, cid);
                if (!isSuperAdmin) psDelC.setString(2, loggedInDept);
                psDelC.executeUpdate();
                psDelC.close();
                successMsg = "Course removed from curriculum.";
            }
        } catch (Exception ex) {
            errorMsg = "Action failed: " + ex.getMessage();
        }
    }

    // Load college settings dynamically
    String institutionName = "College Attendance ERP";
    String adminFullName = hodDisplayName;
    String deptName = loggedInDept;
    String adminRole = isSuperAdmin ? "Dean & Principal" : ("HOD • " + loggedInDept);
    double minAttendancePct = 75.0;

    String today;
    String selectedDateParam = request.getParameter("date");
    SimpleDateFormat sdf = new SimpleDateFormat("yyyy-MM-dd");
    sdf.setLenient(false);
    try {
        if (selectedDateParam != null && !selectedDateParam.isEmpty()) {
            sdf.parse(selectedDateParam);
            today = selectedDateParam;
        } else {
            today = sdf.format(new Date());
        }
    } catch (Exception e) {
        today = sdf.format(new Date());
    }

    String selectedDept = request.getParameter("dept_filter");
    if (!isSuperAdmin) {
        selectedDept = loggedInDept;
    } else if (selectedDept == null || selectedDept.trim().isEmpty()) {
        selectedDept = "ALL";
    }

    List<Map<String, String>> deptObjects = new ArrayList<>();
    List<String> deptsList = new ArrayList<>();
    List<Map<String, String>> facultyRoster = new ArrayList<>();
    int totalStudents = 0, totalFaculty = 0, totalSubjects = 0, totalDepartments = 0;
    int faceRegisteredCount = 0, aiSessionsTotal = 0, aiRecognitionAttempts = 0, aiRecognitionFailures = 0;

    try {
        if (con != null) {
            Statement st = con.createStatement();
            ResultSet rsSet = st.executeQuery("SELECT setting_key, setting_value FROM college_settings");
            while (rsSet.next()) {
                String k = rsSet.getString("setting_key");
                String v = rsSet.getString("setting_value");
                if (v == null) continue;
                if ("institution_name".equals(k)) institutionName = v;
                if ("min_attendance_pct".equals(k)) { try { minAttendancePct = Double.parseDouble(v.trim()); } catch (Exception ignored) {} }
                if (isSuperAdmin && "admin_name".equals(k)) adminFullName = v;
                if (isSuperAdmin && "department_name".equals(k)) deptName = v;
                if (isSuperAdmin && "admin_role".equals(k)) adminRole = v;
            }
            rsSet.close();

            ResultSet rsDept = st.executeQuery("SELECT id, dept_code, dept_name, hod_name FROM departments ORDER BY dept_name");
            while (rsDept.next()) {
                Map<String, String> dm = new HashMap<>();
                dm.put("id", String.valueOf(rsDept.getInt("id")));
                dm.put("code", rsDept.getString("dept_code"));
                dm.put("name", rsDept.getString("dept_name"));
                dm.put("hod", rsDept.getString("hod_name") != null ? rsDept.getString("hod_name") : "");
                deptObjects.add(dm);
                if (!deptsList.contains(rsDept.getString("dept_name"))) deptsList.add(rsDept.getString("dept_name"));
            }
            rsDept.close();
            totalDepartments = deptObjects.size();

            PreparedStatement psStuCnt = "ALL".equalsIgnoreCase(selectedDept)
                ? con.prepareStatement("SELECT COUNT(*) FROM students")
                : con.prepareStatement("SELECT COUNT(*) FROM students WHERE department=?");
            if (!"ALL".equalsIgnoreCase(selectedDept)) psStuCnt.setString(1, selectedDept);
            ResultSet rs1 = psStuCnt.executeQuery();
            if (rs1.next()) totalStudents = rs1.getInt(1);
            rs1.close(); psStuCnt.close();

            PreparedStatement psFacCnt = "ALL".equalsIgnoreCase(selectedDept)
                ? con.prepareStatement("SELECT COUNT(*) FROM users WHERE role='teacher'")
                : con.prepareStatement("SELECT COUNT(*) FROM users WHERE role='teacher' AND department=?");
            if (!"ALL".equalsIgnoreCase(selectedDept)) psFacCnt.setString(1, selectedDept);
            ResultSet rs2 = psFacCnt.executeQuery();
            if (rs2.next()) totalFaculty = rs2.getInt(1);
            rs2.close(); psFacCnt.close();

            PreparedStatement psSubCnt = "ALL".equalsIgnoreCase(selectedDept)
                ? con.prepareStatement("SELECT COUNT(*) FROM subjects")
                : con.prepareStatement("SELECT COUNT(*) FROM subjects WHERE department=?");
            if (!"ALL".equalsIgnoreCase(selectedDept)) psSubCnt.setString(1, selectedDept);
            ResultSet rs3 = psSubCnt.executeQuery();
            if (rs3.next()) totalSubjects = rs3.getInt(1);
            rs3.close(); psSubCnt.close();

            PreparedStatement psFaceCnt = "ALL".equalsIgnoreCase(selectedDept)
                ? con.prepareStatement("SELECT COUNT(*) FROM student_face_data f JOIN students s ON f.student_id=s.id WHERE f.is_active=1")
                : con.prepareStatement("SELECT COUNT(*) FROM student_face_data f JOIN students s ON f.student_id=s.id WHERE f.is_active=1 AND s.department=?");
            if (!"ALL".equalsIgnoreCase(selectedDept)) psFaceCnt.setString(1, selectedDept);
            ResultSet rsFaceCnt = psFaceCnt.executeQuery();
            if (rsFaceCnt.next()) faceRegisteredCount = rsFaceCnt.getInt(1);
            rsFaceCnt.close(); psFaceCnt.close();

            PreparedStatement psAiSess = "ALL".equalsIgnoreCase(selectedDept)
                ? con.prepareStatement("SELECT COUNT(*) AS sc, COALESCE(SUM(recognition_attempts),0) AS att, COALESCE(SUM(recognition_failures),0) AS fail FROM attendance_sessions")
                : con.prepareStatement("SELECT COUNT(*) AS sc, COALESCE(SUM(recognition_attempts),0) AS att, COALESCE(SUM(recognition_failures),0) AS fail FROM attendance_sessions WHERE department=?");
            if (!"ALL".equalsIgnoreCase(selectedDept)) psAiSess.setString(1, selectedDept);
            ResultSet rsAiSess = psAiSess.executeQuery();
            if (rsAiSess.next()) {
                aiSessionsTotal = rsAiSess.getInt("sc");
                aiRecognitionAttempts = rsAiSess.getInt("att");
                aiRecognitionFailures = rsAiSess.getInt("fail");
            }
            rsAiSess.close(); psAiSess.close();

            PreparedStatement psAllFac = isSuperAdmin
                ? con.prepareStatement("SELECT id, username, full_name, department, email FROM users WHERE role='teacher' ORDER BY full_name")
                : con.prepareStatement("SELECT id, username, full_name, department, email FROM users WHERE role='teacher' AND department=? ORDER BY full_name");
            if (!isSuperAdmin) psAllFac.setString(1, loggedInDept);
            ResultSet rsAllFac = psAllFac.executeQuery();
            while (rsAllFac.next()) {
                Map<String, String> fm = new HashMap<>();
                fm.put("id", String.valueOf(rsAllFac.getInt("id")));
                fm.put("username", rsAllFac.getString("username"));
                fm.put("full_name", rsAllFac.getString("full_name") != null ? rsAllFac.getString("full_name") : rsAllFac.getString("username"));
                fm.put("department", rsAllFac.getString("department") != null ? rsAllFac.getString("department") : "General");
                fm.put("email", rsAllFac.getString("email") != null ? rsAllFac.getString("email") : "");
                facultyRoster.add(fm);
            }
            rsAllFac.close();
            psAllFac.close();
            st.close();
        }
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - <%= adminFullName %> - Executive Control Center</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
    <style>
        .chart-box { position: relative; height: 260px; width: 100%; }
    </style>
</head>
<body>

    <header class="navbar">
        <a href="principal_panel.jsp" class="nav-brand">
            <div class="nav-logo" style="background:#f5f3ff; color:#7c3aed; border-color:#ddd6fe;">
                <i class="fa-solid fa-building-columns"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span><%= institutionName %></span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="principal_panel.jsp" class="nav-link active"><i class="fa-solid fa-chart-pie"></i> Overview</a></li>
                <li><a href="faculty_attendance.jsp" class="nav-link"><i class="fa-solid fa-user-check"></i> Faculty Attendance</a></li>
                <li><a href="face_registration.jsp" class="nav-link"><i class="fa-solid fa-id-card-clip"></i> Face Registry</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-users"></i> Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-file-invoice"></i> Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge" style="background:#f5f3ff; color:#6d28d9; border-color:#ddd6fe;">
                <div class="user-avatar" style="background:#7c3aed;"><i class="fa-solid fa-crown" style="font-size:0.7rem;"></i></div>
                <span><%= adminFullName %></span>
            </div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">

        <!-- Executive Profile Card -->
        <div class="profile-card purple">
            <div class="profile-card-inner">
                <div class="profile-main-info">
                    <div class="profile-avatar-large purple">
                        <i class="fa-solid fa-user-shield"></i>
                    </div>
                    <div class="profile-name-block">
                        <h1>
                            <%= adminFullName %>
                            <span class="badge" style="background:#ffffff; color:#7c3aed; border-color:#ddd6fe; font-size:0.75rem;"><i class="fa-solid fa-shield-halved"></i> <%= adminRole %></span>
                        </h1>
                        <div class="profile-meta-chips">
                            <span class="meta-chip">
                                <i class="fa-solid fa-university" style="color:#7c3aed;"></i> Institution: <strong><%= institutionName %></strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-solid fa-building-columns" style="color:#7c3aed;"></i> Departments: <strong><%= totalDepartments %></strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-regular fa-clock" style="color:#7c3aed;"></i> Date: <strong><%= today %></strong>
                            </span>
                        </div>
                    </div>
                </div>

                <div class="profile-card-actions" style="display:flex; gap:0.55rem; flex-wrap:wrap;">
                    <button type="button" class="btn btn-primary" onclick="openModal('addFacultyModal')">
                        <i class="fa-solid fa-user-plus"></i> Add Faculty
                    </button>
                    <button type="button" class="btn btn-outline" onclick="openModal('addCourseModal')">
                        <i class="fa-solid fa-book-medical"></i> Add Course
                    </button>
                    <% if (isSuperAdmin) { %>
                        <button type="button" class="btn btn-outline" onclick="openModal('deptModal')">
                            <i class="fa-solid fa-building-columns"></i> Departments
                        </button>
                        <button type="button" class="btn btn-outline" onclick="openModal('collegeModal')">
                            <i class="fa-solid fa-gear"></i> College Settings
                        </button>
                    <% } %>
                    <a href="faculty_attendance.jsp" class="btn btn-outline">
                        <i class="fa-solid fa-user-check"></i> Faculty Attendance
                    </a>
                </div>
            </div>
        </div>

        <% if (!successMsg.isEmpty()) { %>
            <div style="background:#ecfdf5; border:1.5px solid #a7f3d0; color:#065f46; padding:0.9rem 1.25rem; border-radius:10px; margin-bottom:1.25rem; font-weight:700; display:flex; align-items:center; gap:0.6rem;">
                <i class="fa-solid fa-circle-check" style="font-size:1.15rem;"></i>
                <span><%= successMsg %></span>
            </div>
        <% } %>
        <% if (!errorMsg.isEmpty()) { %>
            <div style="background:#fff1f2; border:1.5px solid #fecdd3; color:#be123c; padding:0.9rem 1.25rem; border-radius:10px; margin-bottom:1.25rem; font-weight:700; display:flex; align-items:center; gap:0.6rem;">
                <i class="fa-solid fa-triangle-exclamation" style="font-size:1.15rem;"></i>
                <span><%= errorMsg %></span>
            </div>
        <% } %>

        <!-- Date & Department Filter Card -->
        <div class="card card-light-blue" style="padding:1.15rem 1.5rem; margin-bottom:1.5rem;">
            <form method="get" action="principal_panel.jsp" style="display:flex; align-items:center; justify-content:space-between; flex-wrap:wrap; gap:1rem;">
                <div style="display:flex; align-items:center; gap:0.85rem; flex-wrap:wrap;">
                    <label for="date" style="font-weight:700; color:#1e3a8a; font-size:0.9rem;">
                        <i class="fa-solid fa-calendar-day" style="color:var(--primary);"></i> Date:
                    </label>
                    <input type="date" id="date" name="date" class="form-control" style="width:170px; background:#fff;" value="<%= today %>">

                    <label for="dept_filter" style="font-weight:700; color:#1e3a8a; font-size:0.9rem;">
                        <i class="fa-solid fa-building-columns" style="color:var(--primary);"></i> Department:
                    </label>
                    <% if (isSuperAdmin) { %>
                        <select id="dept_filter" name="dept_filter" class="form-control" style="min-width:210px; width:auto; background:#fff; font-weight:600;">
                            <option value="ALL" <%= "ALL".equalsIgnoreCase(selectedDept) ? "selected" : "" %>>All College Departments</option>
                            <% for (String dp : deptsList) { %>
                                <option value="<%= dp %>" <%= dp.equalsIgnoreCase(selectedDept) ? "selected" : "" %>><%= dp %></option>
                            <% } %>
                        </select>
                    <% } else { %>
                        <input type="text" class="form-control" style="min-width:230px; width:auto; background:#f8fafc; font-weight:700; color:#1e3a8a;" value="<%= loggedInDept %>" readonly>
                    <% } %>

                    <button type="submit" class="btn btn-primary btn-sm">
                        <i class="fa-solid fa-magnifying-glass"></i> Filter View
                    </button>
                </div>

                <a href="teacher_report.jsp?rdate=<%= today %>&dept_filter=<%= java.net.URLEncoder.encode(selectedDept, "UTF-8") %>" class="btn btn-outline btn-sm" style="background:#fff;">
                    <i class="fa-solid fa-chart-line"></i> Open Full Reports
                </a>
            </form>
        </div>

        <!-- KPI Executive Cards -->
        <div class="stats-grid">
            <div class="stat-card stat-blue">
                <div class="stat-icon blue"><i class="fa-solid fa-graduation-cap"></i></div>
                <div class="stat-info">
                    <h3><%= totalStudents %></h3>
                    <p>Enrolled Students</p>
                </div>
            </div>
            <div class="stat-card stat-purple">
                <div class="stat-icon purple"><i class="fa-solid fa-chalkboard-user"></i></div>
                <div class="stat-info">
                    <h3><%= totalFaculty %></h3>
                    <p>Active Faculty</p>
                </div>
            </div>
            <div class="stat-card stat-amber">
                <div class="stat-icon amber"><i class="fa-solid fa-book"></i></div>
                <div class="stat-info">
                    <h3><%= totalSubjects %></h3>
                    <p>Curriculum Courses</p>
                </div>
            </div>
            <div class="stat-card stat-green">
                <div class="stat-icon green"><i class="fa-solid fa-building-columns"></i></div>
                <div class="stat-info">
                    <h3><%= totalDepartments %></h3>
                    <p>College Departments</p>
                </div>
            </div>
        </div>

        <!-- AI Biometric Face Recognition Readiness & Session Telemetry -->
        <div class="card" style="margin-bottom:1.5rem; border:1.5px solid #bfdbfe; background:#f8fafc;">
            <div class="card-header" style="background:#eff6ff; border-bottom:1px solid #bfdbfe; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.5rem;">
                <h2 style="margin:0; color:#1e3a8a;"><i class="fa-solid fa-robot" style="color:var(--primary);"></i> AI Biometric Face Recognition Telemetry</h2>
                <a href="face_registration.jsp?dept=<%= java.net.URLEncoder.encode(selectedDept.equals("ALL") ? loggedInDept : selectedDept, "UTF-8") %>" class="btn btn-primary btn-sm">
                    <i class="fa-solid fa-id-card-clip"></i> Open Face Registration Registry
                </a>
            </div>
            <div class="card-body" style="padding:1rem 1.5rem; display:grid; grid-template-columns: repeat(auto-fit, minmax(170px, 1fr)); gap:1rem;">
                <div>
                    <div style="font-size:0.75rem; font-weight:700; color:#64748b; text-transform:uppercase;">Faces Registered</div>
                    <div style="font-size:1.35rem; font-weight:800; color:#059669;"><%= faceRegisteredCount %> / <%= totalStudents %></div>
                </div>
                <div>
                    <div style="font-size:0.75rem; font-weight:700; color:#64748b; text-transform:uppercase;">Pending Registration</div>
                    <div style="font-size:1.35rem; font-weight:800; color:#d97706;"><%= Math.max(0, totalStudents - faceRegisteredCount) %></div>
                </div>
                <div>
                    <div style="font-size:0.75rem; font-weight:700; color:#64748b; text-transform:uppercase;">AI Sessions Conducted</div>
                    <div style="font-size:1.35rem; font-weight:800; color:#2563eb;"><%= aiSessionsTotal %></div>
                </div>
                <div>
                    <div style="font-size:0.75rem; font-weight:700; color:#64748b; text-transform:uppercase;">Scan Attempts / Rejects</div>
                    <div style="font-size:1.35rem; font-weight:800; color:#475569;"><%= aiRecognitionAttempts %> <span style="font-size:0.9rem; color:#dc2626;">(<%= aiRecognitionFailures %> fail)</span></div>
                </div>
            </div>
        </div>

        <!-- Monthly Attendance Trend Chart -->
        <div class="card">
            <div class="card-header" style="background:#faf5ff; border-bottom:1px solid #e9d5ff;">
                <h2><i class="fa-solid fa-chart-column" style="color:#7c3aed;"></i> Monthly Daily Student Attendance Trend (%)</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;"><%= "ALL".equalsIgnoreCase(selectedDept) ? "Across All Departments" : selectedDept %></span>
            </div>
            <div class="card-body">
                <%
                    Calendar cal = Calendar.getInstance();
                    int year = cal.get(Calendar.YEAR);
                    int month = cal.get(Calendar.MONTH) + 1;
                    cal.set(Calendar.DAY_OF_MONTH, 1);
                    int daysInMonth = cal.getActualMaximum(Calendar.DAY_OF_MONTH);

                    List<String> daysList = new ArrayList<>();
                    List<Double> presentPercentList = new ArrayList<>();

                    try {
                        for (int d = 1; d <= daysInMonth; d++) {
                            daysList.add("Day " + d);
                            String dayStr = String.format("%04d-%02d-%02d", year, month, d);
                            PreparedStatement psDay = "ALL".equalsIgnoreCase(selectedDept)
                                ? con.prepareStatement("SELECT COUNT(*) AS total, SUM(status='P') AS present FROM attendance WHERE date=?")
                                : con.prepareStatement("SELECT COUNT(*) AS total, SUM(a.status='P') AS present FROM attendance a JOIN students s ON a.student_id=s.id WHERE a.date=? AND s.department=?");
                            psDay.setString(1, dayStr);
                            if (!"ALL".equalsIgnoreCase(selectedDept)) psDay.setString(2, selectedDept);
                            ResultSet rsDay = psDay.executeQuery();

                            int totDay = 0, presDay = 0;
                            if (rsDay.next()) {
                                totDay = rsDay.getInt("total");
                                presDay = rsDay.getInt("present");
                            }
                            rsDay.close();
                            psDay.close();

                            double percent = (totDay > 0) ? (presDay * 100.0 / totDay) : 0.0;
                            presentPercentList.add(Math.round(percent * 10.0) / 10.0);
                        }
                    } catch (Exception e) {}
                %>
                <div class="chart-box">
                    <canvas id="monthlyAttendanceChart"></canvas>
                </div>
                <%
                    StringBuilder sbLabels = new StringBuilder("[");
                    for (int i = 0; i < daysList.size(); i++) {
                        if (i > 0) sbLabels.append(",");
                        sbLabels.append("\"").append(daysList.get(i)).append("\"");
                    }
                    sbLabels.append("]");

                    StringBuilder sbData = new StringBuilder("[");
                    for (int i = 0; i < presentPercentList.size(); i++) {
                        if (i > 0) sbData.append(",");
                        sbData.append(presentPercentList.get(i));
                    }
                    sbData.append("]");
                %>
            </div>
        </div>

        <!-- Faculty Management & Attendance Summary Directory -->
        <div class="card">
            <div class="card-header" style="background:#faf5ff; border-bottom:1px solid #e9d5ff;">
                <h2><i class="fa-solid fa-chalkboard-user" style="color:#7c3aed;"></i> Faculty Directory, Emails & Attendance Summary</h2>
                <button type="button" class="btn btn-primary btn-sm" onclick="openModal('addFacultyModal')">
                    <i class="fa-solid fa-user-plus"></i> Add New Faculty
                </button>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th>Faculty Name</th>
                            <th>Department</th>
                            <th>Notification Email</th>
                            <th>Assigned Course(s)</th>
                            <th>Faculty Attendance %</th>
                            <th style="text-align:right; width:130px;">Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                String facDirSql = "SELECT u.id, u.username, u.full_name, u.department, u.email, COALESCE(u.is_active, 1) AS is_active, " +
                                    "(SELECT GROUP_CONCAT(s.subject_name ORDER BY s.subject_name SEPARATOR ', ') FROM subjects s WHERE s.faculty_username=u.username) AS courses, " +
                                    "(SELECT COUNT(*) FROM faculty_attendance fa WHERE fa.faculty_id=u.id) AS fa_tot, " +
                                    "(SELECT SUM(CASE WHEN fa.status IN ('P','OD') THEN 1 ELSE 0 END) FROM faculty_attendance fa WHERE fa.faculty_id=u.id) AS fa_pres " +
                                    "FROM users u WHERE u.role='teacher' " +
                                    (!"ALL".equalsIgnoreCase(selectedDept) ? "AND u.department=? " : "") +
                                    "ORDER BY u.department, u.full_name";
                                PreparedStatement psFD = con.prepareStatement(facDirSql);
                                if (!"ALL".equalsIgnoreCase(selectedDept)) psFD.setString(1, selectedDept);
                                ResultSet rsFD = psFD.executeQuery();
                                boolean hasFac = false;
                                while (rsFD.next()) {
                                    hasFac = true;
                                    int fid = rsFD.getInt("id");
                                    String fun = rsFD.getString("username");
                                    String ffn = rsFD.getString("full_name") != null ? rsFD.getString("full_name") : fun;
                                    String fdp = rsFD.getString("department") != null ? rsFD.getString("department") : "General";
                                    String fem = rsFD.getString("email") != null ? rsFD.getString("email") : "";
                                    String fcr = rsFD.getString("courses");
                                    boolean fActive = rsFD.getInt("is_active") == 1;
                                    int ftot = rsFD.getInt("fa_tot");
                                    int fpres = rsFD.getInt("fa_pres");
                                    double fpct = ftot > 0 ? (fpres * 100.0 / ftot) : 0.0;
                        %>
                        <tr style="<%= !fActive ? "opacity:0.65; background:#fef2f2;" : "" %>">
                            <td>
                                <strong><%= ffn %></strong>
                                <span class="badge <%= fActive ? "badge-present" : "badge-absent" %>" style="font-size:0.66rem; margin-left:0.35rem;"><%= fActive ? "Active" : "Deactivated" %></span>
                                <div style="font-size:0.75rem; color:var(--text-muted);">Username: <code><%= fun %></code></div>
                            </td>
                            <td><%= fdp %></td>
                            <td>
                                <% if (!fem.isEmpty()) { %>
                                    <span style="font-size:0.84rem; color:#1e293b;"><i class="fa-solid fa-envelope" style="color:#2563eb;"></i> <%= fem %></span>
                                <% } else { %>
                                    <span style="color:#d97706; font-size:0.8rem; font-style:italic;"><i class="fa-solid fa-triangle-exclamation"></i> Email not set</span>
                                <% } %>
                            </td>
                            <td>
                                <% if (fcr != null && !fcr.isEmpty()) { %>
                                    <span class="badge badge-info" style="white-space:normal; text-align:left;"><%= fcr %></span>
                                <% } else { %>
                                    <span style="color:#94a3b8; font-size:0.8rem; font-style:italic;">No course assigned</span>
                                <% } %>
                            </td>
                            <td>
                                <% if (ftot > 0) { %>
                                    <strong style="color:<%= fpct >= 75.0 ? "var(--success)" : "var(--danger)" %>;"><%= String.format("%.1f", fpct) %>%</strong>
                                    <span style="font-size:0.75rem; color:var(--text-muted);">(<%= fpres %>/<%= ftot %>)</span>
                                <% } else { %>
                                    <span style="color:var(--text-muted); font-size:0.82rem;">No records yet</span>
                                <% } %>
                            </td>
                            <td style="text-align:right; white-space:nowrap;">
                                <form method="post" style="display:inline;">
                                    <input type="hidden" name="action" value="toggle_faculty_active">
                                    <input type="hidden" name="faculty_id" value="<%= fid %>">
                                    <button type="submit" class="btn btn-outline btn-sm" style="color:<%= fActive ? "#d97706" : "#059669" %>;" title="<%= fActive ? "Deactivate Login" : "Reactivate Login" %>">
                                        <i class="fa-solid <%= fActive ? "fa-user-lock" : "fa-user-check" %>"></i>
                                    </button>
                                </form>
                                <button type="button" class="btn btn-outline btn-sm"
                                    onclick="openEditFacultyModal(<%= fid %>, '<%= ffn.replace("'", "\\'") %>', '<%= fem.replace("'", "\\'") %>', '<%= fdp.replace("'", "\\'") %>')" title="Edit Faculty">
                                    <i class="fa-solid fa-pen-to-square"></i>
                                </button>
                                <form method="post" style="display:inline;" onsubmit="return confirm('Delete faculty <%= ffn.replace("'", "\\'") %>?');">
                                    <input type="hidden" name="action" value="delete_faculty">
                                    <input type="hidden" name="faculty_id" value="<%= fid %>">
                                    <button type="submit" class="btn btn-outline btn-sm" style="color:var(--danger); border-color:#fca5a5;" title="Delete Faculty">
                                        <i class="fa-solid fa-trash-can"></i>
                                    </button>
                                </form>
                            </td>
                        </tr>
                        <%
                                }
                                rsFD.close();
                                psFD.close();
                                if (!hasFac) {
                        %>
                        <tr><td colspan="6" style="text-align:center; padding:1.5rem; color:var(--text-muted);">No faculty registered in this department yet.</td></tr>
                        <% } } catch (Exception e) {} %>
                    </tbody>
                </table>
            </div>
        </div>

        <!-- Course / Subject Allocation & Today's Attendance Card -->
        <div class="card card-light-blue">
            <div class="card-header">
                <h2><i class="fa-solid fa-book" style="color:var(--primary);"></i> Course Allocation & Attendance Overview (<%= today %>)</h2>
                <button type="button" class="btn btn-primary btn-sm" onclick="openModal('addCourseModal')">
                    <i class="fa-solid fa-plus"></i> Add Course
                </button>
            </div>
            <div class="table-responsive">
                <table class="custom-table" style="background:#ffffff;">
                    <thead>
                        <tr>
                            <th>Course / Subject</th>
                            <th>Department</th>
                            <th>Assigned Faculty</th>
                            <th>Total Students</th>
                            <th>Attendance on <%= today %> (Present / Absent)</th>
                            <th style="text-align:right; width:170px;">Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                String subSql = "SELECT id, subject_name, faculty_name, faculty_username, department FROM subjects "
                                              + (!"ALL".equalsIgnoreCase(selectedDept) ? "WHERE department=? " : "")
                                              + "ORDER BY department, subject_name";
                                PreparedStatement subPS = con.prepareStatement(subSql);
                                if (!"ALL".equalsIgnoreCase(selectedDept)) subPS.setString(1, selectedDept);
                                ResultSet subRS = subPS.executeQuery();
                                boolean hasSubs = false;
                                while (subRS.next()) {
                                    hasSubs = true;
                                    int cid = subRS.getInt("id");
                                    String sub = subRS.getString("subject_name");
                                    String fName = subRS.getString("faculty_name");
                                    String fUser = subRS.getString("faculty_username") != null ? subRS.getString("faculty_username") : "";
                                    String cDept = subRS.getString("department") != null ? subRS.getString("department") : "General";

                                    int deptEnrolled = 0;
                                    try (PreparedStatement psEnr = con.prepareStatement("SELECT COUNT(*) FROM students WHERE department=?")) {
                                        psEnr.setString(1, cDept);
                                        try (ResultSet rsEnr = psEnr.executeQuery()) {
                                            if (rsEnr.next()) deptEnrolled = rsEnr.getInt(1);
                                        }
                                    }

                                    PreparedStatement curPS = con.prepareStatement(
                                        "SELECT COUNT(*) AS total, SUM(CASE WHEN status='P' THEN 1 ELSE 0 END) AS present, SUM(CASE WHEN status='A' THEN 1 ELSE 0 END) AS absent FROM attendance WHERE date=? AND subject=?");
                                    curPS.setString(1, today);
                                    curPS.setString(2, sub);
                                    ResultSet curRS = curPS.executeQuery();
                                    int tot = 0, pres = 0, abs = 0;
                                    if (curRS.next()) { tot = curRS.getInt("total"); pres = curRS.getInt("present"); abs = curRS.getInt("absent"); }
                                    curRS.close(); curPS.close();
                                    double pct = (tot > 0) ? (pres * 100.0 / tot) : 0.0;

                                    List<String> dayAbsentees = new ArrayList<>();
                                    if (abs > 0) {
                                        try (PreparedStatement psAbNames = con.prepareStatement(
                                                "SELECT s.roll_no, s.name, s.division FROM attendance a JOIN students s ON a.student_id=s.id WHERE a.date=? AND a.subject=? AND a.status='A' ORDER BY s.division, s.roll_no")) {
                                            psAbNames.setString(1, today);
                                            psAbNames.setString(2, sub);
                                            try (ResultSet rsAbN = psAbNames.executeQuery()) {
                                                while (rsAbN.next()) {
                                                    dayAbsentees.add("#" + rsAbN.getInt("roll_no") + " " + rsAbN.getString("name") + " (Div " + rsAbN.getString("division") + ")");
                                                }
                                            }
                                        }
                                    }
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td><%= cDept %></td>
                            <td>
                                <span class="badge" style="background:#eff6ff; color:#1e40af; border:1px solid #bfdbfe;">
                                    <i class="fa-solid fa-user-tie"></i> <%= fName != null ? fName : "Unassigned" %>
                                    <%= !fUser.isEmpty() ? " (" + fUser + ")" : "" %>
                                </span>
                            </td>
                            <td>
                                <span class="badge badge-info" style="font-weight:700;"><%= tot > 0 ? tot : deptEnrolled %> Total</span>
                                <% if (tot > 0 && deptEnrolled != tot) { %>
                                    <div style="font-size:0.72rem; color:#64748b; margin-top:0.2rem;"><%= deptEnrolled %> Enrolled in Dept</div>
                                <% } %>
                            </td>
                            <td>
                                <% if (tot > 0) { %>
                                    <div style="display:flex; align-items:center; gap:0.4rem; flex-wrap:wrap;">
                                        <span class="badge badge-present"><%= pres %> Present</span>
                                        <span class="badge badge-absent"><%= abs %> Absent</span>
                                        <strong style="margin-left:0.2rem; color:<%= pct >= minAttendancePct ? "var(--success)" : "var(--danger)" %>;"><%= String.format("%.1f", pct) %>%</strong>
                                    </div>
                                    <% if (!dayAbsentees.isEmpty()) { %>
                                        <details style="margin-top:0.35rem; font-size:0.76rem; color:#991b1b;">
                                            <summary style="cursor:pointer; font-weight:700;">View <%= abs %> Absent Student(s)</summary>
                                            <div style="margin-top:0.25rem; background:#fff1f2; border:1px solid #fecdd3; border-radius:6px; padding:0.35rem 0.55rem; color:#7f1d1d;">
                                                <%= String.join(", ", dayAbsentees) %>
                                            </div>
                                        </details>
                                    <% } %>
                                <% } else { %>
                                    <span style="color:var(--text-muted); font-size:0.82rem;">Not taken on <%= today %></span>
                                <% } %>
                            </td>
                            <td style="text-align:right; white-space:nowrap;">
                                <a href="teacher_report.jsp?rdate=<%= today %>&subject=<%= java.net.URLEncoder.encode(sub, "UTF-8") %>&showAbsent=1" class="btn btn-outline btn-sm" title="View Report">
                                    <i class="fa-solid fa-chart-line"></i>
                                </a>
                                <button type="button" class="btn btn-outline btn-sm"
                                    onclick="openEditCourseModal(<%= cid %>, '<%= sub.replace("'", "\\'") %>', '<%= cDept.replace("'", "\\'") %>', '<%= fUser.replace("'", "\\'") %>')" title="Edit / Reassign Course">
                                    <i class="fa-solid fa-pen-to-square"></i>
                                </button>
                                <form method="post" style="display:inline;" onsubmit="return confirm('Delete course <%= sub.replace("'", "\\'") %>?');">
                                    <input type="hidden" name="action" value="delete_course">
                                    <input type="hidden" name="course_id" value="<%= cid %>">
                                    <button type="submit" class="btn btn-outline btn-sm" style="color:var(--danger); border-color:#fca5a5;" title="Delete Course">
                                        <i class="fa-solid fa-trash-can"></i>
                                    </button>
                                </form>
                            </td>
                        </tr>
                        <%
                                }
                                subRS.close(); subPS.close();
                                if (!hasSubs) {
                        %>
                        <tr><td colspan="6" style="text-align:center; padding:1.5rem; color:var(--text-muted);">No courses configured yet. Click "Add Course" to create one.</td></tr>
                        <% } } catch (Exception e) {} %>
                    </tbody>
                </table>
            </div>
        </div>

        <!-- Full Student Cumulative Attendance Overview -->
        <div class="card">
            <div class="card-header" style="background:#f0fdf4; border-bottom:1px solid #bbf7d0;">
                <h2><i class="fa-solid fa-user-graduate" style="color:var(--success);"></i> Full Student Cumulative Attendance Summary</h2>
                <a href="manage_students.jsp" class="btn btn-outline btn-sm">Manage Student Roster</a>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th>Roll</th>
                            <th>Student Name</th>
                            <th>Department & Division</th>
                            <th>Lectures Attended</th>
                            <th>Overall %</th>
                            <th style="text-align:right;"><%= String.format("%.0f", minAttendancePct) %>% Eligibility</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                String stuSumSql = "SELECT s.roll_no, s.name, s.division, s.department, " +
                                    "COUNT(a.id) AS tot, SUM(CASE WHEN a.status='P' THEN 1 ELSE 0 END) AS pres " +
                                    "FROM students s LEFT JOIN attendance a ON s.id=a.student_id " +
                                    (!"ALL".equalsIgnoreCase(selectedDept) ? "WHERE s.department=? " : "") +
                                    "GROUP BY s.id, s.roll_no, s.name, s.division, s.department " +
                                    "ORDER BY s.department, s.division, s.roll_no";
                                PreparedStatement psSS = con.prepareStatement(stuSumSql);
                                if (!"ALL".equalsIgnoreCase(selectedDept)) psSS.setString(1, selectedDept);
                                ResultSet rsSS = psSS.executeQuery();
                                boolean hasSS = false;
                                while (rsSS.next()) {
                                    hasSS = true;
                                    int stot = rsSS.getInt("tot");
                                    int spres = rsSS.getInt("pres");
                                    double spct = stot > 0 ? (spres * 100.0 / stot) : 0.0;
                        %>
                        <tr>
                            <td><strong>#<%= rsSS.getInt("roll_no") %></strong></td>
                            <td><strong><%= rsSS.getString("name") %></strong></td>
                            <td><%= rsSS.getString("department") %> (Div <%= rsSS.getString("division") %>)</td>
                            <td><%= spres %> / <%= stot %> lectures</td>
                            <td>
                                <% if (stot > 0) { %>
                                    <strong style="color:<%= spct >= minAttendancePct ? "var(--success)" : "var(--danger)" %>;"><%= String.format("%.1f", spct) %>%</strong>
                                <% } else { %>
                                    <span style="color:var(--text-muted);">No sessions yet</span>
                                <% } %>
                            </td>
                            <td style="text-align:right;">
                                <% if (stot == 0) { %>
                                    <span class="badge badge-info">Pending</span>
                                <% } else if (spct >= minAttendancePct) { %>
                                    <span class="badge badge-present"><i class="fa-solid fa-check"></i> Eligible</span>
                                <% } else { %>
                                    <span class="badge badge-absent"><i class="fa-solid fa-triangle-exclamation"></i> Shortage (&lt;<%= String.format("%.0f", minAttendancePct) %>%)</span>
                                <% } %>
                            </td>
                        </tr>
                        <%
                                }
                                rsSS.close(); psSS.close();
                                if (!hasSS) {
                        %>
                        <tr><td colspan="6" style="text-align:center; padding:1.5rem; color:var(--text-muted);">No enrolled students found.</td></tr>
                        <% } } catch (Exception e) {} %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <!-- Modal: Add Faculty -->
    <div class="modal-overlay" id="addFacultyModal">
        <div class="modal-box" style="max-width:520px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-user-plus" style="color:var(--primary);"></i> Add New Faculty Member</h3>
                <button type="button" class="modal-close" onclick="closeModal('addFacultyModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="add_faculty">
                <div class="modal-body">
                    <div class="form-group">
                        <label>Full Name</label>
                        <input type="text" name="full_name" class="form-control" placeholder="e.g. Prof. Ananya Rao" required>
                    </div>
                    <div style="display:grid; grid-template-columns: 1fr 1fr; gap:0.75rem;">
                        <div class="form-group">
                            <label>Login Username</label>
                            <input type="text" name="username" class="form-control" placeholder="e.g. ananya" required>
                        </div>
                        <div class="form-group">
                            <label>Login Password</label>
                            <input type="text" name="password" class="form-control" placeholder="e.g. 12345" required>
                        </div>
                    </div>
                    <div class="form-group">
                        <label>Faculty Email (Used for Automatic Absence Alerts)</label>
                        <input type="email" name="email" class="form-control" placeholder="faculty@college.edu">
                    </div>
                    <div class="form-group">
                        <label>Department</label>
                        <% if (isSuperAdmin) { %>
                            <select name="department" class="form-control" required>
                                <% for (String dp : deptsList) { %>
                                    <option value="<%= dp %>" <%= dp.equalsIgnoreCase(selectedDept) ? "selected" : "" %>><%= dp %></option>
                                <% } %>
                            </select>
                        <% } else { %>
                            <input type="text" name="department" class="form-control" value="<%= loggedInDept %>" readonly style="background:#f8fafc; font-weight:700;">
                        <% } %>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Assign Initial Course / Subject (Optional)</label>
                        <input type="text" name="initial_course" class="form-control" placeholder="e.g. Data Structures (leave blank to assign later)">
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('addFacultyModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-check"></i> Add Faculty</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Modal: Edit Faculty -->
    <div class="modal-overlay" id="editFacultyModal">
        <div class="modal-box" style="max-width:500px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-user-pen" style="color:var(--primary);"></i> Edit Faculty Details & Email</h3>
                <button type="button" class="modal-close" onclick="closeModal('editFacultyModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="edit_faculty">
                <input type="hidden" name="faculty_id" id="editFacId">
                <div class="modal-body">
                    <div class="form-group">
                        <label>Full Name</label>
                        <input type="text" name="full_name" id="editFacName" class="form-control" required>
                    </div>
                    <div class="form-group">
                        <label>Notification Email</label>
                        <input type="email" name="email" id="editFacEmail" class="form-control" placeholder="faculty@gmail.com">
                    </div>
                    <div class="form-group">
                        <label>Department</label>
                        <% if (isSuperAdmin) { %>
                            <select name="department" id="editFacDept" class="form-control" required>
                                <% for (String dp : deptsList) { %>
                                    <option value="<%= dp %>"><%= dp %></option>
                                <% } %>
                            </select>
                        <% } else { %>
                            <input type="text" name="department" id="editFacDept" class="form-control" value="<%= loggedInDept %>" readonly style="background:#f8fafc; font-weight:700;">
                        <% } %>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Reset Password (Optional — leave blank to keep unchanged)</label>
                        <input type="text" name="password" class="form-control" placeholder="Enter new password only if changing">
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('editFacultyModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-floppy-disk"></i> Save Faculty</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Modal: Add Course -->
    <div class="modal-overlay" id="addCourseModal">
        <div class="modal-box" style="max-width:480px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-book-medical" style="color:var(--primary);"></i> Add Course / Subject</h3>
                <button type="button" class="modal-close" onclick="closeModal('addCourseModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="add_course">
                <div class="modal-body">
                    <div class="form-group">
                        <label>Course / Subject Name</label>
                        <input type="text" name="subject_name" class="form-control" placeholder="e.g. Machine Learning" required>
                    </div>
                    <div class="form-group">
                        <label>Department</label>
                        <% if (isSuperAdmin) { %>
                            <select name="department" class="form-control" required>
                                <% for (String dp : deptsList) { %>
                                    <option value="<%= dp %>" <%= dp.equalsIgnoreCase(selectedDept) ? "selected" : "" %>><%= dp %></option>
                                <% } %>
                            </select>
                        <% } else { %>
                            <input type="text" name="department" class="form-control" value="<%= loggedInDept %>" readonly style="background:#f8fafc; font-weight:700;">
                        <% } %>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Assign Course Faculty</label>
                        <select name="faculty_username" class="form-control">
                            <option value="">-- Unassigned --</option>
                            <% for (Map<String, String> fm : facultyRoster) { %>
                                <option value="<%= fm.get("username") %>"><%= fm.get("full_name") %> (<%= fm.get("department") %>)</option>
                            <% } %>
                        </select>
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('addCourseModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-check"></i> Save Course</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Modal: Edit / Reassign Course -->
    <div class="modal-overlay" id="editCourseModal">
        <div class="modal-box" style="max-width:480px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-pen-to-square" style="color:var(--primary);"></i> Edit / Reassign Course</h3>
                <button type="button" class="modal-close" onclick="closeModal('editCourseModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="edit_course">
                <input type="hidden" name="course_id" id="editCourseId">
                <div class="modal-body">
                    <div class="form-group">
                        <label>Course / Subject Name</label>
                        <input type="text" name="subject_name" id="editCourseName" class="form-control" required>
                    </div>
                    <div class="form-group">
                        <label>Department</label>
                        <% if (isSuperAdmin) { %>
                            <select name="department" id="editCourseDept" class="form-control" required>
                                <% for (String dp : deptsList) { %>
                                    <option value="<%= dp %>"><%= dp %></option>
                                <% } %>
                            </select>
                        <% } else { %>
                            <input type="text" name="department" id="editCourseDept" class="form-control" value="<%= loggedInDept %>" readonly style="background:#f8fafc; font-weight:700;">
                        <% } %>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Assigned Faculty</label>
                        <select name="faculty_username" id="editCourseFac" class="form-control">
                            <option value="">-- Unassigned --</option>
                            <% for (Map<String, String> fm : facultyRoster) { %>
                                <option value="<%= fm.get("username") %>"><%= fm.get("full_name") %> (<%= fm.get("department") %>)</option>
                            <% } %>
                        </select>
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('editCourseModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-floppy-disk"></i> Update Course</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Modal: Manage Departments -->
    <div class="modal-overlay" id="deptModal">
        <div class="modal-box" style="max-width:560px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-building-columns" style="color:var(--primary);"></i> Manage College Departments</h3>
                <button type="button" class="modal-close" onclick="closeModal('deptModal')">&times;</button>
            </div>
            <div class="modal-body">
                <form method="post" style="background:#f8fafc; border:1px solid #e2e8f0; border-radius:8px; padding:0.9rem; margin-bottom:1rem;">
                    <input type="hidden" name="action" value="add_dept">
                    <div style="font-size:0.8rem; font-weight:800; color:#334155; margin-bottom:0.5rem;">Add New Department &amp; Optional HOD Account</div>
                    <div style="display:grid; grid-template-columns: 1fr 2fr; gap:0.6rem; margin-bottom:0.6rem;">
                        <input type="text" name="dept_code" class="form-control" placeholder="Code (e.g. BCA)" required maxlength="20">
                        <input type="text" name="dept_name" class="form-control" placeholder="Full Name (e.g. Bachelor of Computer Applications)" required>
                    </div>
                    <div style="display:grid; grid-template-columns: 1fr 1fr; gap:0.6rem; margin-bottom:0.6rem;">
                        <input type="text" name="hod_name" class="form-control" placeholder="HOD Full Name">
                        <input type="email" name="hod_email" class="form-control" placeholder="HOD Email (Optional)">
                    </div>
                    <div style="display:flex; gap:0.6rem;">
                        <input type="text" name="hod_username" class="form-control" placeholder="HOD Username (Optional)">
                        <input type="text" name="hod_password" class="form-control" placeholder="HOD Password (Optional)">
                        <button type="submit" class="btn btn-primary btn-sm" style="white-space:nowrap;"><i class="fa-solid fa-plus"></i> Add Dept</button>
                    </div>
                </form>

                <div style="max-height:240px; overflow-y:auto;">
                    <table class="custom-table" style="font-size:0.84rem;">
                        <thead>
                            <tr><th>Code</th><th>Department Name</th><th style="text-align:right;">Action</th></tr>
                        </thead>
                        <tbody>
                            <% for (Map<String, String> dm : deptObjects) { %>
                            <tr>
                                <td><strong><%= dm.get("code") %></strong></td>
                                <td><%= dm.get("name") %></td>
                                <td style="text-align:right;">
                                    <form method="post" style="display:inline;" onsubmit="return confirm('Remove department <%= dm.get("name").replace("'", "\\'") %>?');">
                                        <input type="hidden" name="action" value="delete_dept">
                                        <input type="hidden" name="dept_id" value="<%= dm.get("id") %>">
                                        <button type="submit" class="btn btn-outline btn-sm" style="color:var(--danger);"><i class="fa-solid fa-trash-can"></i></button>
                                    </form>
                                </td>
                            </tr>
                            <% } %>
                        </tbody>
                    </table>
                </div>
            </div>
            <div class="modal-footer">
                <button type="button" class="btn btn-outline" onclick="closeModal('deptModal')">Close</button>
            </div>
        </div>
    </div>

    <!-- Modal: College Settings -->
    <div class="modal-overlay" id="collegeModal">
        <div class="modal-box" style="max-width:480px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-gear" style="color:var(--primary);"></i> College & Admin Settings</h3>
                <button type="button" class="modal-close" onclick="closeModal('collegeModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="save_college">
                <div class="modal-body">
                    <div class="form-group">
                        <label>College / Institution Name</label>
                        <input type="text" name="institution_name" class="form-control" value="<%= institutionName %>" required>
                    </div>
                    <div class="form-group">
                        <label>Principal / HOD Full Name</label>
                        <input type="text" name="admin_name" class="form-control" value="<%= adminFullName %>" required>
                    </div>
                    <div class="form-group">
                        <label>Designation / Role Title</label>
                        <input type="text" name="admin_role" class="form-control" value="<%= adminRole %>" required>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Minimum Attendance Eligibility Threshold (%)</label>
                        <input type="number" name="min_attendance_pct" class="form-control" min="50" max="95" step="1" value="<%= String.format("%.0f", minAttendancePct) %>" required>
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('collegeModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-floppy-disk"></i> Save Settings</button>
                </div>
            </form>
        </div>
    </div>

    <script>
        function openModal(id) { document.getElementById(id).classList.add('active'); }
        function closeModal(id) { document.getElementById(id).classList.remove('active'); }
        function openEditFacultyModal(id, name, email, dept) {
            document.getElementById('editFacId').value = id;
            document.getElementById('editFacName').value = name;
            document.getElementById('editFacEmail').value = email;
            document.getElementById('editFacDept').value = dept;
            openModal('editFacultyModal');
        }
        function openEditCourseModal(id, name, dept, facUser) {
            document.getElementById('editCourseId').value = id;
            document.getElementById('editCourseName').value = name;
            document.getElementById('editCourseDept').value = dept;
            document.getElementById('editCourseFac').value = facUser;
            openModal('editCourseModal');
        }
        window.onclick = function(e) {
            if (e.target.classList.contains('modal-overlay')) e.target.classList.remove('active');
        };

        const ctx = document.getElementById('monthlyAttendanceChart').getContext('2d');
        new Chart(ctx, {
            type: 'bar',
            data: {
                labels: <%= sbLabels.toString() %>,
                datasets: [{
                    label: 'Overall Daily Attendance Rate (%)',
                    data: <%= sbData.toString() %>,
                    backgroundColor: 'rgba(99, 102, 241, 0.65)',
                    borderColor: 'rgb(79, 70, 229)',
                    borderWidth: 1.5,
                    borderRadius: 4
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                scales: { y: { beginAtZero: true, max: 100, ticks: { callback: v => v + "%" } } },
                plugins: { legend: { display: false } }
            }
        });
    </script>
</body>
</html>
