<%@ page import="java.sql.*" %>
<%@ include file="db.jsp" %>
<%
    // Session Security Check
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }
    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");

    String successMsg = "";
    String errorMsg = "";

    // Handle POST Actions (Add, Edit, Delete)
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String action = request.getParameter("action");
        try {
            if ("add".equalsIgnoreCase(action)) {
                int roll = Integer.parseInt(request.getParameter("roll_no").trim());
                String name = request.getParameter("name").trim();
                String div = request.getParameter("division").trim().toUpperCase();

                PreparedStatement check = con.prepareStatement("SELECT id FROM students WHERE roll_no=? AND division=?");
                check.setInt(1, roll);
                check.setString(2, div);
                ResultSet rsCheck = check.executeQuery();
                if (rsCheck.next()) {
                    errorMsg = "Roll No " + roll + " already exists in Division " + div + "!";
                } else {
                    PreparedStatement ins = con.prepareStatement("INSERT INTO students (roll_no, name, division) VALUES (?, ?, ?)");
                    ins.setInt(1, roll);
                    ins.setString(2, name);
                    ins.setString(3, div);
                    ins.executeUpdate();
                    successMsg = "Student " + name + " (Roll: " + roll + ", Div: " + div + ") added successfully!";
                }
            } else if ("edit".equalsIgnoreCase(action)) {
                int id = Integer.parseInt(request.getParameter("id"));
                int roll = Integer.parseInt(request.getParameter("roll_no").trim());
                String name = request.getParameter("name").trim();
                String div = request.getParameter("division").trim().toUpperCase();

                PreparedStatement upd = con.prepareStatement("UPDATE students SET roll_no=?, name=?, division=? WHERE id=?");
                upd.setInt(1, roll);
                upd.setString(2, name);
                upd.setString(3, div);
                upd.setInt(4, id);
                upd.executeUpdate();
                successMsg = "Student details updated successfully!";
            } else if ("delete".equalsIgnoreCase(action)) {
                int id = Integer.parseInt(request.getParameter("id"));
                PreparedStatement del = con.prepareStatement("DELETE FROM students WHERE id=?");
                del.setInt(1, id);
                del.executeUpdate();
                successMsg = "Student removed from records successfully.";
            }
        } catch (Exception ex) {
            errorMsg = "Error processing request: " + ex.getMessage();
        }
    }

    String selectedDiv = request.getParameter("division_filter");
    if (selectedDiv == null || selectedDiv.trim().isEmpty()) {
        selectedDiv = "ALL";
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Student Management Roster</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        .student-avatar {
            width: 36px;
            height: 36px;
            border-radius: 50%;
            background: #e2e8f0;
            color: #475569;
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

    <!-- Professional Navbar -->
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

        <nav>
            <ul class="nav-menu">
                <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Attendance</a></li>
                <li><a href="manage_students.jsp" class="nav-link active"><i class="fa-solid fa-user-graduate"></i> Manage Students</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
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
        
        <!-- Page Header -->
        <div class="page-header">
            <div class="page-header-title">
                <h1>Student Roster & Management</h1>
                <p>Add, edit, or remove students across divisions and inspect individual attendance trends.</p>
            </div>
            <div class="page-header-actions">
                <button class="btn btn-primary" onclick="openAddModal()">
                    <i class="fa-solid fa-user-plus"></i> Add New Student
                </button>
            </div>
        </div>

        <% if (!successMsg.isEmpty()) { %>
            <div style="background:#ecfdf5; border:1px solid #a7f3d0; color:#065f46; padding:0.9rem 1.25rem; border-radius:10px; margin-bottom:1.5rem; display:flex; align-items:center; gap:0.5rem; font-weight:600;">
                <i class="fa-solid fa-circle-check"></i> <%= successMsg %>
            </div>
        <% } %>

        <% if (!errorMsg.isEmpty()) { %>
            <div style="background:#fef2f2; border:1px solid #fecaca; color:#991b1b; padding:0.9rem 1.25rem; border-radius:10px; margin-bottom:1.5rem; display:flex; align-items:center; gap:0.5rem; font-weight:600;">
                <i class="fa-solid fa-triangle-exclamation"></i> <%= errorMsg %>
            </div>
        <% } %>

        <!-- Search & Filter Controls in Soft Light Blue Tint -->
        <div class="card card-light-blue" style="padding:1.25rem 1.5rem; margin-bottom:1.5rem;">
            <div class="filter-bar" style="margin-bottom:0;">
                <div class="search-box">
                    <i class="fa-solid fa-magnifying-glass"></i>
                    <input type="text" id="studentSearch" class="form-control" placeholder="Search by student name or roll number..." onkeyup="filterStudentsTable()">
                </div>
                <div>
                    <form method="get" id="divisionForm" style="display:flex; align-items:center; gap:0.5rem;">
                        <label for="divFilter" style="font-size:0.85rem; font-weight:700; color:var(--text-muted);">Division:</label>
                        <select name="division_filter" id="divFilter" class="form-control" style="width:130px;" onchange="document.getElementById('divisionForm').submit()">
                            <option value="ALL" <%= "ALL".equals(selectedDiv) ? "selected" : "" %>>All Divisions</option>
                            <%
                                try {
                                    Statement stDiv = con.createStatement();
                                    ResultSet rsDiv = stDiv.executeQuery("SELECT DISTINCT division FROM students ORDER BY division");
                                    while (rsDiv.next()) {
                                        String d = rsDiv.getString("division");
                            %>
                            <option value="<%= d %>" <%= d.equalsIgnoreCase(selectedDiv) ? "selected" : "" %>>Division <%= d %></option>
                            <%
                                    }
                                    rsDiv.close();
                                    stDiv.close();
                                } catch (Exception e) {}
                            %>
                        </select>
                    </form>
                </div>
            </div>
        </div>

        <!-- Student Table -->
        <div class="card">
            <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                <h2><i class="fa-solid fa-list-ol" style="color:var(--primary);"></i> Enrolled Students (<span id="visibleCount">0</span>)</h2>
            </div>
            <div class="table-responsive">
                <table class="custom-table" id="studentTable">
                    <thead>
                        <tr>
                            <th style="width: 100px;">Roll No</th>
                            <th>Student Name</th>
                            <th>Division</th>
                            <th>Overall Attendance</th>
                            <th style="text-align: right; width: 160px;">Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            int totalCount = 0;
                            try {
                                String query = "SELECT s.id, s.roll_no, s.name, s.division, " +
                                               "COUNT(a.id) as total_sessions, " +
                                               "SUM(CASE WHEN a.status = 'P' THEN 1 ELSE 0 END) as present_sessions " +
                                               "FROM students s " +
                                               "LEFT JOIN attendance a ON s.id = a.student_id ";
                                if (!"ALL".equalsIgnoreCase(selectedDiv)) {
                                    query += "WHERE s.division = ? ";
                                }
                                query += "GROUP BY s.id, s.roll_no, s.name, s.division ORDER BY s.division, s.roll_no";

                                PreparedStatement ps = con.prepareStatement(query);
                                if (!"ALL".equalsIgnoreCase(selectedDiv)) {
                                    ps.setString(1, selectedDiv);
                                }
                                ResultSet rs = ps.executeQuery();

                                while (rs.next()) {
                                    totalCount++;
                                    int id = rs.getInt("id");
                                    int roll = rs.getInt("roll_no");
                                    String name = rs.getString("name");
                                    String div = rs.getString("division");
                                    int totalSess = rs.getInt("total_sessions");
                                    int presSess = rs.getInt("present_sessions");
                                    double pct = (totalSess > 0) ? (presSess * 100.0 / totalSess) : 0.0;
                                    String badgeClass = (totalSess == 0) ? "badge-info" : (pct >= 75.0 ? "badge-present" : "badge-absent");

                                    // Initials
                                    String initials = "";
                                    String[] parts = name.split(" ");
                                    if (parts.length >= 2) {
                                        initials = parts[0].substring(0, 1) + parts[1].substring(0, 1);
                                    } else if (name.length() > 0) {
                                        initials = name.substring(0, Math.min(2, name.length()));
                                    }
                        %>
                        <tr class="student-row" data-name="<%= name.toLowerCase() %>" data-roll="<%= roll %>">
                            <td>
                                <span class="badge badge-info" style="font-size:0.85rem;">#<%= roll %></span>
                            </td>
                            <td>
                                <div style="display:flex; align-items:center;">
                                    <div class="student-avatar"><%= initials.toUpperCase() %></div>
                                    <strong style="color:var(--text-main); font-size:0.95rem;"><%= name %></strong>
                                </div>
                            </td>
                            <td>
                                <span class="badge" style="background:#f1f5f9; color:#334155;">Div <%= div %></span>
                            </td>
                            <td>
                                <% if (totalSess == 0) { %>
                                    <span class="badge badge-info"><i class="fa-solid fa-clock"></i> No sessions yet</span>
                                <% } else { %>
                                    <span class="badge <%= badgeClass %>">
                                        <i class="fa-solid <%= pct >= 75.0 ? "fa-circle-check" : "fa-triangle-exclamation" %>"></i>
                                        <%= String.format("%.1f", pct) %>% (<%= presSess %>/<%= totalSess %>)
                                    </span>
                                <% } %>
                            </td>
                            <td style="text-align: right;">
                                <button class="btn btn-outline btn-sm" onclick="openEditModal(<%= id %>, <%= roll %>, '<%= name.replace("'", "\\'") %>', '<%= div %>')" title="Edit Student">
                                    <i class="fa-solid fa-pen-to-square"></i>
                                </button>
                                <button class="btn btn-outline btn-sm" style="color:var(--danger); border-color:#fecaca;" onclick="confirmDelete(<%= id %>, '<%= name.replace("'", "\\'") %>')" title="Remove Student">
                                    <i class="fa-solid fa-trash-can"></i>
                                </button>
                            </td>
                        </tr>
                        <%
                                }
                                rs.close();
                                ps.close();
                            } catch (Exception e) {
                                out.println("<tr><td colspan='5' style='color:red;'>Error loading students: " + e.getMessage() + "</td></tr>");
                            }
                        %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <!-- Add/Edit Student Modal -->
    <div class="modal-overlay" id="studentModal">
        <div class="modal-box">
            <div class="modal-header">
                <h3 id="modalTitle"><i class="fa-solid fa-user-plus"></i> Add New Student</h3>
                <button class="modal-close" onclick="closeModal()"><i class="fa-solid fa-xmark"></i></button>
            </div>
            <form method="post" id="studentForm">
                <input type="hidden" name="action" id="formAction" value="add">
                <input type="hidden" name="id" id="studentId" value="">
                
                <div class="modal-body">
                    <div class="form-group">
                        <label for="modalRoll"><i class="fa-solid fa-id-card"></i> Roll Number</label>
                        <input type="number" name="roll_no" id="modalRoll" class="form-control" placeholder="e.g. 101" required>
                    </div>

                    <div class="form-group">
                        <label for="modalName"><i class="fa-solid fa-user"></i> Full Name</label>
                        <input type="text" name="name" id="modalName" class="form-control" placeholder="e.g. Rahul Sharma" required>
                    </div>

                    <div class="form-group">
                        <label for="modalDiv"><i class="fa-solid fa-users-rectangle"></i> Class / Division</label>
                        <input type="text" name="division" id="modalDiv" class="form-control" placeholder="e.g. B (or A, C, CS-1)" required maxlength="10">
                    </div>
                </div>

                <div class="modal-footer">
                    <button type="button" class="btn btn-outline" onclick="closeModal()">Cancel</button>
                    <button type="submit" class="btn btn-primary" id="modalSubmitBtn">
                        <i class="fa-solid fa-floppy-disk"></i> Save Student
                    </button>
                </div>
            </form>
        </div>
    </div>

    <!-- Hidden Delete Form -->
    <form method="post" id="deleteForm" style="display:none;">
        <input type="hidden" name="action" value="delete">
        <input type="hidden" name="id" id="deleteStudentId" value="">
    </form>

    <script>
        document.getElementById('visibleCount').innerText = '<%= totalCount %>';

        function filterStudentsTable() {
            const query = document.getElementById('studentSearch').value.toLowerCase().trim();
            const rows = document.querySelectorAll('.student-row');
            let visible = 0;

            rows.forEach(row => {
                const name = row.getAttribute('data-name');
                const roll = row.getAttribute('data-roll');
                if (name.includes(query) || roll.includes(query)) {
                    row.style.display = '';
                    visible++;
                } else {
                    row.style.display = 'none';
                }
            });
            document.getElementById('visibleCount').innerText = visible;
        }

        function openAddModal() {
            document.getElementById('modalTitle').innerHTML = '<i class="fa-solid fa-user-plus"></i> Add New Student';
            document.getElementById('formAction').value = 'add';
            document.getElementById('studentId').value = '';
            document.getElementById('modalRoll').value = '';
            document.getElementById('modalName').value = '';
            document.getElementById('modalDiv').value = '<%= "ALL".equalsIgnoreCase(selectedDiv) ? "B" : selectedDiv %>';
            document.getElementById('modalSubmitBtn').innerHTML = '<i class="fa-solid fa-user-plus"></i> Add Student';
            document.getElementById('studentModal').classList.add('active');
            document.getElementById('modalRoll').focus();
        }

        function openEditModal(id, roll, name, div) {
            document.getElementById('modalTitle').innerHTML = '<i class="fa-solid fa-user-pen"></i> Edit Student';
            document.getElementById('formAction').value = 'edit';
            document.getElementById('studentId').value = id;
            document.getElementById('modalRoll').value = roll;
            document.getElementById('modalName').value = name;
            document.getElementById('modalDiv').value = div;
            document.getElementById('modalSubmitBtn').innerHTML = '<i class="fa-solid fa-floppy-disk"></i> Update Details';
            document.getElementById('studentModal').classList.add('active');
            document.getElementById('modalName').focus();
        }

        function closeModal() {
            document.getElementById('studentModal').classList.remove('active');
        }

        function confirmDelete(id, name) {
            if (confirm("Are you sure you want to remove " + name + " from the college roster?\nThis will also remove their attendance history.")) {
                document.getElementById('deleteStudentId').value = id;
                document.getElementById('deleteForm').submit();
            }
        }

        window.onclick = function(e) {
            const modal = document.getElementById('studentModal');
            if (e.target === modal) {
                closeModal();
            }
        }
    </script>
</body>
</html>

