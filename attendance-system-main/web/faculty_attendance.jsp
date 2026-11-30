<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.List, java.util.ArrayList, java.util.Map, java.util.HashMap" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }

    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");

    // Only HOD / Admin Dr. Manjula Sanjay Koti can take faculty attendance
    if (!"principal".equalsIgnoreCase(role)) {
        response.sendRedirect("teacher_home.jsp");
        return;
    }

    String todayDate = new java.sql.Date(System.currentTimeMillis()).toString();
    String selectedDate = request.getParameter("date");
    if (selectedDate == null || selectedDate.trim().isEmpty()) {
        selectedDate = todayDate;
    }

    String message = "";
    boolean isSaved = false;

    // Handle Faculty Attendance Save
    if (request.getParameter("save_faculty") != null) {
        try {
            // Load all teachers
            PreparedStatement psFac = con.prepareStatement(
                "SELECT id, username, full_name, department FROM users WHERE role='teacher' ORDER BY full_name");
            ResultSet rsFac = psFac.executeQuery();

            PreparedStatement check = con.prepareStatement(
                "SELECT id FROM faculty_attendance WHERE faculty_id=? AND date=?");
            PreparedStatement ins = con.prepareStatement(
                "INSERT INTO faculty_attendance (faculty_id, faculty_username, faculty_name, department, date, status, remarks, marked_by) " +
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
            PreparedStatement upd = con.prepareStatement(
                "UPDATE faculty_attendance SET status=?, remarks=?, marked_by=? WHERE id=?");

            int countMarked = 0;
            while (rsFac.next()) {
                int facId = rsFac.getInt("id");
                String facUser = rsFac.getString("username");
                String facName = rsFac.getString("full_name") != null ? rsFac.getString("full_name") : facUser;
                String dept = rsFac.getString("department") != null ? rsFac.getString("department") : "Master of Computer Applications";

                String status = request.getParameter("status_" + facId);
                if (status == null || (!status.equals("P") && !status.equals("A") && !status.equals("L") && !status.equals("OD"))) {
                    status = "P";
                }
                String remarks = request.getParameter("remarks_" + facId);
                if (remarks == null) remarks = "";

                check.setInt(1, facId);
                check.setString(2, selectedDate);
                ResultSet rsCheck = check.executeQuery();

                if (rsCheck.next()) {
                    upd.setString(1, status);
                    upd.setString(2, remarks);
                    upd.setString(3, username);
                    upd.setInt(4, rsCheck.getInt("id"));
                    upd.executeUpdate();
                } else {
                    ins.setInt(1, facId);
                    ins.setString(2, facUser);
                    ins.setString(3, facName);
                    ins.setString(4, dept);
                    ins.setString(5, selectedDate);
                    ins.setString(6, status);
                    ins.setString(7, remarks);
                    ins.setString(8, username);
                    ins.executeUpdate();
                }
                rsCheck.close();
                countMarked++;
            }
            check.close();
            ins.close();
            upd.close();
            rsFac.close();
            psFac.close();

            isSaved = true;
            message = "Faculty attendance for " + selectedDate + " recorded successfully (" + countMarked + " faculty members)!";
        } catch (Exception e) {
            message = "Error recording faculty attendance: " + e.getMessage();
        }
    }

    // Load Faculty List & Existing Attendance
    List<Map<String, Object>> facultyList = new ArrayList<>();
    int presCount = 0, absCount = 0, leaveCount = 0, odCount = 0;

    try {
        String sql = "SELECT u.id, u.username, u.full_name, u.department, s.subject_name, fa.status, fa.remarks " +
                     "FROM users u " +
                     "LEFT JOIN subjects s ON u.username = s.faculty_username " +
                     "LEFT JOIN faculty_attendance fa ON u.id = fa.faculty_id AND fa.date = ? " +
                     "WHERE u.role='teacher' ORDER BY u.full_name";
        PreparedStatement ps = con.prepareStatement(sql);
        ps.setString(1, selectedDate);
        ResultSet rs = ps.executeQuery();

        while (rs.next()) {
            Map<String, Object> f = new HashMap<>();
            f.put("id", rs.getInt("id"));
            f.put("username", rs.getString("username"));
            f.put("full_name", rs.getString("full_name") != null ? rs.getString("full_name") : rs.getString("username"));
            f.put("department", rs.getString("department") != null ? rs.getString("department") : "Master of Computer Applications");
            f.put("subject", rs.getString("subject_name") != null ? rs.getString("subject_name") : "MCA Faculty");
            
            String st = rs.getString("status");
            if (st == null || st.isEmpty()) st = "P";
            f.put("status", st);
            f.put("remarks", rs.getString("remarks") != null ? rs.getString("remarks") : "");

            if ("P".equals(st)) presCount++;
            else if ("A".equals(st)) absCount++;
            else if ("L".equals(st)) leaveCount++;
            else if ("OD".equals(st)) odCount++;

            facultyList.add(f);
        }
        rs.close();
        ps.close();
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Faculty Attendance Register - Dr. Manjula Sanjay Koti</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        .fac-avatar {
            width: 40px;
            height: 40px;
            border-radius: 10px;
            background: #ede9fe;
            color: #6d28d9;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-weight: 800;
            font-size: 0.95rem;
            margin-right: 0.75rem;
            border: 1px solid #ddd6fe;
        }

        .fac-toggle-group {
            display: inline-flex;
            background: #f1f5f9;
            border: 1px solid #cbd5e1;
            padding: 2px;
            border-radius: 8px;
            gap: 2px;
        }

        .fac-toggle-btn {
            border: none;
            background: transparent;
            padding: 0.4rem 0.75rem;
            border-radius: 6px;
            font-size: 0.82rem;
            font-weight: 800;
            cursor: pointer;
            transition: all 0.15s ease;
            color: #64748b;
        }

        .fac-toggle-btn.btn-p.active { background: #059669; color: #ffffff; }
        .fac-toggle-btn.btn-a.active { background: #dc2626; color: #ffffff; }
        .fac-toggle-btn.btn-l.active { background: #d97706; color: #ffffff; }
        .fac-toggle-btn.btn-od.active { background: #2563eb; color: #ffffff; }

        .row-absent { background-color: #fff1f2 !important; }
        .row-leave { background-color: #fffdf5 !important; }
        .row-od { background-color: #f0f9ff !important; }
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
                <span>Master of Computer Applications (MCA)</span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="principal_panel.jsp" class="nav-link"><i class="fa-solid fa-chart-pie"></i> Executive Overview</a></li>
                <li><a href="faculty_attendance.jsp" class="nav-link active"><i class="fa-solid fa-user-check"></i> Faculty Attendance</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-users"></i> All Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-file-invoice"></i> Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge" style="background:#f5f3ff; color:#6d28d9; border-color:#ddd6fe;">
                <div class="user-avatar" style="background:#7c3aed;"><i class="fa-solid fa-crown" style="font-size:0.7rem;"></i></div>
                <span>Dr. Manjula Sanjay Koti</span>
            </div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">

        <!-- Executive Header Profile Card in Soft Pastel Purple -->
        <div class="profile-card purple" style="margin-bottom:1.5rem;">
            <div class="profile-card-inner">
                <div class="profile-main-info">
                    <div class="profile-avatar-large purple">
                        <i class="fa-solid fa-user-check"></i>
                    </div>
                    <div class="profile-name-block">
                        <h1>
                            MCA Faculty Attendance Management
                            <span class="badge" style="background:#ffffff; color:#7c3aed; border-color:#ddd6fe; font-size:0.75rem;"><i class="fa-solid fa-crown"></i> Admin: Dr. Manjula Sanjay Koti</span>
                        </h1>
                        <div class="profile-meta-chips">
                            <span class="meta-chip">
                                <i class="fa-solid fa-building-columns" style="color:#7c3aed;"></i> Department: <strong>Master of Computer Applications (MCA)</strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-solid fa-chalkboard-user" style="color:#7c3aed;"></i> Total Course Faculty: <strong><%= facultyList.size() %> Professors</strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-regular fa-calendar-check" style="color:#7c3aed;"></i> Date: <strong><%= selectedDate %></strong>
                            </span>
                        </div>
                    </div>
                </div>

                <div class="profile-card-actions">
                    <button class="btn btn-outline" onclick="window.print()">
                        <i class="fa-solid fa-print"></i> Print Faculty Register
                    </button>
                </div>
            </div>
        </div>

        <!-- Success Alert Notification -->
        <% if (isSaved) { %>
            <div class="card" style="background:#ecfdf5; border:1px solid #a7f3d0; color:#065f46; padding:1rem 1.25rem; margin-bottom:1.25rem; font-weight:700; display:flex; align-items:center; gap:0.6rem;">
                <i class="fa-solid fa-circle-check" style="font-size:1.2rem;"></i>
                <span><%= message %></span>
            </div>
        <% } %>

        <!-- Date Selector Card in Soft Light Blue Tint -->
        <div class="card card-light-blue" style="padding:1.15rem 1.5rem; margin-bottom:1.5rem;">
            <form method="get" action="faculty_attendance.jsp" style="display:flex; align-items:center; justify-content:space-between; flex-wrap:wrap; gap:1rem;">
                <div style="display:flex; align-items:center; gap:0.75rem;">
                    <label for="dateInput" style="font-weight:700; color:#1e3a8a; font-size:0.92rem;">
                        <i class="fa-solid fa-calendar-day" style="color:var(--primary);"></i> Faculty Attendance Date:
                    </label>
                    <input type="date" id="dateInput" name="date" class="form-control" style="width:180px; background:#fff;" value="<%= selectedDate %>">
                    <button type="submit" class="btn btn-primary btn-sm">
                        <i class="fa-solid fa-magnifying-glass"></i> Load Date
                    </button>
                </div>

                <div style="display:flex; gap:0.5rem; align-items:center;">
                    <span style="font-size:0.82rem; font-weight:700; color:#475569;">Batch Quick Actions:</span>
                    <button type="button" class="btn btn-outline btn-sm" onclick="markAllFaculty('P')" style="background:#ecfdf5; color:#065f46; border-color:#a7f3d0;">
                        <i class="fa-solid fa-check-double"></i> All Present
                    </button>
                    <button type="button" class="btn btn-outline btn-sm" onclick="markAllFaculty('L')" style="background:#fffdf5; color:#92400e; border-color:#fde68a;">
                        <i class="fa-solid fa-clock"></i> All Leave
                    </button>
                </div>
            </form>
        </div>

        <!-- KPI Status Cards Grid in Light Pastel Colors -->
        <div class="stats-grid">
            <div class="stat-card stat-blue">
                <div class="stat-icon blue">
                    <i class="fa-solid fa-users"></i>
                </div>
                <div class="stat-info">
                    <h3 id="statTotal"><%= facultyList.size() %></h3>
                    <p>Total MCA Faculty</p>
                </div>
            </div>

            <div class="stat-card stat-green">
                <div class="stat-icon green">
                    <i class="fa-solid fa-circle-check"></i>
                </div>
                <div class="stat-info">
                    <h3 id="statPresent"><%= presCount %></h3>
                    <p>Present Today</p>
                </div>
            </div>

            <div class="stat-card stat-rose">
                <div class="stat-icon red">
                    <i class="fa-solid fa-circle-xmark"></i>
                </div>
                <div class="stat-info">
                    <h3 id="statAbsent"><%= absCount %></h3>
                    <p>Absent Today</p>
                </div>
            </div>

            <div class="stat-card stat-amber">
                <div class="stat-icon amber">
                    <i class="fa-solid fa-calendar-xmark"></i>
                </div>
                <div class="stat-info">
                    <h3 id="statLeave"><%= leaveCount %> Leave / <%= odCount %> OD</h3>
                    <p>Leave & On-Duty</p>
                </div>
            </div>
        </div>

        <!-- Faculty Attendance Form & Table -->
        <form method="post" id="facAttendanceForm">
            <input type="hidden" name="date" value="<%= selectedDate %>">

            <div class="card">
                <div class="card-header" style="background:#faf5ff; border-bottom:1px solid #e9d5ff;">
                    <h2><i class="fa-solid fa-user-check" style="color:#7c3aed;"></i> Daily Faculty Roll Call (<%= selectedDate %>)</h2>
                    <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">
                        Mark Status: P (Present) | A (Absent) | L (Leave) | OD (On Duty)
                    </span>
                </div>
                <div class="table-responsive">
                    <table class="custom-table" id="facTable">
                        <thead>
                            <tr>
                                <th>Faculty Member</th>
                                <th>Assigned Course</th>
                                <th>Official Username</th>
                                <th style="text-align: center; width: 240px;">Attendance Status</th>
                                <th style="width: 250px;">Remarks / Note</th>
                            </tr>
                        </thead>
                        <tbody>
                            <%
                                for (Map<String, Object> f : facultyList) {
                                    int fid = (Integer) f.get("id");
                                    String fname = (String) f.get("full_name");
                                    String fuser = (String) f.get("username");
                                    String fsub = (String) f.get("subject");
                                    String fstatus = (String) f.get("status");
                                    String fremarks = (String) f.get("remarks");

                                    String initials = fname.length() >= 2 ? fname.substring(0, 2).toUpperCase() : fname.toUpperCase();
                                    String rowClass = "P".equals(fstatus) ? "" : ("A".equals(fstatus) ? "row-absent" : ("L".equals(fstatus) ? "row-leave" : "row-od"));
                            %>
                            <tr class="<%= rowClass %>" id="fac_row_<%= fid %>">
                                <td>
                                    <div style="display:flex; align-items:center;">
                                        <div class="fac-avatar"><%= initials %></div>
                                        <div>
                                            <strong style="font-size:0.95rem; color:#0f172a;"><%= fname %></strong>
                                            <div style="font-size:0.75rem; color:var(--text-muted);"><%= f.get("department") %></div>
                                        </div>
                                    </div>
                                </td>
                                <td>
                                    <span class="badge" style="background:#eff6ff; color:#1e40af; border:1px solid #bfdbfe;">
                                        <i class="fa-solid fa-book-bookmark"></i> <%= fsub %>
                                    </span>
                                </td>
                                <td><code><%= fuser %></code></td>
                                <td style="text-align: center;">
                                    <div class="fac-toggle-group">
                                        <input type="radio" name="status_<%= fid %>" id="fac_p_<%= fid %>" value="P" style="display:none;" <%= "P".equals(fstatus) ? "checked" : "" %>>
                                        <button type="button" class="fac-toggle-btn btn-p <%= "P".equals(fstatus) ? "active" : "" %>" onclick="setFacStatus(<%= fid %>, 'P')">P</button>

                                        <input type="radio" name="status_<%= fid %>" id="fac_a_<%= fid %>" value="A" style="display:none;" <%= "A".equals(fstatus) ? "checked" : "" %>>
                                        <button type="button" class="fac-toggle-btn btn-a <%= "A".equals(fstatus) ? "active" : "" %>" onclick="setFacStatus(<%= fid %>, 'A')">A</button>

                                        <input type="radio" name="status_<%= fid %>" id="fac_l_<%= fid %>" value="L" style="display:none;" <%= "L".equals(fstatus) ? "checked" : "" %>>
                                        <button type="button" class="fac-toggle-btn btn-l <%= "L".equals(fstatus) ? "active" : "" %>" onclick="setFacStatus(<%= fid %>, 'L')">L</button>

                                        <input type="radio" name="status_<%= fid %>" id="fac_od_<%= fid %>" value="OD" style="display:none;" <%= "OD".equals(fstatus) ? "checked" : "" %>>
                                        <button type="button" class="fac-toggle-btn btn-od <%= "OD".equals(fstatus) ? "active" : "" %>" onclick="setFacStatus(<%= fid %>, 'OD')">OD</button>
                                    </div>
                                </td>
                                <td>
                                    <input type="text" name="remarks_<%= fid %>" class="form-control" style="font-size:0.82rem; padding:0.4rem 0.65rem;" placeholder="Optional remarks..." value="<%= fremarks %>">
                                </td>
                            </tr>
                            <% } %>
                        </tbody>
                    </table>
                </div>
            </div>

            <!-- Sticky Bottom Save Action Bar -->
            <div class="sticky-action-bar">
                <div class="action-bar-stats">
                    <span style="font-weight:700; color:#1e3a8a;">
                        <i class="fa-solid fa-shield-check" style="color:var(--primary);"></i> 
                        Executive Authorization: <strong>Dr. Manjula Sanjay Koti (HOD)</strong>
                    </span>
                </div>
                <div>
                    <button type="submit" name="save_faculty" value="1" class="btn btn-primary" style="padding:0.75rem 2rem; font-size:1rem;">
                        <i class="fa-solid fa-floppy-disk"></i> Save Faculty Attendance
                    </button>
                </div>
            </div>

        </form>

        <!-- Cumulative Monthly Faculty Attendance Performance Register -->
        <div class="card card-light-purple" style="margin-top:2rem;">
            <div class="card-header">
                <h2><i class="fa-solid fa-chart-pie" style="color:#7c3aed;"></i> Cumulative Faculty Attendance Ledger (Current Session)</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">Departmental Faculty Summary</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table" style="background:#ffffff;">
                    <thead>
                        <tr>
                            <th>Professor Name</th>
                            <th>Course Taught</th>
                            <th>Total Days Marked</th>
                            <th>Present Days</th>
                            <th>Leave Days</th>
                            <th>Attendance Rate</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                PreparedStatement psSummary = con.prepareStatement(
                                    "SELECT fa.faculty_name, s.subject_name, COUNT(*) AS tot, " +
                                    "SUM(CASE WHEN fa.status IN ('P', 'OD') THEN 1 ELSE 0 END) AS pres, " +
                                    "SUM(CASE WHEN fa.status = 'L' THEN 1 ELSE 0 END) AS lve " +
                                    "FROM faculty_attendance fa " +
                                    "LEFT JOIN users u ON fa.faculty_id = u.id " +
                                    "LEFT JOIN subjects s ON u.username = s.faculty_username " +
                                    "GROUP BY fa.faculty_name, s.subject_name ORDER BY fa.faculty_name");
                                ResultSet rsSum = psSummary.executeQuery();
                                boolean hasSum = false;
                                while (rsSum.next()) {
                                    hasSum = true;
                                    String pName = rsSum.getString("faculty_name");
                                    String pSub = rsSum.getString("subject_name");
                                    int t = rsSum.getInt("tot");
                                    int p = rsSum.getInt("pres");
                                    int l = rsSum.getInt("lve");
                                    double rate = (t > 0) ? (p * 100.0 / t) : 0.0;
                        %>
                        <tr>
                            <td><strong><%= pName %></strong></td>
                            <td><%= pSub != null ? pSub : "Faculty" %></td>
                            <td><span class="badge badge-info"><%= t %> days</span></td>
                            <td><span class="badge badge-present"><%= p %></span></td>
                            <td><span class="badge badge-absent" style="background:#fffbeb; color:#92400e; border-color:#fde68a;"><%= l %></span></td>
                            <td>
                                <strong style="color:<%= rate >= 75.0 ? "var(--success)" : "var(--danger)" %>;">
                                    <%= String.format("%.1f", rate) %>%
                                </strong>
                            </td>
                        </tr>
                        <%
                                }
                                rsSum.close();
                                psSummary.close();

                                if (!hasSum) {
                        %>
                        <tr>
                            <td colspan="6" style="text-align:center; padding:1.5rem; color:var(--text-muted);">
                                No past faculty attendance logs found yet. Save today's roll call above to populate this ledger!
                            </td>
                        </tr>
                        <% } } catch (Exception e) {} %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <script>
        function setFacStatus(facId, status) {
            const radP = document.getElementById('fac_p_' + facId);
            const radA = document.getElementById('fac_a_' + facId);
            const radL = document.getElementById('fac_l_' + facId);
            const radOD = document.getElementById('fac_od_' + facId);
            const row = document.getElementById('fac_row_' + facId);

            row.querySelectorAll('.fac-toggle-btn').forEach(btn => btn.classList.remove('active'));
            row.classList.remove('row-absent', 'row-leave', 'row-od');

            if (status === 'P') {
                radP.checked = true;
                row.querySelector('.btn-p').classList.add('active');
            } else if (status === 'A') {
                radA.checked = true;
                row.querySelector('.btn-a').classList.add('active');
                row.classList.add('row-absent');
            } else if (status === 'L') {
                radL.checked = true;
                row.querySelector('.btn-l').classList.add('active');
                row.classList.add('row-leave');
            } else if (status === 'OD') {
                radOD.checked = true;
                row.querySelector('.btn-od').classList.add('active');
                row.classList.add('row-od');
            }
            updateFacCounters();
        }

        function markAllFaculty(status) {
            const rows = document.querySelectorAll('#facTable tbody tr');
            rows.forEach(row => {
                const facId = row.id.replace('fac_row_', '');
                setFacStatus(facId, status);
            });
        }

        function updateFacCounters() {
            const rows = document.querySelectorAll('#facTable tbody tr');
            let total = rows.length;
            let pres = 0, abs = 0, lve = 0, od = 0;

            rows.forEach(row => {
                const facId = row.id.replace('fac_row_', '');
                if (document.getElementById('fac_p_' + facId).checked) pres++;
                else if (document.getElementById('fac_a_' + facId).checked) abs++;
                else if (document.getElementById('fac_l_' + facId).checked) lve++;
                else if (document.getElementById('fac_od_' + facId).checked) od++;
            });

            document.getElementById('statTotal').innerText = total;
            document.getElementById('statPresent').innerText = pres;
            document.getElementById('statAbsent').innerText = abs;
            document.getElementById('statLeave').innerText = lve + ' Leave / ' + od + ' OD';
        }
    </script>
</body>
</html>
