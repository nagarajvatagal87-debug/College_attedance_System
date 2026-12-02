<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, java.text.SimpleDateFormat, java.util.Date, java.util.List, java.util.ArrayList" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }
    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");
    boolean isPrincipal = "principal".equalsIgnoreCase(role);

    String userFullName = username;
    String userDept = "Master of Computer Applications";
    String institutionName = "College Attendance ERP";
    boolean isSuperAdmin = false;

    try {
        PreparedStatement psU = con.prepareStatement("SELECT full_name, department, is_super_admin FROM users WHERE username=?");
        psU.setString(1, username);
        ResultSet rsU = psU.executeQuery();
        if (rsU.next()) {
            if (rsU.getString("full_name") != null) userFullName = rsU.getString("full_name");
            if (rsU.getString("department") != null) userDept = rsU.getString("department");
            isSuperAdmin = rsU.getInt("is_super_admin") == 1;
        }
        rsU.close(); psU.close();

        Statement stC = con.createStatement();
        ResultSet rsC = stC.executeQuery("SELECT setting_key, setting_value FROM college_settings");
        while (rsC.next()) {
            if ("institution_name".equals(rsC.getString("setting_key")) && rsC.getString("setting_value") != null) {
                institutionName = rsC.getString("setting_value");
            }
        }
        rsC.close(); stC.close();
    } catch (Exception e) {}

    String rdate = request.getParameter("rdate");
    if (rdate == null || rdate.trim().isEmpty()) {
        rdate = new java.sql.Date(System.currentTimeMillis()).toString();
    }
    String showSub = request.getParameter("subject");
    String selectedDept = request.getParameter("dept_filter");
    if (!isPrincipal || !isSuperAdmin) {
        selectedDept = userDept;
    } else if (selectedDept == null || selectedDept.trim().isEmpty()) {
        selectedDept = "ALL";
    }

    List<String> deptsList = new ArrayList<>();
    try {
        Statement stDp = con.createStatement();
        ResultSet rsDp = stDp.executeQuery("SELECT dept_name FROM departments ORDER BY dept_name");
        while (rsDp.next()) deptsList.add(rsDp.getString("dept_name"));
        rsDp.close(); stDp.close();
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Attendance Analytics & Reports</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
</head>
<body>

    <header class="navbar">
        <a href="<%= isPrincipal ? "principal_panel.jsp" : "teacher_home.jsp" %>" class="nav-brand">
            <div class="nav-logo" style="<%= isPrincipal ? "background:#f5f3ff; color:#7c3aed; border-color:#ddd6fe;" : "" %>">
                <i class="fa-solid <%= isPrincipal ? "fa-building-columns" : "fa-graduation-cap" %>"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span><%= isPrincipal ? institutionName : userDept %></span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <% if (isPrincipal) { %>
                    <li><a href="principal_panel.jsp" class="nav-link"><i class="fa-solid fa-chart-pie"></i> Overview</a></li>
                    <li><a href="faculty_attendance.jsp" class="nav-link"><i class="fa-solid fa-user-check"></i> Faculty Attendance</a></li>
                    <li><a href="face_registration.jsp" class="nav-link"><i class="fa-solid fa-id-card-clip"></i> Face Registry</a></li>
                    <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-users"></i> Students</a></li>
                <% } else { %>
                    <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Dashboard</a></li>
                    <li><a href="ai_attendance.jsp" class="nav-link"><i class="fa-solid fa-camera"></i> AI Attendance</a></li>
                    <li><a href="face_registration.jsp" class="nav-link"><i class="fa-solid fa-id-card-clip"></i> Face Registration</a></li>
                    <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-user-graduate"></i> Manage Students</a></li>
                <% } %>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link active"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge" style="<%= isPrincipal ? "background:#f5f3ff; color:#6d28d9; border-color:#ddd6fe;" : "" %>">
                <div class="user-avatar" style="<%= isPrincipal ? "background:#7c3aed;" : "" %>"><%= username.substring(0, 1).toUpperCase() %></div>
                <span><%= userFullName %></span>
            </div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">

        <div class="page-header">
            <div class="page-header-title">
                <h1><%= isPrincipal ? "Full Institutional Attendance Reports" : "My Course Attendance Reports" %></h1>
                <p>Analyze <%= isPrincipal ? "faculty and student" : "your assigned course" %> attendance participation and absentee records for <%= rdate %>.</p>
            </div>
            <div class="page-header-actions">
                <button class="btn btn-outline" onclick="window.print()">
                    <i class="fa-solid fa-print"></i> Print Report
                </button>
                <button class="btn btn-primary" onclick="exportTableToCSV('attendance_report_<%= rdate %>.csv')">
                    <i class="fa-solid fa-file-excel"></i> Export to CSV
                </button>
            </div>
        </div>

        <!-- Date & Department Filter Card -->
        <div class="card card-light-blue" style="padding:1.25rem 1.75rem; margin-bottom:1.5rem;">
            <form method="get" action="teacher_report.jsp" style="display:flex; align-items:center; gap:1rem; flex-wrap:wrap;">
                <label for="rdate" style="font-weight:700; color:#1e3a8a; font-size:0.95rem;">
                    <i class="fa-solid fa-calendar-day" style="color:var(--primary);"></i> Report Date:
                </label>
                <input type="date" name="rdate" id="rdate" class="form-control" style="width:175px; background:#fff;" value="<%= rdate %>" required>

                <% if (isPrincipal && isSuperAdmin) { %>
                    <label for="dept_filter" style="font-weight:700; color:#1e3a8a; font-size:0.95rem;">
                        <i class="fa-solid fa-building-columns" style="color:var(--primary);"></i> Department:
                    </label>
                    <select name="dept_filter" id="dept_filter" class="form-control" style="min-width:210px; width:auto; background:#fff; font-weight:600;">
                        <option value="ALL" <%= "ALL".equalsIgnoreCase(selectedDept) ? "selected" : "" %>>All Departments</option>
                        <% for (String dp : deptsList) { %>
                            <option value="<%= dp %>" <%= dp.equalsIgnoreCase(selectedDept) ? "selected" : "" %>><%= dp %></option>
                        <% } %>
                    </select>
                <% } %>

                <button type="submit" class="btn btn-primary">
                    <i class="fa-solid fa-magnifying-glass"></i> Generate Report
                </button>
            </form>
        </div>

        <%
            int totalPresentCount = 0;
            int totalAbsentCount = 0;
            int sessionsTakenCount = 0;
            double avgDayPercent = 0.0;
            boolean anyTaken = false;

            try {
                String kpiSql;
                if (isPrincipal && "ALL".equalsIgnoreCase(selectedDept)) {
                    kpiSql = "SELECT COUNT(*) AS total, SUM(status='P') AS present, SUM(status='A') AS absent, COUNT(DISTINCT subject) as sessions FROM attendance WHERE date=?";
                } else if (isPrincipal) {
                    kpiSql = "SELECT COUNT(*) AS total, SUM(a.status='P') AS present, SUM(a.status='A') AS absent, COUNT(DISTINCT a.subject) as sessions FROM attendance a JOIN subjects s ON a.subject=s.subject_name WHERE a.date=? AND s.department=?";
                } else {
                    kpiSql = "SELECT COUNT(*) AS total, SUM(a.status='P') AS present, SUM(a.status='A') AS absent, COUNT(DISTINCT a.subject) as sessions FROM attendance a JOIN subjects s ON a.subject=s.subject_name WHERE a.date=? AND s.faculty_username=?";
                }
                PreparedStatement avgPS = con.prepareStatement(kpiSql);
                avgPS.setString(1, rdate);
                if (isPrincipal && !"ALL".equalsIgnoreCase(selectedDept)) avgPS.setString(2, selectedDept);
                else if (!isPrincipal) avgPS.setString(2, username);

                ResultSet avgRS = avgPS.executeQuery();
                if (avgRS.next()) {
                    totalPresentCount = avgRS.getInt("present");
                    totalAbsentCount = avgRS.getInt("absent");
                    sessionsTakenCount = avgRS.getInt("sessions");
                    int grandTotal = avgRS.getInt("total");
                    if (grandTotal > 0) {
                        anyTaken = true;
                        avgDayPercent = (totalPresentCount * 100.0) / grandTotal;
                    }
                }
                avgRS.close(); avgPS.close();
            } catch (Exception e) {}
        %>

        <!-- Day Summary KPI Cards -->
        <div class="stats-grid">
            <div class="stat-card <%= avgDayPercent >= 75.0 ? "stat-green" : "stat-rose" %>">
                <div class="stat-icon <%= avgDayPercent >= 75.0 ? "green" : "red" %>"><i class="fa-solid fa-chart-pie"></i></div>
                <div class="stat-info">
                    <h3><%= String.format("%.1f", avgDayPercent) %>%</h3>
                    <p>Daily Overall Rate</p>
                </div>
            </div>
            <div class="stat-card stat-blue">
                <div class="stat-icon blue"><i class="fa-solid fa-chalkboard"></i></div>
                <div class="stat-info">
                    <h3><%= sessionsTakenCount %></h3>
                    <p>Sessions Conducted</p>
                </div>
            </div>
            <div class="stat-card stat-green">
                <div class="stat-icon green"><i class="fa-solid fa-circle-check"></i></div>
                <div class="stat-info">
                    <h3><%= totalPresentCount %></h3>
                    <p>Present Markings</p>
                </div>
            </div>
            <div class="stat-card stat-rose">
                <div class="stat-icon red"><i class="fa-solid fa-circle-xmark"></i></div>
                <div class="stat-info">
                    <h3><%= totalAbsentCount %></h3>
                    <p>Absent Markings</p>
                </div>
            </div>
        </div>

        <!-- Subject Breakdown Table -->
        <div class="card">
            <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                <h2><i class="fa-solid fa-table-list" style="color:var(--primary);"></i> <%= isPrincipal ? "Department Subject-Wise Attendance" : "My Assigned Course Breakdown" %> (<%= rdate %>)</h2>
            </div>
            <div class="table-responsive">
                <table class="custom-table" id="reportTable">
                    <thead>
                        <tr>
                            <th>Subject</th>
                            <th>Faculty</th>
                            <th>Department</th>
                            <th>Total</th>
                            <th>Present</th>
                            <th>Absent</th>
                            <th>Rate</th>
                            <th>Status</th>
                            <th style="text-align: right;">Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                String subQ = isPrincipal
                                    ? ("SELECT subject_name, faculty_name, department FROM subjects " + (!"ALL".equalsIgnoreCase(selectedDept) ? "WHERE department=? " : "") + "ORDER BY department, subject_name")
                                    : "SELECT subject_name, faculty_name, department FROM subjects WHERE faculty_username=? ORDER BY subject_name";
                                PreparedStatement subPS = con.prepareStatement(subQ);
                                if (isPrincipal && !"ALL".equalsIgnoreCase(selectedDept)) subPS.setString(1, selectedDept);
                                else if (!isPrincipal) subPS.setString(1, username);
                                ResultSet subRS = subPS.executeQuery();

                                while (subRS.next()) {
                                    String sub = subRS.getString("subject_name");
                                    String fName = subRS.getString("faculty_name");
                                    String sDept = subRS.getString("department");

                                    PreparedStatement ps = con.prepareStatement(
                                        "SELECT COUNT(*) AS total, SUM(status='P') AS present, SUM(status='A') AS absent FROM attendance WHERE date=? AND subject=?");
                                    ps.setString(1, rdate);
                                    ps.setString(2, sub);
                                    ResultSet rs = ps.executeQuery();

                                    if (rs.next()) {
                                        int total = rs.getInt("total");
                                        if (total == 0) {
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td><%= fName != null ? fName : "Faculty" %></td>
                            <td><%= sDept %></td>
                            <td style="color:var(--text-muted);">-</td>
                            <td style="color:var(--text-muted);">-</td>
                            <td style="color:var(--text-muted);">-</td>
                            <td style="color:var(--text-muted);">-</td>
                            <td><span class="badge badge-warning"><i class="fa-solid fa-clock"></i> Not Taken</span></td>
                            <td style="text-align: right;">
                                <% if (isPrincipal) { %>
                                    <span class="badge badge-warning"><i class="fa-solid fa-user-clock"></i> Pending by Faculty</span>
                                <% } else { %>
                                    <a href="take_attendance.jsp?date=<%= rdate %>&subject=<%= java.net.URLEncoder.encode(sub, "UTF-8") %>&division=A" class="btn btn-outline btn-sm">
                                        <i class="fa-solid fa-plus"></i> Take Now
                                    </a>
                                <% } %>
                            </td>
                        </tr>
                        <%
                                        } else {
                                            int present = rs.getInt("present");
                                            int absent = rs.getInt("absent");
                                            double pct = (present * 100.0) / total;
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td><%= fName != null ? fName : "Faculty" %></td>
                            <td><%= sDept %></td>
                            <td><span class="badge badge-info"><%= total %></span></td>
                            <td><span class="badge badge-present"><%= present %></span></td>
                            <td><span class="badge badge-absent"><%= absent %></span></td>
                            <td>
                                <strong style="color:<%= pct >= 75.0 ? "var(--success)" : "var(--danger)" %>;">
                                    <%= String.format("%.1f", pct) %>%
                                </strong>
                            </td>
                            <td><span class="badge badge-present"><i class="fa-solid fa-check"></i> Taken</span></td>
                            <td style="text-align: right;">
                                <% if (absent > 0) { %>
                                    <a href="teacher_report.jsp?rdate=<%= rdate %>&dept_filter=<%= java.net.URLEncoder.encode(selectedDept, "UTF-8") %>&subject=<%= java.net.URLEncoder.encode(sub, "UTF-8") %>&showAbsent=1" class="btn btn-outline btn-sm" style="color:var(--danger); border-color:#fecaca;">
                                        <i class="fa-solid fa-users-slash"></i> View (<%= absent %>)
                                    </a>
                                <% } else { %>
                                    <span class="badge badge-present"><i class="fa-solid fa-thumbs-up"></i> 100% Present</span>
                                <% } %>
                            </td>
                        </tr>
                        <%
                                        }
                                    }
                                    rs.close(); ps.close();
                                }
                                subRS.close(); subPS.close();
                            } catch (Exception e) {
                                out.println("<tr><td colspan='9' style='color:red;'>Error loading report: " + e.getMessage() + "</td></tr>");
                            }
                        %>
                    </tbody>
                </table>
            </div>
        </div>

        <!-- Subject Absentee Drill-down -->
        <%
            if (request.getParameter("showAbsent") != null && showSub != null) {
                boolean allowedDrill = isPrincipal;
                if (!allowedDrill) {
                    try {
                        PreparedStatement psOwn = con.prepareStatement("SELECT 1 FROM subjects WHERE subject_name=? AND faculty_username=?");
                        psOwn.setString(1, showSub);
                        psOwn.setString(2, username);
                        ResultSet rsOwn = psOwn.executeQuery();
                        allowedDrill = rsOwn.next();
                        rsOwn.close(); psOwn.close();
                    } catch (Exception e) {}
                }
                if (allowedDrill) {
        %>
        <div class="card" style="border-left: 4px solid var(--danger);">
            <div class="card-header" style="background:#fff1f2;">
                <h2 style="color:#991b1b;"><i class="fa-solid fa-triangle-exclamation"></i> Absent Students for <%= showSub %> (<%= rdate %>)</h2>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th style="width: 100px;">Roll No</th>
                            <th>Student Name</th>
                            <th>Department</th>
                            <th>Division</th>
                            <th>Status</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                PreparedStatement ps3 = con.prepareStatement(
                                    "SELECT s.roll_no, s.name, s.department, s.division FROM students s " +
                                    "JOIN attendance a ON s.id=a.student_id " +
                                    "WHERE a.date=? AND a.subject=? AND a.status='A' ORDER BY s.division, s.roll_no");
                                ps3.setString(1, rdate);
                                ps3.setString(2, showSub);
                                ResultSet rs3 = ps3.executeQuery();
                                if (!rs3.isBeforeFirst()) {
                                    out.println("<tr><td colspan='5' style='text-align:center; color:green;'>No absentees for this session!</td></tr>");
                                } else {
                                    while (rs3.next()) {
                        %>
                        <tr>
                            <td><span class="badge badge-info">#<%= rs3.getInt("roll_no") %></span></td>
                            <td><strong><%= rs3.getString("name") %></strong></td>
                            <td><%= rs3.getString("department") %></td>
                            <td><span class="badge" style="background:#f1f5f9;">Div <%= rs3.getString("division") %></span></td>
                            <td><span class="badge badge-absent"><i class="fa-solid fa-xmark"></i> Absent</span></td>
                        </tr>
                        <%
                                    }
                                }
                                rs3.close(); ps3.close();
                            } catch (Exception e) {}
                        %>
                    </tbody>
                </table>
            </div>
        </div>
        <% } } %>

        <% if (isPrincipal) { %>
        <!-- HOD Full Faculty Attendance Report for Selected Date -->
        <div class="card card-light-purple" style="margin-top:1.5rem;">
            <div class="card-header">
                <h2><i class="fa-solid fa-user-check" style="color:#7c3aed;"></i> Faculty Attendance Status (<%= rdate %>)</h2>
                <a href="faculty_attendance.jsp?date=<%= rdate %>" class="btn btn-outline btn-sm" style="background:#fff;">Manage Faculty Attendance</a>
            </div>
            <div class="table-responsive">
                <table class="custom-table" style="background:#fff;">
                    <thead>
                        <tr>
                            <th>Faculty Name</th>
                            <th>Department</th>
                            <th>Email</th>
                            <th>Status on <%= rdate %></th>
                            <th>Remarks</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                String fq = "SELECT u.full_name, u.department, u.email, fa.status, fa.remarks " +
                                            "FROM users u LEFT JOIN faculty_attendance fa ON u.id=fa.faculty_id AND fa.date=? " +
                                            "WHERE u.role='teacher' " + (!"ALL".equalsIgnoreCase(selectedDept) ? "AND u.department=? " : "") +
                                            "ORDER BY u.department, u.full_name";
                                PreparedStatement psF = con.prepareStatement(fq);
                                psF.setString(1, rdate);
                                if (!"ALL".equalsIgnoreCase(selectedDept)) psF.setString(2, selectedDept);
                                ResultSet rsF = psF.executeQuery();
                                while (rsF.next()) {
                                    String st = rsF.getString("status");
                                    String bCls = "P".equals(st) || "OD".equals(st) ? "badge-present" : ("A".equals(st) ? "badge-absent" : "badge-warning");
                                    String lbl = st == null ? "Not Marked" : ("P".equals(st) ? "Present" : ("A".equals(st) ? "Absent" : ("L".equals(st) ? "Leave" : "On Duty")));
                        %>
                        <tr>
                            <td><strong><%= rsF.getString("full_name") %></strong></td>
                            <td><%= rsF.getString("department") %></td>
                            <td><%= rsF.getString("email") != null ? rsF.getString("email") : "Not set" %></td>
                            <td><span class="badge <%= bCls %>"><%= lbl %></span></td>
                            <td><%= rsF.getString("remarks") != null ? rsF.getString("remarks") : "-" %></td>
                        </tr>
                        <%
                                }
                                rsF.close(); psF.close();
                            } catch (Exception e) {}
                        %>
                    </tbody>
                </table>
            </div>
        </div>
        <% } %>

        <!-- AI Attendance Session History Ledger -->
        <div class="card" style="margin-top:1.5rem;">
            <div class="card-header" style="background:#eff6ff; border-bottom:1px solid #bfdbfe;">
                <h2 style="color:#1e3a8a;"><i class="fa-solid fa-camera" style="color:var(--primary);"></i> AI Face Attendance Sessions History</h2>
                <span style="font-size:0.8rem; color:#475569; font-weight:600;">Track live/finalized sessions & recognition accuracy</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th>Session #</th>
                            <th>Date</th>
                            <th>Subject</th>
                            <th>Dept / Sem / Div</th>
                            <th>Faculty</th>
                            <th>Present / Absent</th>
                            <th>AI Scans (Fail)</th>
                            <th>Status</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            boolean hasSess = false;
                            try {
                                String sSql = isPrincipal && "ALL".equalsIgnoreCase(selectedDept)
                                    ? "SELECT * FROM attendance_sessions ORDER BY id DESC LIMIT 30"
                                    : (isPrincipal
                                        ? "SELECT * FROM attendance_sessions WHERE department=? ORDER BY id DESC LIMIT 30"
                                        : "SELECT * FROM attendance_sessions WHERE faculty_username=? ORDER BY id DESC LIMIT 30");
                                PreparedStatement psSL = con.prepareStatement(sSql);
                                if (isPrincipal && !"ALL".equalsIgnoreCase(selectedDept)) psSL.setString(1, selectedDept);
                                else if (!isPrincipal) psSL.setString(1, username);
                                ResultSet rsSL = psSL.executeQuery();
                                while (rsSL.next()) {
                                    hasSess = true;
                                    String sst = rsSL.getString("status");
                        %>
                        <tr>
                            <td><strong>#<%= rsSL.getInt("id") %></strong></td>
                            <td><%= rsSL.getDate("session_date") %></td>
                            <td><strong><%= rsSL.getString("subject") %></strong></td>
                            <td><%= rsSL.getString("department") %> &bull; <%= rsSL.getString("semester") %> &bull; Div <%= rsSL.getString("division") %></td>
                            <td><%= rsSL.getString("faculty_name") != null ? rsSL.getString("faculty_name") : rsSL.getString("faculty_username") %></td>
                            <td><span class="badge badge-present"><%= rsSL.getInt("present_count") %> P</span> <span class="badge badge-absent"><%= rsSL.getInt("absent_count") %> A</span></td>
                            <td><%= rsSL.getInt("recognition_attempts") %> scans (<span style="color:#dc2626;"><%= rsSL.getInt("recognition_failures") %> fail</span>)</td>
                            <td><span class="badge <%= "FINALIZED".equals(sst) ? "badge-present" : ("ACTIVE".equals(sst) ? "badge-info" : "badge-absent") %>"><%= sst %></span></td>
                        </tr>
                        <%
                                }
                                rsSL.close(); psSL.close();
                            } catch (Exception e) {}
                            if (!hasSess) {
                        %>
                        <tr><td colspan="8" style="text-align:center; padding:1.5rem; color:var(--text-muted);">No AI attendance sessions conducted yet.</td></tr>
                        <% } %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <script>
        function exportTableToCSV(filename) {
            let csv = [];
            let rows = document.querySelectorAll("#reportTable tr");
            for (let i = 0; i < rows.length; i++) {
                let row = [], cols = rows[i].querySelectorAll("td, th");
                for (let j = 0; j < cols.length - 1; j++) {
                    let text = cols[j].innerText.replace(/"/g, '""').trim();
                    row.push('"' + text + '"');
                }
                csv.push(row.join(","));
            }
            let csvFile = new Blob([csv.join("\n")], { type: "text/csv" });
            let downloadLink = document.createElement("a");
            downloadLink.download = filename;
            downloadLink.href = window.URL.createObjectURL(csvFile);
            downloadLink.style.display = "none";
            document.body.appendChild(downloadLink);
            downloadLink.click();
            document.body.removeChild(downloadLink);
        }
    </script>
</body>
</html>
