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
        Statement st = con.createStatement();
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
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Principal & Dean Dashboard</title>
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
                <span>Principal & Dean Portal</span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="principal_panel.jsp" class="nav-link active"><i class="fa-solid fa-chart-pie"></i> Executive Overview</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-users"></i> All Students</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-file-invoice"></i> Faculty Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge" style="background:#f5f3ff; color:#6d28d9; border-color:#ddd6fe;">
                <div class="user-avatar" style="background:#7c3aed;"><i class="fa-solid fa-crown" style="font-size:0.7rem;"></i></div>
                <span>Principal (<%= username %>)</span>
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
                            College Executive Administration
                            <span class="badge" style="background:#ffffff; color:#7c3aed; border-color:#ddd6fe; font-size:0.75rem;"><i class="fa-solid fa-shield-halved"></i> Principal & Dean Office</span>
                        </h1>
                        <div class="profile-meta-chips">
                            <span class="meta-chip">
                                <i class="fa-solid fa-building-columns" style="color:#7c3aed;"></i> Institution: <strong>Faculty of Engineering & Technology</strong>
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

                <div class="profile-card-actions">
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
                    <p>Total Enrolled Students</p>
                </div>
            </div>

            <div class="stat-card stat-purple">
                <div class="stat-icon purple">
                    <i class="fa-solid fa-chalkboard-user"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalFaculty %></h3>
                    <p>Active Faculty Members</p>
                </div>
            </div>

            <div class="stat-card stat-amber">
                <div class="stat-icon amber">
                    <i class="fa-solid fa-book"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalSubjects %></h3>
                    <p>Accredited Subjects</p>
                </div>
            </div>

            <div class="stat-card stat-green">
                <div class="stat-icon green">
                    <i class="fa-solid fa-building-circle-check"></i>
                </div>
                <div class="stat-info">
                    <h3 style="font-size:1.3rem;">Active</h3>
                    <p>System Operating Status</p>
                </div>
            </div>
        </div>

        <!-- Monthly Attendance Trend Chart with Pastel Lavender Header -->
        <div class="card">
            <div class="card-header" style="background:#faf5ff; border-bottom:1px solid #e9d5ff;">
                <h2><i class="fa-solid fa-chart-column" style="color:#7c3aed;"></i> Monthly Daily Attendance Trend (%)</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">Day-by-day college attendance for current month</span>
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
            </div>
        </div>

        <!-- Department Subject Status Overview with Soft Blue Header -->
        <div class="card">
            <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                <h2><i class="fa-solid fa-table-cells" style="color:var(--primary);"></i> Department Subject Status Overview (<%= today %>)</h2>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th>Subject</th>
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
                                PreparedStatement subPS = con.prepareStatement("SELECT subject_name FROM subjects ORDER BY subject_name");
                                ResultSet subRS = subPS.executeQuery();

                                while (subRS.next()) {
                                    String sub = subRS.getString("subject_name");

                                    PreparedStatement ps = con.prepareStatement(
                                        "SELECT COUNT(DISTINCT student_id) AS total, SUM(status='P') AS present, SUM(status='A') AS absent " +
                                        "FROM attendance WHERE date=? AND subject=?");
                                    ps.setString(1, today);
                                    ps.setString(2, sub);
                                    ResultSet rs = ps.executeQuery();

                                    int total = 0, present = 0, absent = 0;
                                    if (rs.next()) {
                                        total = rs.getInt("total");
                                        present = rs.getInt("present");
                                        absent = rs.getInt("absent");
                                    }
                                    rs.close();
                                    ps.close();

                                    boolean taken = total > 0;
                                    double rate = taken ? (present * 100.0 / total) : 0.0;
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td><%= taken ? total : "-" %></td>
                            <td><span class="badge <%= taken ? "badge-present" : "" %>"><%= taken ? present : "-" %></span></td>
                            <td><span class="badge <%= taken && absent > 0 ? "badge-absent" : "" %>"><%= taken ? absent : "-" %></span></td>
                            <td>
                                <% if (taken) { %>
                                    <strong style="color:<%= rate >= 75.0 ? "var(--success)" : "var(--danger)" %>;">
                                        <%= String.format("%.1f", rate) %>%
                                    </strong>
                                <% } else { %>
                                    <span style="color:var(--text-muted);">-</span>
                                <% } %>
                            </td>
                            <td style="text-align: right;">
                                <span class="badge <%= taken ? "badge-present" : "badge-warning" %>">
                                    <i class="fa-solid <%= taken ? "fa-circle-check" : "fa-clock" %>"></i>
                                    <%= taken ? "Recorded" : "Pending" %>
                                </span>
                            </td>
                        </tr>
                        <%
                                }
                                subRS.close();
                                subPS.close();
                            } catch (Exception e) {
                                out.println("<tr><td colspan='6' style='color:red;'>Error: " + e.getMessage() + "</td></tr>");
                            }
                        %>
                    </tbody>
                </table>
            </div>
        </div>

        <!-- Whole-day Absent Students in Soft Light Rose Tint -->
        <div class="card card-light-rose">
            <div class="card-header">
                <h2 style="color:#991b1b;"><i class="fa-solid fa-triangle-exclamation"></i> Whole-Day Absentees (<%= today %>)</h2>
                <span style="font-size:0.82rem; color:var(--text-muted);">Students absent in every lecture conducted on this date</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th style="width: 100px;">Roll No</th>
                            <th>Student Name</th>
                            <th>Division</th>
                            <th style="text-align: right;">Administrative Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                PreparedStatement countSubPS = con.prepareStatement("SELECT COUNT(DISTINCT subject) AS cnt FROM attendance WHERE date=?");
                                countSubPS.setString(1, today);
                                ResultSet countSubRS = countSubPS.executeQuery();
                                int takenSubjectsToday = 0;
                                if (countSubRS.next()) {
                                    takenSubjectsToday = countSubRS.getInt("cnt");
                                }
                                countSubRS.close();
                                countSubPS.close();

                                if (takenSubjectsToday > 0) {
                                    PreparedStatement psWhole = con.prepareStatement(
                                        "SELECT s.roll_no, s.name, s.division FROM students s " +
                                        "WHERE s.id IN ( " +
                                        "    SELECT a.student_id FROM attendance a " +
                                        "    WHERE a.date=? AND a.status='A' " +
                                        "    GROUP BY a.student_id HAVING COUNT(DISTINCT a.subject) = ? " +
                                        ") ORDER BY s.roll_no");
                                    psWhole.setString(1, today);
                                    psWhole.setInt(2, takenSubjectsToday);
                                    ResultSet rsWhole = psWhole.executeQuery();

                                    if (!rsWhole.isBeforeFirst()) {
                        %>
                        <tr>
                            <td colspan="4" style="text-align:center; padding:1.5rem; color:var(--success); font-weight:700;">
                                <i class="fa-solid fa-circle-check" style="font-size:1.5rem; display:block; margin-bottom:0.4rem;"></i>
                                No whole-day absentees reported for <%= today %>!
                            </td>
                        </tr>
                        <%
                                    } else {
                                        while (rsWhole.next()) {
                        %>
                        <tr>
                            <td><span class="badge badge-info">#<%= rsWhole.getInt("roll_no") %></span></td>
                            <td><strong style="color:var(--danger);"><%= rsWhole.getString("name") %></strong></td>
                            <td><span class="badge" style="background:#f1f5f9;">Div <%= rsWhole.getString("division") %></span></td>
                            <td style="text-align: right;">
                                <button class="btn btn-outline btn-sm" style="color:var(--danger); border-color:#fca5a5; background:#fff;" onclick="alert('Notification dispatched to registered parent phone/email for <%= rsWhole.getString("name").replace("'", "\\'") %>')">
                                    <i class="fa-solid fa-envelope"></i> Alert Parents
                                </button>
                            </td>
                        </tr>
                        <%
                                        }
                                    }
                                    rsWhole.close();
                                    psWhole.close();
                                } else {
                        %>
                        <tr>
                            <td colspan="4" style="text-align:center; padding:1.5rem; color:var(--text-muted);">
                                No attendance sessions have been submitted yet for <%= today %>.
                            </td>
                        </tr>
                        <%
                                }
                            } catch (Exception e) {}
                        %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <script>
        const ctx = document.getElementById('monthlyAttendanceChart').getContext('2d');
        const dayLabels = <%= daysList.toString() %>;
        const trendData = <%= presentPercentList.toString() %>;

        new Chart(ctx, {
            type: 'bar',
            data: {
                labels: dayLabels,
                datasets: [{
                    label: 'Attendance %',
                    data: trendData,
                    backgroundColor: 'rgba(79, 70, 229, 0.75)',
                    hoverBackgroundColor: 'rgba(79, 70, 229, 1)',
                    borderRadius: 6,
                    borderSkipped: false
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
                            callback: val => val + '%'
                        },
                        grid: {
                            color: '#f1f5f9'
                        }
                    },
                    x: {
                        grid: {
                            display: false
                        }
                    }
                },
                plugins: {
                    legend: { display: false },
                    tooltip: {
                        callbacks: {
                            label: ctx => ' Attendance: ' + ctx.parsed.y + '%'
                        }
                    }
                }
            }
        });
    </script>
</body>
</html>
