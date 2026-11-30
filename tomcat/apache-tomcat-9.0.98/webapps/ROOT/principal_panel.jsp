<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.Date" %>
<%@ page import="java.util.Calendar" %>
<%@ page import="java.text.SimpleDateFormat" %>
<%@ page import="java.util.List" %>
<%@ page import="java.util.ArrayList" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }

    String username = (String) session.getAttribute("username");

    // Load admin profile and department dynamically from database
    String adminFullName = "Dr. Manjula Sanjay Koti";
    String deptName = "Master of Computer Applications";
    String adminRole = "Dean & Principal, Dept. of MCA";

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

    int totalStudents = 0;
    int totalFaculty = 0;
    int totalSubjects = 0;
    try {
        if (con != null) {
            Statement st = con.createStatement();

            // Load settings
            ResultSet rsSet = st.executeQuery("SELECT setting_key, setting_value FROM college_settings");
            while (rsSet.next()) {
                String k = rsSet.getString("setting_key");
                String v = rsSet.getString("setting_value");
                if ("admin_name".equals(k)) adminFullName = v;
                if ("department_name".equals(k)) deptName = v;
                if ("admin_role".equals(k)) adminRole = v;
            }
            rsSet.close();

            ResultSet rs1 = st.executeQuery("SELECT COUNT(*) FROM students");
            if (rs1.next()) totalStudents = rs1.getInt(1);
            rs1.close();

            ResultSet rs2 = st.executeQuery("SELECT COUNT(*) FROM users WHERE role='teacher'");
            if (rs2.next()) totalFaculty = rs2.getInt(1);
            rs2.close();

            ResultSet rs3 = st.executeQuery("SELECT COUNT(*) FROM subjects");
            if (rs3.next()) totalSubjects = rs3.getInt(1);
            rs3.close();
            st.close();
        }
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - <%= adminFullName %> - Dean & Principal Portal</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
    <style>
        .chart-box {
            position: relative;
            height: 280px;
            width: 100%;
        }
    </style>
</head>
<body>

    <!-- Professional Navbar -->
    <header class="navbar">
        <a href="principal_panel.jsp" class="nav-brand">
            <div class="nav-logo" style="background:#f5f3ff; color:#7c3aed; border-color:#ddd6fe;">
                <i class="fa-solid fa-building-columns"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span><%= deptName %> (MCA)</span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="principal_panel.jsp" class="nav-link active"><i class="fa-solid fa-chart-pie"></i> Executive Overview</a></li>
                <li><a href="faculty_attendance.jsp" class="nav-link"><i class="fa-solid fa-user-check"></i> Faculty Attendance</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-users"></i> All Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-file-invoice"></i> Faculty Reports</a></li>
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

        <!-- Structured Executive Profile Card in Soft Pastel Purple -->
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
                                <i class="fa-solid fa-building-columns" style="color:#7c3aed;"></i> Department: <strong><%= deptName %> (MCA)</strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-regular fa-calendar-check" style="color:#7c3aed;"></i> Academic Session: <strong>2026 – 2027</strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-regular fa-clock" style="color:#7c3aed;"></i> Today: <strong><%= today %></strong>
                            </span>
                        </div>
                    </div>
                </div>

                <div class="profile-card-actions" style="display:flex; gap:0.6rem; flex-wrap:wrap;">
                    <a href="faculty_attendance.jsp" class="btn btn-primary">
                        <i class="fa-solid fa-user-check"></i> Take Faculty Attendance
                    </a>
                    <a href="parent_notifications.jsp" class="btn btn-outline">
                        <i class="fa-solid fa-envelope-open-text"></i> Parent Alerts
                    </a>
                    <a href="manage_students.jsp" class="btn btn-outline">
                        <i class="fa-solid fa-user-plus"></i> Manage Students
                    </a>
                    <button class="btn btn-outline" onclick="window.print()">
                        <i class="fa-solid fa-print"></i> Print Executive Summary
                    </button>
                </div>
            </div>
        </div>

        <!-- Date Selector Card in Soft Light Blue Tint -->
        <div class="card card-light-blue" style="padding:1.15rem 1.5rem; margin-bottom:1.5rem;">
            <form method="get" action="principal_panel.jsp" style="display:flex; align-items:center; gap:1rem; flex-wrap:wrap;">
                <label for="date" style="font-weight:700; color:#1e3a8a; font-size:0.92rem;">
                    <i class="fa-solid fa-calendar-day" style="color:var(--primary);"></i> Inspect Academic Date:
                </label>
                <input type="date" id="date" name="date" class="form-control" style="width:200px; background:#fff;" value="<%= today %>">
                <button type="submit" class="btn btn-primary btn-sm">
                    <i class="fa-solid fa-magnifying-glass"></i> View Analytics
                </button>
            </form>
        </div>

        <!-- Structured KPI Executive Cards in Light Color Tints -->
        <div class="stats-grid">
            <div class="stat-card stat-blue">
                <div class="stat-icon blue">
                    <i class="fa-solid fa-graduation-cap"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalStudents %></h3>
                    <p>Enrolled MCA Students</p>
                </div>
            </div>

            <div class="stat-card stat-purple">
                <div class="stat-icon purple">
                    <i class="fa-solid fa-chalkboard-user"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalFaculty %></h3>
                    <p>Active MCA Faculty</p>
                </div>
            </div>

            <div class="stat-card stat-amber">
                <div class="stat-icon amber">
                    <i class="fa-solid fa-book"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalSubjects %></h3>
                    <p>Curriculum Subjects</p>
                </div>
            </div>

            <div class="stat-card stat-green">
                <div class="stat-icon green">
                    <i class="fa-solid fa-building-circle-check"></i>
                </div>
                <div class="stat-info">
                    <h3 style="font-size:1.3rem;">Operational</h3>
                    <p>MySQL Database System</p>
                </div>
            </div>
        </div>

        <!-- Monthly Attendance Trend Chart with Pastel Lavender Header -->
        <div class="card">
            <div class="card-header" style="background:#faf5ff; border-bottom:1px solid #e9d5ff;">
                <h2><i class="fa-solid fa-chart-column" style="color:#7c3aed;"></i> MCA Monthly Daily Attendance Trend (%)</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">Day-by-day attendance across all subjects</span>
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
                            PreparedStatement psDay = con.prepareStatement(
                                "SELECT COUNT(*) AS total, SUM(status='P') AS present FROM attendance WHERE date=?");
                            psDay.setString(1, dayStr);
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

        <!-- MCA Faculty & Course Allocation Directory Card in Pastel Light Blue -->
        <div class="card card-light-blue" style="margin-bottom:1.5rem;">
            <div class="card-header">
                <h2><i class="fa-solid fa-chalkboard-user" style="color:var(--primary);"></i> MCA Faculty & Course Allocation Directory</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:700;">Live from Database</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table" style="background:#ffffff;">
                    <thead>
                        <tr>
                            <th>Subject / Course</th>
                            <th>Faculty Name</th>
                            <th>Faculty Username</th>
                            <th>Department</th>
                            <th style="text-align: right;">Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                PreparedStatement psFacDir = con.prepareStatement(
                                    "SELECT s.subject_name, s.faculty_name, s.faculty_username, s.department " +
                                    "FROM subjects s ORDER BY s.subject_name");
                                ResultSet rsFacDir = psFacDir.executeQuery();
                                while (rsFacDir.next()) {
                                    String sub = rsFacDir.getString("subject_name");
                                    String facName = rsFacDir.getString("faculty_name");
                                    String facUser = rsFacDir.getString("faculty_username");
                                    String fDept = rsFacDir.getString("department");
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td><span class="badge" style="background:#eff6ff; color:#1e40af; border:1px solid #bfdbfe;"><i class="fa-solid fa-user-tie"></i> <%= facName != null ? facName : "Assigned Faculty" %></span></td>
                            <td><code><%= facUser %></code></td>
                            <td><%= fDept %></td>
                            <td style="text-align: right;">
                                <a href="teacher_report.jsp?sub=<%= java.net.URLEncoder.encode(sub, "UTF-8") %>&show=1" class="btn btn-outline btn-sm">
                                    <i class="fa-solid fa-chart-line"></i> View Report
                                </a>
                            </td>
                        </tr>
                        <%
                                }
                                rsFacDir.close();
                                psFacDir.close();
                            } catch (Exception e) {}
                        %>
                    </tbody>
                </table>
            </div>
        </div>

        <!-- Department Subject Status Overview with Soft Blue Header -->
        <div class="card">
            <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                <h2><i class="fa-solid fa-table-cells" style="color:var(--primary);"></i> Department Subject Attendance Overview (<%= today %>)</h2>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th>Subject</th>
                            <th>Course Faculty</th>
                            <th>Total Students</th>
                            <th>Present</th>
                            <th>Absent</th>
                            <th>Attendance %</th>
                            <th style="text-align: right;">Reporting Status</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                PreparedStatement subPS = con.prepareStatement("SELECT subject_name, faculty_name FROM subjects ORDER BY subject_name");
                                ResultSet subRS = subPS.executeQuery();

                                while (subRS.next()) {
                                    String sub = subRS.getString("subject_name");
                                    String fName = subRS.getString("faculty_name");

                                    PreparedStatement curPS = con.prepareStatement(
                                        "SELECT COUNT(*) AS total, SUM(status='P') AS present, SUM(status='A') AS absent FROM attendance WHERE date=? AND subject=?");
                                    curPS.setString(1, today);
                                    curPS.setString(2, sub);
                                    ResultSet curRS = curPS.executeQuery();

                                    int tot = 0, pres = 0, abs = 0;
                                    if (curRS.next()) {
                                        tot = curRS.getInt("total");
                                        pres = curRS.getInt("present");
                                        abs = curRS.getInt("absent");
                                    }
                                    curRS.close();
                                    curPS.close();

                                    double pct = (tot > 0) ? (pres * 100.0 / tot) : 0.0;
                                    boolean taken = tot > 0;
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td><span style="font-weight:600; color:#475569;"><%= fName != null ? fName : "Faculty" %></span></td>
                            <td><span class="badge badge-info"><%= tot %></span></td>
                            <td><span class="badge badge-present"><%= pres %></span></td>
                            <td><span class="badge badge-absent"><%= abs %></span></td>
                            <td>
                                <% if (taken) { %>
                                    <strong style="color: <%= pct >= 75.0 ? "var(--success)" : "var(--danger)" %>;">
                                        <%= String.format("%.1f", pct) %>%
                                    </strong>
                                <% } else { %>
                                    <span style="color:var(--text-muted); font-size:0.85rem;">Not Taken Yet</span>
                                <% } %>
                            </td>
                            <td style="text-align: right;">
                                <% if (taken) { %>
                                    <span class="badge badge-present"><i class="fa-solid fa-check"></i> Recorded</span>
                                <% } else { %>
                                    <span class="badge badge-absent"><i class="fa-solid fa-clock"></i> Pending</span>
                                <% } %>
                            </td>
                        </tr>
                        <%
                                }
                                subRS.close();
                                subPS.close();
                            } catch (Exception e) {}
                        %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <script>
        const ctx = document.getElementById('monthlyAttendanceChart').getContext('2d');
        const labels = <%= sbLabels.toString() %>;
        const dataValues = <%= sbData.toString() %>;

        new Chart(ctx, {
            type: 'bar',
            data: {
                labels: labels,
                datasets: [{
                    label: 'Overall Daily Attendance Rate (%)',
                    data: dataValues,
                    backgroundColor: 'rgba(99, 102, 241, 0.65)',
                    borderColor: 'rgb(79, 70, 229)',
                    borderWidth: 1.5,
                    borderRadius: 4
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                scales: {
                    y: {
                        beginAtZero: true,
                        max: 100,
                        ticks: {
                            callback: function(value) { return value + "%"; }
                        }
                    }
                },
                plugins: {
                    legend: { display: false }
                }
            }
        });
    </script>
</body>
</html>