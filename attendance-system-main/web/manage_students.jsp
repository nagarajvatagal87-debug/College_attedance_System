<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.List, java.util.ArrayList" %>
<%@ include file="db.jsp" %>
<%
    // Session Security Check
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }
    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");

    // Fetch user & institution details
    String userFullName = username;
    String userDept = "Master of Computer Applications";
    String institutionName = "College Attendance ERP";
    boolean isSuperAdmin = false;
    try {
        if (con != null) {
            PreparedStatement psU = con.prepareStatement("SELECT full_name, department, is_super_admin FROM users WHERE username=?");
            psU.setString(1, username);
            ResultSet rsU = psU.executeQuery();
            if (rsU.next()) {
                if (rsU.getString("full_name") != null) userFullName = rsU.getString("full_name");
                if (rsU.getString("department") != null) userDept = rsU.getString("department");
                isSuperAdmin = rsU.getInt("is_super_admin") == 1;
            }
            rsU.close();
            psU.close();

            Statement stC = con.createStatement();
            ResultSet rsC = stC.executeQuery("SELECT setting_key, setting_value FROM college_settings");
            while (rsC.next()) {
                if ("institution_name".equals(rsC.getString("setting_key")) && rsC.getString("setting_value") != null) {
                    institutionName = rsC.getString("setting_value");
                }
            }
            rsC.close();
            stC.close();
        }
    } catch(Exception e) {}

    boolean canPickAnyDept = "principal".equalsIgnoreCase(role) && isSuperAdmin;

    String successMsg = "";
    String errorMsg = "";

    // Handle POST Actions (Add, Bulk Add, Edit, Delete)
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        request.setCharacterEncoding("UTF-8");
        String action = request.getParameter("action");
        try {
            if ("add".equalsIgnoreCase(action)) {
                int roll = Integer.parseInt(request.getParameter("roll_no").trim());
                String name = request.getParameter("name").trim();
                String div = request.getParameter("division").trim().toUpperCase();
                String dept = (canPickAnyDept && request.getParameter("department") != null && !request.getParameter("department").trim().isEmpty())
                    ? request.getParameter("department").trim() : userDept;

                String pName = request.getParameter("parent_name") != null ? request.getParameter("parent_name").trim() : "";
                String pEmail = request.getParameter("parent_email") != null ? request.getParameter("parent_email").trim() : "";
                String pPhone = request.getParameter("parent_phone") != null ? request.getParameter("parent_phone").trim() : "";
                String pLang = request.getParameter("preferred_language") != null ? request.getParameter("preferred_language").trim() : "English";
                if (pLang.isEmpty()) pLang = "English";
                String facePhoto = request.getParameter("face_photo") != null ? request.getParameter("face_photo").trim() : "";
                String faceDesc = request.getParameter("face_descriptor") != null ? request.getParameter("face_descriptor").trim() : "";

                String pNameVal = pName.isEmpty() ? null : pName;
                String pEmailVal = pEmail.isEmpty() ? null : pEmail;
                String pPhoneVal = pPhone.isEmpty() ? null : pPhone;
                String facePhotoVal = facePhoto.isEmpty() ? null : facePhoto;
                String faceDescVal = faceDesc.isEmpty() ? null : faceDesc;

                PreparedStatement check = con.prepareStatement("SELECT id FROM students WHERE roll_no=? AND division=? AND department=?");
                check.setInt(1, roll);
                check.setString(2, div);
                check.setString(3, dept);
                ResultSet rsCheck = check.executeQuery();
                if (rsCheck.next()) {
                    errorMsg = "Roll No " + roll + " already exists in " + dept + " (Division " + div + ")!";
                } else {
                    PreparedStatement ins = con.prepareStatement(
                        "INSERT INTO students (roll_no, name, division, department, parent_name, parent_email, parent_phone, preferred_language, face_photo, face_descriptor) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)");
                    ins.setInt(1, roll);
                    ins.setString(2, name);
                    ins.setString(3, div);
                    ins.setString(4, dept);
                    ins.setString(5, pNameVal);
                    ins.setString(6, pEmailVal);
                    ins.setString(7, pPhoneVal);
                    ins.setString(8, pLang);
                    ins.setString(9, facePhotoVal);
                    ins.setString(10, faceDescVal);
                    ins.executeUpdate();
                    ins.close();
                    successMsg = "Student " + name + " (Roll: #" + roll + ", Div: " + div + ", " + dept + ") enrolled successfully!";
                }
                rsCheck.close();
                check.close();

            } else if ("bulk_add".equalsIgnoreCase(action)) {
                String bulkText = request.getParameter("bulk_students");
                String defaultDiv = request.getParameter("default_division");
                if (defaultDiv == null || defaultDiv.trim().isEmpty()) defaultDiv = "A";
                defaultDiv = defaultDiv.trim().toUpperCase();
                String defaultDept = (canPickAnyDept && request.getParameter("default_department") != null && !request.getParameter("default_department").trim().isEmpty())
                    ? request.getParameter("default_department").trim() : userDept;

                int addedCount = 0;
                int skippedCount = 0;

                if (bulkText != null && !bulkText.trim().isEmpty()) {
                    String[] lines = bulkText.split("\\r?\\n");
                    PreparedStatement check = con.prepareStatement("SELECT id FROM students WHERE roll_no=? AND division=? AND department=?");
                    PreparedStatement ins = con.prepareStatement(
                        "INSERT INTO students (roll_no, name, division, department, parent_name, parent_email, parent_phone, preferred_language) VALUES (?, ?, ?, ?, ?, ?, ?, ?)");

                    for (String line : lines) {
                        line = line.trim();
                        if (line.isEmpty() || line.startsWith("#")) continue;

                        // Supports:
                        // Roll, Student Name, Division
                        // or Roll, Student Name, Division, Parent Name, Parent Email, Parent Phone, Language
                        String[] parts = line.split("[,\\t]+");
                        if (parts.length >= 2) {
                            try {
                                int r = Integer.parseInt(parts[0].trim());
                                String n = parts[1].trim();
                                String d = (parts.length >= 3 && !parts[2].trim().isEmpty()) ? parts[2].trim().toUpperCase() : defaultDiv;
                                String pName = (parts.length >= 4 && !parts[3].trim().isEmpty()) ? parts[3].trim() : null;
                                String pMail = (parts.length >= 5 && !parts[4].trim().isEmpty()) ? parts[4].trim() : null;
                                String pPhone = (parts.length >= 6 && !parts[5].trim().isEmpty()) ? parts[5].trim() : null;
                                String pLang = (parts.length >= 7 && !parts[6].trim().isEmpty()) ? parts[6].trim() : "English";

                                check.setInt(1, r);
                                check.setString(2, d);
                                check.setString(3, defaultDept);
                                ResultSet rsC = check.executeQuery();
                                if (!rsC.next()) {
                                    ins.setInt(1, r);
                                    ins.setString(2, n);
                                    ins.setString(3, d);
                                    ins.setString(4, defaultDept);
                                    ins.setString(5, pName);
                                    ins.setString(6, pMail);
                                    ins.setString(7, pPhone);
                                    ins.setString(8, pLang);
                                    ins.executeUpdate();
                                    addedCount++;
                                } else {
                                    skippedCount++;
                                }
                                rsC.close();
                            } catch (Exception parseEx) {
                                skippedCount++;
                            }
                        }
                    }
                    check.close();
                    ins.close();
                    successMsg = "Batch enrollment completed for " + defaultDept + ": " + addedCount + " students added (" + skippedCount + " skipped).";
                }

            } else if ("edit".equalsIgnoreCase(action)) {
                int id = Integer.parseInt(request.getParameter("id"));
                int roll = Integer.parseInt(request.getParameter("roll_no").trim());
                String name = request.getParameter("name").trim();
                String div = request.getParameter("division").trim().toUpperCase();
                String dept = (canPickAnyDept && request.getParameter("department") != null && !request.getParameter("department").trim().isEmpty())
                    ? request.getParameter("department").trim() : userDept;

                String pName = request.getParameter("parent_name") != null ? request.getParameter("parent_name").trim() : "";
                String pEmail = request.getParameter("parent_email") != null ? request.getParameter("parent_email").trim() : "";
                String pPhone = request.getParameter("parent_phone") != null ? request.getParameter("parent_phone").trim() : "";
                String pLang = request.getParameter("preferred_language") != null ? request.getParameter("preferred_language").trim() : "English";
                if (pLang.isEmpty()) pLang = "English";
                String facePhoto = request.getParameter("face_photo") != null ? request.getParameter("face_photo").trim() : "";
                String faceDesc = request.getParameter("face_descriptor") != null ? request.getParameter("face_descriptor").trim() : "";

                String pNameVal = pName.isEmpty() ? null : pName;
                String pEmailVal = pEmail.isEmpty() ? null : pEmail;
                String pPhoneVal = pPhone.isEmpty() ? null : pPhone;

                if (!facePhoto.isEmpty()) {
                    PreparedStatement upd = con.prepareStatement(
                        "UPDATE students SET roll_no=?, name=?, division=?, department=?, parent_name=?, parent_email=?, parent_phone=?, preferred_language=?, face_photo=?, face_descriptor=? WHERE id=?");
                    upd.setInt(1, roll);
                    upd.setString(2, name);
                    upd.setString(3, div);
                    upd.setString(4, dept);
                    upd.setString(5, pNameVal);
                    upd.setString(6, pEmailVal);
                    upd.setString(7, pPhoneVal);
                    upd.setString(8, pLang);
                    upd.setString(9, facePhoto);
                    upd.setString(10, faceDesc.isEmpty() ? null : faceDesc);
                    upd.setInt(11, id);
                    upd.executeUpdate();
                    upd.close();
                } else {
                    PreparedStatement upd = con.prepareStatement(
                        "UPDATE students SET roll_no=?, name=?, division=?, department=?, parent_name=?, parent_email=?, parent_phone=?, preferred_language=? WHERE id=?");
                    upd.setInt(1, roll);
                    upd.setString(2, name);
                    upd.setString(3, div);
                    upd.setString(4, dept);
                    upd.setString(5, pNameVal);
                    upd.setString(6, pEmailVal);
                    upd.setString(7, pPhoneVal);
                    upd.setString(8, pLang);
                    upd.setInt(9, id);
                    upd.executeUpdate();
                    upd.close();
                }
                successMsg = "Student and parent details updated successfully!";

            } else if ("delete".equalsIgnoreCase(action)) {
                int id = Integer.parseInt(request.getParameter("id"));
                PreparedStatement delAtt = con.prepareStatement("DELETE FROM attendance WHERE student_id=?");
                delAtt.setInt(1, id);
                delAtt.executeUpdate();
                delAtt.close();

                PreparedStatement del = con.prepareStatement("DELETE FROM students WHERE id=?");
                del.setInt(1, id);
                del.executeUpdate();
                del.close();
                successMsg = "Student removed from records.";
            }
        } catch (Exception ex) {
            errorMsg = "Error processing request: " + ex.getMessage();
        }
    }

    // Filter by division and department
    String selectedDiv = request.getParameter("division_filter");
    if (selectedDiv == null || selectedDiv.trim().isEmpty()) {
        selectedDiv = "ALL";
    }
    String selectedDept = request.getParameter("dept_filter");
    if (!canPickAnyDept) {
        selectedDept = userDept;
    } else if (selectedDept == null || selectedDept.trim().isEmpty()) {
        selectedDept = "ALL";
    }

    // Dynamic departments from DB
    List<String> deptsList = new ArrayList<>();
    try {
        Statement stDept = con.createStatement();
        ResultSet rsDp = stDept.executeQuery("SELECT dept_name FROM departments ORDER BY dept_name");
        while (rsDp.next()) {
            if (!deptsList.contains(rsDp.getString("dept_name"))) deptsList.add(rsDp.getString("dept_name"));
        }
        rsDp.close();
        ResultSet rsDp2 = stDept.executeQuery("SELECT DISTINCT department FROM students ORDER BY department");
        while (rsDp2.next()) {
            String dn = rsDp2.getString("department");
            if (dn != null && !dn.trim().isEmpty() && !deptsList.contains(dn)) deptsList.add(dn);
        }
        rsDp2.close();
        stDept.close();
    } catch (Exception e) {}
    if (deptsList.isEmpty()) deptsList.add("Master of Computer Applications");

    // Dynamic divisions from DB
    List<String> divisionsList = new ArrayList<>();
    try {
        Statement stDiv = con.createStatement();
        ResultSet rsD = stDiv.executeQuery("SELECT DISTINCT division FROM students ORDER BY division");
        while (rsD.next()) {
            divisionsList.add(rsD.getString("division"));
        }
        rsD.close();
        stDiv.close();
    } catch (Exception e) {}
    if (divisionsList.isEmpty()) {
        divisionsList.add("A");
        divisionsList.add("B");
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Student & Parent Directory</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        .student-avatar {
            width: 36px;
            height: 36px;
            border-radius: 50%;
            background: #e0e7ff;
            color: #3730a3;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-weight: 700;
            font-size: 0.85rem;
            margin-right: 0.75rem;
            flex-shrink: 0;
        }
        .lang-badge {
            display: inline-flex;
            align-items: center;
            gap: 0.35rem;
            padding: 0.25rem 0.65rem;
            border-radius: 9999px;
            font-size: 0.75rem;
            font-weight: 700;
            white-space: nowrap;
        }
        .lang-en { background: #eff6ff; color: #1d4ed8; border: 1px solid #bfdbfe; }
        .lang-kn { background: #fef3c7; color: #b45309; border: 1px solid #fde68a; }
        .lang-hi { background: #f3e8ff; color: #7e22ce; border: 1px solid #e9d5ff; }
        .lang-te { background: #ecfdf5; color: #047857; border: 1px solid #a7f3d0; }
        .lang-mr { background: #fff1f2; color: #be123c; border: 1px solid #fecdd3; }
    </style>
</head>
<body>

    <!-- Professional Navbar -->
    <header class="navbar">
        <a href="<%= "principal".equalsIgnoreCase(role) ? "principal_panel.jsp" : "teacher_home.jsp" %>" class="nav-brand">
            <div class="nav-logo">
                <i class="fa-solid fa-graduation-cap"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span><%= canPickAnyDept ? institutionName : userDept %></span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <% if ("principal".equalsIgnoreCase(role)) { %>
                    <li><a href="principal_panel.jsp" class="nav-link"><i class="fa-solid fa-chart-pie"></i> Overview</a></li>
                    <li><a href="faculty_attendance.jsp" class="nav-link"><i class="fa-solid fa-user-check"></i> Faculty Attendance</a></li>
                    <li><a href="manage_students.jsp" class="nav-link active"><i class="fa-solid fa-users"></i> Students</a></li>
                <% } else { %>
                    <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Attendance</a></li>
                    <li><a href="manage_students.jsp" class="nav-link active"><i class="fa-solid fa-user-graduate"></i> Manage Students</a></li>
                <% } %>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge" style="background:#eff6ff; border-color:#bfdbfe;">
                <div class="user-avatar"><%= username.substring(0, 1).toUpperCase() %></div>
                <span><%= userFullName %></span>
            </div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">

        <!-- Header Card -->
        <div class="profile-card" style="margin-bottom: 1.5rem;">
            <div class="profile-card-inner">
                <div class="profile-main-info">
                    <div class="profile-avatar-large">
                        <i class="fa-solid fa-users"></i>
                    </div>
                    <div class="profile-name-block">
                        <h1>Student & Parent Directory</h1>
                        <p style="color:var(--text-muted); font-size:0.9rem; margin-top:0.25rem;">
                            <%= institutionName %> &bull; Manage enrolled students across departments, parent contacts, and notification language preferences.
                        </p>
                    </div>
                </div>
                <div class="profile-card-actions" style="display:flex; gap:0.75rem; flex-wrap:wrap;">
                    <button type="button" class="btn btn-outline" onclick="openBulkModal()">
                        <i class="fa-solid fa-file-import"></i> Bulk Import
                    </button>
                    <button type="button" class="btn btn-primary" onclick="openAddModal()">
                        <i class="fa-solid fa-user-plus"></i> Enroll Student
                    </button>
                </div>
            </div>
        </div>

        <% if (!successMsg.isEmpty()) { %>
            <div style="background:#ecfdf5; border:1.5px solid #a7f3d0; color:#065f46; padding:0.9rem 1.2rem; border-radius:10px; margin-bottom:1.25rem; font-size:0.92rem; font-weight:700; display:flex; align-items:center; gap:0.65rem;">
                <i class="fa-solid fa-circle-check" style="font-size:1.15rem;"></i>
                <span><%= successMsg %></span>
            </div>
        <% } %>

        <% if (!errorMsg.isEmpty()) { %>
            <div style="background:#fff1f2; border:1.5px solid #fecdd3; color:#be123c; padding:0.9rem 1.2rem; border-radius:10px; margin-bottom:1.25rem; font-size:0.92rem; font-weight:700; display:flex; align-items:center; gap:0.65rem;">
                <i class="fa-solid fa-triangle-exclamation" style="font-size:1.15rem;"></i>
                <span><%= errorMsg %></span>
            </div>
        <% } %>

        <!-- Filter and Search Card -->
        <div class="card card-light-purple" style="padding:1.15rem 1.5rem; margin-bottom:1.5rem;">
            <div class="filter-bar" style="justify-content:space-between;">
                <div class="search-box" style="max-width:400px;">
                    <i class="fa-solid fa-magnifying-glass"></i>
                    <input type="text" id="searchInput" class="form-control" style="background:#ffffff;" placeholder="Search student name, roll no, or parent..." onkeyup="filterStudentTable()">
                </div>

                <form method="get" id="filterForm" style="display:flex; align-items:center; gap:0.75rem; flex-wrap:wrap;">
                    <label style="font-size:0.88rem; font-weight:700; color:#4c1d95; white-space:nowrap;">
                        <i class="fa-solid fa-building-columns"></i> Department:
                    </label>
                    <% if (canPickAnyDept) { %>
                        <select name="dept_filter" class="form-control" style="min-width:210px; width:auto; background:#ffffff; font-weight:600;" onchange="document.getElementById('filterForm').submit()">
                            <option value="ALL" <%= "ALL".equalsIgnoreCase(selectedDept) ? "selected" : "" %>>All Departments</option>
                            <% for (String dp : deptsList) { %>
                                <option value="<%= dp %>" <%= dp.equalsIgnoreCase(selectedDept) ? "selected" : "" %>><%= dp %></option>
                            <% } %>
                        </select>
                    <% } else { %>
                        <input type="text" class="form-control" style="min-width:210px; width:auto; background:#f8fafc; font-weight:700; color:#4c1d95;" value="<%= userDept %>" readonly>
                    <% } %>

                    <label style="font-size:0.88rem; font-weight:700; color:#4c1d95; white-space:nowrap;">
                        <i class="fa-solid fa-filter"></i> Division:
                    </label>
                    <select name="division_filter" class="form-control" style="width:165px; background:#ffffff; font-weight:600;" onchange="document.getElementById('filterForm').submit()">
                        <option value="ALL" <%= "ALL".equalsIgnoreCase(selectedDiv) ? "selected" : "" %>>All Divisions</option>
                        <% for (String d : divisionsList) { %>
                            <option value="<%= d %>" <%= d.equalsIgnoreCase(selectedDiv) ? "selected" : "" %>>Division <%= d %></option>
                        <% } %>
                    </select>
                </form>
            </div>
        </div>

        <!-- Student Roster Table -->
        <div class="card">
            <div class="card-header">
                <h2>
                    <i class="fa-solid fa-user-graduate" style="color:var(--primary);"></i>
                    Enrolled Students (<%= "ALL".equalsIgnoreCase(selectedDept) ? "All Departments" : selectedDept %> &bull; <%= selectedDiv.equalsIgnoreCase("ALL") ? "All Divisions" : "Division " + selectedDiv %>)
                </h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">
                    Live Database Records
                </span>
            </div>

            <div class="table-responsive">
                <table class="custom-table" id="studentsTable">
                    <thead>
                        <tr>
                            <th style="width:85px;">Roll</th>
                            <th>Student Full Name</th>
                            <th>Department & Division</th>
                            <th>Parent Details & Contact</th>
                            <th style="width:155px;">Alert Language</th>
                            <th style="width:145px;">Attendance %</th>
                            <th style="width:125px; text-align:right;">Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            boolean hasStudents = false;
                            try {
                                String query = "SELECT s.*, "
                                             + "(SELECT COUNT(*) FROM attendance a WHERE a.student_id = s.id) as total_lectures, "
                                             + "(SELECT COUNT(*) FROM attendance a WHERE a.student_id = s.id AND a.status = 'P') as present_lectures "
                                             + "FROM students s WHERE 1=1 ";
                                if (!"ALL".equalsIgnoreCase(selectedDiv)) {
                                    query += "AND s.division = ? ";
                                }
                                if (!"ALL".equalsIgnoreCase(selectedDept)) {
                                    query += "AND s.department = ? ";
                                }
                                query += "ORDER BY s.department ASC, s.division ASC, s.roll_no ASC";

                                PreparedStatement ps = con.prepareStatement(query);
                                int pIdx = 1;
                                if (!"ALL".equalsIgnoreCase(selectedDiv)) {
                                    ps.setString(pIdx++, selectedDiv);
                                }
                                if (!"ALL".equalsIgnoreCase(selectedDept)) {
                                    ps.setString(pIdx++, selectedDept);
                                }
                                ResultSet rs = ps.executeQuery();

                                while (rs.next()) {
                                    hasStudents = true;
                                    int sid = rs.getInt("id");
                                    int sroll = rs.getInt("roll_no");
                                    String sname = rs.getString("name");
                                    String sdiv = rs.getString("division");
                                    String sdept = rs.getString("department") != null ? rs.getString("department") : "Master of Computer Applications";
                                    String pNameRaw = rs.getString("parent_name");
                                    String pMailRaw = rs.getString("parent_email");
                                    String pPhoneRaw = rs.getString("parent_phone");
                                    String pLang = rs.getString("preferred_language");
                                    if (pLang == null || pLang.trim().isEmpty()) pLang = "English";
                                    String facePhotoRaw = rs.getString("face_photo");
                                    boolean hasFacePhoto = (facePhotoRaw != null && facePhotoRaw.startsWith("data:image"));

                                    int tot = rs.getInt("total_lectures");
                                    int pres = rs.getInt("present_lectures");
                                    double pct = tot > 0 ? ((double) pres / tot) * 100.0 : 0.0;

                                    // Initials for avatar
                                    String initials = "";
                                    String[] nameParts = sname.trim().split("\\s+");
                                    if (nameParts.length >= 2) {
                                        initials = ("" + nameParts[0].charAt(0) + nameParts[nameParts.length - 1].charAt(0)).toUpperCase();
                                    } else if (nameParts.length == 1 && !nameParts[0].isEmpty()) {
                                        initials = nameParts[0].substring(0, Math.min(2, nameParts[0].length())).toUpperCase();
                                    }

                                    // Language badge
                                    String langClass = "lang-en";
                                    String langDisplay = "English";
                                    if ("Kannada".equalsIgnoreCase(pLang)) {
                                        langClass = "lang-kn";
                                        langDisplay = "ಕನ್ನಡ (KN)";
                                    } else if ("Hindi".equalsIgnoreCase(pLang)) {
                                        langClass = "lang-hi";
                                        langDisplay = "हिंदी (HI)";
                                    } else if ("Telugu".equalsIgnoreCase(pLang)) {
                                        langClass = "lang-te";
                                        langDisplay = "తెలుగు (TE)";
                                    } else if ("Marathi".equalsIgnoreCase(pLang)) {
                                        langClass = "lang-mr";
                                        langDisplay = "मराठी (MR)";
                                    }
                        %>
                        <tr>
                            <td><strong>#<%= sroll %></strong></td>
                            <td>
                                <div style="display:flex; align-items:center;">
                                    <% if (hasFacePhoto) { %>
                                        <img src="<%= facePhotoRaw %>" alt="<%= sname %>" style="width:38px; height:38px; border-radius:50%; object-fit:cover; margin-right:0.75rem; border:2px solid #93c5fd; flex-shrink:0;">
                                    <% } else { %>
                                        <div class="student-avatar"><%= initials %></div>
                                    <% } %>
                                    <div>
                                        <div style="font-weight:700; color:var(--text-main); font-size:0.95rem;"><%= sname %></div>
                                        <div style="font-size:0.7rem; font-weight:700; color:<%= hasFacePhoto ? "#059669" : "#94a3b8" %>;">
                                            <i class="fa-solid <%= hasFacePhoto ? "fa-camera-retro" : "fa-camera" %>"></i>
                                            <%= hasFacePhoto ? "Face Photo Enrolled" : "No Face Photo" %>
                                        </div>
                                    </div>
                                </div>
                            </td>
                            <td>
                                <div style="display:flex; flex-direction:column; gap:0.25rem; align-items:flex-start;">
                                    <span class="badge" style="background:#eff6ff; color:#2563eb; border:1px solid #bfdbfe; font-weight:700;">
                                        Division <%= sdiv %>
                                    </span>
                                    <span style="font-size:0.74rem; color:var(--text-muted); font-weight:600;"><%= sdept %></span>
                                </div>
                            </td>
                            <td>
                                <%
                                    boolean hasParentInfo = (pNameRaw != null && !pNameRaw.trim().isEmpty())
                                                         || (pPhoneRaw != null && !pPhoneRaw.trim().isEmpty())
                                                         || (pMailRaw != null && !pMailRaw.trim().isEmpty());
                                %>
                                <% if (hasParentInfo) { %>
                                    <div>
                                        <span style="font-weight:600; color:#1e293b;">
                                            <i class="fa-solid fa-user-shield" style="color:#6366f1;"></i>
                                            <%= (pNameRaw != null && !pNameRaw.trim().isEmpty()) ? pNameRaw : "Parent / Guardian" %>
                                        </span>
                                        <div style="font-size:0.8rem; color:var(--text-muted); margin-top:2px; display:flex; flex-wrap:wrap; gap:0.65rem;">
                                            <% if (pPhoneRaw != null && !pPhoneRaw.trim().isEmpty()) { %>
                                                <span><i class="fa-solid fa-phone" style="color:#10b981;"></i> <%= pPhoneRaw %></span>
                                            <% } %>
                                            <% if (pMailRaw != null && !pMailRaw.trim().isEmpty()) { %>
                                                <span><i class="fa-solid fa-envelope" style="color:#3b82f6;"></i> <%= pMailRaw %></span>
                                            <% } %>
                                        </div>
                                    </div>
                                <% } else { %>
                                    <span style="color:#94a3b8; font-size:0.82rem; font-style:italic;">
                                        <i class="fa-regular fa-circle-question"></i> Not registered yet
                                    </span>
                                <% } %>
                            </td>
                            <td>
                                <span class="lang-badge <%= langClass %>">
                                    <i class="fa-solid fa-language"></i> <%= langDisplay %>
                                </span>
                            </td>
                            <td>
                                <% if (tot > 0) { %>
                                    <strong style="color:<%= pct >= 75.0 ? "var(--success)" : "var(--danger)" %>;">
                                        <%= String.format("%.1f", pct) %>%
                                    </strong>
                                    <span style="font-size:0.75rem; color:var(--text-muted);">(<%= pres %>/<%= tot %>)</span>
                                <% } else { %>
                                    <span style="color:var(--text-muted); font-size:0.82rem;">No lectures yet</span>
                                <% } %>
                            </td>
                            <td style="text-align: right; white-space: nowrap;">
                                <button type="button" class="btn btn-outline btn-sm" onclick="openEditModal(<%= sid %>, <%= sroll %>, '<%= sname.replace("'", "\\'") %>', '<%= sdiv %>', '<%= sdept.replace("'", "\\'") %>', '<%= pNameRaw != null ? pNameRaw.replace("'", "\\'") : "" %>', '<%= pMailRaw != null ? pMailRaw.replace("'", "\\'") : "" %>', '<%= pPhoneRaw != null ? pPhoneRaw.replace("'", "\\'") : "" %>', '<%= pLang %>')" title="Edit Student">
                                    <i class="fa-solid fa-pen-to-square"></i>
                                </button>
                                <button type="button" class="btn btn-outline btn-sm" style="color:var(--danger); border-color:#fca5a5;" onclick="confirmDelete(<%= sid %>, '<%= sname.replace("'", "\\'") %>')" title="Delete Student">
                                    <i class="fa-solid fa-trash-can"></i>
                                </button>
                            </td>
                        </tr>
                        <%
                                }
                                rs.close();
                                ps.close();
                            } catch (Exception e) {}
                        %>
                        <% if (!hasStudents) { %>
                        <tr id="emptyRow">
                            <td colspan="7" style="text-align:center; padding:3rem 1rem; color:var(--text-muted);">
                                <i class="fa-solid fa-user-slash" style="font-size:2.5rem; color:#cbd5e1; margin-bottom:0.75rem; display:block;"></i>
                                <strong style="font-size:1.05rem; display:block;">No students found in <%= selectedDiv.equalsIgnoreCase("ALL") ? "the department roster" : "Division " + selectedDiv %></strong>
                                <span style="font-size:0.85rem;">Click "Enroll Student" or "Bulk Import" to add students.</span>
                            </td>
                        </tr>
                        <% } %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <!-- Enroll Student Modal -->
    <div class="modal-overlay" id="addModal">
        <div class="modal-box" style="max-width:540px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-user-plus" style="color:var(--primary);"></i> Enroll New Student</h3>
                <button type="button" class="modal-close" onclick="closeModal('addModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="add">
                <div class="modal-body">
                    <div style="display:grid; grid-template-columns: 1fr 2fr; gap:0.75rem;">
                        <div class="form-group">
                            <label for="addRoll"><i class="fa-solid fa-hashtag"></i> Roll Number</label>
                            <input type="number" name="roll_no" id="addRoll" class="form-control" placeholder="e.g. 52" required min="1">
                        </div>
                        <div class="form-group">
                            <label for="addName"><i class="fa-solid fa-user"></i> Full Name</label>
                            <input type="text" name="name" id="addName" class="form-control" placeholder="Student full name" required>
                        </div>
                    </div>

                    <div style="display:grid; grid-template-columns: 1fr 2fr; gap:0.75rem;">
                        <div class="form-group">
                            <label for="addDiv"><i class="fa-solid fa-users-rectangle"></i> Class Division</label>
                            <input type="text" name="division" id="addDiv" class="form-control" value="<%= selectedDiv.equalsIgnoreCase("ALL") ? "A" : selectedDiv %>" required maxlength="10">
                        </div>
                        <div class="form-group">
                            <label for="addDept"><i class="fa-solid fa-building-columns"></i> Department</label>
                            <% if (canPickAnyDept) { %>
                                <select name="department" id="addDept" class="form-control" required>
                                    <% for (String dp : deptsList) {
                                        String defDept = "ALL".equalsIgnoreCase(selectedDept) ? userDept : selectedDept;
                                    %>
                                        <option value="<%= dp %>" <%= dp.equalsIgnoreCase(defDept) ? "selected" : "" %>><%= dp %></option>
                                    <% } %>
                                </select>
                            <% } else { %>
                                <input type="text" name="department" id="addDept" class="form-control" value="<%= userDept %>" readonly style="background:#f8fafc; font-weight:700;">
                            <% } %>
                        </div>
                    </div>

                    <div style="background:#f8fafc; border:1px solid #e2e8f0; border-radius:10px; padding:0.85rem; margin-top:0.75rem;">
                        <div style="font-size:0.78rem; font-weight:800; color:#334155; text-transform:uppercase; margin-bottom:0.6rem;">
                            <i class="fa-solid fa-envelope-open-text" style="color:#2563eb;"></i> Parent Notification Contact & Language (Optional)
                        </div>

                        <div class="form-group">
                            <label for="addParentName"><i class="fa-solid fa-user-shield"></i> Parent / Guardian Name</label>
                            <input type="text" name="parent_name" id="addParentName" class="form-control" placeholder="Leave blank if registering later">
                        </div>

                        <div style="display:grid; grid-template-columns: 1fr 1fr; gap:0.75rem;">
                            <div class="form-group">
                                <label for="addParentPhone"><i class="fa-solid fa-phone"></i> Parent Mobile (SMS)</label>
                                <input type="tel" name="parent_phone" id="addParentPhone" class="form-control" placeholder="e.g. +91 98765 43210">
                            </div>
                            <div class="form-group">
                                <label for="addParentEmail"><i class="fa-solid fa-envelope"></i> Parent Email</label>
                                <input type="email" name="parent_email" id="addParentEmail" class="form-control" placeholder="parent@gmail.com">
                            </div>
                        </div>

                        <div class="form-group" style="margin-bottom:0;">
                            <label for="addLang"><i class="fa-solid fa-language"></i> Preferred Notice Language (Email/SMS)</label>
                            <select name="preferred_language" id="addLang" class="form-control">
                                <option value="English" selected>English (Default)</option>
                                <option value="Kannada">Kannada (ಕನ್ನಡ)</option>
                                <option value="Hindi">Hindi (हिंदी)</option>
                                <option value="Telugu">Telugu (తెలుగు)</option>
                            </select>
                        </div>
                    </div>

                    <!-- Reference Face Photo Enrollment (For Smart Photo Capture Attendance) -->
                    <div style="background:#f0fdf4; border:1px solid #bbf7d0; border-radius:10px; padding:0.85rem; margin-top:0.75rem;">
                        <div style="font-size:0.78rem; font-weight:800; color:#065f46; text-transform:uppercase; margin-bottom:0.5rem;">
                            <i class="fa-solid fa-camera-retro" style="color:#059669;"></i> Student Reference Photo (Optional — for Photo Attendance)
                        </div>
                        <input type="hidden" name="face_photo" id="addFacePhoto">
                        <input type="hidden" name="face_descriptor" id="addFaceDesc">
                        <div style="display:flex; align-items:center; gap:0.75rem; flex-wrap:wrap;">
                            <img id="addFacePreview" src="" alt="" style="display:none; width:56px; height:56px; border-radius:10px; object-fit:cover; border:2px solid #10b981;">
                            <button type="button" class="btn btn-outline btn-sm" style="background:#ffffff; color:#047857; border-color:#6ee7b7;" onclick="openFaceCam('add')">
                                <i class="fa-solid fa-camera"></i> Capture Webcam Photo
                            </button>
                            <label class="btn btn-outline btn-sm" style="background:#ffffff; cursor:pointer; margin:0;">
                                <i class="fa-solid fa-upload"></i> Upload Image
                                <input type="file" accept="image/*" style="display:none;" onchange="handleFaceFile(this, 'add')">
                            </label>
                            <span id="addFaceStatus" style="font-size:0.76rem; color:#475569; font-weight:600;">No photo selected</span>
                        </div>
                        <div id="addCamBox" style="display:none; margin-top:0.65rem; text-align:center;">
                            <video id="addVideo" autoplay playsinline style="width:220px; height:165px; border-radius:8px; background:#000; object-fit:cover;"></video>
                            <div style="margin-top:0.4rem;">
                                <button type="button" class="btn btn-success btn-sm" onclick="snapFaceCam('add')"><i class="fa-solid fa-circle-dot"></i> Snap Photo</button>
                                <button type="button" class="btn btn-outline btn-sm" onclick="stopFaceCam('add')">Cancel</button>
                            </div>
                        </div>
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('addModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-check"></i> Enroll Student</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Bulk Import Students Modal -->
    <div class="modal-overlay" id="bulkModal">
        <div class="modal-box" style="max-width:580px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-file-import" style="color:var(--primary);"></i> Bulk Import Students</h3>
                <button type="button" class="modal-close" onclick="closeModal('bulkModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="bulk_add">
                <div class="modal-body">
                    <p style="font-size:0.84rem; color:var(--text-muted); margin-bottom:0.75rem;">
                        Paste your student roster below. Formats supported:
                        <br><code>Roll, Student Name, Division</code> (Parent details can be registered now or later)
                        <br>or with parents: <code>Roll, Student Name, Division, Parent Name, Email, Phone, Language</code>
                    </p>
                    <div style="display:grid; grid-template-columns: 1fr 2fr; gap:0.75rem;">
                        <div class="form-group">
                            <label for="defaultDiv"><i class="fa-solid fa-layer-group"></i> Default Division</label>
                            <input type="text" name="default_division" id="defaultDiv" class="form-control" value="A" maxlength="5">
                        </div>
                        <div class="form-group">
                            <label for="defaultDept"><i class="fa-solid fa-building-columns"></i> Department</label>
                            <% if (canPickAnyDept) { %>
                                <select name="default_department" id="defaultDept" class="form-control" required>
                                    <% for (String dp : deptsList) {
                                        String defDept = "ALL".equalsIgnoreCase(selectedDept) ? userDept : selectedDept;
                                    %>
                                        <option value="<%= dp %>" <%= dp.equalsIgnoreCase(defDept) ? "selected" : "" %>><%= dp %></option>
                                    <% } %>
                                </select>
                            <% } else { %>
                                <input type="text" name="default_department" id="defaultDept" class="form-control" value="<%= userDept %>" readonly style="background:#f8fafc; font-weight:700;">
                            <% } %>
                        </div>
                    </div>
                    <div class="form-group">
                        <label for="bulkArea"><i class="fa-solid fa-list-ol"></i> Students (One per line)</label>
                        <textarea name="bulk_students" id="bulkArea" class="form-control" rows="8" placeholder="1, Student Name, A&#10;2, Another Student, A" required></textarea>
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('bulkModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-upload"></i> Import All Students</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Edit Student Modal -->
    <div class="modal-overlay" id="editModal">
        <div class="modal-box" style="max-width:540px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-user-pen" style="color:var(--primary);"></i> Edit Student & Parent Profile</h3>
                <button type="button" class="modal-close" onclick="closeModal('editModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="edit">
                <input type="hidden" name="id" id="editId">
                <div class="modal-body">
                    <div style="display:grid; grid-template-columns: 1fr 2fr; gap:0.75rem;">
                        <div class="form-group">
                            <label for="editRoll"><i class="fa-solid fa-hashtag"></i> Roll No</label>
                            <input type="number" name="roll_no" id="editRoll" class="form-control" required min="1">
                        </div>
                        <div class="form-group">
                            <label for="editName"><i class="fa-solid fa-user"></i> Full Name</label>
                            <input type="text" name="name" id="editName" class="form-control" required>
                        </div>
                    </div>

                    <div style="display:grid; grid-template-columns: 1fr 2fr; gap:0.75rem;">
                        <div class="form-group">
                            <label for="editDiv"><i class="fa-solid fa-users-rectangle"></i> Class Division</label>
                            <input type="text" name="division" id="editDiv" class="form-control" required maxlength="10">
                        </div>
                        <div class="form-group">
                            <label for="editDept"><i class="fa-solid fa-building-columns"></i> Department</label>
                            <% if (canPickAnyDept) { %>
                                <select name="department" id="editDept" class="form-control" required>
                                    <% for (String dp : deptsList) { %>
                                        <option value="<%= dp %>"><%= dp %></option>
                                    <% } %>
                                </select>
                            <% } else { %>
                                <input type="text" name="department" id="editDept" class="form-control" value="<%= userDept %>" readonly style="background:#f8fafc; font-weight:700;">
                            <% } %>
                        </div>
                    </div>

                    <div style="background:#f8fafc; border:1px solid #e2e8f0; border-radius:10px; padding:0.85rem; margin-top:0.75rem;">
                        <div style="font-size:0.78rem; font-weight:800; color:#334155; text-transform:uppercase; margin-bottom:0.6rem;">
                            <i class="fa-solid fa-envelope-open-text" style="color:#2563eb;"></i> Parent Notification Contact & Language
                        </div>

                        <div class="form-group">
                            <label for="editParentName"><i class="fa-solid fa-user-shield"></i> Parent / Guardian Name</label>
                            <input type="text" name="parent_name" id="editParentName" class="form-control" placeholder="Leave blank if not registered">
                        </div>

                        <div style="display:grid; grid-template-columns: 1fr 1fr; gap:0.75rem;">
                            <div class="form-group">
                                <label for="editParentPhone"><i class="fa-solid fa-phone"></i> Parent Mobile (SMS)</label>
                                <input type="tel" name="parent_phone" id="editParentPhone" class="form-control" placeholder="+91 98765 43210">
                            </div>
                            <div class="form-group">
                                <label for="editParentEmail"><i class="fa-solid fa-envelope"></i> Parent Email</label>
                                <input type="email" name="parent_email" id="editParentEmail" class="form-control" placeholder="parent@gmail.com">
                            </div>
                        </div>

                        <div class="form-group" style="margin-bottom:0;">
                            <label for="editLang"><i class="fa-solid fa-language"></i> Preferred Notice Language</label>
                            <select name="preferred_language" id="editLang" class="form-control">
                                <option value="English">English (Default)</option>
                                <option value="Kannada">Kannada (ಕನ್ನಡ)</option>
                                <option value="Hindi">Hindi (हिंदी)</option>
                                <option value="Telugu">Telugu (తెలుగు)</option>
                            </select>
                        </div>
                    </div>

                    <!-- Update Student Reference Face Photo -->
                    <div style="background:#f0fdf4; border:1px solid #bbf7d0; border-radius:10px; padding:0.85rem; margin-top:0.75rem;">
                        <div style="font-size:0.78rem; font-weight:800; color:#065f46; text-transform:uppercase; margin-bottom:0.5rem;">
                            <i class="fa-solid fa-camera-retro" style="color:#059669;"></i> Student Reference Photo (For Photo Attendance)
                        </div>
                        <input type="hidden" name="face_photo" id="editFacePhoto">
                        <input type="hidden" name="face_descriptor" id="editFaceDesc">
                        <div style="display:flex; align-items:center; gap:0.75rem; flex-wrap:wrap;">
                            <img id="editFacePreview" src="" alt="" style="display:none; width:56px; height:56px; border-radius:10px; object-fit:cover; border:2px solid #10b981;">
                            <button type="button" class="btn btn-outline btn-sm" style="background:#ffffff; color:#047857; border-color:#6ee7b7;" onclick="openFaceCam('edit')">
                                <i class="fa-solid fa-camera"></i> Capture / Update Webcam Photo
                            </button>
                            <label class="btn btn-outline btn-sm" style="background:#ffffff; cursor:pointer; margin:0;">
                                <i class="fa-solid fa-upload"></i> Upload Image
                                <input type="file" accept="image/*" style="display:none;" onchange="handleFaceFile(this, 'edit')">
                            </label>
                            <span id="editFaceStatus" style="font-size:0.76rem; color:#475569; font-weight:600;">Keep existing photo</span>
                        </div>
                        <div id="editCamBox" style="display:none; margin-top:0.65rem; text-align:center;">
                            <video id="editVideo" autoplay playsinline style="width:220px; height:165px; border-radius:8px; background:#000; object-fit:cover;"></video>
                            <div style="margin-top:0.4rem;">
                                <button type="button" class="btn btn-success btn-sm" onclick="snapFaceCam('edit')"><i class="fa-solid fa-circle-dot"></i> Snap Photo</button>
                                <button type="button" class="btn btn-outline btn-sm" onclick="stopFaceCam('edit')">Cancel</button>
                            </div>
                        </div>
                    </div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('editModal')">Cancel</button>
                    <button type="submit" class="btn btn-primary"><i class="fa-solid fa-floppy-disk"></i> Save Changes</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Delete Confirmation Modal -->
    <div class="modal-overlay" id="deleteModal">
        <div class="modal-box" style="max-width:440px;">
            <div class="modal-header">
                <h3 style="color:var(--danger);"><i class="fa-solid fa-triangle-exclamation"></i> Confirm Deletion</h3>
                <button type="button" class="modal-close" onclick="closeModal('deleteModal')">&times;</button>
            </div>
            <form method="post">
                <input type="hidden" name="action" value="delete">
                <input type="hidden" name="id" id="deleteId">
                <div class="modal-body">
                    <p style="font-size:0.95rem;">Are you sure you want to permanently remove <strong id="deleteStudentName"></strong> from the student roster?</p>
                    <p style="font-size:0.82rem; color:var(--text-muted); margin-top:0.4rem;">
                        This action will also remove any associated attendance records.
                    </p>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal('deleteModal')">Cancel</button>
                    <button type="submit" class="btn btn-danger"><i class="fa-solid fa-trash-can"></i> Delete Permanently</button>
                </div>
            </form>
        </div>
    </div>

    <script>
        function openAddModal() {
            document.getElementById('addModal').classList.add('active');
        }
        function openBulkModal() {
            document.getElementById('bulkModal').classList.add('active');
        }
        function openEditModal(id, roll, name, div, dept, pName, pMail, pPhone, pLang) {
            document.getElementById('editId').value = id;
            document.getElementById('editRoll').value = roll;
            document.getElementById('editName').value = name;
            document.getElementById('editDiv').value = div;
            document.getElementById('editDept').value = dept || '<%= userDept %>';
            document.getElementById('editParentName').value = pName || '';
            document.getElementById('editParentEmail').value = pMail || '';
            document.getElementById('editParentPhone').value = pPhone || '';
            document.getElementById('editLang').value = pLang || 'English';
            document.getElementById('editFacePhoto').value = '';
            document.getElementById('editFaceDesc').value = '';
            document.getElementById('editFacePreview').style.display = 'none';
            document.getElementById('editFaceStatus').innerText = 'Keep existing photo';
            stopFaceCam('edit');
            document.getElementById('editModal').classList.add('active');
        }
        function confirmDelete(id, name) {
            document.getElementById('deleteId').value = id;
            document.getElementById('deleteStudentName').innerText = name;
            document.getElementById('deleteModal').classList.add('active');
        }
        function closeModal(modalId) {
            stopFaceCam('add');
            stopFaceCam('edit');
            document.getElementById(modalId).classList.remove('active');
        }

        const faceStreams = {};
        function computeFaceDescriptorFromCanvas(canvas) {
            // Downsample centered crop to 8x8 grayscale luminance vector normalized zero-mean unit-variance
            const gCanvas = document.createElement('canvas');
            gCanvas.width = 8; gCanvas.height = 8;
            const gCtx = gCanvas.getContext('2d');
            const cw = canvas.width, ch = canvas.height;
            const cropSize = Math.min(cw, ch) * 0.7;
            gCtx.drawImage(canvas, (cw - cropSize) / 2, (ch - cropSize) / 2, cropSize, cropSize, 0, 0, 8, 8);
            const data = gCtx.getImageData(0, 0, 8, 8).data;
            const vals = [];
            let sum = 0;
            for (let i = 0; i < data.length; i += 4) {
                const lum = 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2];
                vals.push(lum);
                sum += lum;
            }
            const mean = sum / vals.length;
            let normSq = 0;
            const centered = vals.map(v => { const d = v - mean; normSq += d * d; return d; });
            const norm = Math.sqrt(normSq) || 1;
            return JSON.stringify(centered.map(d => Math.round((d / norm) * 1000) / 1000));
        }

        async function openFaceCam(prefix) {
            try {
                const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'user' } });
                faceStreams[prefix] = stream;
                const video = document.getElementById(prefix + 'Video');
                video.srcObject = stream;
                document.getElementById(prefix + 'CamBox').style.display = 'block';
            } catch (err) {
                alert('Camera access unavailable (' + err.message + '). You can use "Upload Image" instead.');
            }
        }

        function stopFaceCam(prefix) {
            if (faceStreams[prefix]) {
                faceStreams[prefix].getTracks().forEach(t => t.stop());
                delete faceStreams[prefix];
            }
            const box = document.getElementById(prefix + 'CamBox');
            if (box) box.style.display = 'none';
        }

        function snapFaceCam(prefix) {
            const video = document.getElementById(prefix + 'Video');
            const canvas = document.createElement('canvas');
            canvas.width = 160; canvas.height = 160;
            const ctx = canvas.getContext('2d');
            const vw = video.videoWidth || 160, vh = video.videoHeight || 160;
            const side = Math.min(vw, vh);
            ctx.drawImage(video, (vw - side) / 2, (vh - side) / 2, side, side, 0, 0, 160, 160);
            const dataUrl = canvas.toDataURL('image/jpeg', 0.72);
            document.getElementById(prefix + 'FacePhoto').value = dataUrl;
            document.getElementById(prefix + 'FaceDesc').value = computeFaceDescriptorFromCanvas(canvas);
            const prev = document.getElementById(prefix + 'FacePreview');
            prev.src = dataUrl; prev.style.display = 'inline-block';
            document.getElementById(prefix + 'FaceStatus').innerText = 'Photo & Face Signature Ready ✓';
            stopFaceCam(prefix);
        }

        function handleFaceFile(input, prefix) {
            const file = input.files && input.files[0];
            if (!file) return;
            const img = new Image();
            img.onload = function() {
                const canvas = document.createElement('canvas');
                canvas.width = 160; canvas.height = 160;
                const ctx = canvas.getContext('2d');
                const side = Math.min(img.width, img.height);
                ctx.drawImage(img, (img.width - side) / 2, (img.height - side) / 2, side, side, 0, 0, 160, 160);
                const dataUrl = canvas.toDataURL('image/jpeg', 0.72);
                document.getElementById(prefix + 'FacePhoto').value = dataUrl;
                document.getElementById(prefix + 'FaceDesc').value = computeFaceDescriptorFromCanvas(canvas);
                const prev = document.getElementById(prefix + 'FacePreview');
                prev.src = dataUrl; prev.style.display = 'inline-block';
                document.getElementById(prefix + 'FaceStatus').innerText = 'Photo & Face Signature Ready ✓';
                URL.revokeObjectURL(img.src);
            };
            img.src = URL.createObjectURL(file);
        }

        function filterStudentTable() {
            const input = document.getElementById('searchInput').value.toLowerCase();
            const rows = document.querySelectorAll('#studentsTable tbody tr');
            rows.forEach(row => {
                if (row.id === 'emptyRow') return;
                const text = row.innerText.toLowerCase();
                row.style.display = text.includes(input) ? '' : 'none';
            });
        }

        // Close modal on background click
        window.onclick = function(e) {
            if (e.target.classList.contains('modal-overlay')) {
                e.target.classList.remove('active');
            }
        }
    </script>
</body>
</html>
