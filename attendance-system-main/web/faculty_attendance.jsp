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

    // Only HOD / Principal can take faculty attendance
    if (!"principal".equalsIgnoreCase(role)) {
        response.sendRedirect("teacher_home.jsp");
        return;
    }

    // Load logged-in HOD / Admin identity & department
    String hodDisplayName = username;
    String loggedInDept = "Master of Computer Applications";
    boolean isSuperAdmin = false;
    try {
        PreparedStatement psMe = con.prepareStatement("SELECT full_name, department, is_super_admin FROM users WHERE username=?");
        psMe.setString(1, username);
        ResultSet rsMe = psMe.executeQuery();
        if (rsMe.next()) {
            if (rsMe.getString("full_name") != null) hodDisplayName = rsMe.getString("full_name");
            if (rsMe.getString("department") != null) loggedInDept = rsMe.getString("department");
            isSuperAdmin = rsMe.getInt("is_super_admin") == 1;
        }
        rsMe.close(); psMe.close();
    } catch (Exception e) {}

    // Load college settings dynamically
    String institutionName = "College Attendance ERP";
    String adminFullName = hodDisplayName;
    String adminRole = isSuperAdmin ? "HOD & Principal" : ("HOD • " + loggedInDept);
    String smtpHost = "smtp.gmail.com";
    String smtpPort = "587";
    String smtpUser = "";
    String smtpPass = "";
    String senderName = "SmartAttend College ERP";
    String smsProv = "none", smsKey = "", smsSender = "SMRTAT";

    try {
        Statement stS = con.createStatement();
        ResultSet rsS = stS.executeQuery("SELECT setting_key, setting_value FROM college_settings");
        while (rsS.next()) {
            String k = rsS.getString("setting_key");
            String v = rsS.getString("setting_value");
            if (v == null) continue;
            if ("institution_name".equals(k)) institutionName = v;
            if (isSuperAdmin && "admin_name".equals(k)) adminFullName = v;
            if (isSuperAdmin && "admin_role".equals(k)) adminRole = v;
            if ("mail_smtp_host".equals(k)) smtpHost = v;
            if ("mail_smtp_port".equals(k)) smtpPort = v;
            if ("mail_sender_email".equals(k)) smtpUser = v;
            if ("mail_sender_password".equals(k)) smtpPass = v;
            if ("mail_sender_name".equals(k)) senderName = v;
            if ("sms_provider".equals(k)) smsProv = v.trim();
            if ("sms_api_key".equals(k)) smsKey = v.trim();
            if ("sms_sender_id".equals(k)) smsSender = v.trim();
        }
        rsS.close();
        stS.close();
    } catch (Exception e) {}

    String todayDate = new java.sql.Date(System.currentTimeMillis()).toString();
    String selectedDate = request.getParameter("date");
    if (selectedDate == null || selectedDate.trim().isEmpty()) {
        selectedDate = todayDate;
    }
    String selectedDept = request.getParameter("dept_filter");
    if (!isSuperAdmin) {
        selectedDept = loggedInDept;
    } else if (selectedDept == null || selectedDept.trim().isEmpty()) {
        selectedDept = "ALL";
    }

    String message = "";
    String errorMessage = "";
    boolean isSaved = false;
    List<Map<String, String>> dispatchedFacultyAlerts = new ArrayList<>();
    List<Thread> mailThreads = new ArrayList<>();

    // Handle Retry of a Failed Faculty Email
    if ("POST".equalsIgnoreCase(request.getMethod()) && "resend_fac_mail".equals(request.getParameter("action"))) {
        try {
            int nid = Integer.parseInt(request.getParameter("notif_id"));
            PreparedStatement psGet = con.prepareStatement("SELECT faculty_email, email_subject, message_body FROM faculty_notifications WHERE id=?");
            psGet.setInt(1, nid);
            ResultSet rsG = psGet.executeQuery();
            if (rsG.next()) {
                String to = rsG.getString("faculty_email");
                String sub = rsG.getString("email_subject");
                String body = rsG.getString("message_body");
                String res = MailService.sendEmail(smtpHost, smtpPort, smtpUser, smtpPass, senderName, to, sub, body);
                String newStatus = "SUCCESS".equals(res) ? ("Delivered to " + to) : ("Failed: " + res);
                if (newStatus.length() > 250) newStatus = newStatus.substring(0, 247) + "...";
                PreparedStatement psUpd = con.prepareStatement("UPDATE faculty_notifications SET status=? WHERE id=?");
                psUpd.setString(1, newStatus);
                psUpd.setInt(2, nid);
                psUpd.executeUpdate();
                psUpd.close();
                if ("SUCCESS".equals(res)) {
                    isSaved = true;
                    message = "Faculty absence notice #" + nid + " resent successfully to " + to + "!";
                } else {
                    errorMessage = "Resend failed: " + res;
                }
            }
            rsG.close();
            psGet.close();
        } catch (Exception ex) {
            errorMessage = "Retry error: " + ex.getMessage();
        }
    }

    // Handle Faculty Attendance Save
    if (request.getParameter("save_faculty") != null) {
        request.setCharacterEncoding("UTF-8");
        try {
            String facSql = "SELECT id, username, full_name, department, email, phone FROM users WHERE role='teacher' "
                          + (!"ALL".equalsIgnoreCase(selectedDept) ? "AND department=? " : "")
                          + "ORDER BY full_name";
            PreparedStatement psFac = con.prepareStatement(facSql);
            if (!"ALL".equalsIgnoreCase(selectedDept)) psFac.setString(1, selectedDept);
            ResultSet rsFac = psFac.executeQuery();

            PreparedStatement check = con.prepareStatement(
                "SELECT id FROM faculty_attendance WHERE faculty_id=? AND date=?");
            PreparedStatement ins = con.prepareStatement(
                "INSERT INTO faculty_attendance (faculty_id, faculty_username, faculty_name, department, date, status, remarks, marked_by) " +
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
            PreparedStatement upd = con.prepareStatement(
                "UPDATE faculty_attendance SET status=?, remarks=?, marked_by=? WHERE id=?");
            PreparedStatement psNotif = con.prepareStatement(
                "INSERT INTO faculty_notifications (faculty_id, faculty_name, faculty_email, faculty_phone, department, date, status_marked, remarks, email_subject, message_body, status, sms_status) " +
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", Statement.RETURN_GENERATED_KEYS);

            int countMarked = 0;
            while (rsFac.next()) {
                int facId = rsFac.getInt("id");
                String facUser = rsFac.getString("username");
                String facName = rsFac.getString("full_name") != null ? rsFac.getString("full_name") : facUser;
                String dept = rsFac.getString("department") != null ? rsFac.getString("department") : "General";
                String facEmail = rsFac.getString("email") != null ? rsFac.getString("email").trim() : "";
                String facPhone = rsFac.getString("phone") != null ? rsFac.getString("phone").trim() : "";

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

                // Auto Email Notification when Faculty is marked ABSENT ('A')
                if ("A".equals(status)) {
                    String mailSub = "Faculty Absence Notice (" + selectedDate + ") - " + dept + " | " + institutionName;
                    String mailBody = "Dear " + facName + ",\n\n"
                                    + "This is an automated attendance notification from " + institutionName + " (" + dept + ").\n\n"
                                    + "You have been marked ABSENT in the Faculty Attendance Register for " + selectedDate + ".\n"
                                    + (!remarks.trim().isEmpty() ? "Remarks: " + remarks.trim() + "\n\n" : "\n")
                                    + "If this was an approved leave or on-duty assignment, please coordinate with " + adminFullName + " (" + adminRole + ") to update your record.\n\n"
                                    + "Regards,\n" + adminFullName + "\n" + adminRole + "\n" + institutionName;

                    String initStatus = "Queued";
                    if (facEmail.contains("@") && smtpPass != null && !smtpPass.trim().isEmpty()) {
                        initStatus = "Sending via Gmail SMTP...";
                    } else if (smtpPass == null || smtpPass.trim().isEmpty()) {
                        initStatus = "Pending (SMTP App Password Not Set)";
                    } else {
                        initStatus = "No Faculty Email Registered";
                    }

                    boolean canFacEmail = facEmail.contains("@") && smtpPass != null && !smtpPass.trim().isEmpty();
                    boolean canFacSms = !facPhone.isEmpty() && !"none".equalsIgnoreCase(smsProv) && !smsKey.isEmpty();
                    String initSmsStatus = canFacSms ? ("Sending SMS via " + smsProv.toUpperCase() + "...") : (facPhone.isEmpty() ? "No Phone Registered" : "SMS Gateway Not Configured");
                    String facSmsText = institutionName + ": Prof. " + facName + ", you were marked ABSENT in Faculty Register on " + selectedDate + ".";

                    psNotif.setInt(1, facId);
                    psNotif.setString(2, facName);
                    psNotif.setString(3, facEmail.isEmpty() ? "Not Registered" : facEmail);
                    psNotif.setString(4, facPhone.isEmpty() ? "Not Registered" : facPhone);
                    psNotif.setString(5, dept);
                    psNotif.setString(6, selectedDate);
                    psNotif.setString(7, status);
                    psNotif.setString(8, remarks);
                    psNotif.setString(9, mailSub);
                    psNotif.setString(10, mailBody);
                    psNotif.setString(11, initStatus);
                    psNotif.setString(12, initSmsStatus);
                    psNotif.executeUpdate();

                    ResultSet rsKey = psNotif.getGeneratedKeys();
                    int notifId = rsKey.next() ? rsKey.getInt(1) : 0;
                    rsKey.close();

                    final Map<String, String> alertMap = new HashMap<>();
                    alertMap.put("faculty_name", facName);
                    alertMap.put("faculty_email", facEmail.isEmpty() ? "Not Registered" : facEmail);
                    alertMap.put("department", dept);
                    alertMap.put("status", initStatus);
                    dispatchedFacultyAlerts.add(alertMap);

                    if ((canFacEmail || canFacSms) && notifId > 0) {
                        final boolean fDoEm = canFacEmail, fDoSm = canFacSms;
                        final String fHost = smtpHost, fPort = smtpPort, fUser = smtpUser, fPass = smtpPass, fFrom = senderName;
                        final String fTo = facEmail, fSub = mailSub, fBody = mailBody;
                        final String fSmsP = smsProv, fSmsK = smsKey, fSmsS = smsSender, fPh = facPhone, fSmTxt = facSmsText;
                        final String fInitEm = initStatus, fInitSm = initSmsStatus;
                        final int fNid = notifId;
                        Thread mt = new Thread(new Runnable() {
                            public void run() {
                                String finalStatus = fInitEm;
                                String finalSmsSt = fInitSm;
                                if (fDoEm) {
                                    try {
                                        String res = MailService.sendEmail(fHost, fPort, fUser, fPass, fFrom, fTo, fSub, fBody);
                                        finalStatus = "SUCCESS".equals(res) ? ("Delivered to " + fTo) : ("Failed: " + res);
                                    } catch (Throwable t) {
                                        finalStatus = "Failed: " + t.getMessage();
                                    }
                                    if (finalStatus.length() > 250) finalStatus = finalStatus.substring(0, 247) + "...";
                                }
                                if (fDoSm) {
                                    try {
                                        String rs = SmsService.sendSms(fSmsP, fSmsK, fSmsS, fPh, fSmTxt);
                                        finalSmsSt = "SUCCESS".equals(rs) ? ("SMS Delivered to " + fPh) : ("SMS Failed: " + rs);
                                    } catch (Throwable t) {
                                        finalSmsSt = "SMS Failed: " + t.getMessage();
                                    }
                                    if (finalSmsSt.length() > 250) finalSmsSt = finalSmsSt.substring(0, 247) + "...";
                                }
                                alertMap.put("status", finalStatus);
                                try {
                                    String dbURL = System.getenv("DB_URL");
                                    String dbU = System.getenv("DB_USER");
                                    String dbP = System.getenv("DB_PASS");
                                    if (dbURL == null || dbURL.isEmpty()) dbURL = "jdbc:mysql://localhost:3306/attendance_db?allowPublicKeyRetrieval=true&useSSL=false&serverTimezone=UTC";
                                    if (dbU == null || dbU.isEmpty()) dbU = "root";
                                    if (dbP == null) dbP = "abcd";
                                    Class.forName("com.mysql.cj.jdbc.Driver");
                                    try (Connection cA = DriverManager.getConnection(dbURL, dbU, dbP);
                                         PreparedStatement psU = cA.prepareStatement("UPDATE faculty_notifications SET status=?, sms_status=? WHERE id=?")) {
                                        psU.setString(1, finalStatus);
                                        psU.setString(2, finalSmsSt);
                                        psU.setInt(3, fNid);
                                        psU.executeUpdate();
                                    }
                                } catch (Exception ex) {}
                            }
                        });
                        mt.start();
                        mailThreads.add(mt);
                    }
                }
            }
            psNotif.close();
            check.close();
            ins.close();
            upd.close();
            rsFac.close();
            psFac.close();

            for (Thread t : mailThreads) {
                try { t.join(12000); } catch (InterruptedException ie) {}
            }

            isSaved = true;
            message = "Faculty attendance for " + selectedDate + " recorded successfully (" + countMarked + " faculty members)!";
        } catch (Exception e) {
            errorMessage = "Error recording faculty attendance: " + e.getMessage();
        }
    }

    // Load Departments List
    List<String> deptsList = new ArrayList<>();
    try {
        Statement stDp = con.createStatement();
        ResultSet rsDp = stDp.executeQuery("SELECT dept_name FROM departments ORDER BY dept_name");
        while (rsDp.next()) deptsList.add(rsDp.getString("dept_name"));
        rsDp.close();
        ResultSet rsDp2 = stDp.executeQuery("SELECT DISTINCT department FROM users WHERE role='teacher' ORDER BY department");
        while (rsDp2.next()) {
            String dn = rsDp2.getString("department");
            if (dn != null && !dn.trim().isEmpty() && !deptsList.contains(dn)) deptsList.add(dn);
        }
        rsDp2.close();
        stDp.close();
    } catch (Exception e) {}

    // Load Faculty List & Existing Attendance (group multiple subjects cleanly)
    List<Map<String, Object>> facultyList = new ArrayList<>();
    int presCount = 0, absCount = 0, leaveCount = 0, odCount = 0;

    try {
        String sql = "SELECT u.id, u.username, u.full_name, u.department, u.email, " +
                     "GROUP_CONCAT(s.subject_name ORDER BY s.subject_name SEPARATOR ', ') AS subjects_taught, " +
                     "fa.status, fa.remarks " +
                     "FROM users u " +
                     "LEFT JOIN subjects s ON u.username = s.faculty_username " +
                     "LEFT JOIN faculty_attendance fa ON u.id = fa.faculty_id AND fa.date = ? " +
                     "WHERE u.role='teacher' " +
                     (!"ALL".equalsIgnoreCase(selectedDept) ? "AND u.department=? " : "") +
                     "GROUP BY u.id, u.username, u.full_name, u.department, u.email, fa.status, fa.remarks " +
                     "ORDER BY u.department, u.full_name";
        PreparedStatement ps = con.prepareStatement(sql);
        ps.setString(1, selectedDate);
        if (!"ALL".equalsIgnoreCase(selectedDept)) ps.setString(2, selectedDept);
        ResultSet rs = ps.executeQuery();

        while (rs.next()) {
            Map<String, Object> f = new HashMap<>();
            f.put("id", rs.getInt("id"));
            f.put("username", rs.getString("username"));
            f.put("full_name", rs.getString("full_name") != null ? rs.getString("full_name") : rs.getString("username"));
            f.put("department", rs.getString("department") != null ? rs.getString("department") : "General");
            f.put("email", rs.getString("email") != null ? rs.getString("email").trim() : "");
            f.put("subject", rs.getString("subjects_taught") != null ? rs.getString("subjects_taught") : "Unassigned");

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
    <title>SmartAttend - Faculty Attendance & Auto Alerts</title>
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
            flex-shrink: 0;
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

    <header class="navbar">
        <a href="principal_panel.jsp" class="nav-brand">
            <div class="nav-logo" style="background:#f5f3ff; color:#7c3aed; border-color:#ddd6fe;">
                <i class="fa-solid fa-building-columns"></i>
            </div>
            <div class="nav-title">
                <h2>SmartAttend</h2>
                <span><%= institutionName %></span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="principal_panel.jsp" class="nav-link"><i class="fa-solid fa-chart-pie"></i> Overview</a></li>
                <li><a href="faculty_attendance.jsp" class="nav-link active"><i class="fa-solid fa-user-check"></i> Faculty Attendance</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-users"></i> Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
                <li><a href="teacher_report.jsp" class="nav-link"><i class="fa-solid fa-file-invoice"></i> Reports</a></li>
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

        <!-- Executive Header Profile Card -->
        <div class="profile-card purple" style="margin-bottom:1.5rem;">
            <div class="profile-card-inner">
                <div class="profile-main-info">
                    <div class="profile-avatar-large purple">
                        <i class="fa-solid fa-user-check"></i>
                    </div>
                    <div class="profile-name-block">
                        <h1>
                            Faculty Attendance & Automated Alerts
                            <span class="badge" style="background:#ffffff; color:#7c3aed; border-color:#ddd6fe; font-size:0.75rem;"><i class="fa-solid fa-crown"></i> <%= adminRole %></span>
                        </h1>
                        <div class="profile-meta-chips">
                            <span class="meta-chip">
                                <i class="fa-solid fa-building-columns" style="color:#7c3aed;"></i> Scope: <strong><%= "ALL".equalsIgnoreCase(selectedDept) ? "All Departments" : selectedDept %></strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-solid fa-chalkboard-user" style="color:#7c3aed;"></i> Faculty Listed: <strong><%= facultyList.size() %> Professors</strong>
                            </span>
                            <span class="meta-chip">
                                <i class="fa-regular fa-calendar-check" style="color:#7c3aed;"></i> Date: <strong><%= selectedDate %></strong>
                            </span>
                        </div>
                    </div>
                </div>

                <div class="profile-card-actions" style="display:flex; gap:0.6rem;">
                    <a href="principal_panel.jsp" class="btn btn-outline">
                        <i class="fa-solid fa-user-plus"></i> Manage Faculty & Emails
                    </a>
                    <button class="btn btn-outline" onclick="window.print()">
                        <i class="fa-solid fa-print"></i> Print Register
                    </button>
                </div>
            </div>
        </div>

        <% if (isSaved) { %>
            <div style="background:#ecfdf5; border:1.5px solid #a7f3d0; color:#065f46; padding:1rem 1.25rem; border-radius:10px; margin-bottom:1.25rem; font-weight:700;">
                <div style="display:flex; align-items:center; gap:0.6rem;">
                    <i class="fa-solid fa-circle-check" style="font-size:1.2rem;"></i>
                    <span><%= message %></span>
                </div>
                <% if (!dispatchedFacultyAlerts.isEmpty()) { %>
                    <div style="margin-top:0.85rem; background:#ffffff; border:1px solid #bbf7d0; border-radius:8px; padding:0.85rem;">
                        <div style="font-size:0.85rem; color:#0f172a; margin-bottom:0.5rem;">
                            <i class="fa-solid fa-envelope" style="color:#2563eb;"></i> Automatic Absence Emails Triggered (<%= dispatchedFacultyAlerts.size() %> Absent):
                        </div>
                        <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap:0.6rem;">
                            <% for (Map<String, String> fa : dispatchedFacultyAlerts) {
                                String fSt = fa.get("status");
                                boolean ok = fSt.startsWith("Delivered");
                                boolean fail = fSt.startsWith("Failed");
                            %>
                            <div style="background:#f8fafc; border:1px solid #cbd5e1; border-radius:8px; padding:0.65rem; font-size:0.8rem;">
                                <strong><%= fa.get("faculty_name") %></strong> (<%= fa.get("department") %>)
                                <div style="color:#475569; font-size:0.75rem;"><%= fa.get("faculty_email") %></div>
                                <div style="margin-top:0.25rem; color:<%= ok ? "#059669" : (fail ? "#dc2626" : "#d97706") %>;">
                                    <i class="fa-solid <%= ok ? "fa-check-double" : (fail ? "fa-triangle-exclamation" : "fa-clock") %>"></i> <%= fSt %>
                                </div>
                            </div>
                            <% } %>
                        </div>
                    </div>
                <% } %>
            </div>
        <% } %>

        <% if (!errorMessage.isEmpty()) { %>
            <div style="background:#fff1f2; border:1.5px solid #fecdd3; color:#be123c; padding:1rem 1.25rem; border-radius:10px; margin-bottom:1.25rem; font-weight:700; display:flex; align-items:center; gap:0.6rem;">
                <i class="fa-solid fa-triangle-exclamation" style="font-size:1.2rem;"></i>
                <span><%= errorMessage %></span>
            </div>
        <% } %>

        <!-- Date & Department Filter Card -->
        <div class="card card-light-blue" style="padding:1.15rem 1.5rem; margin-bottom:1.5rem;">
            <form method="get" action="faculty_attendance.jsp" style="display:flex; align-items:center; justify-content:space-between; flex-wrap:wrap; gap:1rem;">
                <div style="display:flex; align-items:center; gap:0.75rem; flex-wrap:wrap;">
                    <label for="dateInput" style="font-weight:700; color:#1e3a8a; font-size:0.9rem;">
                        <i class="fa-solid fa-calendar-day" style="color:var(--primary);"></i> Date:
                    </label>
                    <input type="date" id="dateInput" name="date" class="form-control" style="width:165px; background:#fff;" value="<%= selectedDate %>">

                    <label for="deptFilter" style="font-weight:700; color:#1e3a8a; font-size:0.9rem;">
                        <i class="fa-solid fa-building-columns" style="color:var(--primary);"></i> Department:
                    </label>
                    <% if (isSuperAdmin) { %>
                        <select id="deptFilter" name="dept_filter" class="form-control" style="min-width:210px; width:auto; background:#fff; font-weight:600;">
                            <option value="ALL" <%= "ALL".equalsIgnoreCase(selectedDept) ? "selected" : "" %>>All Departments</option>
                            <% for (String dp : deptsList) { %>
                                <option value="<%= dp %>" <%= dp.equalsIgnoreCase(selectedDept) ? "selected" : "" %>><%= dp %></option>
                            <% } %>
                        </select>
                    <% } else { %>
                        <input type="text" class="form-control" style="min-width:210px; width:auto; background:#f8fafc; font-weight:700; color:#1e3a8a;" value="<%= loggedInDept %>" readonly>
                    <% } %>

                    <button type="submit" class="btn btn-primary btn-sm">
                        <i class="fa-solid fa-magnifying-glass"></i> Load Roll Call
                    </button>
                </div>

                <div style="display:flex; gap:0.5rem; align-items:center;">
                    <span style="font-size:0.82rem; font-weight:700; color:#475569;">Batch Actions:</span>
                    <button type="button" class="btn btn-outline btn-sm" onclick="markAllFaculty('P')" style="background:#ecfdf5; color:#065f46; border-color:#a7f3d0;">
                        <i class="fa-solid fa-check-double"></i> All Present
                    </button>
                    <button type="button" class="btn btn-outline btn-sm" onclick="markAllFaculty('L')" style="background:#fffdf5; color:#92400e; border-color:#fde68a;">
                        <i class="fa-solid fa-clock"></i> All Leave
                    </button>
                </div>
            </form>
        </div>

        <!-- KPI Status Cards -->
        <div class="stats-grid">
            <div class="stat-card stat-blue">
                <div class="stat-icon blue"><i class="fa-solid fa-users"></i></div>
                <div class="stat-info">
                    <h3 id="statTotal"><%= facultyList.size() %></h3>
                    <p>Faculty Count</p>
                </div>
            </div>
            <div class="stat-card stat-green">
                <div class="stat-icon green"><i class="fa-solid fa-circle-check"></i></div>
                <div class="stat-info">
                    <h3 id="statPresent"><%= presCount %></h3>
                    <p>Present</p>
                </div>
            </div>
            <div class="stat-card stat-rose">
                <div class="stat-icon red"><i class="fa-solid fa-circle-xmark"></i></div>
                <div class="stat-info">
                    <h3 id="statAbsent"><%= absCount %></h3>
                    <p>Absent (Auto-Email)</p>
                </div>
            </div>
            <div class="stat-card stat-amber">
                <div class="stat-icon amber"><i class="fa-solid fa-calendar-xmark"></i></div>
                <div class="stat-info">
                    <h3 id="statLeave"><%= leaveCount %> Leave / <%= odCount %> OD</h3>
                    <p>Leave & On-Duty</p>
                </div>
            </div>
        </div>

        <!-- Faculty Attendance Form & Table -->
        <form method="post" id="facAttendanceForm">
            <input type="hidden" name="date" value="<%= selectedDate %>">
            <input type="hidden" name="dept_filter" value="<%= selectedDept %>">

            <div class="card">
                <div class="card-header" style="background:#faf5ff; border-bottom:1px solid #e9d5ff;">
                    <h2><i class="fa-solid fa-user-check" style="color:#7c3aed;"></i> Daily Faculty Roll Call (<%= selectedDate %>)</h2>
                    <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">
                        Marking 'A' (Absent) automatically emails the faculty member
                    </span>
                </div>
                <div class="table-responsive">
                    <table class="custom-table" id="facTable">
                        <thead>
                            <tr>
                                <th>Faculty Member</th>
                                <th>Assigned Course(s)</th>
                                <th>Notification Email</th>
                                <th style="text-align: center; width: 240px;">Attendance Status</th>
                                <th style="width: 230px;">Remarks / Note</th>
                            </tr>
                        </thead>
                        <tbody>
                            <%
                                for (Map<String, Object> f : facultyList) {
                                    int fid = (Integer) f.get("id");
                                    String fname = (String) f.get("full_name");
                                    String fuser = (String) f.get("username");
                                    String femail = (String) f.get("email");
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
                                            <div style="font-size:0.75rem; color:var(--text-muted);"><%= f.get("department") %> &bull; <code><%= fuser %></code></div>
                                        </div>
                                    </div>
                                </td>
                                <td>
                                    <span class="badge" style="background:#eff6ff; color:#1e40af; border:1px solid #bfdbfe; white-space:normal; text-align:left;">
                                        <i class="fa-solid fa-book-bookmark"></i> <%= fsub %>
                                    </span>
                                </td>
                                <td>
                                    <% if (femail != null && !femail.isEmpty()) { %>
                                        <span style="font-size:0.84rem; font-weight:600; color:#1e293b;"><i class="fa-solid fa-envelope" style="color:#2563eb;"></i> <%= femail %></span>
                                    <% } else { %>
                                        <span style="color:#94a3b8; font-size:0.8rem; font-style:italic;">No email set</span>
                                    <% } %>
                                </td>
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

            <div class="sticky-action-bar">
                <div class="action-bar-stats">
                    <span style="font-weight:700; color:#1e3a8a;">
                        <i class="fa-solid fa-shield-check" style="color:var(--primary);"></i>
                        Authorized by: <strong><%= adminFullName %></strong>
                    </span>
                </div>
                <div>
                    <button type="submit" name="save_faculty" value="1" class="btn btn-primary" style="padding:0.75rem 2rem; font-size:1rem;">
                        <i class="fa-solid fa-floppy-disk"></i> Save & Dispatch Absence Emails
                    </button>
                </div>
            </div>
        </form>

        <!-- Faculty Absence Email Dispatch Log -->
        <div class="card" style="margin-top:2rem;">
            <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
                <h2><i class="fa-solid fa-envelope-open-text" style="color:var(--primary);"></i> Faculty Absence Email Dispatch Log</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">Automatic emails sent when faculty marked Absent</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table">
                    <thead>
                        <tr>
                            <th>Date</th>
                            <th>Faculty Name</th>
                            <th>Department</th>
                            <th>Email Address</th>
                            <th>Dispatch Status</th>
                            <th style="text-align:right;">Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            boolean hasFacNotifs = false;
                            try {
                                String fnSql = "SELECT * FROM faculty_notifications "
                                             + (!"ALL".equalsIgnoreCase(selectedDept) ? "WHERE department=? " : "")
                                             + "ORDER BY id DESC LIMIT 50";
                                PreparedStatement psFN = con.prepareStatement(fnSql);
                                if (!"ALL".equalsIgnoreCase(selectedDept)) psFN.setString(1, selectedDept);
                                ResultSet rsFN = psFN.executeQuery();
                                while (rsFN.next()) {
                                    hasFacNotifs = true;
                                    int nid = rsFN.getInt("id");
                                    String st = rsFN.getString("status") != null ? rsFN.getString("status") : "Queued";
                                    boolean stOk = st.startsWith("Delivered");
                                    boolean stFail = st.startsWith("Failed");
                                    String bCls = stOk ? "badge-present" : (stFail ? "badge-absent" : "badge-warning");
                                    String iCls = stOk ? "fa-check-double" : (stFail ? "fa-triangle-exclamation" : "fa-clock");
                                    String fem = rsFN.getString("faculty_email");
                        %>
                        <tr>
                            <td><strong><%= rsFN.getString("date") %></strong></td>
                            <td><strong><%= rsFN.getString("faculty_name") %></strong></td>
                            <td><%= rsFN.getString("department") %></td>
                            <td><%= fem %></td>
                            <td><span class="badge <%= bCls %>" style="white-space:normal; text-align:left;"><i class="fa-solid <%= iCls %>"></i> <%= st %></span></td>
                            <td style="text-align:right;">
                                <% if (!stOk && fem != null && fem.contains("@")) { %>
                                    <form method="post" action="faculty_attendance.jsp" style="display:inline;">
                                        <input type="hidden" name="action" value="resend_fac_mail">
                                        <input type="hidden" name="notif_id" value="<%= nid %>">
                                        <button type="submit" class="btn btn-outline btn-sm" style="color:#2563eb; border-color:#93c5fd;">
                                            <i class="fa-solid fa-rotate-right"></i> Retry
                                        </button>
                                    </form>
                                <% } else { %>
                                    <span style="color:var(--text-muted); font-size:0.8rem;">—</span>
                                <% } %>
                            </td>
                        </tr>
                        <%
                                }
                                rsFN.close();
                                psFN.close();
                            } catch (Exception e) {}
                            if (!hasFacNotifs) {
                        %>
                        <tr>
                            <td colspan="6" style="text-align:center; padding:1.5rem; color:var(--text-muted);">
                                No faculty absence emails triggered yet.
                            </td>
                        </tr>
                        <% } %>
                    </tbody>
                </table>
            </div>
        </div>

        <!-- Cumulative Monthly Faculty Attendance Ledger -->
        <div class="card card-light-purple" style="margin-top:1.5rem;">
            <div class="card-header">
                <h2><i class="fa-solid fa-chart-pie" style="color:#7c3aed;"></i> Cumulative Faculty Attendance Ledger</h2>
                <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">Full Faculty Attendance History</span>
            </div>
            <div class="table-responsive">
                <table class="custom-table" style="background:#ffffff;">
                    <thead>
                        <tr>
                            <th>Professor Name</th>
                            <th>Department</th>
                            <th>Course(s) Taught</th>
                            <th>Total Days</th>
                            <th>Present / OD</th>
                            <th>Absent</th>
                            <th>Leave</th>
                            <th>Attendance Rate</th>
                        </tr>
                    </thead>
                    <tbody>
                        <%
                            try {
                                String sumSql = "SELECT fa.faculty_name, fa.department, " +
                                    "(SELECT GROUP_CONCAT(s.subject_name ORDER BY s.subject_name SEPARATOR ', ') FROM subjects s WHERE s.faculty_username = fa.faculty_username) AS sub_list, " +
                                    "COUNT(*) AS tot, " +
                                    "SUM(CASE WHEN fa.status IN ('P', 'OD') THEN 1 ELSE 0 END) AS pres, " +
                                    "SUM(CASE WHEN fa.status = 'A' THEN 1 ELSE 0 END) AS abs_cnt, " +
                                    "SUM(CASE WHEN fa.status = 'L' THEN 1 ELSE 0 END) AS lve " +
                                    "FROM faculty_attendance fa " +
                                    (!"ALL".equalsIgnoreCase(selectedDept) ? "WHERE fa.department=? " : "") +
                                    "GROUP BY fa.faculty_username, fa.faculty_name, fa.department ORDER BY fa.department, fa.faculty_name";
                                PreparedStatement psSummary = con.prepareStatement(sumSql);
                                if (!"ALL".equalsIgnoreCase(selectedDept)) psSummary.setString(1, selectedDept);
                                ResultSet rsSum = psSummary.executeQuery();
                                boolean hasSum = false;
                                while (rsSum.next()) {
                                    hasSum = true;
                                    String pName = rsSum.getString("faculty_name");
                                    String pDept = rsSum.getString("department");
                                    String pSub = rsSum.getString("sub_list");
                                    int t = rsSum.getInt("tot");
                                    int p = rsSum.getInt("pres");
                                    int aCnt = rsSum.getInt("abs_cnt");
                                    int l = rsSum.getInt("lve");
                                    double rate = (t > 0) ? (p * 100.0 / t) : 0.0;
                        %>
                        <tr>
                            <td><strong><%= pName %></strong></td>
                            <td><%= pDept %></td>
                            <td><%= pSub != null ? pSub : "Unassigned" %></td>
                            <td><span class="badge badge-info"><%= t %> days</span></td>
                            <td><span class="badge badge-present"><%= p %></span></td>
                            <td><span class="badge badge-absent"><%= aCnt %></span></td>
                            <td><span class="badge badge-warning"><%= l %></span></td>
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
                            <td colspan="8" style="text-align:center; padding:1.5rem; color:var(--text-muted);">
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

            if (status === 'P') { radP.checked = true; row.querySelector('.btn-p').classList.add('active'); }
            else if (status === 'A') { radA.checked = true; row.querySelector('.btn-a').classList.add('active'); row.classList.add('row-absent'); }
            else if (status === 'L') { radL.checked = true; row.querySelector('.btn-l').classList.add('active'); row.classList.add('row-leave'); }
            else if (status === 'OD') { radOD.checked = true; row.querySelector('.btn-od').classList.add('active'); row.classList.add('row-od'); }
            updateFacCounters();
        }

        function markAllFaculty(status) {
            document.querySelectorAll('#facTable tbody tr').forEach(row => {
                setFacStatus(row.id.replace('fac_row_', ''), status);
            });
        }

        function updateFacCounters() {
            const rows = document.querySelectorAll('#facTable tbody tr');
            let total = rows.length, pres = 0, abs = 0, lve = 0, od = 0;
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
