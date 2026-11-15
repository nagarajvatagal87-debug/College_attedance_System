<%@ page import="java.sql.*" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }

    String username = (String) session.getAttribute("username");
    String date = request.getParameter("date");
    String subject = request.getParameter("subject");
    String division = request.getParameter("division");

    if (division == null || division.trim().isEmpty()) {
        division = "B";
    }

    if (date == null || subject == null) {
        response.sendRedirect("teacher_home.jsp");
        return;
    }

    String message = "";
    boolean isSaved = false;

    // Handle Form Submission (Save or Update)
    if (request.getParameter("save") != null) {
        try {
            PreparedStatement psStudents = con.prepareStatement(
                "SELECT id FROM students WHERE division=? ORDER BY roll_no");
            psStudents.setString(1, division);
            ResultSet rsStudents = psStudents.executeQuery();

            // Check if record exists
            PreparedStatement check = con.prepareStatement(
                "SELECT id FROM attendance WHERE date=? AND subject=? AND student_id=?");

            while (rsStudents.next()) {
                int id = rsStudents.getInt("id");
                String status = request.getParameter("status_" + id);
                if (status == null || (!status.equals("P") && !status.equals("A"))) {
                    status = "P"; // fallback default
                }

                check.setString(1, date);
                check.setString(2, subject);
                check.setInt(3, id);
                ResultSet rsCheck = check.executeQuery();

                if (rsCheck.next()) {
                    PreparedStatement upd = con.prepareStatement(
                        "UPDATE attendance SET status=?, marked_by=? WHERE id=?");
                    upd.setString(1, status);
                    upd.setString(2, username);
                    upd.setInt(3, rsCheck.getInt("id"));
                    upd.executeUpdate();
                    upd.close();
                } else {
                    PreparedStatement ins = con.prepareStatement(
                        "INSERT INTO attendance(student_id, date, subject, status, marked_by) VALUES(?,?,?,?,?)");
                    ins.setInt(1, id);
                    ins.setString(2, date);
                    ins.setString(3, subject);
                    ins.setString(4, status);
                    ins.setString(5, username);
                    ins.executeUpdate();
                    ins.close();
                }
                rsCheck.close();
            }
            check.close();
            rsStudents.close();
            psStudents.close();

            isSaved = true;
            message = "Attendance marked and saved successfully!";
        } catch (Exception e) {
            message = "Error saving attendance: " + e.getMessage();
        }
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Mark Attendance (<%= subject %>)</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        .roll-badge {
            background: #e2e8f0;
            color: #1e293b;
            font-weight: 800;
            padding: 0.35rem 0.75rem;
            border-radius: var(--radius-full);
            font-size: 0.85rem;
            display: inline-block;
            min-width: 42px;
            text-align: center;
        }

        .student-item {
            transition: background 0.15s ease;
        }

        .student-item.is-absent {
            background-color: #fff1f2 !important;
        }

        .student-avatar {
            width: 38px;
            height: 38px;
            border-radius: 50%;
            background: #e0e7ff;
            color: #4338ca;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-weight: 700;
            font-size: 0.85rem;
            margin-right: 0.75rem;
        }
    </style>
</head>
<body>

    <!-- Header Navbar -->
    <header class="navbar">
        <a href="teacher_home.jsp" class="nav-brand">
            <div class="nav-logo">
                <i class="fa-solid fa-graduation-cap"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span>College Attendance System</span>
            </div>
        </a>

        <div class="nav-user">
            <div class="user-badge">
                <div class="user-avatar"><%= username.substring(0, 1).toUpperCase() %></div>
                <span><%= username %></span>
            </div>
            <a href="teacher_home.jsp" class="btn btn-outline btn-sm"><i class="fa-solid fa-arrow-left"></i> Dashboard</a>
        </div>
    </header>

    <main class="main-content">

        <!-- Top Session Info Card in Soft Sky Blue Tint -->
        <div class="card card-light-blue" style="margin-bottom:1.5rem;">
            <div class="card-body" style="padding:1.4rem 1.75rem; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:1.25rem;">
                <div>
                    <span class="badge" style="background:#ffffff; color:var(--primary); border:1px solid #bfdbfe; font-size:0.8rem; font-weight:700; text-transform:uppercase; letter-spacing:0.04em;">
                        <i class="fa-solid fa-chalkboard-user"></i> Active Lecture Roll Call
                    </span>
                    <h1 style="font-size:1.6rem; font-weight:800; margin-top:0.4rem; color:#1e3a8a;"><%= subject %></h1>
                    <p style="font-size:0.92rem; color:var(--text-muted); margin-top:0.25rem;">
                        <i class="fa-regular fa-calendar" style="color:var(--primary);"></i> <strong>Date:</strong> <%= date %> &nbsp;|&nbsp; 
                        <i class="fa-solid fa-users-rectangle" style="color:var(--primary);"></i> <strong>Division:</strong> <%= division %>
                    </p>
                </div>
                <div>
                    <a href="teacher_home.jsp" class="btn btn-outline" style="background:#ffffff;">
                        <i class="fa-solid fa-arrow-left"></i> Change Subject / Date
                    </a>
                </div>
            </div>
        </div>

        <% if (isSaved) { %>
            <div class="card" style="background:#ecfdf5; border:1px solid #a7f3d0; padding:1.5rem; text-align:center; margin-bottom:1.5rem;">
                <div style="font-size:2rem; color:var(--success); margin-bottom:0.5rem;"><i class="fa-solid fa-circle-check"></i></div>
                <h3 style="color:#065f46; font-size:1.3rem; font-weight:800;"><%= message %></h3>
                <p style="color:#047857; margin-top:0.3rem;">All records have been synchronized with the college database.</p>
                <div style="margin-top:1.25rem; display:flex; justify-content:center; gap:1rem;">
                    <a href="teacher_home.jsp" class="btn btn-primary"><i class="fa-solid fa-house"></i> Return to Dashboard</a>
                    <a href="teacher_report.jsp?rdate=<%= date %>&show=1" class="btn btn-outline"><i class="fa-solid fa-chart-simple"></i> View Day Report</a>
                </div>
            </div>
        <% } %>

        <%
            // Check if attendance already exists
            PreparedStatement checkExists = con.prepareStatement(
                "SELECT COUNT(*) AS cnt FROM attendance a JOIN students s ON a.student_id=s.id WHERE a.date=? AND a.subject=? AND s.division=?");
            checkExists.setString(1, date);
            checkExists.setString(2, subject);
            checkExists.setString(3, division);
            ResultSet rsExists = checkExists.executeQuery();
            boolean alreadyTaken = false;
            if (rsExists.next() && rsExists.getInt("cnt") > 0) {
                alreadyTaken = true;
            }
            rsExists.close();
            checkExists.close();
        %>

        <% if (alreadyTaken && !isSaved) { %>
            <div style="background:#fffbeb; border:1px solid #fde68a; color:#92400e; padding:1rem 1.25rem; border-radius:10px; margin-bottom:1.5rem; display:flex; align-items:center; gap:0.75rem; font-weight:600;">
                <i class="fa-solid fa-circle-info" style="font-size:1.25rem;"></i>
                <div>
                    <strong>Editing Existing Attendance:</strong> Records have already been taken for this session. Modifying statuses below will update the existing records.
                </div>
            </div>
        <% } %>

        <!-- Filter & Quick Bulk Actions in Soft Lavender Tint -->
        <div class="card card-light-purple" style="padding:1.25rem 1.75rem; margin-bottom:1.5rem;">
            <div class="filter-bar" style="margin-bottom:0; justify-content:space-between;">
                <div class="search-box" style="max-width:380px;">
                    <i class="fa-solid fa-magnifying-glass"></i>
                    <input type="text" id="filterStudent" class="form-control" placeholder="Quick search roll or name..." onkeyup="filterRollCall()">
                </div>
                <div style="display:flex; gap:0.75rem; align-items:center;">
                    <span style="font-size:0.85rem; font-weight:700; color:var(--text-muted);">Batch Actions:</span>
                    <button type="button" class="btn btn-sm btn-outline" onclick="markAll('P')" style="color:#065f46; border-color:#a7f3d0; background:#ecfdf5;">
                        <i class="fa-solid fa-check-double"></i> Mark All Present
                    </button>
                    <button type="button" class="btn btn-sm btn-outline" onclick="markAll('A')" style="color:#991b1b; border-color:#fecaca; background:#fef2f2;">
                        <i class="fa-solid fa-xmark"></i> Mark All Absent
                    </button>
                </div>
            </div>
        </div>

        <!-- Attendance Table -->
        <form method="post" id="attendanceForm">
            <input type="hidden" name="date" value="<%= date %>">
            <input type="hidden" name="subject" value="<%= subject %>">
            <input type="hidden" name="division" value="<%= division %>">

            <div class="card">
                <div class="card-header">
                    <h2><i class="fa-solid fa-clipboard-user"></i> Student Attendance Sheet</h2>
                    <span style="font-size:0.85rem; color:var(--text-muted); font-weight:600;">Tap 'P' for Present or 'A' for Absent</span>
                </div>
                <div class="table-responsive">
                    <table class="custom-table" id="rollCallTable">
                        <thead>
                            <tr>
                                <th style="width: 100px;">Roll No</th>
                                <th>Student Name</th>
                                <th style="width: 120px;">Division</th>
                                <th style="text-align: center; width: 180px;">Status</th>
                            </tr>
                        </thead>
                        <tbody>
                            <%
                                int totalStudents = 0;
                                try {
                                    String sql = "SELECT s.id, s.roll_no, s.name, s.division, a.status " +
                                                 "FROM students s " +
                                                 "LEFT JOIN attendance a ON s.id = a.student_id AND a.date = ? AND a.subject = ? " +
                                                 "WHERE s.division = ? " +
                                                 "ORDER BY s.roll_no";
                                    PreparedStatement ps = con.prepareStatement(sql);
                                    ps.setString(1, date);
                                    ps.setString(2, subject);
                                    ps.setString(3, division);
                                    ResultSet rs = ps.executeQuery();

                                    while (rs.next()) {
                                        totalStudents++;
                                        int id = rs.getInt("id");
                                        int roll = rs.getInt("roll_no");
                                        String name = rs.getString("name");
                                        String div = rs.getString("division");
                                        String status = rs.getString("status");
                                        if (status == null || status.trim().isEmpty()) {
                                            status = "P"; // default Present for quick workflow
                                        }

                                        // Initials
                                        String initials = "";
                                        String[] parts = name.split(" ");
                                        if (parts.length >= 2) {
                                            initials = parts[0].substring(0, 1) + parts[1].substring(0, 1);
                                        } else if (name.length() > 0) {
                                            initials = name.substring(0, Math.min(2, name.length()));
                                        }
                            %>
                            <tr class="student-item <%= "A".equals(status) ? "is-absent" : "" %>" id="row_<%= id %>" data-name="<%= name.toLowerCase() %>" data-roll="<%= roll %>">
                                <td>
                                    <span class="roll-badge">#<%= roll %></span>
                                </td>
                                <td>
                                    <div style="display:flex; align-items:center;">
                                        <div class="student-avatar"><%= initials.toUpperCase() %></div>
                                        <strong style="font-size:0.95rem; color:var(--text-main);"><%= name %></strong>
                                    </div>
                                </td>
                                <td>
                                    <span class="badge" style="background:#f1f5f9; color:#475569;">Div <%= div %></span>
                                </td>
                                <td style="text-align: center;">
                                    <div class="attendance-toggle-group">
                                        <input type="radio" name="status_<%= id %>" id="p_<%= id %>" value="P" <%= "P".equals(status) ? "checked" : "" %>>
                                        <button type="button" class="attendance-toggle-btn btn-p <%= "P".equals(status) ? "active" : "" %>" onclick="setStatus(<%= id %>, 'P')">
                                            <i class="fa-solid fa-check"></i> P
                                        </button>

                                        <input type="radio" name="status_<%= id %>" id="a_<%= id %>" value="A" <%= "A".equals(status) ? "checked" : "" %>>
                                        <button type="button" class="attendance-toggle-btn btn-a <%= "A".equals(status) ? "active" : "" %>" onclick="setStatus(<%= id %>, 'A')">
                                            <i class="fa-solid fa-xmark"></i> A
                                        </button>
                                    </div>
                                </td>
                            </tr>
                            <%
                                    }
                                    rs.close();
                                    ps.close();
                                } catch (Exception e) {
                                    out.println("<tr><td colspan='4' style='color:red;'>Error loading roster: " + e.getMessage() + "</td></tr>");
                                }
                            %>
                        </tbody>
                    </table>
                </div>
            </div>

            <!-- Sticky Bottom Action Bar with Real-Time Live Counters -->
            <div class="sticky-action-bar">
                <div class="action-bar-stats">
                    <div class="stat-pill" style="color:var(--text-main);">
                        <i class="fa-solid fa-users"></i> Total: <span id="counterTotal"><%= totalStudents %></span>
                    </div>
                    <div class="stat-pill" style="color:var(--success);">
                        <i class="fa-solid fa-circle-check"></i> Present: <span id="counterPresent">0</span>
                    </div>
                    <div class="stat-pill" style="color:var(--danger);">
                        <i class="fa-solid fa-circle-xmark"></i> Absent: <span id="counterAbsent">0</span>
                    </div>
                    <div class="stat-pill" style="color:var(--primary); background:var(--primary-light); padding:0.35rem 0.75rem; border-radius:var(--radius-full);">
                        <i class="fa-solid fa-chart-pie"></i> Rate: <span id="counterRate">0%</span>
                    </div>
                </div>

                <div style="display:flex; gap:0.75rem; align-items:center;">
                    <a href="teacher_home.jsp" class="btn btn-outline">Cancel</a>
                    <button type="submit" name="save" value="1" class="btn btn-primary" style="padding:0.75rem 1.75rem; font-size:1rem;">
                        <i class="fa-solid fa-floppy-disk"></i> Save Attendance
                    </button>
                </div>
            </div>
        </form>

    </main>

    <script>
        function setStatus(studentId, status) {
            const radioP = document.getElementById('p_' + studentId);
            const radioA = document.getElementById('a_' + studentId);
            const row = document.getElementById('row_' + studentId);
            const group = row.querySelector('.attendance-toggle-group');
            const btnP = group.querySelector('.btn-p');
            const btnA = group.querySelector('.btn-a');

            if (status === 'P') {
                radioP.checked = true;
                btnP.classList.add('active');
                btnA.classList.remove('active');
                row.classList.remove('is-absent');
            } else {
                radioA.checked = true;
                btnA.classList.add('active');
                btnP.classList.remove('active');
                row.classList.add('is-absent');
            }
            updateCounters();
        }

        function markAll(status) {
            const rows = document.querySelectorAll('.student-item');
            rows.forEach(row => {
                const id = row.id.replace('row_', '');
                setStatus(id, status);
            });
        }

        function updateCounters() {
            const rows = document.querySelectorAll('.student-item');
            let total = rows.length;
            let present = 0;
            let absent = 0;

            rows.forEach(row => {
                const radioP = row.querySelector('input[value="P"]');
                if (radioP && radioP.checked) {
                    present++;
                } else {
                    absent++;
                }
            });

            document.getElementById('counterTotal').innerText = total;
            document.getElementById('counterPresent').innerText = present;
            document.getElementById('counterAbsent').innerText = absent;

            let rate = (total > 0) ? ((present / total) * 100).toFixed(1) : 0;
            document.getElementById('counterRate').innerText = rate + '%';
        }

        function filterRollCall() {
            const query = document.getElementById('filterStudent').value.toLowerCase().trim();
            const rows = document.querySelectorAll('.student-item');

            rows.forEach(row => {
                const name = row.getAttribute('data-name');
                const roll = row.getAttribute('data-roll');
                if (name.includes(query) || roll.includes(query)) {
                    row.style.display = '';
                } else {
                    row.style.display = 'none';
                }
            });
        }

        // Initialize counters on page load
        document.addEventListener('DOMContentLoaded', updateCounters);
    </script>
</body>
</html>
