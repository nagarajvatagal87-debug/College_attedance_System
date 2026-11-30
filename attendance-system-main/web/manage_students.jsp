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

    // Fetch user details
    String userFullName = username;
    String userDept = "Master of Computer Applications";
    try {
        if (con != null) {
            PreparedStatement psU = con.prepareStatement("SELECT full_name, department FROM users WHERE username=?");
            psU.setString(1, username);
            ResultSet rsU = psU.executeQuery();
            if (rsU.next()) {
                if (rsU.getString("full_name") != null) userFullName = rsU.getString("full_name");
                if (rsU.getString("department") != null) userDept = rsU.getString("department");
            }
            rsU.close();
            psU.close();
        }
    } catch(Exception e) {}

    String successMsg = "";
    String errorMsg = "";

    // Handle POST Actions (Add, Bulk Add, Edit, Delete)
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String action = request.getParameter("action");
        try {
            if ("add".equalsIgnoreCase(action)) {
                int roll = Integer.parseInt(request.getParameter("roll_no").trim());
                String name = request.getParameter("name").trim();
                String div = request.getParameter("division").trim().toUpperCase();

                String pName = request.getParameter("parent_name") != null ? request.getParameter("parent_name").trim() : "";
                String pEmail = request.getParameter("parent_email") != null ? request.getParameter("parent_email").trim() : "";
                String pPhone = request.getParameter("parent_phone") != null ? request.getParameter("parent_phone").trim() : "";
                String pLang = request.getParameter("preferred_language") != null ? request.getParameter("preferred_language").trim() : "English";
                if (pLang.isEmpty()) pLang = "English";

                String pNameVal = pName.isEmpty() ? null : pName;
                String pEmailVal = pEmail.isEmpty() ? null : pEmail;
                String pPhoneVal = pPhone.isEmpty() ? null : pPhone;

                PreparedStatement check = con.prepareStatement("SELECT id FROM students WHERE roll_no=? AND division=?");
                check.setInt(1, roll);
                check.setString(2, div);
                ResultSet rsCheck = check.executeQuery();
                if (rsCheck.next()) {
                    errorMsg = "Roll No " + roll + " already exists in Division " + div + "!";
                } else {
                    PreparedStatement ins = con.prepareStatement(
                        "INSERT INTO students (roll_no, name, division, parent_name, parent_email, parent_phone, preferred_language) VALUES (?, ?, ?, ?, ?, ?, ?)");
                    ins.setInt(1, roll);
                    ins.setString(2, name);
                    ins.setString(3, div);
                    ins.setString(4, pNameVal);
                    ins.setString(5, pEmailVal);
                    ins.setString(6, pPhoneVal);
                    ins.setString(7, pLang);
                    ins.executeUpdate();
                    ins.close();
                    successMsg = "Student " + name + " (Roll: #" + roll + ", Div: " + div + ") enrolled successfully!";
                }
                rsCheck.close();
                check.close();

            } else if ("bulk_add".equalsIgnoreCase(action)) {
                String bulkText = request.getParameter("bulk_students");
                String defaultDiv = request.getParameter("default_division");
                if (defaultDiv == null || defaultDiv.trim().isEmpty()) defaultDiv = "A";
                defaultDiv = defaultDiv.trim().toUpperCase();

                int addedCount = 0;
                int skippedCount = 0;

                if (bulkText != null && !bulkText.trim().isEmpty()) {
                    String[] lines = bulkText.split("\\r?\\n");
                    PreparedStatement check = con.prepareStatement("SELECT id FROM students WHERE roll_no=? AND division=?");
                    PreparedStatement ins = con.prepareStatement(
                        "INSERT INTO students (roll_no, name, division, parent_name, parent_email, parent_phone, preferred_language) VALUES (?, ?, ?, ?, ?, ?, ?)");

                    for (String line : lines) {
                        line = line.trim();
                        if (line.isEmpty() || line.startsWith("#")) continue;

                        // Supports format:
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
                                ResultSet rsC = check.executeQuery();
                                if (!rsC.next()) {
                                    ins.setInt(1, r);
                                    ins.setString(2, n);
                                    ins.setString(3, d);
                                    ins.setString(4, pName);
                                    ins.setString(5, pMail);
                                    ins.setString(6, pPhone);
                                    ins.setString(7, pLang);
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
                    successMsg = "Batch enrollment completed: " + addedCount + " students added (" + skippedCount + " skipped).";
                }

            } else if ("edit".equalsIgnoreCase(action)) {
                int id = Integer.parseInt(request.getParameter("id"));
                int roll = Integer.parseInt(request.getParameter("roll_no").trim());
                String name = request.getParameter("name").trim();
                String div = request.getParameter("division").trim().toUpperCase();

                String pName = request.getParameter("parent_name") != null ? request.getParameter("parent_name").trim() : "";
                String pEmail = request.getParameter("parent_email") != null ? request.getParameter("parent_email").trim() : "";
                String pPhone = request.getParameter("parent_phone") != null ? request.getParameter("parent_phone").trim() : "";
                String pLang = request.getParameter("preferred_language") != null ? request.getParameter("preferred_language").trim() : "English";
                if (pLang.isEmpty()) pLang = "English";

                String pNameVal = pName.isEmpty() ? null : pName;
                String pEmailVal = pEmail.isEmpty() ? null : pEmail;
                String pPhoneVal = pPhone.isEmpty() ? null : pPhone;

                PreparedStatement upd = con.prepareStatement(
                    "UPDATE students SET roll_no=?, name=?, division=?, parent_name=?, parent_email=?, parent_phone=?, preferred_language=? WHERE id=?");
                upd.setInt(1, roll);
                upd.setString(2, name);
                upd.setString(3, div);
                upd.setString(4, pNameVal);
                upd.setString(5, pEmailVal);
                upd.setString(6, pPhoneVal);
                upd.setString(7, pLang);
                upd.setInt(8, id);
                upd.executeUpdate();
                upd.close();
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

    // Filter by division
    String selectedDiv = request.getParameter("division_filter");
    if (selectedDiv == null || selectedDiv.trim().isEmpty()) {
        selectedDiv = "ALL";
    }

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
    <title>SmartAttend - MCA Student & Parent Directory</title>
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
            padding: 0.25rem 0.6rem;
            border-radius: 9999px;
            font-size: 0.75rem;
            font-weight: 700;
        }
        .lang-en { background: #eff6ff; color: #1d4ed8; border: 1px solid #bfdbfe; }
        .lang-kn { background: #fef3c7; color: #b45309; border: 1px solid #fde68a; }
        .lang-hi { background: #f3e8ff; color: #7e22ce; border: 1px solid #e9d5ff; }
        .lang-te { background: #ecfdf5; color: #047857; border: 1px solid #a7f3d0; }
        .lang-mr { background: #fff1f2; color: #be123c; border: 1px solid #fecdd3; }

        .search-box {
            position: relative;
            flex: 1;
            max-width: 360px;
        }
        .search-box i {
            position: absolute;
            left: 0.85rem;
            top: 50%;
            transform: translateY(-50%);
            color: var(--text-muted);
        }
        .search-box input {
            padding-left: 2.3rem;
            width: 100%;
        }
    </style>
</head>
<body>

    <!-- Professional Navbar -->
    <header class="navbar">
        <a href="<%= "admin".equalsIgnoreCase(role) ? "admin_home.jsp" : "teacher_home.jsp" %>" class="nav-brand">
            <div class="nav-logo">
                <i class="fa-solid fa-graduation-cap"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span><%= userDept %></span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <% if ("admin".equalsIgnoreCase(role)) { %>
                    <li><a href="admin_home.jsp" class="nav-link"><i class="fa-solid fa-chart-pie"></i> Admin Panel</a></li>
                <% } %>
                <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Attendance</a></li>
                <li><a href="manage_students.jsp" class="nav-link active"><i class="fa-solid fa-user-graduate"></i> Manage Students</a></li>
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

    <div class="container" style="max-width: 1200px; margin: 1.5rem auto; padding: 0 1rem;">

        <!-- Header Row -->
        <div style="display:flex; justify-content:space-between; align-items:flex-start; flex-wrap:wrap; gap:1rem; margin-bottom:1.5rem;">
            <div>
                <h2 style="font-size:1.6rem; font-weight:800; color:var(--text-main); margin-bottom:0.35rem;">
                    <i class="fa-solid fa-users" style="color:var(--primary);"></i> MCA Student & Parent Directory
                </h2>
                <p style="color:var(--text-muted); font-size:0.9rem;">
                    Manage enrolled MCA students, parent emergency contacts, and automated multi-lingual notification preferences.
                </p>
            </div>
            <div style="display:flex; gap:0.6rem; flex-wrap:wrap;">
                <button type="button" class="btn btn-outline" onclick="openBulkModal()">
                    <i class="fa-solid fa-file-import"></i> Bulk Import
                </button>
                <button type="button" class="btn btn-primary" onclick="openAddModal()">
                    <i class="fa-solid fa-user-plus"></i> Enroll Student
                </button>
            </div>
        </div>

        <% if (!successMsg.isEmpty()) { %>
            <div class="alert alert-success" style="margin-bottom:1.25rem;">
                <i class="fa-solid fa-circle-check"></i> <%= successMsg %>
            </div>
        <% } %>

        <% if (!errorMsg.isEmpty()) { %>
            <div class="alert alert-danger" style="margin-bottom:1.25rem;">
                <i class="fa-solid fa-triangle-exclamation"></i> <%= errorMsg %>
            </div>
        <% } %>

        <!-- Filter and Search Card -->
        <div class="card" style="margin-bottom:1.25rem; padding:1rem 1.25rem;">
            <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:1rem;">
                <div class="search-box">
                    <i class="fa-solid fa-magnifying-glass"></i>
                    <input type="text" id="searchInput" class="form-control" placeholder="Search student name, roll no, or parent..." onkeyup="filterStudentTable()">
                </div>

                <form method="get" id="filterForm" style="display:flex; align-items:center; gap:0.6rem;">
                    <label style="font-size:0.85rem; font-weight:700; color:var(--text-muted);"><i class="fa-solid fa-filter"></i> Division:</label>
                    <select name="division_filter" class="form-control" style="width:130px; font-weight:600;" onchange="document.getElementById('filterForm').submit()">
                        <option value="ALL" <%= "ALL".equalsIgnoreCase(selectedDiv) ? "selected" : "" %>>All Divisions</option>
                        <% for (String d : divisionsList) { %>
                            <option value="<%= d %>" <%= d.equalsIgnoreCase(selectedDiv) ? "selected" : "" %>>Division <%= d %></option>
                        <% } %>
                    </select>
                </form>
            </div>
        </div>

        <!-- Student Roster Table -->
        <div class="card" style="padding:0; overflow:hidden;">
            <div style="padding:1rem 1.25rem; background:#ffffff; border-bottom:1px solid var(--border-subtle); display:flex; justify-content:space-between; align-items:center;">
                <h3 style="font-size:1.05rem; font-weight:700; color:var(--text-main);">
                    <i class="fa-solid fa-user-graduate" style="color:var(--primary);"></i> Enrolled Students (<%= selectedDiv.equalsIgnoreCase("ALL") ? "All Divisions" : "Division " + selectedDiv %>)
                </h3>
                <span style="font-size:0.8rem; color:var(--text-muted); background:#f8fafc; padding:0.25rem 0.65rem; border-radius:9999px; border:1px solid #e2e8f0;">
                    Live Database Records
                </span>
            </div>

            <div class="table-responsive">
                <table class="table" id="studentsTable" style="width:100%; margin-bottom:0;">
                    <thead>
                        <tr style="background:#f8fafc;">
                            <th style="width:80px;">Roll</th>
                            <th>Student Full Name</th>
                            <th style="width:110px;">Division</th>
                            <th>Parent Details & Contact</th>
                            <th style="width:140px;">Alert Language</th>
                            <th style="width:140px;">Attendance %</th>
                            <th style="width:110px; text-align:right;">Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            boolean hasStudents = false;
                            try {
                                String query = "SELECT s.*, "
                                             + "(SELECT COUNT(*) FROM attendance a WHERE a.student_id = s.id) as total_lectures, "
                                             + "(SELECT COUNT(*) FROM attendance a WHERE a.student_id = s.id AND a.status = 'Present') as present_lectures "
                                             + "FROM students s ";
                                if (!"ALL".equalsIgnoreCase(selectedDiv)) {
                                    query += "WHERE s.division = ? ";
                                }
                                query += "ORDER BY s.division ASC, s.roll_no ASC";

                                PreparedStatement ps = con.prepareStatement(query);
                                if (!"ALL".equalsIgnoreCase(selectedDiv)) {
                                    ps.setString(1, selectedDiv);
                                }
                                ResultSet rs = ps.executeQuery();

                                while (rs.next()) {
                                    hasStudents = true;
                                    int sid = rs.getInt("id");
                                    int sroll = rs.getInt("roll_no");
                                    String sname = rs.getString("name");
                                    String sdiv = rs.getString("division");
                                    String pNameRaw = rs.getString("parent_name");
                                    String pMailRaw = rs.getString("parent_email");
                                    String pPhoneRaw = rs.getString("parent_phone");
                                    String pLang = rs.getString("preferred_language");
                                    if (pLang == null || pLang.trim().isEmpty()) pLang = "English";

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
                                    <div class="student-avatar"><%= initials %></div>
                                    <div>
                                        <div style="font-weight:700; color:var(--text-main); font-size:0.95rem;"><%= sname %></div>
                                    </div>
                                </div>
                            </td>
                            <td>
                                <span class="badge" style="background:#eff6ff; color:#2563eb; border:1px solid #bfdbfe; font-weight:700;">
                                    Division <%= sdiv %>
                                </span>
                            </td>
                            <td>
                                <% if (pNameRaw != null && !pNameRaw.trim().isEmpty()) { %>
                                    <div>
                                        <span style="font-weight:600; color:#1e293b;"><i class="fa-solid fa-user-shield" style="color:#6366f1;"></i> <%= pNameRaw %></span>
                                        <div style="font-size:0.8rem; color:var(--text-muted); margin-top:2px;">
                                            <% if (pPhoneRaw != null && !pPhoneRaw.trim().isEmpty()) { %>
                                                <span><i class="fa-solid fa-phone" style="color:#10b981;"></i> <%= pPhoneRaw %></span>
                                            <% } %>
                                            <% if (pMailRaw != null && !pMailRaw.trim().isEmpty()) { %>
                                                <span style="margin-left:0.5rem;"><i class="fa-solid fa-envelope" style="color:#3b82f6;"></i> <%= pMailRaw %></span>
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
                            <td style="text-align: right;">
                                <button type="button" class="btn btn-outline btn-sm" onclick="openEditModal(<%= sid %>, <%= sroll %>, '<%= sname.replace("'", "\\'") %>', '<%= sdiv %>', '<%= pNameRaw != null ? pNameRaw.replace("'", "\\'") : "" %>', '<%= pMailRaw != null ? pMailRaw.replace("'", "\\'") : "" %>', '<%= pPhoneRaw != null ? pPhoneRaw.replace("'", "\\'") : "" %>', '<%= pLang %>')" title="Edit Student">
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

    </div>

    <!-- Enroll Student Modal -->
    <div class="modal-overlay" id="addModal">
        <div class="modal-box" style="max-width:540px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-user-plus" style="color:var(--primary);"></i> Enroll New MCA Student</h3>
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
                            <input type="text" name="name" id="addName" class="form-control" placeholder="e.g. Nagaraj Vatagal" required>
                        </div>
                    </div>

                    <div class="form-group">
                        <label for="addDiv"><i class="fa-solid fa-users-rectangle"></i> Class Division</label>
                        <input type="text" name="division" id="addDiv" class="form-control" value="<%= selectedDiv.equalsIgnoreCase("ALL") ? "A" : selectedDiv %>" required maxlength="10">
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
                <h3><i class="fa-solid fa-file-import" style="color:var(--primary);"></i> Bulk Import MCA Students</h3>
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
                    <div class="form-group">
                        <label for="defaultDiv"><i class="fa-solid fa-layer-group"></i> Default Division</label>
                        <input type="text" name="default_division" id="defaultDiv" class="form-control" value="A" style="width:120px;" maxlength="5">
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

                    <div class="form-group">
                        <label for="editDiv"><i class="fa-solid fa-users-rectangle"></i> Class Division</label>
                        <input type="text" name="division" id="editDiv" class="form-control" required maxlength="10">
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
                    <p style="font-size:0.95rem;">Are you sure you want to permanently remove <strong id="deleteStudentName"></strong> from the MCA roster?</p>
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
        function openEditModal(id, roll, name, div, pName, pMail, pPhone, pLang) {
            document.getElementById('editId').value = id;
            document.getElementById('editRoll').value = roll;
            document.getElementById('editName').value = name;
            document.getElementById('editDiv').value = div;
            document.getElementById('editParentName').value = pName || '';
            document.getElementById('editParentEmail').value = pMail || '';
            document.getElementById('editParentPhone').value = pPhone || '';
            document.getElementById('editLang').value = pLang || 'English';
            document.getElementById('editModal').classList.add('active');
        }
        function confirmDelete(id, name) {
            document.getElementById('deleteId').value = id;
            document.getElementById('deleteStudentName').innerText = name;
            document.getElementById('deleteModal').classList.add('active');
        }
        function closeModal(modalId) {
            document.getElementById(modalId).classList.remove('active');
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
