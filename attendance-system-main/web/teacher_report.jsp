<%@ page import="java.sql.*,java.text.SimpleDateFormat,java.util.Date" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }
    String username = (String) session.getAttribute("username");

    String rdate = request.getParameter("rdate");
    if (rdate == null || rdate.trim().isEmpty()) {
        rdate = new java.sql.Date(System.currentTimeMillis()).toString();
    }
    String showSub = request.getParameter("subject");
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

    <!-- Professional Navbar -->
    <header class="navbar">
        <a href="teacher_home.jsp" class="nav-brand">
            <div class="nav-logo">
                <i class="fa-solid fa-graduation-cap"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span>Master of Computer Applications (MCA)</span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Attendance</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-user-graduate"></i> Manage Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link active"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge">
                <div class="user-avatar"><%= username.substring(0, 1).toUpperCase() %></div>
                <span><%= username %></span>
            </div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">

        <!-- Page Header & Print/Export Actions -->
        <div class="page-header">
            <div class="page-header-title">
                <h1>Attendance Analytics & Daily Reports</h1>
                <p>Examine class participation, subject performance, and absentee lists for <%= rdate %>.</p>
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

        <!-- Date Selector Card in Soft Sky Blue Tint -->
        <div class="card card-light-blue" style="padding:1.25rem 1.75rem; margin-bottom:1.5rem;">
            <form method="get" action="teacher_report.jsp" style="display:flex; align-items:center; gap:1rem; flex-wrap:wrap;">
                <label for="rdate" style="font-weight:700; color:#1e3a8a; font-size:0.95rem;">
                    <i class="fa-solid fa-calendar-day" style="color:var(--primary);"></i> Select Report Date:
                </label>
                <input type="date" name="rdate" id="rdate" class="form-control" style="width:200px; background:#fff;" value="<%= rdate %>" required>
                <button type="submit" class="btn btn-primary">
                    <i class="fa-solid fa-magnifying-glass"></i> Generate Report
                </button>
            </form>
        </div>

        <%
            int totalEnrolled = 0;
            int totalPresentCount = 0;
            int totalAbsentCount = 0;
            int sessionsTakenCount = 0;
            double avgDayPercent = 0.0;
            boolean anyTaken = false;

            try {
                PreparedStatement avgPS = con.prepareStatement(
                    "SELECT COUNT(*) AS total, SUM(status='P') AS present, SUM(status='A') AS absent, " +
                    "COUNT(DISTINCT subject) as sessions " +
                    "FROM attendance WHERE date=?");
                avgPS.setString(1, rdate);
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
                avgRS.close();
                avgPS.close();
            } catch (Exception e) {}
        %>

        <!-- Day Summary KPI Cards in Pastel Light Colors -->
        <div class="stats-grid">
            <div class="stat-card <%= avgDayPercent >= 75.0 ? "stat-green" : "stat-rose" %>">
                <div class="stat-icon <%= avgDayPercent >= 75.0 ? "green" : "red" %>">
                    <i class="fa-solid fa-chart-pie"></i>
                </div>
                <div class="stat-info">
                    <h3><%= String.format("%.1f", avgDayPercent) %>%</h3>
                    <p>Daily Overall Attendance</p>
                </div>
            </div>

            <div class="stat-card stat-blue">
                <div class="stat-icon blue">
                    <i class="fa-solid fa-chalkboard"></i>
                </div>
                <div class="stat-info">
                    <h3><%= sessionsTakenCount %></h3>
                    <p>Sessions Conducted</p>
                </div>
            </div>

            <div class="stat-card stat-green">
                <div class="stat-icon green">
                    <i class="fa-solid fa-circle-check"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalPresentCount %></h3>
                    <p>Total Student Attendances</p>
                </div>
            </div>

            <div class="stat-card stat-rose">
                <div class="stat-icon red">
                    <i class="fa-solid fa-circle-xmark"></i>
                </div>
                <div class="stat-info">
                    <h3><%= totalAbsentCount %></h3>
                    <p>Total Absent Instances</p>
                </div>
            </div>
        </div>

        <!-- Subject Breakdown Table with Soft Blue Header -->
        <div class="card">
            <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                <h2><i class="fa-solid fa-table-list" style="color:var(--primary);"></i> Subject-Wise Attendance Breakdown</h2>
            </div>
            <div class="table-responsive">
                <table class="custom-table" id="reportTable">
                    <thead>
                        <tr>
                            <th>Subject</th>
                            <th>Total Students</th>
                            <th>Present</th>
                            <th>Absent</th>
                            <th>Attendance Rate</th>
                            <th>Status</th>
                            <th style="text-align: right;">Absentees</th>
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
                                        "SELECT COUNT(*) AS total, SUM(status='P') AS present, SUM(status='A') AS absent " +
                                        "FROM attendance WHERE date=? AND subject=?");
                                    ps.setString(1, rdate);
                                    ps.setString(2, sub);
                                    ResultSet rs = ps.executeQuery();

                                    if (rs.next()) {
                                        int total = rs.getInt("total");
                                        if (total == 0) {
                        %>
                        <tr>
                            <td><strong><%= sub %></strong></td>
                            <td style="color:var(--text-muted);">-</td>
                            <td style="color:var(--text-muted);">-</td>
                            <td style="color:var(--text-muted);">-</td>
                            <td style="color:var(--text-muted);">-</td>
                            <td><span class="badge badge-warning"><i class="fa-solid fa-clock"></i> Not Taken</span></td>
                            <td style="text-align: right;">
                                <a href="take_attendance.jsp?date=<%= rdate %>&subject=<%= java.net.URLEncoder.encode(sub, "UTF-8") %>&division=B" class="btn btn-outline btn-sm">
                                    <i class="fa-solid fa-plus"></i> Take Now
                                </a>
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
                                    <a href="teacher_report.jsp?rdate=<%= rdate %>&subject=<%= java.net.URLEncoder.encode(sub, "UTF-8") %>&showAbsent=1" class="btn btn-outline btn-sm" style="color:var(--danger); border-color:#fecaca;">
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
                                    rs.close();
                                    ps.close();
                                }
                                subRS.close();
                                subPS.close();
                            } catch (Exception e) {
                                out.println("<tr><td colspan='7' style='color:red;'>Error loading report: " + e.getMessage() + "</td></tr>");
                            }
                        %>
                    </tbody>
                </table>
            </div>
        </div>

        <!-- Subject Absentee Drill-down -->
        <%
            if (request.getParameter("showAbsent") != null && showSub != null) {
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
                            <th>Division</th>
                            <th>Status</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                PreparedStatement ps3 = con.prepareStatement(
                                    "SELECT s.roll_no, s.name, s.division FROM students s " +
                                    "JOIN attendance a ON s.id=a.student_id " +
                                    "WHERE a.date=? AND a.subject=? AND a.status='A' ORDER BY s.roll_no");
                                ps3.setString(1, rdate);
                                ps3.setString(2, showSub);
                                ResultSet rs3 = ps3.executeQuery();

                                if (!rs3.isBeforeFirst()) {
                                    out.println("<tr><td colspan='4' style='text-align:center; color:green;'>No absentees for this session!</td></tr>");
                                } else {
                                    while (rs3.next()) {
                        %>
                        <tr>
                            <td><span class="badge badge-info">#<%= rs3.getInt("roll_no") %></span></td>
                            <td><strong><%= rs3.getString("name") %></strong></td>
                            <td><span class="badge" style="background:#f1f5f9;">Div <%= rs3.getString("division") %></span></td>
                            <td><span class="badge badge-absent"><i class="fa-solid fa-xmark"></i> Absent</span></td>
                        </tr>
                        <%
                                    }
                                }
                                rs3.close();
                                ps3.close();
                            } catch (Exception e) {}
                        %>
                    </tbody>
                </table>
            </div>
        </div>
        <% } %>

        <!-- Whole-day Absent Students -->
        <% if (anyTaken) { %>
        <div class="card" style="border-left: 4px solid var(--warning);">
            <div class="card-header">
                <h2><i class="fa-solid fa-person-circle-exclamation" style="color:var(--warning);"></i> Whole-Day Absentees (<%= rdate %>)</h2>
                <span style="font-size:0.85rem; color:var(--text-muted);">Students absent across all conducted lectures today</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th style="width: 100px;">Roll No</th>
                            <th>Student Name</th>
                            <th>Division</th>
                            <th>Action Required</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                PreparedStatement psWholeDay = con.prepareStatement(
                                    "SELECT s.roll_no, s.name, s.division " +
                                    "FROM students s " +
                                    "WHERE s.id IN ( " +
                                    "    SELECT student_id " +
                                    "    FROM attendance " +
                                    "    WHERE date=? AND status='A' " +
                                    "    GROUP BY student_id " +
                                    "    HAVING COUNT(DISTINCT subject) = ? " +
                                    ") " +
                                    "ORDER BY s.roll_no");
                                psWholeDay.setString(1, rdate);
                                psWholeDay.setInt(2, sessionsTakenCount);
                                ResultSet rsWholeDay = psWholeDay.executeQuery();

                                if (!rsWholeDay.isBeforeFirst()) {
                        %>
                        <tr>
                            <td colspan="4" style="text-align:center; padding:1.5rem; color:var(--success); font-weight:700;">
                                <i class="fa-solid fa-shield-heart" style="font-size:1.5rem; display:block; margin-bottom:0.5rem;"></i>
                                No whole-day absentees today! Excellent student turn-out.
                            </td>
                        </tr>
                        <%
                                } else {
                                    while (rsWholeDay.next()) {
                        %>
                        <tr>
                            <td><span class="badge badge-info">#<%= rsWholeDay.getInt("roll_no") %></span></td>
                            <td><strong style="color:var(--danger);"><%= rsWholeDay.getString("name") %></strong></td>
                            <td><span class="badge" style="background:#f1f5f9;">Div <%= rsWholeDay.getString("division") %></span></td>
                            <td><span class="badge badge-warning"><i class="fa-solid fa-bell"></i> Send Absence Alert to Parent</span></td>
                        </tr>
                        <%
                                    }
                                }
                                rsWholeDay.close();
                                psWholeDay.close();
                            } catch (Exception e) {}
                        %>
                    </tbody>
                </table>
            </div>
        </div>
        <% } %>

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
