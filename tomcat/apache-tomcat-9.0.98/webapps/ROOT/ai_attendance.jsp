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
    if ("student".equalsIgnoreCase(role)) {
        response.sendRedirect("student_home.jsp");
        return;
    }
    boolean isPrincipal = "principal".equalsIgnoreCase(role);
    String fullName = session.getAttribute("full_name") != null ? session.getAttribute("full_name").toString() : username;
    String userDept = session.getAttribute("department") != null ? session.getAttribute("department").toString() : "Master of Computer Applications";
    String todayDate = new java.sql.Date(System.currentTimeMillis()).toString();
    String paramDate = request.getParameter("date");
    if (paramDate != null && !paramDate.trim().isEmpty()) todayDate = paramDate.trim();
    String paramSubject = request.getParameter("subject") != null ? request.getParameter("subject").trim() : "";
    String paramDiv = request.getParameter("division") != null ? request.getParameter("division").trim().toUpperCase() : "A";
    String paramSem = request.getParameter("semester") != null && !request.getParameter("semester").trim().isEmpty() ? request.getParameter("semester").trim() : "Sem 1";
    String csrfToken = SecurityUtil.getOrCreateCsrfToken(session);

    List<String> mySubjects = new ArrayList<>();
    List<String> divisions = new ArrayList<>();
    try {
        if (con != null) {
            PreparedStatement psSub = con.prepareStatement("SELECT subject_name FROM subjects WHERE faculty_username=? ORDER BY subject_name");
            psSub.setString(1, username);
            ResultSet rsSub = psSub.executeQuery();
            while (rsSub.next()) mySubjects.add(rsSub.getString("subject_name"));
            rsSub.close(); psSub.close();

            PreparedStatement psDiv = con.prepareStatement("SELECT DISTINCT division FROM students WHERE department=? ORDER BY division");
            psDiv.setString(1, userDept);
            ResultSet rsDiv = psDiv.executeQuery();
            while (rsDiv.next()) divisions.add(rsDiv.getString("division"));
            rsDiv.close(); psDiv.close();
        }
    } catch (Exception e) {}
    if (divisions.isEmpty()) divisions.add("A");
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Individual AI Face Recognition Attendance</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        .ai-workspace { display: grid; grid-template-columns: minmax(320px, 440px) 1fr; gap: 1.5rem; margin-bottom: 1.5rem; align-items: start; }
        @media (max-width: 920px) { .ai-workspace { grid-template-columns: 1fr; } }
        .cam-box { background: #0f172a; border-radius: 14px; padding: 1rem; color: #fff; }
        .cam-frame { position: relative; width: 100%; height: 280px; background: #1e293b; border-radius: 10px; overflow: hidden; display: flex; align-items: center; justify-content: center; border: 2px solid #334155; }
        .cam-reticle { position: absolute; width: 175px; height: 215px; border: 2px solid rgba(56, 189, 248, 0.85); border-radius: 50% / 45%; box-shadow: 0 0 0 9999px rgba(15, 23, 42, 0.25); pointer-events: none; }
        .indicator-row { display: flex; gap: 0.5rem; flex-wrap: wrap; margin-top: 0.75rem; }
        .ind-pill { padding: 0.28rem 0.65rem; border-radius: 99px; font-size: 0.74rem; font-weight: 700; background: #1e293b; border: 1px solid #334155; color: #cbd5e1; }
        .ind-pill.ok { background: #064e3b; border-color: #10b981; color: #6ee7b7; }
        .ind-pill.err { background: #7f1d1d; border-color: #f87171; color: #fecaca; }
        .recog-card { background: #f8fafc; border: 1.5px solid #cbd5e1; border-radius: 12px; padding: 1rem; margin-bottom: 1rem; }
        .recog-card.matched { background: #ecfdf5; border-color: #6ee7b7; }
        .recog-card.rejected { background: #fff1f2; border-color: #fecdd3; }
        .kpi-strip { display: grid; grid-template-columns: repeat(auto-fit, minmax(140px, 1fr)); gap: 0.85rem; margin-bottom: 1.5rem; }
        .kpi-mini { background: #fff; border: 1.5px solid #e2e8f0; border-radius: 10px; padding: 0.85rem 1rem; text-align: center; }
        .kpi-mini h3 { margin: 0; font-size: 1.5rem; font-weight: 800; color: #0f172a; }
        .kpi-mini p { margin: 0.15rem 0 0 0; font-size: 0.74rem; font-weight: 700; color: #64748b; text-transform: uppercase; }
    </style>
</head>
<body>
    <header class="navbar">
        <a href="teacher_home.jsp" class="nav-brand">
            <div class="nav-logo"><i class="fa-solid fa-camera"></i></div>
            <div class="nav-title"><h2>SmartAttend</h2><span>AI Individual Attendance &bull; <%= userDept %></span></div>
        </a>
        <nav>
            <ul class="nav-menu">
                <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Dashboard</a></li>
                <li><a href="ai_attendance.jsp" class="nav-link active"><i class="fa-solid fa-camera"></i> AI Attendance</a></li>
                <li><a href="face_registration.jsp" class="nav-link"><i class="fa-solid fa-id-card-clip"></i> Face Registration</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-user-graduate"></i> Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
            </ul>
        </nav>
        <div class="nav-user">
            <div class="user-badge"><div class="user-avatar"><%= username.substring(0, 1).toUpperCase() %></div><span><%= fullName %></span></div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">
        <% if (isPrincipal) { %>
            <div class="card" style="background:#fff1f2; border:1.5px solid #fecdd3; padding:2rem; text-align:center;">
                <h2 style="color:#991b1b;">View-Only Role — Only Assigned Course Faculty Can Run AI Attendance Sessions</h2>
                <p style="color:#7f1d1d;">HOD/Principal accounts manage faculty attendance and institutional analytics while assigned professors execute student roll call.</p>
                <a href="principal_panel.jsp" class="btn btn-primary" style="margin-top:1rem;">Return to Executive Overview</a>
            </div>
        <% } else { %>

        <!-- Top Session Metadata & Control Header -->
        <div class="card card-light-blue" style="margin-bottom:1.25rem;">
            <div class="card-body" style="padding:1.2rem 1.5rem;">
                <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:1rem; margin-bottom:1rem;">
                    <div>
                        <span class="badge" style="background:#fff; color:var(--primary); border:1px solid #bfdbfe;">
                            <i class="fa-solid fa-building-columns"></i> <%= userDept %> &bull; Faculty: <%= fullName %>
                        </span>
                        <h1 style="font-size:1.45rem; font-weight:800; color:#1e3a8a; margin:0.35rem 0 0 0;">
                            AI Face Recognition Attendance Session
                        </h1>
                    </div>
                    <div style="display:flex; gap:0.6rem; align-items:center; flex-wrap:wrap;">
                        <span id="sessionStatusBadge" class="badge badge-warning" style="font-size:0.82rem; padding:0.45rem 0.85rem;">SESSION NOT STARTED</span>
                        <span id="aiServiceBadge" class="badge badge-info" style="font-size:0.8rem; padding:0.45rem 0.85rem;">Checking AI...</span>
                        <span class="badge" style="background:#fff; color:#334155; border:1px solid #cbd5e1;" id="liveClock"><%= todayDate %></span>
                    </div>
                </div>

                <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(170px, 1fr)); gap:0.75rem; align-items:end;">
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Attendance Format</label>
                        <select id="aiFormatSwitch" class="form-control" style="background:#eff6ff; font-weight:700; color:#1e3a8a; border-color:#93c5fd;" onchange="if(this.value==='MANUAL') goToManualFallback();">
                            <option value="AI_FACE" selected>AI Face Recognition</option>
                            <option value="MANUAL">Manual Roll Call (Sheet)</option>
                        </select>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Assigned Course / Subject</label>
                        <select id="sessSubject" class="form-control" style="background:#fff;">
                            <% if (mySubjects.isEmpty()) { %><option value="">No Assigned Subject</option><% } %>
                            <% for (String sub : mySubjects) { %><option value="<%= sub %>" <%= sub.equalsIgnoreCase(paramSubject) ? "selected" : "" %>><%= sub %></option><% } %>
                        </select>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Semester</label>
                        <select id="sessSem" class="form-control" style="background:#fff;">
                            <option value="Sem 1" <%= "Sem 1".equalsIgnoreCase(paramSem) ? "selected" : "" %>>Sem 1</option>
                            <option value="Sem 2" <%= "Sem 2".equalsIgnoreCase(paramSem) ? "selected" : "" %>>Sem 2</option>
                            <option value="Sem 3" <%= "Sem 3".equalsIgnoreCase(paramSem) ? "selected" : "" %>>Sem 3</option>
                            <option value="Sem 4" <%= "Sem 4".equalsIgnoreCase(paramSem) ? "selected" : "" %>>Sem 4</option>
                        </select>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Division</label>
                        <select id="sessDiv" class="form-control" style="background:#fff;">
                            <% for (String d : divisions) { %><option value="<%= d %>" <%= d.equalsIgnoreCase(paramDiv) ? "selected" : "" %>>Division <%= d %></option><% } %>
                        </select>
                    </div>
                    <div class="form-group" style="margin-bottom:0;">
                        <label>Attendance Date (System)</label>
                        <input type="date" id="sessDate" class="form-control" style="background:#fff;" value="<%= todayDate %>">
                    </div>
                    <div style="display:flex; gap:0.5rem; flex-wrap:wrap;">
                        <button type="button" id="startSessBtn" class="btn btn-primary" onclick="startSession()" style="height:42px;" <%= mySubjects.isEmpty() ? "disabled" : "" %>>
                            <i class="fa-solid fa-play"></i> START AI ATTENDANCE
                        </button>
                        <button type="button" id="endSessBtn" class="btn" onclick="openFinalizeModal()" style="display:none; height:42px; background:#dc2626; color:#fff; font-weight:700;">
                            <i class="fa-solid fa-flag-checkered"></i> END ATTENDANCE
                        </button>
                    </div>
                </div>
            </div>
        </div>

        <!-- Live Statistics Strip (All real MySQL session metrics) -->
        <div class="kpi-strip">
            <div class="kpi-mini"><h3 id="kpiEligible">0</h3><p>Total Eligible</p></div>
            <div class="kpi-mini" style="border-color:#bfdbfe;"><h3 id="kpiRegistered" style="color:#1d4ed8;">0</h3><p>Face Registered</p></div>
            <div class="kpi-mini" style="border-color:#a7f3d0;"><h3 id="kpiPresent" style="color:#059669;">0</h3><p>Present (P)</p></div>
            <div class="kpi-mini" style="border-color:#fde68a;"><h3 id="kpiPending" style="color:#d97706;">0</h3><p>Pending</p></div>
            <div class="kpi-mini" style="border-color:#fecdd3;"><h3 id="kpiAbsent" style="color:#dc2626;">0</h3><p>Absent Finalized</p></div>
            <div class="kpi-mini" style="border-color:#fca5a5;"><h3 id="kpiFailures" style="color:#b91c1c;">0</h3><p>Recog Failures</p></div>
        </div>

        <!-- Active AI Recognition Studio -->
        <div id="studioWorkspace" class="ai-workspace" style="display:none;">
            <!-- Left: Live Camera & Recognition Result -->
            <div>
                <div class="cam-box">
                    <div class="cam-frame">
                        <video id="attVideo" autoplay playsinline muted style="width:100%; height:100%; object-fit:cover; display:none;"></video>
                        <img id="attUploadPreview" style="width:100%; height:100%; object-fit:cover; display:none;">
                        <div id="attCamPlaceholder" style="text-align:center; color:#94a3b8; font-size:0.84rem; padding:1rem;">
                            <i class="fa-solid fa-user-viewfinder" style="font-size:2.4rem; color:#38bdf8; display:block; margin-bottom:0.5rem;"></i>
                            Click <strong>Start Camera</strong> so students can stand 1-by-1 in front of the lens.
                        </div>
                        <div class="cam-reticle"></div>
                    </div>
                    <canvas id="attCanvas" width="480" height="360" style="display:none;"></canvas>

                    <div class="indicator-row">
                        <span id="indCam" class="ind-pill"><i class="fa-solid fa-video-slash"></i> Camera Off</span>
                        <span id="indLiveness" class="ind-pill"><i class="fa-solid fa-shield-halved"></i> Liveness Ready</span>
                        <span id="indRecog" class="ind-pill"><i class="fa-solid fa-face-smile"></i> Awaiting Scan</span>
                    </div>

                    <div style="display:flex; gap:0.5rem; flex-wrap:wrap; margin-top:0.9rem;">
                        <button type="button" class="btn btn-sm btn-primary" onclick="startAttCamera()">
                            <i class="fa-solid fa-video"></i> Start Camera
                        </button>
                        <button type="button" class="btn btn-sm btn-outline" style="background:#1e293b; color:#e2e8f0; border-color:#475569;" onclick="stopAttCamera()">
                            <i class="fa-solid fa-stop"></i> Stop Camera
                        </button>
                        <button type="button" id="scanBtn" class="btn btn-sm" style="background:#059669; color:#fff; font-weight:800; flex:1;" onclick="scanIndividualStudent()">
                            <i class="fa-solid fa-expand"></i> Capture & Recognize Student
                        </button>
                    </div>
                    <div style="display:flex; gap:0.5rem; flex-wrap:wrap; margin-top:0.55rem; align-items:center; justify-content:space-between;">
                        <label style="display:flex; align-items:center; gap:0.4rem; font-size:0.78rem; cursor:pointer; color:#93c5fd;">
                            <input type="checkbox" id="autoScanToggle" onchange="toggleAutoScan()"> Auto-Scan Next Student (Every 4s)
                        </label>
                        <label class="btn btn-sm btn-outline" style="background:#1e293b; color:#93c5fd; border-color:#475569; margin:0; cursor:pointer;">
                            <i class="fa-solid fa-upload"></i> Test Frame Upload
                            <input type="file" id="attFrameUpload" accept="image/*" style="display:none;" onchange="handleUploadRecognize(event)">
                        </label>
                    </div>
                </div>

                <!-- Live Recognition Result Card -->
                <div id="recogResultCard" class="recog-card" style="margin-top:1rem;">
                    <div style="font-size:0.78rem; font-weight:800; text-transform:uppercase; color:#64748b; margin-bottom:0.35rem;">
                        Latest Recognition Verification Result
                    </div>
                    <div id="recogHeadline" style="font-size:1.05rem; font-weight:800; color:#0f172a;">Ready to scan first student...</div>
                    <div id="recogMeta" style="font-size:0.82rem; color:#475569; margin-top:0.25rem;">
                        Every scan passes OpenCV YuNet single-face detection, anti-spoof liveness, SFace 128-D matching, and Java authorization before marking Present.
                    </div>
                </div>
            </div>

            <!-- Right: Live Session Student Status Table & Manual Fallback -->
            <div class="card" style="margin-bottom:0;">
                <div class="card-header" style="background:#f8fafc; border-bottom:1px solid #cbd5e1; display:flex; justify-content:space-between; align-items:center;">
                    <h2 style="margin:0;"><i class="fa-solid fa-users-viewfinder" style="color:var(--primary);"></i> Session Attendance Live Ledger</h2>
                    <span style="font-size:0.78rem; color:#475569; font-weight:700;">Fallback Manual controls always available</span>
                </div>
                <div class="table-responsive">
                    <table class="custom-table" id="sessionRosterTable">
                        <thead>
                            <tr>
                                <th>Roll</th>
                                <th>Student</th>
                                <th>Biometric</th>
                                <th>Status & Method</th>
                                <th>Scan Time / Score</th>
                                <th style="text-align:right;">Manual Override</th>
                            </tr>
                        </thead>
                        <tbody id="sessionRosterBody"></tbody>
                    </table>
                </div>
            </div>
        </div>

        <!-- Finalized Absent Notification Report Banner -->
        <div id="finalReportCard" class="card" style="display:none; background:#ecfdf5; border:1.5px solid #a7f3d0;">
            <div class="card-body" id="finalReportBody"></div>
        </div>
        <% } %>
    </main>

    <!-- Confirm End Attendance / Finalize Modal -->
    <div class="modal-overlay" id="finalizeModal">
        <div class="modal-box" style="max-width:560px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-flag-checkered" style="color:#dc2626;"></i> Confirm Session Finalization</h3>
                <button type="button" class="modal-close" onclick="document.getElementById('finalizeModal').classList.remove('active')">&times;</button>
            </div>
            <div class="modal-body">
                <p style="font-size:0.88rem; color:#334155; line-height:1.55;">
                    A face scan failure alone never marks a student absent automatically. Review pending students carefully before closing this session:
                </p>
                <div id="finalizeSummaryBox" style="background:#f8fafc; border:1px solid #cbd5e1; border-radius:8px; padding:0.9rem; margin:0.85rem 0; font-size:0.85rem;"></div>
                <p style="font-size:0.82rem; color:#991b1b; font-weight:700;">
                    Confirming finalization will mark remaining PENDING students as ABSENT (A), lock this session, sync the database, and automatically trigger Parent Email & SMS notifications.
                </p>
            </div>
            <div class="modal-footer">
                <button type="button" class="btn btn-outline" onclick="document.getElementById('finalizeModal').classList.remove('active')">Review Pending First</button>
                <button type="button" id="confirmFinBtn" class="btn" style="background:#dc2626; color:#fff; font-weight:700;" onclick="confirmFinalizeSession()">
                    <i class="fa-solid fa-check-double"></i> Confirm Finalize & Send Alerts
                </button>
            </div>
        </div>
    </div>

    <script>
        const CSRF_TOKEN = "<%= csrfToken %>";
        let activeSessionId = null;
        let currentSessionState = null;
        let attStream = null;
        let autoTimer = null;
        let scanBusy = false;

        setInterval(() => {
            const el = document.getElementById('liveClock');
            if (el) el.innerText = new Date().toLocaleString();
        }, 1000);

        async function checkAiHealth() {
            const b = document.getElementById('aiServiceBadge');
            if (!b) return;
            try {
                const res = await fetch('api/face-register?action=health');
                const d = await res.json();
                if (d.status === 'healthy') {
                    b.className = 'badge badge-present';
                    b.innerHTML = '<i class="fa-solid fa-robot"></i> AI Ready (' + d.model_version + ')';
                } else {
                    b.className = 'badge badge-absent';
                    b.innerHTML = '<i class="fa-solid fa-triangle-exclamation"></i> AI Models Missing';
                }
            } catch (e) {
                b.className = 'badge badge-absent';
                b.innerHTML = '<i class="fa-solid fa-plug-circle-xmark"></i> Python AI Offline (Use Manual)';
            }
        }

        function goToManualFallback() {
            const d = document.getElementById('sessDate').value;
            const s = document.getElementById('sessSubject').value;
            const div = document.getElementById('sessDiv').value;
            location.href = 'take_attendance.jsp?date=' + encodeURIComponent(d) + '&subject=' + encodeURIComponent(s) + '&division=' + encodeURIComponent(div);
        }

        async function startSession() {
            const params = new URLSearchParams();
            params.append('csrf_token', CSRF_TOKEN);
            params.append('action', 'start');
            params.append('subject', document.getElementById('sessSubject').value);
            params.append('semester', document.getElementById('sessSem').value);
            params.append('division', document.getElementById('sessDiv').value);
            params.append('session_date', document.getElementById('sessDate').value);

            const btn = document.getElementById('startSessBtn');
            btn.disabled = true;
            try {
                const res = await fetch('api/attendance-session', { method: 'POST', body: params });
                const data = await res.json();
                if (!data.success) {
                    alert(data.message || 'Could not start AI attendance session.');
                    btn.disabled = false;
                    return;
                }
                activeSessionId = data.session_id;
                document.getElementById('studioWorkspace').style.display = 'grid';
                document.getElementById('finalReportCard').style.display = 'none';
                document.getElementById('endSessBtn').style.display = 'inline-flex';
                btn.style.display = 'none';
                document.getElementById('sessSubject').disabled = true;
                document.getElementById('sessSem').disabled = true;
                document.getElementById('sessDiv').disabled = true;
                document.getElementById('sessDate').disabled = true;
                applySessionState(data);
            } catch (e) {
                alert('Error starting session: ' + e.message);
                btn.disabled = false;
            }
        }

        function applySessionState(st) {
            currentSessionState = st;
            const badge = document.getElementById('sessionStatusBadge');
            if (st.status === 'ACTIVE') {
                badge.className = 'badge badge-present';
                badge.innerHTML = '<i class="fa-solid fa-circle-dot"></i> SESSION ACTIVE (#' + st.session_id + ')';
            } else {
                badge.className = 'badge badge-info';
                badge.innerHTML = '<i class="fa-solid fa-lock"></i> ' + st.status + ' (#' + st.session_id + ')';
            }
            const k = st.stats || {};
            document.getElementById('kpiEligible').innerText = k.total_eligible || 0;
            document.getElementById('kpiRegistered').innerText = k.face_registered || 0;
            document.getElementById('kpiPresent').innerText = k.present || 0;
            document.getElementById('kpiPending').innerText = k.pending || 0;
            document.getElementById('kpiAbsent').innerText = k.absent || 0;
            document.getElementById('kpiFailures').innerText = k.recognition_failures || 0;

            const tbody = document.getElementById('sessionRosterBody');
            tbody.innerHTML = '';
            const locked = st.status !== 'ACTIVE';
            (st.students || []).forEach(stu => {
                const tr = document.createElement('tr');
                let statusPill = '<span class="badge badge-warning">PENDING</span>';
                if (stu.status === 'P') statusPill = '<span class="badge badge-present"><i class="fa-solid fa-check"></i> PRESENT (' + stu.marking_method + ')</span>';
                if (stu.status === 'A') statusPill = '<span class="badge badge-absent"><i class="fa-solid fa-xmark"></i> ABSENT (' + stu.marking_method + ')</span>';

                tr.innerHTML =
                    '<td><strong>#' + stu.roll_no + '</strong></td>' +
                    '<td><strong>' + escapeHtml(stu.name) + '</strong></td>' +
                    '<td>' + (stu.face_registered ? '<span class="badge badge-info" style="font-size:0.7rem;">Enrolled</span>' : '<span class="badge" style="background:#f1f5f9;color:#64748b;font-size:0.7rem;">No Face</span>') + '</td>' +
                    '<td>' + statusPill + '</td>' +
                    '<td style="font-size:0.76rem; color:#475569;">' + (stu.marked_at ? stu.marked_at : '—') + (stu.match_score > 0 ? (' | Score ' + (stu.match_score * 100).toFixed(1) + '%') : '') + '</td>' +
                    '<td style="text-align:right; white-space:nowrap;">' +
                        (locked ? '<span style="color:#94a3b8;font-size:0.75rem;">Locked</span>' :
                        '<button type="button" class="btn btn-sm btn-outline" style="color:#059669; border-color:#86efac;" onclick="manualMark(' + stu.student_id + ',\'P\')">P</button> ' +
                        '<button type="button" class="btn btn-sm btn-outline" style="color:#dc2626; border-color:#fecaca;" onclick="manualMark(' + stu.student_id + ',\'A\')">A</button>') +
                    '</td>';
                tbody.appendChild(tr);
            });
        }

        async function startAttCamera() {
            const ind = document.getElementById('indCam');
            if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
                ind.className = 'ind-pill err';
                ind.innerHTML = '<i class="fa-solid fa-triangle-exclamation"></i> Camera Unsupported (Need HTTPS/localhost)';
                return;
            }
            try {
                attStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'user', width: 480, height: 360 } });
                const v = document.getElementById('attVideo');
                v.srcObject = attStream;
                v.style.display = 'block';
                document.getElementById('attUploadPreview').style.display = 'none';
                document.getElementById('attCamPlaceholder').style.display = 'none';
                ind.className = 'ind-pill ok';
                ind.innerHTML = '<i class="fa-solid fa-video"></i> Camera Active';
            } catch (err) {
                ind.className = 'ind-pill err';
                ind.innerHTML = '<i class="fa-solid fa-triangle-exclamation"></i> Permission Denied';
                setRecogResult(false, 'Camera Permission Error', err.message + '. Grant browser camera access or use Manual Mode fallback.');
            }
        }

        function stopAttCamera() {
            if (autoTimer) { clearInterval(autoTimer); autoTimer = null; document.getElementById('autoScanToggle').checked = false; }
            if (attStream) { attStream.getTracks().forEach(t => t.stop()); attStream = null; }
            const v = document.getElementById('attVideo');
            if (v) { v.srcObject = null; v.style.display = 'none'; }
            document.getElementById('attCamPlaceholder').style.display = 'block';
            const ind = document.getElementById('indCam');
            ind.className = 'ind-pill';
            ind.innerHTML = '<i class="fa-solid fa-video-slash"></i> Camera Off';
        }

        function toggleAutoScan() {
            if (document.getElementById('autoScanToggle').checked) {
                autoTimer = setInterval(() => {
                    if (!scanBusy && activeSessionId && attStream) scanIndividualStudent();
                }, 4000);
            } else if (autoTimer) {
                clearInterval(autoTimer); autoTimer = null;
            }
        }

        function grabCanvasData() {
            const v = document.getElementById('attVideo');
            const c = document.getElementById('attCanvas');
            c.getContext('2d').drawImage(v, 0, 0, c.width, c.height);
            return c.toDataURL('image/jpeg', 0.85);
        }

        async function scanIndividualStudent() {
            if (!activeSessionId || scanBusy) return;
            const v = document.getElementById('attVideo');
            if (!attStream || v.readyState < 2) {
                setRecogResult(false, 'Camera Not Running', 'Click Start Camera first or upload a test frame.');
                return;
            }
            scanBusy = true;
            const indRec = document.getElementById('indRecog');
            const indLiv = document.getElementById('indLiveness');
            indRec.className = 'ind-pill';
            indRec.innerHTML = '<i class="fa-solid fa-spinner fa-spin"></i> Scanning Face...';

            try {
                // Capture 2-frame burst 220ms apart for genuine active liveness micro-motion check
                const frame1 = grabCanvasData();
                await new Promise(r => setTimeout(r, 220));
                const frame2 = grabCanvasData();

                await submitRecognitionPayload(frame1, [frame2]);
            } finally {
                scanBusy = false;
            }
        }

        function handleUploadRecognize(evt) {
            const f = evt.target.files && evt.target.files[0];
            if (!f || !activeSessionId) return;
            const reader = new FileReader();
            reader.onload = function(e) {
                const img = new Image();
                img.onload = async function() {
                    const c = document.getElementById('attCanvas');
                    c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
                    const b64 = c.toDataURL('image/jpeg', 0.85);
                    const prev = document.getElementById('attUploadPreview');
                    prev.src = b64; prev.style.display = 'block';
                    document.getElementById('attCamPlaceholder').style.display = 'none';
                    await submitRecognitionPayload(b64, []);
                };
                img.src = e.target.result;
            };
            reader.readAsDataURL(f);
            evt.target.value = '';
        }

        async function submitRecognitionPayload(primaryImg, burstArr) {
            const indRec = document.getElementById('indRecog');
            const indLiv = document.getElementById('indLiveness');
            const params = new URLSearchParams();
            params.append('csrf_token', CSRF_TOKEN);
            params.append('action', 'recognize');
            params.append('session_id', String(activeSessionId));
            params.append('image', primaryImg);
            burstArr.forEach(bf => params.append('burst_frames', bf));

            try {
                const res = await fetch('api/attendance-session', { method: 'POST', body: params });
                const data = await res.json();
                if (data.state) applySessionState(data.state);

                if (data.matched && data.success) {
                    indLiv.className = 'ind-pill ok';
                    indLiv.innerHTML = '<i class="fa-solid fa-shield-check"></i> Liveness Verified';
                    indRec.className = 'ind-pill ok';
                    indRec.innerHTML = '<i class="fa-solid fa-check"></i> Matched #' + data.roll_no;
                    const detail = 'Department: ' + data.department + ' | Match Score: ' + (data.match_score * 100).toFixed(1) + '% | Status: PRESENT | Time: ' + data.scan_time;
                    setRecogResult(true, (data.already_marked ? 'Already Present: ' : 'SUCCESS: ') + data.student_name + ' (Roll #' + data.roll_no + ')', detail);
                } else {
                    indLiv.className = data.liveness_verified ? 'ind-pill ok' : 'ind-pill err';
                    indLiv.innerHTML = data.liveness_verified ? '<i class="fa-solid fa-shield-check"></i> Liveness OK' : '<i class="fa-solid fa-ban"></i> Liveness/Quality Failed';
                    indRec.className = 'ind-pill err';
                    indRec.innerHTML = '<i class="fa-solid fa-xmark"></i> Not Matched';
                    setRecogResult(false, 'Recognition Rejected (Not Marked)', data.message || 'Unknown face or validation check failed.');
                }
            } catch (e) {
                indRec.className = 'ind-pill err';
                indRec.innerHTML = '<i class="fa-solid fa-triangle-exclamation"></i> Error';
                setRecogResult(false, 'Recognition Error', e.message);
            }
        }

        function setRecogResult(ok, title, meta) {
            const card = document.getElementById('recogResultCard');
            card.className = 'recog-card ' + (ok ? 'matched' : 'rejected');
            document.getElementById('recogHeadline').innerText = title;
            document.getElementById('recogMeta').innerText = meta;
        }

        async function manualMark(studentId, status) {
            if (!activeSessionId) return;
            const params = new URLSearchParams();
            params.append('csrf_token', CSRF_TOKEN);
            params.append('action', 'manual_mark');
            params.append('session_id', String(activeSessionId));
            params.append('student_id', String(studentId));
            params.append('status', status);
            params.append('remarks', 'Faculty manual fallback/verification');
            const res = await fetch('api/attendance-session', { method: 'POST', body: params });
            const data = await res.json();
            if (data.state) applySessionState(data.state);
        }

        function openFinalizeModal() {
            stopAttCamera();
            if (!currentSessionState) return;
            const k = currentSessionState.stats || {};
            const absList = (currentSessionState.students || []).filter(s => s.status === 'A' || s.status === 'PENDING').map(s => '#' + s.roll_no + ' ' + s.name);
            document.getElementById('finalizeSummaryBox').innerHTML =
                '<div><strong>Present Marked:</strong> ' + (k.present || 0) + ' student(s)</div>' +
                '<div><strong>Absent (Not Recognized):</strong> ' + ((k.absent || 0) + (k.pending || 0)) + ' student(s) ' + (absList.length ? ('(' + escapeHtml(absList.join(', ')) + ')') : '(None)') + '</div>';
            document.getElementById('finalizeModal').classList.add('active');
        }

        async function confirmFinalizeSession() {
            const btn = document.getElementById('confirmFinBtn');
            btn.disabled = true;
            btn.innerHTML = '<i class="fa-solid fa-spinner fa-spin"></i> Finalizing & Dispatching Alerts...';

            const params = new URLSearchParams();
            params.append('csrf_token', CSRF_TOKEN);
            params.append('action', 'finalize');
            params.append('session_id', String(activeSessionId));
            params.append('confirm_finalize', 'true');

            try {
                const res = await fetch('api/attendance-session', { method: 'POST', body: params });
                const data = await res.json();
                document.getElementById('finalizeModal').classList.remove('active');
                if (data.state) applySessionState(data.state);
                document.getElementById('endSessBtn').style.display = 'none';
                document.getElementById('scanBtn').disabled = true;

                const reportCard = document.getElementById('finalReportCard');
                const body = document.getElementById('finalReportBody');
                reportCard.style.display = 'block';

                let html = '<h3 style="color:#065f46; margin-top:0;"><i class="fa-solid fa-circle-check"></i> ' + escapeHtml(data.message) + '</h3>';
                const notifs = data.notifications || [];
                if (notifs.length === 0) {
                    html += '<p style="color:#047857;">Zero finalized absences or notifications were already dispatched for this session.</p>';
                } else {
                    html += '<div style="display:grid; grid-template-columns:repeat(auto-fit, minmax(260px,1fr)); gap:0.75rem; margin-top:0.85rem;">';
                    notifs.forEach(n => {
                        let rawPh = String(n.parent_phone || '').replace(/[^0-9]/g, '');
                        if (rawPh.length === 10) rawPh = '91' + rawPh;
                        else if (rawPh.startsWith('0') && rawPh.length === 11) rawPh = '91' + rawPh.substring(1);
                        const waBtn = rawPh.length >= 10
                            ? '<a href="https://wa.me/' + rawPh + '?text=' + encodeURIComponent(n.sms_body || '') + '" target="_blank" class="btn btn-sm" style="margin-top:0.4rem; display:inline-flex; gap:0.3rem; align-items:center; background:#dcfce7; color:#15803d; border:1px solid #86efac; text-decoration:none; font-size:0.74rem; padding:0.2rem 0.5rem; border-radius:6px; font-weight:700;"><i class="fa-brands fa-whatsapp"></i> Send WhatsApp</a>'
                            : '';
                        const missingHint = (n.parent_email === 'Not Registered' && n.parent_phone === 'Not Registered')
                            ? '<div style="margin-top:0.3rem; font-size:0.72rem; color:#b45309;">Parent email/phone missing — <a href="manage_students.jsp" style="color:#1d4ed8; font-weight:700;">Update in Manage Students</a></div>'
                            : '';
                        html += '<div style="background:#fff; border:1px solid #bbf7d0; border-radius:8px; padding:0.75rem; font-size:0.8rem;">' +
                            '<strong>' + escapeHtml(n.student_name) + ' (#' + escapeHtml(n.roll_no) + ')</strong><br>' +
                            '<span style="color:#475569; font-size:0.74rem;">To: ' + escapeHtml(n.parent_email) + ' &bull; ' + escapeHtml(n.parent_phone) + '</span><br>' +
                            '<span style="color:#2563eb;"><i class="fa-solid fa-envelope"></i> ' + escapeHtml(n.email_status) + '</span><br>' +
                            '<span style="color:#059669;"><i class="fa-solid fa-mobile-screen"></i> ' + escapeHtml(n.sms_status) + '</span>' +
                            missingHint + waBtn + '</div>';
                    });
                    html += '</div>';
                }
                html += '<div style="margin-top:1rem;"><a href="parent_notifications.jsp" class="btn btn-primary btn-sm">Open Notification Dashboard</a> <a href="teacher_report.jsp" class="btn btn-outline btn-sm">View Reports</a></div>';
                body.innerHTML = html;
            } catch (e) {
                alert('Finalization failed: ' + e.message);
            } finally {
                btn.disabled = false;
                btn.innerHTML = '<i class="fa-solid fa-check-double"></i> Confirm Finalize & Send Alerts';
            }
        }

        function escapeHtml(s) {
            return String(s || '').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
        }

        document.addEventListener('DOMContentLoaded', checkAiHealth);
    </script>
</body>
</html>
