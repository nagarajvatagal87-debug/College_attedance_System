<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, java.util.*" %>
<%@ page import="com.smartattend.util.SecurityUtil" %>
<%@ include file="db.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }
    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");
    if (!"teacher".equalsIgnoreCase(role) && !"principal".equalsIgnoreCase(role)) {
        response.sendRedirect("student_home.jsp");
        return;
    }

    boolean isPrincipal = "principal".equalsIgnoreCase(role);
    boolean isSuperAdmin = Boolean.TRUE.equals(session.getAttribute("is_super_admin"));
    String userDept = session.getAttribute("department") != null ? session.getAttribute("department").toString() : "Master of Computer Applications";
    String userFullName = session.getAttribute("full_name") != null ? session.getAttribute("full_name").toString() : username;
    String csrfToken = SecurityUtil.getOrCreateCsrfToken(session);

    String selectedDept = request.getParameter("dept");
    if (!(isPrincipal && isSuperAdmin) || selectedDept == null || selectedDept.trim().isEmpty()) {
        selectedDept = userDept;
    }

    List<String> deptsList = new ArrayList<>();
    List<Map<String, String>> studentStatusList = new ArrayList<>();
    int regCount = 0, unregCount = 0;

    try {
        if (con != null) {
            Statement stD = con.createStatement();
            ResultSet rsD = stD.executeQuery("SELECT dept_name FROM departments ORDER BY dept_name");
            while (rsD.next()) deptsList.add(rsD.getString("dept_name"));
            rsD.close(); stD.close();

            String sql = "SELECT s.id, s.roll_no, s.name, s.division, s.semester, s.department, " +
                         "f.id AS face_id, f.model_version, f.sample_count, f.quality_score, f.registered_by, f.registered_at, f.is_active " +
                         "FROM students s LEFT JOIN student_face_data f ON s.id = f.student_id AND f.is_active = 1 " +
                         "WHERE s.department = ? ORDER BY s.semester, s.division, s.roll_no";
            PreparedStatement ps = con.prepareStatement(sql);
            ps.setString(1, selectedDept);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                Map<String, String> row = new HashMap<>();
                boolean isReg = rs.getObject("face_id") != null && rs.getInt("is_active") == 1;
                if (isReg) regCount++; else unregCount++;
                row.put("id", String.valueOf(rs.getInt("id")));
                row.put("roll_no", String.valueOf(rs.getInt("roll_no")));
                row.put("name", rs.getString("name"));
                row.put("division", rs.getString("division"));
                row.put("semester", rs.getString("semester") != null ? rs.getString("semester") : "Sem 1");
                row.put("department", rs.getString("department"));
                row.put("registered", isReg ? "true" : "false");
                row.put("model_version", rs.getString("model_version") != null ? rs.getString("model_version") : "");
                row.put("sample_count", String.valueOf(rs.getInt("sample_count")));
                row.put("quality_score", isReg ? String.format("%.2f", rs.getDouble("quality_score")) : "0.00");
                row.put("registered_by", rs.getString("registered_by") != null ? rs.getString("registered_by") : "");
                row.put("registered_at", rs.getTimestamp("registered_at") != null ? rs.getTimestamp("registered_at").toString() : "");
                studentStatusList.add(row);
            }
            rs.close(); ps.close();
        }
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Student Face Registration Studio</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        .studio-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(340px, 1fr)); gap: 1.5rem; margin-bottom: 1.5rem; }
        .cam-stage { background: #0f172a; border-radius: 14px; padding: 1rem; color: #fff; }
        .cam-viewport { position: relative; width: 100%; height: 270px; background: #1e293b; border-radius: 10px; overflow: hidden; display: flex; align-items: center; justify-content: center; border: 2px solid #334155; }
        .cam-guide { position: absolute; width: 170px; height: 210px; border: 2px dashed rgba(96, 165, 250, 0.75); border-radius: 50% / 45%; pointer-events: none; }
        .samples-strip { display: grid; grid-template-columns: repeat(3, 1fr); gap: 0.65rem; margin-top: 0.85rem; }
        .sample-slot { background: #1e293b; border: 1.5px dashed #475569; border-radius: 8px; height: 78px; display: flex; align-items: center; justify-content: center; font-size: 0.72rem; color: #94a3b8; overflow: hidden; position: relative; }
        .sample-slot img { width: 100%; height: 100%; object-fit: cover; }
        .sample-slot.filled { border-color: #10b981; border-style: solid; }
        .toast-banner { padding: 0.85rem 1.1rem; border-radius: 10px; font-weight: 700; font-size: 0.86rem; margin-bottom: 1rem; display: none; align-items: center; gap: 0.6rem; }
        .toast-banner.show { display: flex; }
        .toast-success { background: #ecfdf5; border: 1.5px solid #a7f3d0; color: #065f46; }
        .toast-error { background: #fff1f2; border: 1.5px solid #fecdd3; color: #be123c; }
        .toast-info { background: #eff6ff; border: 1.5px solid #bfdbfe; color: #1e40af; }
    </style>
</head>
<body>
    <header class="navbar">
        <a href="<%= isPrincipal ? "principal_panel.jsp" : "teacher_home.jsp" %>" class="nav-brand">
            <div class="nav-logo"><i class="fa-solid fa-face-viewfinder"></i></div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span>Biometric Face Studio &bull; <%= selectedDept %></span>
            </div>
        </a>
        <nav>
            <ul class="nav-menu">
                <% if (isPrincipal) { %>
                    <li><a href="principal_panel.jsp" class="nav-link"><i class="fa-solid fa-chart-pie"></i> Overview</a></li>
                    <li><a href="faculty_attendance.jsp" class="nav-link"><i class="fa-solid fa-user-check"></i> Faculty Attendance</a></li>
                <% } else { %>
                    <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Dashboard</a></li>
                    <li><a href="ai_attendance.jsp" class="nav-link"><i class="fa-solid fa-camera"></i> AI Attendance</a></li>
                <% } %>
                <li><a href="face_registration.jsp" class="nav-link active"><i class="fa-solid fa-id-card-clip"></i> Face Registration</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-user-graduate"></i> Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
            </ul>
        </nav>
        <div class="nav-user">
            <div class="user-badge"><div class="user-avatar"><%= username.substring(0, 1).toUpperCase() %></div><span><%= userFullName %></span></div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">
        <div class="page-header" style="margin-bottom:1.25rem;">
            <div class="page-header-title">
                <h1><i class="fa-solid fa-face-viewfinder" style="color:var(--primary);"></i> Student Biometric Face Registration</h1>
                <p>Enroll encrypted 128-D SFace + YuNet templates in MySQL with single-face validation, liveness quality checks, and duplicate prevention.</p>
            </div>
            <div class="page-header-actions" style="display:flex; gap:0.6rem; align-items:center; flex-wrap:wrap;">
                <span id="aiHealthPill" class="badge badge-info" style="padding:0.45rem 0.85rem;">
                    <i class="fa-solid fa-spinner fa-spin"></i> Checking Python AI Service...
                </span>
                <% if (!isPrincipal) { %>
                    <a href="ai_attendance.jsp" class="btn btn-primary"><i class="fa-solid fa-camera"></i> Launch AI Attendance</a>
                <% } %>
            </div>
        </div>

        <div class="stats-grid" style="margin-bottom:1.25rem;">
            <div class="stat-card stat-blue">
                <div class="stat-icon blue"><i class="fa-solid fa-users"></i></div>
                <div class="stat-info"><h3><%= regCount + unregCount %></h3><p>Total Dept Students</p></div>
            </div>
            <div class="stat-card stat-green">
                <div class="stat-icon green"><i class="fa-solid fa-user-check"></i></div>
                <div class="stat-info"><h3><%= regCount %></h3><p>Faces Registered (Active)</p></div>
            </div>
            <div class="stat-card stat-amber">
                <div class="stat-icon amber"><i class="fa-solid fa-user-clock"></i></div>
                <div class="stat-info"><h3><%= unregCount %></h3><p>Pending Face Registration</p></div>
            </div>
            <div class="stat-card stat-purple">
                <div class="stat-icon purple"><i class="fa-solid fa-shield-halved"></i></div>
                <div class="stat-info"><h3 style="font-size:1.1rem;">AES Fernet</h3><p>Encrypted Embeddings Only</p></div>
            </div>
        </div>

        <div id="globalToast" class="toast-banner"></div>

        <div class="studio-grid">
            <!-- Step 1: Student Lookup & Verification -->
            <div class="card" style="margin-bottom:0;">
                <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                    <h2><i class="fa-solid fa-magnifying-glass" style="color:var(--primary);"></i> 1. Locate & Verify Student</h2>
                </div>
                <div class="card-body">
                    <div style="display:grid; grid-template-columns: 1fr 1fr; gap:0.75rem;">
                        <div class="form-group">
                            <label>Department</label>
                            <select id="lookupDept" class="form-control" <%= (isPrincipal && isSuperAdmin) ? "" : "disabled" %> onchange="if(this.value) location.href='face_registration.jsp?dept='+encodeURIComponent(this.value)">
                                <% if (deptsList.isEmpty()) { %><option value="<%= selectedDept %>"><%= selectedDept %></option><% } %>
                                <% for (String dp : deptsList) { %>
                                    <option value="<%= dp %>" <%= dp.equalsIgnoreCase(selectedDept) ? "selected" : "" %>><%= dp %></option>
                                <% } %>
                            </select>
                        </div>
                        <div class="form-group">
                            <label>Semester</label>
                            <select id="lookupSem" class="form-control">
                                <option value="Sem 1">Sem 1</option>
                                <option value="Sem 2">Sem 2</option>
                                <option value="Sem 3">Sem 3</option>
                                <option value="Sem 4">Sem 4</option>
                            </select>
                        </div>
                    </div>

                    <div style="display:grid; grid-template-columns: 1fr 1fr auto; gap:0.75rem; align-items:end;">
                        <div class="form-group" style="margin-bottom:0;">
                            <label>Division</label>
                            <input type="text" id="lookupDiv" class="form-control" value="A" placeholder="A">
                        </div>
                        <div class="form-group" style="margin-bottom:0;">
                            <label>Roll Number</label>
                            <input type="number" id="lookupRoll" class="form-control" placeholder="e.g. 36">
                        </div>
                        <button type="button" class="btn btn-primary" onclick="lookupStudent()" style="height:42px;">
                            <i class="fa-solid fa-search"></i> Search
                        </button>
                    </div>

                    <!-- Verified Student Details Panel -->
                    <div id="studentDetailsBox" style="display:none; margin-top:1.15rem; background:#f8fafc; border:1.5px solid #cbd5e1; border-radius:10px; padding:1rem;">
                        <div style="display:flex; justify-content:space-between; align-items:flex-start; gap:0.5rem;">
                            <div>
                                <h3 id="stName" style="margin:0; font-size:1.1rem; color:#0f172a;"></h3>
                                <div id="stMeta" style="font-size:0.8rem; color:#475569; margin-top:0.2rem;"></div>
                                <div id="stParent" style="font-size:0.78rem; color:#64748b; margin-top:0.2rem;"></div>
                            </div>
                            <span id="stFaceBadge" class="badge"></span>
                        </div>
                        <div id="stFaceMeta" style="font-size:0.76rem; color:#334155; margin-top:0.65rem; padding-top:0.55rem; border-top:1px dashed #cbd5e1; display:none;"></div>

                        <div style="margin-top:0.9rem; background:#fffbeb; border:1px solid #fde68a; border-radius:8px; padding:0.7rem 0.85rem;">
                            <label style="display:flex; gap:0.55rem; align-items:flex-start; cursor:pointer; font-size:0.8rem; font-weight:700; color:#92400e; margin:0;">
                                <input type="checkbox" id="consentCheck" style="margin-top:0.2rem;">
                                <span>Student Biometric Consent Verified: The student consents to encrypted facial template storage strictly for classroom attendance.</span>
                            </label>
                        </div>

                        <div style="margin-top:0.75rem; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.5rem;">
                            <label id="allowUpdateWrap" style="display:none; align-items:center; gap:0.45rem; font-size:0.8rem; font-weight:700; color:#1e40af; cursor:pointer;">
                                <input type="checkbox" id="allowUpdateCheck"> Allow Overwrite / Re-registration
                            </label>
                            <button type="button" id="deleteFaceBtn" class="btn btn-sm btn-outline" style="display:none; color:#dc2626; border-color:#fecaca;" onclick="deleteFaceData()">
                                <i class="fa-solid fa-trash-can"></i> Revoke & Delete Face Data
                            </button>
                        </div>
                    </div>
                </div>
            </div>

            <!-- Step 2: Camera Capture & Multi-Sample Extraction -->
            <div class="card" style="margin-bottom:0;">
                <div class="card-header" style="background:#f0fdf4; border-bottom:1px solid #bbf7d0;">
                    <h2><i class="fa-solid fa-camera" style="color:var(--success);"></i> 2. Capture Face Samples & Register</h2>
                </div>
                <div class="card-body">
                    <div class="cam-stage">
                        <div class="cam-viewport">
                            <video id="regCamVideo" autoplay playsinline muted style="width:100%; height:100%; object-fit:cover; display:none;"></video>
                            <div id="regCamPlaceholder" style="color:#94a3b8; font-size:0.84rem; text-align:center; padding:1rem;">
                                <i class="fa-solid fa-video" style="font-size:2.2rem; color:#60a5fa; display:block; margin-bottom:0.5rem;"></i>
                                Start camera to capture 3 slightly varied face angles (center, left, right) or upload clear photos below.
                            </div>
                            <div class="cam-guide"></div>
                        </div>
                        <canvas id="regCanvas" width="360" height="270" style="display:none;"></canvas>

                        <div style="display:flex; gap:0.5rem; flex-wrap:wrap; justify-content:center; margin-top:0.8rem;">
                            <button type="button" class="btn btn-sm btn-primary" onclick="startRegCam()">
                                <i class="fa-solid fa-video"></i> Start Camera
                            </button>
                            <button type="button" class="btn btn-sm btn-outline" style="background:#1e293b; color:#e2e8f0; border-color:#475569;" onclick="stopRegCam()">
                                <i class="fa-solid fa-stop"></i> Stop
                            </button>
                            <button type="button" class="btn btn-sm" style="background:#059669; color:#fff; font-weight:700;" onclick="captureSampleSlot()">
                                <i class="fa-solid fa-camera-retro"></i> Snap Angle (<span id="nextSlotNum">1</span>/3)
                            </button>
                            <button type="button" class="btn btn-sm btn-outline" style="background:#1e293b; color:#fca5a5; border-color:#475569;" onclick="clearSamples()">
                                <i class="fa-solid fa-eraser"></i> Reset Samples
                            </button>
                            <label class="btn btn-sm btn-outline" style="background:#1e293b; color:#93c5fd; border-color:#475569; margin:0; cursor:pointer;">
                                <i class="fa-solid fa-upload"></i> Upload Image
                                <input type="file" id="regFileInput" accept="image/*" style="display:none;" onchange="addUploadedSample(event)">
                            </label>
                        </div>

                        <div class="samples-strip">
                            <div class="sample-slot" id="slot_0"><span>1. Front Pose</span></div>
                            <div class="sample-slot" id="slot_1"><span>2. Slight Left</span></div>
                            <div class="sample-slot" id="slot_2"><span>3. Slight Right</span></div>
                        </div>
                    </div>

                    <button type="button" id="submitRegBtn" class="btn btn-primary" style="width:100%; margin-top:1rem; padding:0.85rem; font-size:0.98rem;" onclick="submitRegistration()">
                        <i class="fa-solid fa-fingerprint"></i> Validate Face & Save Encrypted Biometric Template
                    </button>
                </div>
            </div>
        </div>

        <!-- Department Face Registration Status Table -->
        <div class="card">
            <div class="card-header" style="background:#f8fafc; border-bottom:1px solid #cbd5e1; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.5rem;">
                <h2><i class="fa-solid fa-list-check" style="color:var(--primary);"></i> Department Face Registration Roster (<%= selectedDept %>)</h2>
                <input type="text" id="filterRoster" class="form-control" style="max-width:260px;" placeholder="Filter by roll, name, status..." onkeyup="filterStatusTable()">
            </div>
            <div class="table-responsive">
                <table class="custom-table" id="statusTable">
                    <thead>
                        <tr>
                            <th>Roll</th>
                            <th>Student Name</th>
                            <th>Sem / Div</th>
                            <th>Biometric Status</th>
                            <th>Model / Quality</th>
                            <th>Registered By</th>
                            <th style="text-align:right;">Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <% for (Map<String, String> st : studentStatusList) {
                            boolean isReg = "true".equals(st.get("registered"));
                        %>
                        <tr>
                            <td><strong>#<%= st.get("roll_no") %></strong></td>
                            <td><strong><%= st.get("name") %></strong></td>
                            <td><%= st.get("semester") %> &bull; Div <%= st.get("division") %></td>
                            <td>
                                <span class="badge <%= isReg ? "badge-present" : "badge-warning" %>">
                                    <i class="fa-solid <%= isReg ? "fa-circle-check" : "fa-clock" %>"></i>
                                    <%= isReg ? "Registered" : "Unregistered" %>
                                </span>
                            </td>
                            <td style="font-size:0.78rem; color:#475569;">
                                <%= isReg ? (st.get("model_version") + " (Q: " + st.get("quality_score") + ", " + st.get("sample_count") + "x)") : "—" %>
                            </td>
                            <td style="font-size:0.78rem; color:#64748b;">
                                <%= isReg ? (st.get("registered_by") + " on " + st.get("registered_at")) : "Pending" %>
                            </td>
                            <td style="text-align:right;">
                                <button type="button" class="btn btn-sm btn-outline"
                                    onclick="quickLoadStudent('<%= st.get("semester") %>', '<%= st.get("division") %>', '<%= st.get("roll_no") %>')">
                                    <i class="fa-solid fa-crosshairs"></i> <%= isReg ? "Manage / Update" : "Register Face" %>
                                </button>
                            </td>
                        </tr>
                        <% } %>
                        <% if (studentStatusList.isEmpty()) { %>
                        <tr><td colspan="7" style="text-align:center; padding:2rem; color:var(--text-muted);">No students found in this department.</td></tr>
                        <% } %>
                    </tbody>
                </table>
            </div>
        </div>
    </main>

    <script>
        const CSRF_TOKEN = "<%= csrfToken %>";
        let currentStudentId = null;
        let currentStudentRegistered = false;
        let camStream = null;
        let capturedSamples = [];

        async function checkAiHealth() {
            const pill = document.getElementById('aiHealthPill');
            try {
                const res = await fetch('api/face-register?action=health');
                const data = await res.json();
                if (data.status === 'healthy') {
                    pill.className = 'badge badge-present';
                    pill.innerHTML = '<i class="fa-solid fa-circle-check"></i> AI Online: ' + data.model_version;
                } else {
                    pill.className = 'badge badge-absent';
                    pill.innerHTML = '<i class="fa-solid fa-triangle-exclamation"></i> Python AI Degraded';
                }
            } catch (e) {
                pill.className = 'badge badge-absent';
                pill.innerHTML = '<i class="fa-solid fa-plug-circle-xmark"></i> Python AI Offline (Start port 5001)';
            }
        }

        function showToast(msg, type) {
            const box = document.getElementById('globalToast');
            box.className = 'toast-banner show ' + (type === 'success' ? 'toast-success' : (type === 'error' ? 'toast-error' : 'toast-info'));
            box.innerHTML = '<i class="fa-solid ' + (type === 'success' ? 'fa-circle-check' : (type === 'error' ? 'fa-circle-exclamation' : 'fa-circle-info')) + '"></i><span>' + msg + '</span>';
        }

        function quickLoadStudent(sem, div, roll) {
            document.getElementById('lookupSem').value = sem;
            document.getElementById('lookupDiv').value = div;
            document.getElementById('lookupRoll').value = roll;
            lookupStudent();
            window.scrollTo({ top: 0, behavior: 'smooth' });
        }

        async function lookupStudent() {
            const dept = document.getElementById('lookupDept').value;
            const sem = document.getElementById('lookupSem').value;
            const div = document.getElementById('lookupDiv').value.trim();
            const roll = document.getElementById('lookupRoll').value.trim();
            if (!roll) { showToast('Enter a valid Roll Number to search.', 'error'); return; }

            try {
                const url = 'api/face-register?action=lookup&department=' + encodeURIComponent(dept) +
                            '&semester=' + encodeURIComponent(sem) +
                            '&division=' + encodeURIComponent(div) +
                            '&roll_no=' + encodeURIComponent(roll);
                const res = await fetch(url);
                const data = await res.json();
                if (!data.success) {
                    document.getElementById('studentDetailsBox').style.display = 'none';
                    currentStudentId = null;
                    showToast(data.message || 'Student not found.', 'error');
                    return;
                }
                const st = data.student;
                currentStudentId = st.id;
                currentStudentRegistered = !!st.face_registered;
                document.getElementById('studentDetailsBox').style.display = 'block';
                document.getElementById('stName').innerText = st.name + ' (Roll #' + st.roll_no + ')';
                document.getElementById('stMeta').innerText = st.department + ' • ' + st.semester + ' • Division ' + st.division;
                document.getElementById('stParent').innerText = 'Parent/Guardian: ' + (st.parent_name || 'Not Set');

                const badge = document.getElementById('stFaceBadge');
                const meta = document.getElementById('stFaceMeta');
                const updWrap = document.getElementById('allowUpdateWrap');
                const delBtn = document.getElementById('deleteFaceBtn');
                document.getElementById('allowUpdateCheck').checked = false;

                if (st.face_registered) {
                    badge.className = 'badge badge-present';
                    badge.innerHTML = '<i class="fa-solid fa-circle-check"></i> Face Registered';
                    meta.style.display = 'block';
                    meta.innerText = 'Model: ' + st.model_version + ' | Samples: ' + st.sample_count + ' | Quality: ' + st.quality_score + ' | By: ' + st.registered_by;
                    updWrap.style.display = 'inline-flex';
                    delBtn.style.display = 'inline-flex';
                } else {
                    badge.className = 'badge badge-warning';
                    badge.innerHTML = '<i class="fa-solid fa-clock"></i> Unregistered';
                    meta.style.display = 'none';
                    updWrap.style.display = 'none';
                    delBtn.style.display = 'none';
                }
                showToast('Loaded student #' + st.roll_no + ' ' + st.name + ' from MySQL.', 'info');
            } catch (e) {
                showToast('Error looking up student: ' + e.message, 'error');
            }
        }

        async function startRegCam() {
            if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
                showToast('Browser camera unavailable (requires HTTPS or localhost). Use Upload Image instead.', 'error');
                return;
            }
            try {
                camStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'user', width: 480, height: 360 } });
                const v = document.getElementById('regCamVideo');
                v.srcObject = camStream;
                v.style.display = 'block';
                document.getElementById('regCamPlaceholder').style.display = 'none';
            } catch (err) {
                showToast('Camera permission denied or hardware unavailable: ' + err.message, 'error');
            }
        }

        function stopRegCam() {
            if (camStream) { camStream.getTracks().forEach(t => t.stop()); camStream = null; }
            const v = document.getElementById('regCamVideo');
            v.srcObject = null; v.style.display = 'none';
            document.getElementById('regCamPlaceholder').style.display = 'block';
        }

        function renderSampleSlots() {
            const labels = ['1. Front Pose', '2. Slight Left', '3. Slight Right'];
            for (let i = 0; i < 3; i++) {
                const slot = document.getElementById('slot_' + i);
                if (capturedSamples[i]) {
                    slot.className = 'sample-slot filled';
                    slot.innerHTML = '<img src="' + capturedSamples[i] + '" alt="Sample ' + (i+1) + '">';
                } else {
                    slot.className = 'sample-slot';
                    slot.innerHTML = '<span>' + labels[i] + '</span>';
                }
            }
            document.getElementById('nextSlotNum').innerText = Math.min(capturedSamples.length + 1, 3);
        }

        function captureSampleSlot() {
            const v = document.getElementById('regCamVideo');
            if (!camStream || v.readyState < 2) {
                showToast('Start the live camera first or upload sample images.', 'error');
                return;
            }
            const c = document.getElementById('regCanvas');
            c.getContext('2d').drawImage(v, 0, 0, c.width, c.height);
            const dataUrl = c.toDataURL('image/jpeg', 0.85);
            if (capturedSamples.length < 3) {
                capturedSamples.push(dataUrl);
            } else {
                capturedSamples[capturedSamples.length - 1] = dataUrl;
            }
            renderSampleSlots();
            showToast('Captured sample #' + capturedSamples.length + '/3. Adjust pose slightly for the next sample.', 'info');
        }

        function addUploadedSample(evt) {
            const f = evt.target.files && evt.target.files[0];
            if (!f) return;
            const reader = new FileReader();
            reader.onload = function(e) {
                const img = new Image();
                img.onload = function() {
                    const c = document.getElementById('regCanvas');
                    c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
                    const compressed = c.toDataURL('image/jpeg', 0.85);
                    if (capturedSamples.length < 3) capturedSamples.push(compressed);
                    else capturedSamples[2] = compressed;
                    renderSampleSlots();
                    showToast('Added image sample #' + capturedSamples.length + '.', 'info');
                };
                img.src = e.target.result;
            };
            reader.readAsDataURL(f);
            evt.target.value = '';
        }

        function clearSamples() {
            capturedSamples = [];
            renderSampleSlots();
        }

        async function submitRegistration() {
            if (!currentStudentId) { showToast('Locate a student first before registering.', 'error'); return; }
            if (!document.getElementById('consentCheck').checked) { showToast('Student biometric consent checkbox must be checked.', 'error'); return; }
            if (currentStudentRegistered && !document.getElementById('allowUpdateCheck').checked) {
                showToast('Student already has a face registration. Check "Allow Overwrite" to replace it.', 'error'); return;
            }
            if (capturedSamples.length === 0) { showToast('Capture or upload at least 1 clear face sample first (3 recommended).', 'error'); return; }

            const btn = document.getElementById('submitRegBtn');
            btn.disabled = true;
            btn.innerHTML = '<i class="fa-solid fa-spinner fa-spin"></i> Running OpenCV YuNet + SFace Validation & Encryption...';

            const params = new URLSearchParams();
            params.append('csrf_token', CSRF_TOKEN);
            params.append('action', 'register');
            params.append('student_id', String(currentStudentId));
            params.append('consent_given', 'true');
            params.append('allow_update', document.getElementById('allowUpdateCheck').checked ? 'true' : 'false');
            capturedSamples.forEach(s => params.append('samples', s));

            try {
                const res = await fetch('api/face-register', { method: 'POST', body: params });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message + ' (' + data.model_version + ')', 'success');
                    stopRegCam();
                    setTimeout(() => location.reload(), 1200);
                } else {
                    showToast(data.message || 'Face validation rejected.', 'error');
                }
            } catch (e) {
                showToast('Communication failed: ' + e.message, 'error');
            } finally {
                btn.disabled = false;
                btn.innerHTML = '<i class="fa-solid fa-fingerprint"></i> Validate Face & Save Encrypted Biometric Template';
            }
        }

        async function deleteFaceData() {
            if (!currentStudentId || !confirm('Revoke biometric consent and permanently delete encrypted face data for this student?')) return;
            const params = new URLSearchParams();
            params.append('csrf_token', CSRF_TOKEN);
            params.append('action', 'delete');
            params.append('student_id', String(currentStudentId));
            try {
                const res = await fetch('api/face-register', { method: 'POST', body: params });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message, 'success');
                    setTimeout(() => location.reload(), 900);
                } else {
                    showToast(data.message || 'Delete failed.', 'error');
                }
            } catch (e) {
                showToast('Delete error: ' + e.message, 'error');
            }
        }

        function filterStatusTable() {
            const q = document.getElementById('filterRoster').value.toLowerCase().trim();
            document.querySelectorAll('#statusTable tbody tr').forEach(tr => {
                tr.style.display = tr.innerText.toLowerCase().includes(q) ? '' : 'none';
            });
        }

        document.addEventListener('DOMContentLoaded', checkAiHealth);
    </script>
</body>
</html>
