<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.List, java.util.ArrayList, java.util.Map, java.util.HashMap" %>
<%@ include file="db.jsp" %>
<%@ include file="mail_helper.jsp" %>
<%@ include file="sms_helper.jsp" %>
<%
    if (session == null || session.getAttribute("username") == null) {
        response.sendRedirect("login.jsp");
        return;
    }

    String username = (String) session.getAttribute("username");
    String role = (String) session.getAttribute("role");

    String smtpMsg = "";
    String smtpStatusType = "info";
    String smsMsg = "";
    String smsStatusType = "info";

    // Handle SMTP configuration & test email
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        request.setCharacterEncoding("UTF-8");
        String action = request.getParameter("action");
        if ("save_smtp".equals(action)) {
            String email = request.getParameter("mail_sender_email") != null ? request.getParameter("mail_sender_email").trim() : "";
            String pass = request.getParameter("mail_sender_password") != null ? request.getParameter("mail_sender_password").trim() : "";
            String name = request.getParameter("mail_sender_name") != null ? request.getParameter("mail_sender_name").trim() : "";

            try {
                PreparedStatement psUpd = con.prepareStatement("INSERT INTO college_settings (setting_key, setting_value) VALUES (?, ?) ON DUPLICATE KEY UPDATE setting_value=VALUES(setting_value)");
                psUpd.setString(1, "mail_sender_email"); psUpd.setString(2, email); psUpd.executeUpdate();
                psUpd.setString(1, "mail_sender_password"); psUpd.setString(2, pass); psUpd.executeUpdate();
                psUpd.setString(1, "mail_sender_name"); psUpd.setString(2, name); psUpd.executeUpdate();
                psUpd.close();
                smtpMsg = "Gmail SMTP gateway credentials saved successfully!";
                smtpStatusType = "success";
            } catch (Exception ex) {
                smtpMsg = "Error saving settings: " + ex.getMessage();
                smtpStatusType = "error";
            }
        } else if ("test_smtp".equals(action)) {
            String testTo = request.getParameter("test_recipient");
            String host = "smtp.gmail.com";
            String port = "587";
            String user = request.getParameter("mail_sender_email");
            String pass = request.getParameter("mail_sender_password");
            String fromName = request.getParameter("mail_sender_name");

            String testSub = "SmartAttend Test Notice: Real-Time Verification";
            String testBody = "Dear Administrator / Parent,\n\nThis is a verified live test notification from the SmartAttend College Attendance System (Department of MCA).\n\nYour Gmail SMTP gateway and Google App Password are functioning properly. When students are marked absent, official notices in their preferred language (English, Kannada, Hindi, Telugu) will now be delivered directly to parent email inboxes!\n\nRegards,\nDr. Manjula Sanjay Koti\nHOD & Dean, Department of MCA";

            String res = MailService.sendEmail(host, port, user, pass, fromName, testTo, testSub, testBody);
            if ("SUCCESS".equals(res)) {
                smtpMsg = "SUCCESS! Verified live test email delivered to " + testTo + "!";
                smtpStatusType = "success";
            } else {
                smtpMsg = res + " — Ensure you use a 16-character Google App Password from myaccount.google.com/apppasswords";
                smtpStatusType = "error";
            }
        } else if ("resend".equals(action)) {
            try {
                int nid = Integer.parseInt(request.getParameter("notif_id"));
                String host = "smtp.gmail.com", port = "587", user = "", pass = "", fromName = "SmartAttend - Department of MCA";
                try (Statement stS = con.createStatement(); ResultSet rsS = stS.executeQuery("SELECT setting_key, setting_value FROM college_settings")) {
                    while (rsS.next()) {
                        String k = rsS.getString("setting_key");
                        String v = rsS.getString("setting_value");
                        if ("mail_smtp_host".equals(k) && v != null) host = v;
                        if ("mail_smtp_port".equals(k) && v != null) port = v;
                        if ("mail_sender_email".equals(k) && v != null) user = v;
                        if ("mail_sender_password".equals(k) && v != null) pass = v;
                        if ("mail_sender_name".equals(k) && v != null) fromName = v;
                    }
                }
                try (PreparedStatement psGet = con.prepareStatement("SELECT parent_email, email_subject, message_body FROM parent_notifications WHERE id=?")) {
                    psGet.setInt(1, nid);
                    try (ResultSet rsG = psGet.executeQuery()) {
                        if (rsG.next()) {
                            String to = rsG.getString("parent_email");
                            String sub = rsG.getString("email_subject");
                            String body = rsG.getString("message_body");
                            String res = MailService.sendEmail(host, port, user, pass, fromName, to, sub, body);
                            String newStatus = "SUCCESS".equals(res) ? ("Delivered to " + to) : ("Failed: " + res);
                            if (newStatus.length() > 250) newStatus = newStatus.substring(0, 247) + "...";
                            try (PreparedStatement psUpd = con.prepareStatement("UPDATE parent_notifications SET status=?, email_status=?, retry_count=COALESCE(retry_count,0)+1 WHERE id=?")) {
                                psUpd.setString(1, newStatus);
                                psUpd.setString(2, newStatus);
                                psUpd.setInt(3, nid);
                                psUpd.executeUpdate();
                            }
                            if ("SUCCESS".equals(res)) {
                                smtpMsg = "Resent email notice #" + nid + " successfully to " + to + "!";
                                smtpStatusType = "success";
                            } else {
                                smtpMsg = "Email resend failed for #" + nid + ": " + res;
                                smtpStatusType = "error";
                            }
                        }
                    }
                }
            } catch (Exception ex) {
                smtpMsg = "Resend error: " + ex.getMessage();
                smtpStatusType = "error";
            }
        }
    }

    // Load current SMTP, SMS & college config
    String currentSmtpUser = "nagarajvatagal87@gmail.com";
    String currentSmtpPass = "";
    String currentSmtpName = "SmartAttend College ERP";
    String currentSmsProvider = "none";
    String currentSmsKey = "";
    String currentSmsSender = "SMRTAT";
    String currentSmsTemplate = "Dear Parent, Your ward {student_name}, Roll Number {roll_no}, was marked ABSENT for {subject} on {date}. Please contact the respective faculty for further information.";
    String institutionName = "College Attendance ERP";
    String adminFullName = "HOD / Principal";
    String userDept = "Master of Computer Applications";
    String userFullName = username;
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

        Statement stSmtp = con.createStatement();
        ResultSet rsS = stSmtp.executeQuery("SELECT setting_key, setting_value FROM college_settings");
        while (rsS.next()) {
            String k = rsS.getString("setting_key");
            String v = rsS.getString("setting_value");
            if (v == null) continue;
            if ("mail_sender_email".equals(k)) currentSmtpUser = v;
            if ("mail_sender_password".equals(k)) currentSmtpPass = v;
            if ("mail_sender_name".equals(k)) currentSmtpName = v;
            if ("sms_provider".equals(k)) currentSmsProvider = v;
            if ("sms_api_key".equals(k)) currentSmsKey = v;
            if ("sms_sender_id".equals(k)) currentSmsSender = v;
            if ("sms_template_absent".equals(k)) currentSmsTemplate = v;
            if ("institution_name".equals(k)) institutionName = v;
            if ("admin_name".equals(k)) adminFullName = v;
        }
        rsS.close();
        stSmtp.close();
    } catch(Exception e) {}

    String filterLang = request.getParameter("lang");
    if (filterLang == null) filterLang = "ALL";

    String filterDate = request.getParameter("date");
    if (filterDate == null) filterDate = "";

    List<Map<String, String>> notifList = new ArrayList<>();
    int countTotal = 0, countKn = 0, countEn = 0, countHi = 0, countTe = 0;

    try {
        if (con != null) {
            boolean scopeByDept = !("principal".equalsIgnoreCase(role) && isSuperAdmin);
            String sql = "SELECT * FROM parent_notifications WHERE 1=1 ";
            if (scopeByDept) {
                sql += "AND department = ? ";
            }
            if (!"ALL".equalsIgnoreCase(filterLang)) {
                sql += "AND language = ? ";
            }
            if (!filterDate.isEmpty()) {
                sql += "AND date = ? ";
            }
            sql += "ORDER BY id DESC LIMIT 200";

            PreparedStatement ps = con.prepareStatement(sql);
            int idx = 1;
            if (scopeByDept) {
                ps.setString(idx++, userDept);
            }
            if (!"ALL".equalsIgnoreCase(filterLang)) {
                ps.setString(idx++, filterLang);
            }
            if (!filterDate.isEmpty()) {
                ps.setString(idx++, filterDate);
            }

            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                countTotal++;
                Map<String, String> n = new HashMap<>();
                n.put("id", String.valueOf(rs.getInt("id")));
                n.put("student_name", rs.getString("student_name"));
                n.put("roll_no", String.valueOf(rs.getInt("roll_no")));
                n.put("division", rs.getString("division"));
                n.put("parent_name", rs.getString("parent_name"));
                n.put("parent_email", rs.getString("parent_email"));
                n.put("parent_phone", rs.getString("parent_phone"));
                String lang = rs.getString("language");
                n.put("language", lang);
                n.put("subject", rs.getString("subject"));
                n.put("date", String.valueOf(rs.getDate("date")));
                n.put("email_subject", rs.getString("email_subject"));
                n.put("message_body", rs.getString("message_body"));
                n.put("channel", rs.getString("channel"));
                String stRaw = rs.getString("status");
                String emSt = rs.getString("email_status");
                String smSt = rs.getString("sms_status");
                if (emSt == null || emSt.trim().isEmpty()) emSt = stRaw != null ? stRaw : "Queued";
                if (smSt == null || smSt.trim().isEmpty()) smSt = "SMS Gateway Not Configured";
                n.put("status", stRaw != null ? stRaw : "Queued");
                n.put("email_status", emSt);
                n.put("sms_status", smSt);
                n.put("created_at", String.valueOf(rs.getTimestamp("created_at")));

                if ("Kannada".equalsIgnoreCase(lang)) countKn++;
                else if ("Hindi".equalsIgnoreCase(lang)) countHi++;
                else if ("Telugu".equalsIgnoreCase(lang)) countTe++;
                else countEn++;

                notifList.add(n);
            }
            rs.close();
            ps.close();
        }
    } catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Parent Absentee Notification Dispatch Log</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        .lang-pill {
            font-size: 0.74rem;
            padding: 0.2rem 0.6rem;
            border-radius: 6px;
            font-weight: 700;
            display: inline-flex;
            align-items: center;
            gap: 0.35rem;
        }
        .lang-en { background: #eff6ff; color: #1e40af; border: 1px solid #bfdbfe; }
        .lang-kn { background: #fef3c7; color: #92400e; border: 1px solid #fde68a; }
        .lang-hi { background: #f3e8ff; color: #6b21a8; border: 1px solid #d8b4fe; }
        .lang-te { background: #ecfdf5; color: #065f46; border: 1px solid #a7f3d0; }
    </style>
</head>
<body>

    <!-- Professional Navbar -->
    <header class="navbar">
        <a href="<%= "principal".equalsIgnoreCase(role) ? "principal_panel.jsp" : "teacher_home.jsp" %>" class="nav-brand">
            <div class="nav-logo">
                <i class="fa-solid fa-graduation-cap"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span>College Attendance ERP</span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <% if ("principal".equalsIgnoreCase(role)) { %>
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
                <li><a href="parent_notifications.jsp" class="nav-link active"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-chart-line"></i> Reports</a></li>
            </ul>
        </nav>

        <div class="nav-user">
            <div class="user-badge">
                <div class="user-avatar"><%= username.substring(0, 1).toUpperCase() %></div>
                <span><%= userFullName %></span>
            </div>
            <a href="logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
        </div>
    </header>

    <main class="main-content">

        <!-- Header Profile Card in Soft Light Blue Tint -->
        <div class="profile-card" style="margin-bottom:1.5rem;">
            <div class="profile-card-inner">
                <div class="profile-main-info">
                    <div class="profile-avatar-large">
                        <i class="fa-solid fa-envelope-open-text"></i>
                    </div>
                    <div class="profile-name-block">
                        <h1>
                            Automated Parent Absentee Notification Dispatch Center
                            <span class="badge badge-info" style="font-size:0.75rem;">Multi-Language Engine</span>
                        </h1>
                        <div class="profile-meta-chips">
                            <span class="meta-chip">
                                <i class="fa-solid fa-building-columns"></i> Institution: <strong><%= institutionName %></strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-solid fa-language"></i> Supported Languages: <strong>English, ಕನ್ನಡ (Kannada), हिंदी (Hindi), తెలుగు (Telugu)</strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-solid fa-bell"></i> Trigger: <strong>Automated upon marking Absent in Roll Call</strong>
                            </span>
                        </div>
                    </div>
                </div>

                <div class="profile-card-actions">
                    <button class="btn btn-outline" onclick="window.print()">
                        <i class="fa-solid fa-print"></i> Print Dispatch Log
                    </button>
                </div>
            </div>
        </div>

        <!-- KPI Stats Cards in Pastel Tints -->
        <div class="stats-grid">
            <div class="stat-card stat-blue">
                <div class="stat-icon blue">
                    <i class="fa-solid fa-paper-plane"></i>
                </div>
                <div class="stat-info">
                    <h3><%= notifList.size() %></h3>
                    <p>Total Alerts Logged</p>
                </div>
            </div>

            <div class="stat-card stat-amber">
                <div class="stat-icon amber">
                    <i class="fa-solid fa-language"></i>
                </div>
                <div class="stat-info">
                    <h3><%= countKn %></h3>
                    <p>Kannada (ಕನ್ನಡ) Notices</p>
                </div>
            </div>

            <div class="stat-card stat-purple">
                <div class="stat-icon purple">
                    <i class="fa-solid fa-language"></i>
                </div>
                <div class="stat-info">
                    <h3><%= countHi %></h3>
                    <p>Hindi (हिंदी) Notices</p>
                </div>
            </div>

            <div class="stat-card stat-green">
                <div class="stat-icon green">
                    <i class="fa-solid fa-language"></i>
                </div>
                <div class="stat-info">
                    <h3><%= countEn %></h3>
                    <p>English Notices</p>
                </div>
            </div>
        </div>

        <!-- Live Gmail SMTP Gateway Configuration Card -->
        <div class="card" style="margin-bottom:1.5rem; border:1.5px solid #cbd5e1; box-shadow:0 4px 12px -2px rgba(0,0,0,0.05);">
            <div class="card-header" style="background:#f8fafc; border-bottom:1.5px solid #e2e8f0; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.75rem;">
                <div>
                    <h2 style="font-size:1.15rem; color:#0f172a; margin:0;">
                        <i class="fa-solid fa-server" style="color:var(--primary);"></i> Live Gmail SMTP Gateway & App Password Configuration
                    </h2>
                    <p style="font-size:0.82rem; color:var(--text-muted); margin:0.25rem 0 0 0;">
                        Connect your Gmail account using a 16-character Google App Password to deliver live absentee emails directly to parents.
                    </p>
                </div>
                <div>
                    <% if (currentSmtpPass != null && !currentSmtpPass.trim().isEmpty()) { %>
                        <span class="badge badge-present" style="font-size:0.8rem; padding:0.35rem 0.75rem;">
                            <i class="fa-solid fa-circle-check"></i> Live Gateway Configured
                        </span>
                    <% } else { %>
                        <span class="badge badge-absent" style="font-size:0.8rem; padding:0.35rem 0.75rem; background:#fff1f2; color:#be123c; border:1px solid #fecdd3;">
                            <i class="fa-solid fa-triangle-exclamation"></i> App Password Required
                        </span>
                    <% } %>
                </div>
            </div>

            <div class="card-body" style="padding:1.4rem 1.75rem;">
                <% if (!smtpMsg.isEmpty()) { %>
                    <div style="background:<%= "success".equals(smtpStatusType) ? "#ecfdf5" : "#fff1f2" %>; border:1.5px solid <%= "success".equals(smtpStatusType) ? "#a7f3d0" : "#fecdd3" %>; color:<%= "success".equals(smtpStatusType) ? "#065f46" : "#be123c" %>; padding:0.85rem 1.15rem; border-radius:10px; margin-bottom:1.25rem; font-size:0.9rem; font-weight:700; display:flex; align-items:center; gap:0.6rem;">
                        <i class="fa-solid <%= "success".equals(smtpStatusType) ? "fa-circle-check" : "fa-circle-exclamation" %>" style="font-size:1.2rem;"></i>
                        <span><%= smtpMsg %></span>
                    </div>
                <% } %>

                <form method="post" action="parent_notifications.jsp">
                    <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap:1rem; margin-bottom:1rem;">
                        <div class="form-group" style="margin-bottom:0;">
                            <label style="font-size:0.82rem; font-weight:700; color:#334155; margin-bottom:0.35rem; display:block;">
                                <i class="fa-solid fa-envelope" style="color:var(--primary);"></i> Sender Gmail Address
                            </label>
                            <input type="email" name="mail_sender_email" class="form-control" style="background:#ffffff;" value="<%= currentSmtpUser %>" placeholder="e.g. yourname@gmail.com" required>
                        </div>

                        <div class="form-group" style="margin-bottom:0;">
                            <label style="font-size:0.82rem; font-weight:700; color:#334155; margin-bottom:0.35rem; display:flex; justify-content:space-between; align-items:center;">
                                <span><i class="fa-solid fa-key" style="color:#d97706;"></i> Google 16-Char App Password</span>
                                <a href="https://myaccount.google.com/apppasswords" target="_blank" style="font-size:0.75rem; color:#2563eb; text-decoration:underline;">Generate Password →</a>
                            </label>
                            <div style="position:relative;">
                                <input type="password" name="mail_sender_password" id="smtpPassInput" class="form-control" style="background:#ffffff; padding-right:2.5rem; font-family:monospace; letter-spacing:0.1em;" value="<%= currentSmtpPass %>" placeholder="xxxx xxxx xxxx xxxx" required>
                                <button type="button" onclick="toggleSmtpPass()" style="position:absolute; right:0.75rem; top:50%; transform:translateY(-50%); background:none; border:none; color:#64748b; cursor:pointer;" title="Show/Hide">
                                    <i class="fa-regular fa-eye" id="smtpPassIcon"></i>
                                </button>
                            </div>
                        </div>

                        <div class="form-group" style="margin-bottom:0;">
                            <label style="font-size:0.82rem; font-weight:700; color:#334155; margin-bottom:0.35rem; display:block;">
                                <i class="fa-solid fa-signature" style="color:#7c3aed;"></i> Sender Display Name
                            </label>
                            <input type="text" name="mail_sender_name" class="form-control" style="background:#ffffff;" value="<%= currentSmtpName %>" placeholder="SmartAttend - Department of MCA" required>
                        </div>
                    </div>

                    <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:1rem; padding-top:0.75rem; border-top:1px dashed #e2e8f0;">
                        <button type="submit" name="action" value="save_smtp" class="btn btn-primary" style="height:42px; display:inline-flex; align-items:center; gap:0.5rem;">
                            <i class="fa-solid fa-floppy-disk"></i> Save SMTP Credentials
                        </button>

                        <div style="display:flex; align-items:center; gap:0.5rem; flex-wrap:wrap;">
                            <input type="email" name="test_recipient" class="form-control" style="width:250px; height:42px; background:#ffffff;" value="<%= currentSmtpUser %>" placeholder="Test Recipient Email">
                            <button type="submit" name="action" value="test_smtp" class="btn btn-outline" style="height:42px; border-color:#2563eb; color:#2563eb; background:#eff6ff; display:inline-flex; align-items:center; gap:0.5rem;">
                                <i class="fa-solid fa-paper-plane"></i> Send Live Test Email
                            </button>
                        </div>
                    </div>
                </form>
            </div>
        </div>

        <!-- Filter Bar Card in Soft Light Purple Tint -->
        <div class="card card-light-purple" style="padding:1.15rem 1.5rem; margin-bottom:1.5rem;">
            <form method="get" action="parent_notifications.jsp" style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:1rem;">
                
                <div style="display:flex; align-items:center; gap:0.75rem; flex-wrap:wrap;">
                    <label style="font-weight:700; color:#4c1d95; font-size:0.88rem;">
                        <i class="fa-solid fa-filter"></i> Filter Language:
                    </label>
                    <select name="lang" class="form-control" style="width:170px; background:#fff;" onchange="this.form.submit()">
                        <option value="ALL" <%= "ALL".equalsIgnoreCase(filterLang) ? "selected" : "" %>>All Languages</option>
                        <option value="English" <%= "English".equalsIgnoreCase(filterLang) ? "selected" : "" %>>English</option>
                        <option value="Kannada" <%= "Kannada".equalsIgnoreCase(filterLang) ? "selected" : "" %>>Kannada (ಕನ್ನಡ)</option>
                        <option value="Hindi" <%= "Hindi".equalsIgnoreCase(filterLang) ? "selected" : "" %>>Hindi (हिंदी)</option>
                        <option value="Telugu" <%= "Telugu".equalsIgnoreCase(filterLang) ? "selected" : "" %>>Telugu (తెలుగు)</option>
                    </select>

                    <label style="font-weight:700; color:#4c1d95; font-size:0.88rem; margin-left:0.5rem;">
                        <i class="fa-solid fa-calendar"></i> Date:
                    </label>
                    <input type="date" name="date" class="form-control" style="width:160px; background:#fff;" value="<%= filterDate %>" onchange="this.form.submit()">

                    <% if (!"ALL".equalsIgnoreCase(filterLang) || !filterDate.isEmpty()) { %>
                        <a href="parent_notifications.jsp" class="btn btn-outline btn-sm">Reset</a>
                    <% } %>
                </div>

                <div class="search-box" style="max-width:300px;">
                    <i class="fa-solid fa-magnifying-glass"></i>
                    <input type="text" id="searchNotif" class="form-control" placeholder="Search student or parent..." onkeyup="filterNotifTable()">
                </div>

            </form>
        </div>

        <!-- Notifications Table -->
        <div class="card">
            <div class="card-header">
                <h2><i class="fa-solid fa-list-check"></i> Dispatched Parent Alerts Register</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">Records saved directly into MySQL database</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table" id="notifTable">
                    <thead>
                        <tr>
                            <th style="width: 70px;">Roll</th>
                            <th>Student Name</th>
                            <th>Course / Subject</th>
                            <th>Parent Phone & Email</th>
                            <th>Language</th>
                            <th>Date</th>
                            <th>Email Delivery</th>
                            <th>WhatsApp / Phone Alert</th>
                            <th style="text-align: right; width: 200px;">Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            for (int i = 0; i < notifList.size(); i++) {
                                Map<String, String> n = notifList.get(i);
                                String lang = n.get("language");
                                String langClass = "lang-en";
                                String langLabel = "English";
                                if ("Kannada".equalsIgnoreCase(lang)) { langClass = "lang-kn"; langLabel = "ಕನ್ನಡ"; }
                                else if ("Hindi".equalsIgnoreCase(lang)) { langClass = "lang-hi"; langLabel = "हिंदी"; }
                                else if ("Telugu".equalsIgnoreCase(lang)) { langClass = "lang-te"; langLabel = "తెలుగు"; }
                        %>
                        <tr>
                            <td><strong>#<%= n.get("roll_no") %></strong></td>
                            <td>
                                <strong><%= n.get("student_name") %></strong>
                                <div style="font-size:0.75rem; color:var(--text-muted);">Div <%= n.get("division") %></div>
                            </td>
                            <td>
                                <span class="badge" style="background:#eff6ff; color:#1e40af; border:1px solid #bfdbfe;">
                                    <%= n.get("subject") %>
                                </span>
                            </td>
                            <td>
                                <div><strong><%= n.get("parent_name") %></strong></div>
                                <div style="font-size:0.75rem; color:var(--text-muted);">
                                    <i class="fa-solid fa-phone" style="color:var(--success);"></i> <%= n.get("parent_phone") %> &nbsp;|&nbsp;
                                    <i class="fa-solid fa-envelope" style="color:var(--primary);"></i> <%= n.get("parent_email") %>
                                </div>
                            </td>
                            <td>
                                <span class="lang-pill <%= langClass %>">
                                    <i class="fa-solid fa-language"></i> <%= langLabel %>
                                </span>
                            </td>
                            <td><%= n.get("date") %></td>
                            <td>
                                <%
                                    String emSt = n.get("email_status") != null ? n.get("email_status") : "Queued";
                                    boolean emOk = emSt.startsWith("Delivered") || "Dispatched".equalsIgnoreCase(emSt);
                                    boolean emFail = emSt.startsWith("Failed");
                                    String emBadge = emOk ? "badge-present" : (emFail ? "badge-absent" : "badge-warning");
                                    String emIcon = emOk ? "fa-check-double" : (emFail ? "fa-triangle-exclamation" : "fa-clock");
                                %>
                                <span class="badge <%= emBadge %>" style="font-size:0.71rem; white-space:normal; text-align:left;">
                                    <i class="fa-solid <%= emIcon %>"></i> <%= emSt %>
                                </span>
                            </td>
                            <td>
                                <%
                                    String rawPh = n.get("parent_phone") != null ? n.get("parent_phone").replaceAll("[^0-9]", "") : "";
                                    if (rawPh.length() == 10) rawPh = "91" + rawPh;
                                    else if (rawPh.startsWith("0") && rawPh.length() == 11) rawPh = "91" + rawPh.substring(1);
                                    String waMsg = institutionName + ": Your ward " + n.get("student_name") + " (Roll #" + n.get("roll_no") + ") was marked ABSENT for " + n.get("subject") + " on " + n.get("date") + ".";
                                    String waUrl = !rawPh.isEmpty() ? ("https://wa.me/" + rawPh + "?text=" + java.net.URLEncoder.encode(waMsg, "UTF-8")) : "";
                                %>
                                <% if (!rawPh.isEmpty()) { %>
                                    <span class="badge badge-present" style="font-size:0.71rem; background:#dcfce7; color:#15803d; border:1px solid #86efac;">
                                        <i class="fa-brands fa-whatsapp"></i> WhatsApp Ready
                                    </span>
                                <% } else { %>
                                    <span class="badge badge-warning" style="font-size:0.71rem;">
                                        <i class="fa-solid fa-phone-slash"></i> No Phone Registered
                                    </span>
                                <% } %>
                            </td>
                            <td style="text-align: right; white-space:nowrap;">
                                <button type="button" class="btn btn-outline btn-sm" onclick="showMailModal(<%= i %>)">
                                    <i class="fa-regular fa-envelope"></i> View
                                </button>
                                <% if (!emSt.startsWith("Delivered") && n.get("parent_email") != null && n.get("parent_email").contains("@")) { %>
                                    <form method="post" action="parent_notifications.jsp" style="display:inline;">
                                        <input type="hidden" name="action" value="resend">
                                        <input type="hidden" name="notif_id" value="<%= n.get("id") %>">
                                        <button type="submit" class="btn btn-outline btn-sm" style="color:#2563eb; border-color:#93c5fd;" title="Retry Email Dispatch">
                                            <i class="fa-solid fa-rotate-right"></i> Email
                                        </button>
                                    </form>
                                <% } %>
                                <% if (!rawPh.isEmpty()) { %>
                                    <a href="<%= waUrl %>" target="_blank" class="btn btn-outline btn-sm" style="color:#15803d; border-color:#86efac; background:#dcfce7; font-weight:700;" title="Send Direct WhatsApp Alert">
                                        <i class="fa-brands fa-whatsapp"></i> WhatsApp
                                    </a>
                                <% } %>
                            </td>
                        </tr>
                        <% } %>

                        <% if (notifList.isEmpty()) { %>
                        <tr>
                            <td colspan="9" style="text-align:center; padding:3rem 1.5rem; color:var(--text-muted);">
                                <i class="fa-regular fa-envelope-open" style="font-size:2.5rem; margin-bottom:0.75rem; display:block; opacity:0.35; color:#2563eb;"></i>
                                <h3 style="font-size:1.15rem; color:#1e293b; margin-bottom:0.35rem;">No Parent Absentee Alerts Recorded Yet</h3>
                                <p style="font-size:0.85rem; max-width:460px; margin:auto;">
                                    Whenever a course faculty marks any student Absent ('A') in roll call, an automated notice is generated and dispatched to their parents in their chosen language.
                                </p>
                            </td>
                        </tr>
                        <% } %>
                    </tbody>
                </table>
            </div>
        </div>

    </main>

    <!-- Modal to View Translated Email Body -->
    <div class="modal-overlay" id="mailModal">
        <div class="modal-box" style="max-width:580px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-envelope-circle-check" style="color:var(--primary);"></i> Parent Absentee Notice Transcript</h3>
                <button type="button" class="modal-close" onclick="closeModal('mailModal')">&times;</button>
            </div>
            <div class="modal-body">
                <div style="background:#f8fafc; border:1px solid #cbd5e1; border-radius:8px; padding:0.85rem; margin-bottom:0.75rem; font-size:0.84rem;">
                    <div><strong>Recipient Parent:</strong> <span id="mParent"></span> (<span id="mPhone"></span>)</div>
                    <div style="margin-top:0.25rem;"><strong>Email Address:</strong> <span id="mEmail"></span></div>
                    <div style="margin-top:0.25rem;"><strong>Student Ward:</strong> <span id="mStudent"></span></div>
                    <div style="margin-top:0.25rem;"><strong>Language:</strong> <span id="mLang" class="lang-pill lang-en"></span></div>
                    <div style="margin-top:0.25rem;"><strong>Subject:</strong> <span id="mSubj"></span></div>
                </div>
                <div style="white-space:pre-wrap; background:#ffffff; border:1.5px solid #bfdbfe; border-radius:8px; padding:1.15rem; font-size:0.88rem; line-height:1.6; color:#0f172a;" id="mBody">
                </div>
            </div>
            <div class="modal-footer">
                <button type="button" class="btn btn-primary" onclick="closeModal('mailModal')">Close</button>
            </div>
        </div>
    </div>

    <script>
        const notifData = [
            <% for (Map<String, String> n : notifList) { %>
                {
                    student: "<%= n.get("student_name").replace("\"", "\\\"") %> (#<%= n.get("roll_no") %>, Div <%= n.get("division") %>)",
                    parent: "<%= n.get("parent_name").replace("\"", "\\\"") %>",
                    email: "<%= n.get("parent_email").replace("\"", "\\\"") %>",
                    phone: "<%= n.get("parent_phone").replace("\"", "\\\"") %>",
                    lang: "<%= n.get("language") %>",
                    subj: "<%= n.get("email_subject").replace("\"", "\\\"") %>",
                    body: `<%= n.get("message_body").replace("`", "\\`") %>`
                },
            <% } %>
        ];

        function showMailModal(idx) {
            if (notifData[idx]) {
                const item = notifData[idx];
                document.getElementById('mStudent').innerText = item.student;
                document.getElementById('mParent').innerText = item.parent;
                document.getElementById('mEmail').innerText = item.email;
                document.getElementById('mPhone').innerText = item.phone;
                document.getElementById('mLang').innerText = item.lang;
                document.getElementById('mSubj').innerText = item.subj;
                document.getElementById('mBody').innerText = item.body;
                document.getElementById('mailModal').classList.add('active');
            }
        }

        function closeModal(id) {
            document.getElementById(id).classList.remove('active');
        }

        function filterNotifTable() {
            const query = document.getElementById('searchNotif').value.toLowerCase().trim();
            const rows = document.querySelectorAll('#notifTable tbody tr');
            rows.forEach(row => {
                const text = row.innerText.toLowerCase();
                row.style.display = text.includes(query) ? '' : 'none';
            });
        }

        function toggleSmtpPass() {
            const input = document.getElementById('smtpPassInput');
            const icon = document.getElementById('smtpPassIcon');
            if (input.type === 'password') {
                input.type = 'text';
                icon.classList.remove('fa-eye');
                icon.classList.add('fa-eye-slash');
            } else {
                input.type = 'password';
                icon.classList.remove('fa-eye-slash');
                icon.classList.add('fa-eye');
            }
        }
    </script>
</body>
</html>