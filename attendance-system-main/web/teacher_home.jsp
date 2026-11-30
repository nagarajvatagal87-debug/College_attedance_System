<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }
    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");
    String todayDate = new java.sql.Date(System.currentTimeMillis()).toString();

    // Query teacher details and department from database
    String teacherFullName = "Prof. " + username;
    String departmentName = "Master of Computer Applications";
    String assignedSubject = "";

    int totalStudents = 0;
    int totalSubjects = 0;
    int sessionsToday = 0;

    try {
        if (con != null) {
            // Load full name and department
            PreparedStatement psUser = con.prepareStatement("SELECT full_name, department FROM users WHERE username=?");
            psUser.setString(1, username);
            ResultSet rsUser = psUser.executeQuery();
            if (rsUser.next()) {
                if (rsUser.getString("full_name") != null) teacherFullName = rsUser.getString("full_name");
                if (rsUser.getString("department") != null) departmentName = rsUser.getString("department");
            }
            rsUser.close();
            psUser.close();

            // Find assigned subject for this faculty
            PreparedStatement psSubAssigned = con.prepareStatement("SELECT subject_name FROM subjects WHERE faculty_username=?");
            psSubAssigned.setString(1, username);
            ResultSet rsSubAssigned = psSubAssigned.executeQuery();
            if (rsSubAssigned.next()) {
                assignedSubject = rsSubAssigned.getString("subject_name");
            }
            rsSubAssigned.close();
            psSubAssigned.close();

            // Metrics
            Statement st = con.createStatement();
            ResultSet rs1 = st.executeQuery("SELECT COUNT(*) FROM students");
            if (rs1.next()) totalStudents = rs1.getInt(1);
            rs1.close();

            ResultSet rs2 = st.executeQuery("SELECT COUNT(*) FROM subjects");
            if (rs2.next()) totalSubjects = rs2.getInt(1);
            rs2.close();

            PreparedStatement ps3 = con.prepareStatement("SELECT COUNT(DISTINCT subject) FROM attendance WHERE date=?");
            ps3.setString(1, todayDate);
            ResultSet rs3 = ps3.executeQuery();
            if (rs3.next()) sessionsToday = rs3.getInt(1);
            rs3.close();
            ps3.close();
            st.close();
        }
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - <%= teacherFullName %> Dashboard</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
</head>
<body>

    <!-- Professional Navbar -->
    <header class="navbar">
        <a href="teacher_home.jsp" class="nav-brand">
            <div class="nav-logo">
                <i class="fa-solid fa-graduation-cap"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span>MCA Attendance Management</span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="teacher_home.jsp" class="nav-link active"><i class="fa-solid fa-calendar-check"></i> Attendance</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-user-graduate"></i> Manage Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge" style="background:#eff6ff; border-color:#bfdbfe;">
                <div class="user-avatar"><%= username.substring(0, 1).toUpperCase() %></div>
                <span><%= teacherFullName %></span>
            </div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">

        <!-- Structured Faculty Profile Card in Soft Light Blue -->
        <div class="profile-card">
            <div class="profile-card-inner">
                <div class="profile-main-info">
                    <div class="profile-avatar-large">
                        <%= username.substring(0, 1).toUpperCase() %>
                    </div>
                    <div class="profile-name-block">
                        <h1>
                            Welcome, <%= teacherFullName %>
                            <span class="badge badge-info" style="font-size:0.75rem;"><i class="fa-solid fa-circle-check"></i> Course Faculty</span>
                        </h1>
                        <div class="profile-meta-chips">
                            <span class="meta-chip">
                                <i class="fa-solid fa-building-columns"></i> Department: <strong><%= departmentName %> (MCA)</strong>
                            </span>
                            <% if (!assignedSubject.isEmpty()) { %>
                                <span class="meta-chip" style="background:#eff6ff; border-color:#93c5fd; color:#1e40af;">
                                    <i class="fa-solid fa-book-bookmark"></i> Assigned Course: <strong><%= assignedSubject %></strong>
                                </span>
                            <% } %>
                            <span class="meta-chip">
                                <i class="fa-regular fa-calendar-check"></i> Session: <strong>2026 – 2027</strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-regular fa-clock"></i> Today: <strong><%= todayDate %></strong>
                            </span>
                        </div>
                    </div>
                </div>

                <div class="profile-card-actions">
                    <a href="manage_students.jsp" class="btn btn-outline btn-sm">
                        <i class="fa-solid fa-user-plus"></i> Add Students
                    </a>
                    <a href="teacher_report.jsp" class="btn btn-outline btn-sm">
                        <i class="fa-solid fa-file-lines"></i> Reports
                    </a>
                </div>
            </div>
        </div>

        <!-- Structured KPI Cards in Pastel Light Tints -->
        <div class="stats-grid">
            <div class="stat-card stat-blue">
                <div class="stat-icon blue">
                    <i class="fa-solid fa-users"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalStudents %></h3>
                    <p>Enrolled MCA Students</p>
                </div>
            </div>

            <div class="stat-card stat-purple">
                <div class="stat-icon purple">
                    <i class="fa-solid fa-book-open"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalSubjects %></h3>
                    <p>MCA Curriculum Subjects</p>
                </div>
            </div>

            <div class="stat-card stat-green">
                <div class="stat-icon green">
                    <i class="fa-solid fa-circle-check"></i>
                </div>
                <div class="stat-info">
                    <h3><%= sessionsToday %></h3>
                    <p>Sessions Conducted Today</p>
                </div>
            </div>

            <div class="stat-card stat-amber">
                <div class="stat-icon amber">
                    <i class="fa-regular fa-calendar-days"></i>
                </div>
                <div class="stat-info">
                    <h3 style="font-size:1.3rem;"><%= todayDate %></h3>
                    <p>Current Academic Date</p>
                </div>
            </div>
        </div>

        <!-- Grid Layout: Take Attendance Form & Quick Guide in Light Color Cards -->
        <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(360px, 1fr)); gap: 1.5rem; margin-bottom: 1.5rem;">
            
            <!-- Launch Attendance Card with Soft Sky Header -->
            <div class="card" style="margin-bottom:0;">
                <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                    <h2><i class="fa-solid fa-clipboard-check" style="color:var(--primary);"></i> Take Roll Call</h2>
                </div>
                <div class="card-body">
                    <form method="get" action="take_attendance.jsp">
                        
                        <div class="form-group">
                            <label for="date"><i class="fa-solid fa-calendar"></i> Attendance Date</label>
                            <input type="date" name="date" id="date" class="form-control" value="<%= todayDate %>" required>
                        </div>

                        <div class="form-group">
                            <label for="subject"><i class="fa-solid fa-book"></i> Course / Subject</label>
                            <select name="subject" id="subject" class="form-control" required>
                                <option value="">-- Choose MCA Subject --</option>
                                <%
                                    try {
                                        Statement stSub = con.createStatement();
                                        ResultSet rsSub = stSub.executeQuery("SELECT subject_name, faculty_name, faculty_username FROM subjects ORDER BY subject_name");
                                        while (rsSub.next()) {
                                            String sub = rsSub.getString("subject_name");
                                            String facName = rsSub.getString("faculty_name");
                                            String facUser = rsSub.getString("faculty_username");
                                            boolean isMine = username.equalsIgnoreCase(facUser);
                                %>
                                <option value="<%= sub %>" <%= isMine ? "selected" : "" %>>
                                    <%= sub %> <%= (facName != null && !facName.isEmpty()) ? "(" + facName + ")" : "" %> <%= isMine ? "★" : "" %>
                                </option>
                                <%
                                        }
                                        rsSub.close();
                                        stSub.close();
                                    } catch (Exception e) {}
                                %>
                            </select>
                        </div>

                        <div class="form-group">
                            <label for="division"><i class="fa-solid fa-users-rectangle"></i> Class Division</label>
                            <select name="division" id="division" class="form-control" required>
                                <%
                                    boolean hasDiv = false;
                                    try {
                                        Statement stD = con.createStatement();
                                        ResultSet rsD = stD.executeQuery("SELECT DISTINCT division FROM students ORDER BY division");
                                        while (rsD.next()) {
                                            hasDiv = true;
                                            String d = rsD.getString("division");
                                %>
                                <option value="<%= d %>" <%= "A".equalsIgnoreCase(d) ? "selected" : "" %>>Division <%= d %></option>
                                <%
                                        }
                                        rsD.close();
                                        stD.close();
                                    } catch (Exception e) {}

                                    if (!hasDiv) {
                                %>
                                <option value="A" selected>Division A</option>
                                <option value="B">Division B</option>
                                <% } %>
                            </select>
                        </div>

                        <button type="submit" class="btn btn-primary" style="width:100%; padding:0.85rem; font-size:1rem; margin-top:0.5rem;">
                            <i class="fa-solid fa-arrow-right"></i> Start Roll Call
                        </button>
                    </form>
                </div>
            </div>

            <!-- Quick Features Card in Soft Light Amber Tint -->
            <div class="card card-light-amber" style="margin-bottom:0;">
                <div class="card-header">
                    <h2><i class="fa-solid fa-lightbulb" style="color:var(--warning);"></i> MCA Classroom Roll Call Guidelines</h2>
                </div>
                <div class="card-body">
                    <ul style="list-style:none; display:flex; flex-direction:column; gap:1.25rem;">
                        <li style="display:flex; gap:1rem; align-items:flex-start;">
                            <div style="background:#ffffff; color:var(--success); border:1px solid #bbf7d0; width:38px; height:38px; border-radius:8px; display:flex; align-items:center; justify-content:center; flex-shrink:0;">
                                <i class="fa-solid fa-bolt"></i>
                            </div>
                            <div>
                                <strong style="font-size:0.95rem; color:var(--text-main);">Rapid 1-Click Roll Call</strong>
                                <p style="font-size:0.85rem; color:var(--text-muted); margin-top:0.2rem;">All enrolled students load as 'Present' by default. Tap 'A' for absentees to finish marking in under 30 seconds.</p>
                            </div>
                        </li>

                        <li style="display:flex; gap:1rem; align-items:flex-start;">
                            <div style="background:#ffffff; color:var(--primary); border:1px solid #bfdbfe; width:38px; height:38px; border-radius:8px; display:flex; align-items:center; justify-content:center; flex-shrink:0;">
                                <i class="fa-solid fa-user-pen"></i>
                            </div>
                            <div>
                                <strong style="font-size:0.95rem; color:var(--text-main);">Manage Student Roster</strong>
                                <p style="font-size:0.85rem; color:var(--text-muted); margin-top:0.2rem;">Need to enroll students or import a batch list? Manage your roster anytime in <a href="manage_students.jsp" style="color:var(--primary); font-weight:700;">Manage Students</a>.</p>
                            </div>
                        </li>

                        <li style="display:flex; gap:1rem; align-items:flex-start;">
                            <div style="background:#ffffff; color:var(--warning); border:1px solid #fde68a; width:38px; height:38px; border-radius:8px; display:flex; align-items:center; justify-content:center; flex-shrink:0;">
                                <i class="fa-solid fa-shield-halved"></i>
                            </div>
                            <div>
                                <strong style="font-size:0.95rem; color:var(--text-main);">75% University Mandatory Compliance</strong>
                                <p style="font-size:0.85rem; color:var(--text-muted); margin-top:0.2rem;">All records contribute directly to university exam eligibility monitored by Head of Dept <strong>Dr. Manjula Sanjay Koti</strong>.</p>
                            </div>
                        </li>
                    </ul>
                </div>
            </div>
        </div>

        <!-- Today's Attendance Sessions Overview Table with Soft Light Green Header -->
        <div class="card">
            <div class="card-header" style="background:#f0fdf4; border-bottom:1px solid #bbf7d0;">
                <h2><i class="fa-solid fa-list-check" style="color:var(--success);"></i> Today's Conducted Sessions (<%= todayDate %>)</h2>
                <a href="teacher_report.jsp?rdate=<%= todayDate %>&show=1" class="btn btn-outline btn-sm">Full Report</a>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th>Subject</th>
                            <th>Total Students</th>
                            <th>Present</th>
                            <th>Absent</th>
                            <th>Attendance Rate</th>
                            <th style="text-align: right;">Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            boolean hasTodayData = false;
                            try {
                                PreparedStatement psToday = con.prepareStatement(
                                    "SELECT a.subject, COUNT(*) as total, SUM(CASE WHEN a.status='P' THEN 1 ELSE 0 END) as pres, " +
                                    "SUM(CASE WHEN a.status='A' THEN 1 ELSE 0 END) as abs " +
                                    "FROM attendance a WHERE a.date=? GROUP BY a.subject ORDER BY a.subject");
                                psToday.setString(1, todayDate);
                                ResultSet rsToday = psToday.executeQuery();

                                while (rsToday.next()) {
                                    hasTodayData = true;
                                    String sub = rsToday.getString("subject");
                                    int tot = rsToday.getInt("total");
                                    int pres = rsToday.getInt("pres");
                                    int ab = rsToday.getInt("abs");
                                    double pct = (tot > 0) ? (pres * 100.0 / tot) : 0;
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td><span class="badge badge-info"><%= tot %></span></td>
                            <td><span class="badge badge-present"><%= pres %></span></td>
                            <td><span class="badge badge-absent"><%= ab %></span></td>
                            <td>
                                <strong style="color:<%= pct >= 75.0 ? "var(--success)" : "var(--danger)" %>;">
                                    <%= String.format("%.1f", pct) %>%
                                </strong>
                            </td>
                            <td style="text-align: right;">
                                <a href="take_attendance.jsp?date=<%= todayDate %>&subject=<%= java.net.URLEncoder.encode(sub, "UTF-8") %>&division=A" class="btn btn-outline btn-sm">
                                    <i class="fa-solid fa-pen-to-square"></i> Edit
                                </a>
                            </td>
                        </tr>
                        <%
                                }
                                rsToday.close();
                                psToday.close();
                            } catch (Exception e) {}

                            if (!hasTodayData) {
                        %>
                        <tr>
                            <td colspan="6" style="text-align:center; padding:2rem; color:var(--text-muted);">
                                <i class="fa-regular fa-clipboard" style="font-size:2rem; margin-bottom:0.5rem; display:block; opacity:0.5;"></i>
                                No attendance sessions have been conducted yet today. Select your MCA subject above to start roll call!
                            </td>
                        </tr>
                        <% } %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

</body>
</html>