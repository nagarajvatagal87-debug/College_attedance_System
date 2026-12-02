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
    String date = request.getParameter("date");
    String subject = request.getParameter("subject");
    String division = request.getParameter("division");

    if (division == null || division.trim().isEmpty()) {
        division = "A";
    }

    if (date == null || subject == null) {
        response.sendRedirect("teacher_home.jsp");
        return;
    }

    String message = "";
    boolean isSaved = false;
    List<Map<String, String>> dispatchedAlerts = new ArrayList<>();
    List<Map<String, String>> rosterJsList = new ArrayList<>();
    List<Thread> mailThreads = new ArrayList<>();

    // Load institution & subject ownership settings
    String institutionName = "SmartAttend College ERP";
    String adminName = "Head of Department";
    String adminRole = "HOD / Principal";
    String subjectFacultyUser = "";
    String subjectFacultyName = "";
    String subjectDept = "Master of Computer Applications";
    boolean subjectExists = false;

    try {
        Statement stC = con.createStatement();
        ResultSet rsC = stC.executeQuery("SELECT setting_key, setting_value FROM college_settings");
        while (rsC.next()) {
            String k = rsC.getString("setting_key");
            String v = rsC.getString("setting_value");
            if ("institution_name".equals(k) && v != null) institutionName = v;
            if ("admin_name".equals(k) && v != null) adminName = v;
            if ("admin_role".equals(k) && v != null) adminRole = v;
        }
        rsC.close();
        stC.close();

        PreparedStatement psSubCheck = con.prepareStatement("SELECT faculty_username, faculty_name, department FROM subjects WHERE subject_name=?");
        psSubCheck.setString(1, subject);
        ResultSet rsSubCheck = psSubCheck.executeQuery();
        if (rsSubCheck.next()) {
            subjectExists = true;
            subjectFacultyUser = rsSubCheck.getString("faculty_username") != null ? rsSubCheck.getString("faculty_username") : "";
            subjectFacultyName = rsSubCheck.getString("faculty_name") != null ? rsSubCheck.getString("faculty_name") : "";
            if (rsSubCheck.getString("department") != null && !rsSubCheck.getString("department").trim().isEmpty()) {
                subjectDept = rsSubCheck.getString("department");
            }
        }
        rsSubCheck.close();
        psSubCheck.close();
    } catch (Exception e) {}

    boolean isPrincipal = "principal".equalsIgnoreCase(role);
    // Only the assigned course faculty can take/submit student attendance (HOD/Principal is view-only for student attendance)
    boolean isAuthorized = !isPrincipal && subjectExists && username.equalsIgnoreCase(subjectFacultyUser);

    // Handle Form Submission (Save or Update) - Strictly assigned course faculty only
    if (request.getParameter("save") != null && isAuthorized) {
        request.setCharacterEncoding("UTF-8");
        try {
            // Load SMTP & Phone/SMS gateway settings from college_settings
            String smtpHost = "smtp.gmail.com";
            String smtpPort = "587";
            String smtpUser = "";
            String smtpPass = "";
            String senderName = institutionName + " - " + subjectDept;
            String smsProvider = "none";
            String smsApiKey = "";
            String smsSenderId = "SMRTAT";

            try {
                Statement stSettings = con.createStatement();
                ResultSet rsS = stSettings.executeQuery("SELECT setting_key, setting_value FROM college_settings");
                while (rsS.next()) {
                    String k = rsS.getString("setting_key");
                    String v = rsS.getString("setting_value");
                    if ("mail_smtp_host".equals(k) && v != null) smtpHost = v;
                    if ("mail_smtp_port".equals(k) && v != null) smtpPort = v;
                    if ("mail_sender_email".equals(k) && v != null) smtpUser = v;
                    if ("mail_sender_password".equals(k) && v != null) smtpPass = v;
                    if ("mail_sender_name".equals(k) && v != null) senderName = v;
                    if ("sms_provider".equals(k) && v != null) smsProvider = v.trim();
                    if ("sms_api_key".equals(k) && v != null) smsApiKey = v.trim();
                    if ("sms_sender_id".equals(k) && v != null) smsSenderId = v.trim();
                }
                rsS.close();
                stSettings.close();
            } catch (Exception e) {}

            String captureMode = request.getParameter("capture_mode");
            if (captureMode == null || !"Photo Capture".equalsIgnoreCase(captureMode.trim())) {
                captureMode = "Manual";
            } else {
                captureMode = "Photo Capture";
            }

            PreparedStatement psStudents = con.prepareStatement(
                "SELECT id, roll_no, name, division, parent_name, parent_email, parent_phone, preferred_language, face_photo " +
                "FROM students WHERE division=? AND department=? ORDER BY roll_no");
            psStudents.setString(1, division);
            psStudents.setString(2, subjectDept);
            ResultSet rsStudents = psStudents.executeQuery();

            // Check if record exists
            PreparedStatement check = con.prepareStatement(
                "SELECT id FROM attendance WHERE date=? AND subject=? AND student_id=?");

            // Prepare insert notification statement with independent Email + Phone/SMS tracking
            PreparedStatement psNotif = con.prepareStatement(
                "INSERT INTO parent_notifications " +
                "(student_id, student_name, roll_no, division, department, parent_name, parent_email, parent_phone, language, subject, date, email_subject, message_body, channel, status, email_status, sms_status) " +
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'Email & SMS', ?, ?, ?)",
                Statement.RETURN_GENERATED_KEYS);

            while (rsStudents.next()) {
                int id = rsStudents.getInt("id");
                int sRoll = rsStudents.getInt("roll_no");
                String sName = rsStudents.getString("name");
                String sDiv = rsStudents.getString("division");
                String pNameRaw = rsStudents.getString("parent_name");
                String pEmailRaw = rsStudents.getString("parent_email");
                String pPhoneRaw = rsStudents.getString("parent_phone");
                String pLang = rsStudents.getString("preferred_language") != null && !rsStudents.getString("preferred_language").isEmpty() ? rsStudents.getString("preferred_language") : "English";
                String existingFace = rsStudents.getString("face_photo");

                String pName = (pNameRaw != null && !pNameRaw.trim().isEmpty()) ? pNameRaw.trim() : "";
                String pEmail = (pEmailRaw != null && !pEmailRaw.trim().isEmpty()) ? pEmailRaw.trim() : "";
                String pPhone = (pPhoneRaw != null && !pPhoneRaw.trim().isEmpty()) ? pPhoneRaw.trim() : "";

                String status = request.getParameter("status_" + id);
                if (status == null || (!status.equals("P") && !status.equals("A"))) {
                    status = "P"; // fallback default
                }

                String capPhoto = request.getParameter("captured_photo_" + id);
                if (capPhoto != null && capPhoto.trim().isEmpty()) capPhoto = null;
                String rowCaptureMode = (capPhoto != null || "Photo Capture".equals(captureMode)) ? captureMode : "Manual";

                // Auto-enroll reference face photo/descriptor if student had none enrolled yet
                String enrollFace = request.getParameter("enroll_face_" + id);
                String enrollDesc = request.getParameter("enroll_desc_" + id);
                if ((existingFace == null || existingFace.trim().isEmpty()) && enrollFace != null && !enrollFace.trim().isEmpty() && enrollDesc != null && !enrollDesc.trim().isEmpty()) {
                    try (PreparedStatement psEnr = con.prepareStatement("UPDATE students SET face_photo=?, face_descriptor=? WHERE id=?")) {
                        psEnr.setString(1, enrollFace.trim());
                        psEnr.setString(2, enrollDesc.trim());
                        psEnr.setInt(3, id);
                        psEnr.executeUpdate();
                    } catch (Exception exEnr) {}
                }

                check.setString(1, date);
                check.setString(2, subject);
                check.setInt(3, id);
                ResultSet rsCheck = check.executeQuery();

                if (rsCheck.next()) {
                    PreparedStatement upd = con.prepareStatement(
                        "UPDATE attendance SET status=?, marked_by=?, capture_mode=?, captured_photo=COALESCE(?, captured_photo) WHERE id=?");
                    upd.setString(1, status);
                    upd.setString(2, username);
                    upd.setString(3, rowCaptureMode);
                    if (capPhoto != null) upd.setString(4, capPhoto);
                    else upd.setNull(4, java.sql.Types.LONGVARCHAR);
                    upd.setInt(5, rsCheck.getInt("id"));
                    upd.executeUpdate();
                    upd.close();
                } else {
                    PreparedStatement ins = con.prepareStatement(
                        "INSERT INTO attendance(student_id, date, subject, status, marked_by, capture_mode, captured_photo) VALUES(?,?,?,?,?,?,?)");
                    ins.setInt(1, id);
                    ins.setString(2, date);
                    ins.setString(3, subject);
                    ins.setString(4, status);
                    ins.setString(5, username);
                    ins.setString(6, rowCaptureMode);
                    if (capPhoto != null) ins.setString(7, capPhoto);
                    else ins.setNull(7, java.sql.Types.LONGVARCHAR);
                    ins.executeUpdate();
                    ins.close();
                }
                rsCheck.close();

                // If marked ABSENT, automatically generate multi-language alert to parents (Email + Phone/SMS)!
                if ("A".equals(status)) {
                    String mailSubject = "";
                    String mailBody = "";
                    String smsBody = "";

                    if ("Kannada".equalsIgnoreCase(pLang)) {
                        mailSubject = "ತುರ್ತು ಹಾಜರಾತಿ ಸೂಚನೆ: " + sName + " " + subject + " ತರಗತಿಗೆ ಗೈರುಹಾಜರಾಗಿದ್ದಾರೆ (" + date + ")";
                        mailBody = (!pName.isEmpty() ? "ಗೌರವಾನ್ವಿತ " + pName + " ರವರಿಗೆ,\n\n" : "ಗೌರವಾನ್ವಿತ ಪೋಷಕರೇ (" + sName + " ರವರ ಪೋಷಕರು),\n\n") +
                                   institutionName + " (" + subjectDept + ") ವಿಭಾಗದಿಂದ ಪ್ರಮುಖ ಹಾಜರಾತಿ ಪ್ರಕಟಣೆ.\n" +
                                   "ನಿಮ್ಮ ಮಗ/ಮಗಳು " + sName + " (ರೋಲ್ ನಂ: #" + sRoll + ", ವಿಭಾಗ " + sDiv + ") ದಿನಾಂಕ " + date + " ರಂದು ನಡೆದ " + subject + " ತರಗತಿಗೆ ಗೈರುಹಾಜರಾಗಿದ್ದಾರೆ (ABSENT).\n\n" +
                                   "ವಿಶ್ವವಿದ್ಯಾಲಯದ ನಿಯಮಗಳ ಪ್ರಕಾರ, ಅಂತಿಮ ಸೆಮಿಸ್ಟರ್ ಪರೀಕ್ಷೆ ಬರೆಯಲು ಕನಿಷ್ಠ 75% ಹಾಜರಾತಿ ಕಡ್ಡಾಯವಾಗಿದೆ. ದಯವಿಟ್ಟು ನಿಮ್ಮ ಮಗ/ಮಗಳನ್ನು ನಿಯಮಿತವಾಗಿ ತರಗತಿಗಳಿಗೆ ಹಾಜರಾಗಲು ತಿಳಿಸಿ.\n\n" +
                                   "ಗೌರವಗಳೊಂದಿಗೆ,\n" + adminName + "\n" + adminRole + " (" + subjectDept + ")";
                        smsBody = institutionName + ": " + sName + " (#" + sRoll + ") " + date + " ರಂದು " + subject + " ತರಗತಿಗೆ ಗೈರುಹಾಜರಾಗಿದ್ದಾರೆ (ABSENT). 75% ಹಾಜರಾತಿ ಕಡ್ಡಾಯವಾಗಿದೆ.";
                    } else if ("Hindi".equalsIgnoreCase(pLang)) {
                        mailSubject = "महत्वपूर्ण उपस्थिति सूचना: " + sName + " " + subject + " की कक्षा में अनुपस्थित (" + date + ")";
                        mailBody = (!pName.isEmpty() ? "आदरणीय " + pName + " जी,\n\n" : "आदरणीय अभिभावक (" + sName + " के अभिभावक),\n\n") +
                                   institutionName + " (" + subjectDept + ") विभाग की ओर से आधिकारिक सूचना।\n" +
                                   "आपका पाल्य " + sName + " (रोल नं: #" + sRoll + ", वर्ग " + sDiv + ") दिनांक " + date + " को " + subject + " की कक्षा में अनुपस्थित (ABSENT) रहा है।\n\n" +
                                   "विश्वविद्यालय नियमानुसार परीक्षा में बैठने हेतु 75% उपस्थिति अनिवार्य है। कृपया ध्यान दें एवं नियमित उपस्थिति सुनिश्चित करें।\n\n" +
                                   "सादर,\n" + adminName + "\n" + adminRole + " (" + subjectDept + ")";
                        smsBody = institutionName + ": " + sName + " (#" + sRoll + ") " + date + " को " + subject + " कक्षा में अनुपस्थित (ABSENT) हैं। कृपया ध्यान दें।";
                    } else if ("Telugu".equalsIgnoreCase(pLang)) {
                        mailSubject = "హాజరు నోటీసు: " + sName + " " + subject + " తరగతికి గైర్హాజరు (" + date + ")";
                        mailBody = (!pName.isEmpty() ? "గౌరవనీయులైన " + pName + " గారికి,\n\n" : "గౌరవనీయులైన తల్లిదండ్రులకు (" + sName + "),\n\n") +
                                   institutionName + " (" + subjectDept + ") విభాగం నుండి ముఖ్యమైన సమాచారం.\n" +
                                   "మీ విద్యార్థి " + sName + " (రోల్ నెం: #" + sRoll + ", విభాగం " + sDiv + ") తేది " + date + " నాడు " + subject + " తరగతికి గైర్హాజరు (ABSENT) అయ్యారు.\n\n" +
                                   "పరీక్షలకు 75% కనీస హాజరు తప్పనిసరి. దయచేసి గమనించగలరు.\n\n" +
                                   "ఇట్లు,\n" + adminName + "\n" + adminRole + " (" + subjectDept + ")";
                        smsBody = institutionName + ": " + sName + " (#" + sRoll + ") " + date + " న " + subject + " తరగతికి గైర్హాజరు (ABSENT). దయచేసి గమనించండి.";
                    } else { // English Default
                        mailSubject = "Urgent Attendance Notice: " + sName + " marked ABSENT for " + subject + " on " + date;
                        mailBody = (!pName.isEmpty() ? "Dear " + pName + ",\n\n" : "Dear Parent / Guardian of " + sName + ",\n\n") +
                                   "This is an official automated notification from " + institutionName + " (Department of " + subjectDept + ").\n\n" +
                                   "Your ward " + sName + " (Roll No: #" + sRoll + ", Division " + sDiv + ") was marked ABSENT for the " + subject + " lecture held on " + date + ".\n\n" +
                                   "As per University regulations, a minimum of 75% attendance is mandatory to be eligible for the semester examinations. Please ensure your ward attends upcoming lectures regularly.\n\n" +
                                   "Regards,\n" + adminName + "\n" + adminRole + " (" + subjectDept + ")";
                        smsBody = institutionName + ": Your ward " + sName + " (Roll #" + sRoll + ", Div " + sDiv + ") is ABSENT for " + subject + " today (" + date + "). - " + subjectDept;
                    }

                    boolean canSendEmail = (pEmail != null && pEmail.contains("@") && smtpPass != null && !smtpPass.trim().isEmpty());
                    boolean canSendSms = (!pPhone.isEmpty() && !smsProvider.isEmpty() && !"none".equalsIgnoreCase(smsProvider) && !smsApiKey.isEmpty());

                    String initEmailStatus = canSendEmail ? "Sending via Gmail SMTP..." : ((smtpPass == null || smtpPass.trim().isEmpty()) ? "Pending (App Password Not Set)" : "No Parent Email Registered");
                    String initSmsStatus = canSendSms ? ("Sending SMS via " + smsProvider.toUpperCase() + "...") : (pPhone.isEmpty() ? "No Parent Phone Registered" : ("WhatsApp Alert Ready (" + pPhone + ")"));
                    String initialStatus = canSendEmail ? initEmailStatus : (canSendSms ? initSmsStatus : initEmailStatus);

                    // Save dispatch record in DB
                    psNotif.setInt(1, id);
                    psNotif.setString(2, sName);
                    psNotif.setInt(3, sRoll);
                    psNotif.setString(4, sDiv);
                    psNotif.setString(5, subjectDept);
                    psNotif.setString(6, pName.isEmpty() ? "Parent / Guardian" : pName);
                    psNotif.setString(7, pEmail.isEmpty() ? "Not Registered" : pEmail);
                    psNotif.setString(8, pPhone.isEmpty() ? "Not Registered" : pPhone);
                    psNotif.setString(9, pLang);
                    psNotif.setString(10, subject);
                    psNotif.setString(11, date);
                    psNotif.setString(12, mailSubject);
                    psNotif.setString(13, mailBody);
                    psNotif.setString(14, initialStatus);
                    psNotif.setString(15, initEmailStatus);
                    psNotif.setString(16, initSmsStatus);
                    psNotif.executeUpdate();

                    ResultSet rsNotifKey = psNotif.getGeneratedKeys();
                    int generatedNotifId = 0;
                    if (rsNotifKey.next()) {
                        generatedNotifId = rsNotifKey.getInt(1);
                    }
                    rsNotifKey.close();

                    final Map<String, String> alert = new HashMap<>();
                    alert.put("student_name", sName);
                    alert.put("roll_no", String.valueOf(sRoll));
                    alert.put("parent_name", pName.isEmpty() ? "Parent / Guardian" : pName);
                    alert.put("parent_email", pEmail.isEmpty() ? "Not Registered" : pEmail);
                    alert.put("parent_phone", pPhone.isEmpty() ? "Not Registered" : pPhone);
                    alert.put("language", pLang);
                    alert.put("email_subject", mailSubject);
                    alert.put("message_body", mailBody);
                    alert.put("sms_body", smsBody);
                    alert.put("status", initialStatus);
                    alert.put("email_status", initEmailStatus);
                    alert.put("sms_status", initSmsStatus);
                    dispatchedAlerts.add(alert);

                    // Real Live Dual-Channel Dispatch (Email via Gmail SMTP + Phone/SMS via Gateway) in parallel worker thread
                    if ((canSendEmail || canSendSms) && generatedNotifId > 0) {
                        final boolean fDoEmail = canSendEmail;
                        final boolean fDoSms = canSendSms;
                        final String fHost = smtpHost;
                        final String fPort = smtpPort;
                        final String fUser = smtpUser;
                        final String fPass = smtpPass;
                        final String fFrom = senderName;
                        final String fTo = pEmail;
                        final String fSub = mailSubject;
                        final String fBody = mailBody;
                        final String fSmsProv = smsProvider;
                        final String fSmsKey = smsApiKey;
                        final String fSmsSender = smsSenderId;
                        final String fPhone = pPhone;
                        final String fSmsBody = smsBody;
                        final String fInitEmail = initEmailStatus;
                        final String fInitSms = initSmsStatus;
                        final int fNotifId = generatedNotifId;

                        Thread dispatchThread = new Thread(new Runnable() {
                            public void run() {
                                String finalEmailStatus = fInitEmail;
                                String finalSmsStatus = fInitSms;
                                if (fDoEmail) {
                                    try {
                                        String res = MailService.sendEmail(fHost, fPort, fUser, fPass, fFrom, fTo, fSub, fBody);
                                        finalEmailStatus = "SUCCESS".equals(res) ? ("Delivered to " + fTo) : ("Failed: " + res);
                                    } catch (Throwable t) {
                                        finalEmailStatus = "Failed: " + t.getMessage();
                                    }
                                    if (finalEmailStatus.length() > 250) {
                                        finalEmailStatus = finalEmailStatus.substring(0, 247) + "...";
                                    }
                                }
                                if (fDoSms) {
                                    try {
                                        String resSms = SmsService.sendSms(fSmsProv, fSmsKey, fSmsSender, fPhone, fSmsBody);
                                        finalSmsStatus = "SUCCESS".equals(resSms) ? ("SMS Delivered to " + fPhone) : ("SMS Failed: " + resSms);
                                    } catch (Throwable t) {
                                        finalSmsStatus = "SMS Failed: " + t.getMessage();
                                    }
                                    if (finalSmsStatus.length() > 250) {
                                        finalSmsStatus = finalSmsStatus.substring(0, 247) + "...";
                                    }
                                }

                                String combinedStatus = fDoEmail ? finalEmailStatus : finalSmsStatus;
                                alert.put("email_status", finalEmailStatus);
                                alert.put("sms_status", finalSmsStatus);
                                alert.put("status", combinedStatus);

                                try {
                                    String dbURL = System.getenv("DB_URL");
                                    String dbU = System.getenv("DB_USER");
                                    String dbP = System.getenv("DB_PASS");
                                    if (dbURL == null || dbURL.isEmpty()) dbURL = "jdbc:mysql://localhost:3306/attendance_db?allowPublicKeyRetrieval=true&useSSL=false&serverTimezone=UTC";
                                    if (dbU == null || dbU.isEmpty()) dbU = "root";
                                    if (dbP == null) dbP = "abcd";

                                    Class.forName("com.mysql.cj.jdbc.Driver");
                                    try (Connection cAsync = DriverManager.getConnection(dbURL, dbU, dbP);
                                         PreparedStatement psUpd = cAsync.prepareStatement("UPDATE parent_notifications SET status=?, email_status=?, sms_status=? WHERE id=?")) {
                                        psUpd.setString(1, combinedStatus);
                                        psUpd.setString(2, finalEmailStatus);
                                        psUpd.setString(3, finalSmsStatus);
                                        psUpd.setInt(4, fNotifId);
                                        psUpd.executeUpdate();
                                    }
                                } catch (Exception ex) {
                                    System.err.println("[SmartAttend] Failed updating parent_notifications #" + fNotifId + ": " + ex.getMessage());
                                }
                            }
                        });
                        dispatchThread.start();
                        mailThreads.add(dispatchThread);
                    }
                }
            }
            psNotif.close();
            check.close();
            rsStudents.close();
            psStudents.close();

            // Wait briefly for concurrent SMTP threads to complete so UI shows exact delivery status
            for (Thread t : mailThreads) {
                try {
                    t.join(12000);
                } catch (InterruptedException ie) {}
            }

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

        .lang-pill {
            font-size: 0.72rem;
            padding: 0.15rem 0.45rem;
            border-radius: 4px;
            font-weight: 700;
        }
        .lang-en { background: #eff6ff; color: #1e40af; }
        .lang-kn { background: #fef3c7; color: #92400e; }
        .lang-hi { background: #f3e8ff; color: #6b21a8; }
        .lang-te { background: #ecfdf5; color: #065f46; }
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
                <span><%= subjectDept %></span>
            </div>
        </a>

        <nav>
            <ul class="nav-menu">
                <li><a href="teacher_home.jsp" class="nav-link"><i class="fa-solid fa-calendar-check"></i> Dashboard</a></li>
                <li><a href="ai_attendance.jsp" class="nav-link"><i class="fa-solid fa-camera"></i> AI Attendance</a></li>
                <li><a href="face_registration.jsp" class="nav-link"><i class="fa-solid fa-id-card-clip"></i> Face Registration</a></li>
                <li><a href="manage_students.jsp" class="nav-link"><i class="fa-solid fa-user-graduate"></i> Students</a></li>
                <li><a href="parent_notifications.jsp" class="nav-link"><i class="fa-solid fa-envelope-open-text"></i> Parent Alerts</a></li>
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

        <% if (!isAuthorized) { %>
            <div class="card" style="background:#fff1f2; border:1.5px solid #fecdd3; padding:2.5rem; text-align:center; max-width:640px; margin:2rem auto;">
                <div style="font-size:3rem; color:#dc2626; margin-bottom:0.75rem;">
                    <i class="fa-solid fa-shield-halved"></i>
                </div>
                <h2 style="color:#991b1b; font-size:1.5rem; font-weight:800; margin-bottom:0.5rem;">
                    <%= isPrincipal ? "View-Only Role — HOD Cannot Mark Student Attendance" : "Access Restricted — Subject Ownership Conflict" %>
                </h2>
                <p style="color:#7f1d1d; font-size:0.95rem; line-height:1.6;">
                    <% if (isPrincipal) { %>
                        Student attendance for <strong><%= subject %></strong> can only be marked by the assigned course faculty
                        (<strong><%= subjectFacultyName %></strong>). As HOD / Principal, you can take <strong>Faculty Attendance</strong> and view all student attendance reports.
                    <% } else if (!subjectExists) { %>
                        The requested course <strong><%= subject %></strong> was not found in the curriculum database.
                    <% } else { %>
                        Course <strong><%= subject %></strong> is assigned to <strong><%= subjectFacultyName %></strong> (<code><%= subjectFacultyUser %></code>).
                        Faculty members can only mark attendance for their own assigned courses.
                    <% } %>
                </p>
                <div style="margin-top:1.5rem; display:flex; justify-content:center; gap:0.75rem; flex-wrap:wrap;">
                    <% if (isPrincipal) { %>
                        <a href="principal_panel.jsp" class="btn btn-primary"><i class="fa-solid fa-chart-pie"></i> Go to Executive Overview</a>
                        <a href="teacher_report.jsp" class="btn btn-outline"><i class="fa-solid fa-chart-line"></i> View Full Student Reports</a>
                    <% } else { %>
                        <a href="teacher_home.jsp" class="btn btn-primary"><i class="fa-solid fa-arrow-left"></i> Return to My Assigned Courses</a>
                    <% } %>
                </div>
            </div>
        <% } else { %>

        <!-- Top Session Info Card in Soft Sky Blue Tint -->
        <div class="card card-light-blue" style="margin-bottom:1.5rem;">
            <div class="card-body" style="padding:1.4rem 1.75rem; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:1.25rem;">
                <div>
                    <span class="badge" style="background:#ffffff; color:var(--primary); border:1px solid #bfdbfe; font-size:0.8rem; font-weight:700; text-transform:uppercase; letter-spacing:0.04em;">
                        <i class="fa-solid fa-chalkboard-user"></i> Active Roll Call &bull; <%= subjectDept %>
                    </span>
                    <h1 style="font-size:1.6rem; font-weight:800; margin-top:0.4rem; color:#1e3a8a;"><%= subject %></h1>
                    <p style="font-size:0.92rem; color:var(--text-muted); margin-top:0.25rem;">
                        <i class="fa-regular fa-calendar" style="color:var(--primary);"></i> <strong>Date:</strong> <%= date %> &nbsp;|&nbsp; 
                        <i class="fa-solid fa-users-rectangle" style="color:var(--primary);"></i> <strong>Division:</strong> <%= division %> &nbsp;|&nbsp;
                        <i class="fa-solid fa-envelope-circle-check" style="color:var(--success);"></i> <strong>Auto Parent Alerts:</strong> Enabled (Multi-Language)
                    </p>
                </div>
                <div style="display:flex; align-items:center; gap:0.65rem; flex-wrap:wrap;">
                    <div style="display:flex; align-items:center; gap:0.45rem;">
                        <label for="manualFormatSwitch" style="font-size:0.78rem; font-weight:700; color:#1e3a8a; margin:0;">Format:</label>
                        <select id="manualFormatSwitch" class="form-control" style="width:auto; min-width:210px; height:38px; padding:0.3rem 0.65rem; font-size:0.84rem; font-weight:700; background:#ffffff; color:#1e3a8a; border-color:#93c5fd;" onchange="if(this.value==='AI_FACE') location.href='ai_attendance.jsp?date=<%= java.net.URLEncoder.encode(date, "UTF-8") %>&subject=<%= java.net.URLEncoder.encode(subject, "UTF-8") %>&division=<%= java.net.URLEncoder.encode(division, "UTF-8") %>';">
                            <option value="MANUAL" selected>Manual Roll Call (Active)</option>
                            <option value="AI_FACE">Switch to AI Face Recognition</option>
                        </select>
                    </div>
                    <a href="teacher_home.jsp" class="btn btn-outline" style="background:#ffffff; height:38px; display:inline-flex; align-items:center;">
                        <i class="fa-solid fa-arrow-left"></i> Change Subject / Date
                    </a>
                </div>
            </div>
        </div>

        <!-- Success & Automated Multi-Language Parent Dispatch Banner -->
        <% if (isSaved) { %>
            <div class="card" style="background:#ecfdf5; border:1px solid #a7f3d0; padding:1.5rem; text-align:center; margin-bottom:1.5rem;">
                <div style="font-size:2rem; color:var(--success); margin-bottom:0.5rem;"><i class="fa-solid fa-circle-check"></i></div>
                <h3 style="color:#065f46; font-size:1.3rem; font-weight:800;"><%= message %></h3>
                <p style="color:#047857; margin-top:0.3rem;">All attendance records are synchronized with the MySQL database.</p>
                
                <% if (!dispatchedAlerts.isEmpty()) { %>
                    <div style="margin-top:1.25rem; background:#ffffff; border:1.5px solid #bbf7d0; border-radius:12px; padding:1.25rem; text-align:left;">
                        <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.5rem; margin-bottom:0.75rem;">
                            <strong style="color:#065f46; font-size:0.95rem;">
                                <i class="fa-solid fa-envelope-open-text" style="color:var(--primary);"></i> 
                                Automated Parent Notices Dispatched (<%= dispatchedAlerts.size() %> Absentees)
                            </strong>
                            <span class="badge" style="background:#f0fdf4; color:#047857; border:1px solid #a7f3d0;">
                                Multi-Language Email & SMS
                            </span>
                        </div>
                        
                        <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap:0.75rem;">
                            <% for (int i = 0; i < dispatchedAlerts.size(); i++) { 
                                Map<String, String> al = dispatchedAlerts.get(i);
                            %>
                                <div style="background:#f8fafc; border:1px solid #cbd5e1; border-radius:10px; padding:0.75rem;">
                                    <div style="display:flex; justify-content:space-between; align-items:flex-start;">
                                        <strong><%= al.get("student_name") %> (#<%= al.get("roll_no") %>)</strong>
                                        <span class="lang-pill <%= "Kannada".equalsIgnoreCase(al.get("language")) ? "lang-kn" : ("Hindi".equalsIgnoreCase(al.get("language")) ? "lang-hi" : ("Telugu".equalsIgnoreCase(al.get("language")) ? "lang-te" : "lang-en")) %>">
                                            <%= al.get("language") %>
                                        </span>
                                    </div>
                                    <div style="font-size:0.78rem; color:var(--text-muted); margin-top:0.25rem;">
                                        Parent: <%= al.get("parent_name") %> (<%= al.get("parent_phone") %>) &bull; <%= al.get("parent_email") %>
                                    </div>
                                    <%
                                        String alEmailSt = al.get("email_status") != null ? al.get("email_status") : "Queued";
                                        boolean emDeliv = alEmailSt.startsWith("Delivered");
                                        boolean emFail = alEmailSt.startsWith("Failed");

                                        String alSmsSt = al.get("sms_status") != null ? al.get("sms_status") : "Queued";
                                        boolean smDeliv = alSmsSt.startsWith("SMS Delivered");
                                        boolean smFail = alSmsSt.startsWith("SMS Failed");

                                        String rawPh = al.get("parent_phone") != null ? al.get("parent_phone").replaceAll("[^0-9]", "") : "";
                                        if (rawPh.length() == 10) rawPh = "91" + rawPh;
                                        else if (rawPh.startsWith("0") && rawPh.length() == 11) rawPh = "91" + rawPh.substring(1);
                                        String waText = java.net.URLEncoder.encode(al.get("sms_body") != null ? al.get("sms_body") : "", "UTF-8");
                                    %>
                                    <div style="margin-top:0.4rem; display:flex; flex-direction:column; gap:0.2rem; font-size:0.73rem; font-weight:700;">
                                        <div style="color:<%= emDeliv ? "#059669" : (emFail ? "#dc2626" : "#d97706") %>;">
                                            <i class="fa-solid fa-envelope"></i> Email: <%= alEmailSt %>
                                        </div>
                                        <div style="color:<%= smDeliv ? "#059669" : (smFail ? "#dc2626" : "#0369a1") %>;">
                                            <i class="fa-solid fa-mobile-screen-button"></i> Phone / SMS: <%= alSmsSt %>
                                        </div>
                                    </div>
                                    <div style="margin-top:0.5rem; display:flex; gap:0.4rem; flex-wrap:wrap;">
                                        <button type="button" class="btn btn-outline btn-sm" style="font-size:0.72rem; padding:0.2rem 0.5rem;" onclick="viewAlert(<%= i %>)">
                                            <i class="fa-regular fa-envelope"></i> Preview Notice
                                        </button>
                                        <% if (!rawPh.isEmpty()) { %>
                                            <a href="https://wa.me/<%= rawPh %>?text=<%= waText %>" target="_blank" class="btn btn-sm" style="font-size:0.72rem; padding:0.2rem 0.55rem; background:#dcfce7; color:#15803d; border:1px solid #86efac; text-decoration:none; border-radius:6px; font-weight:700;">
                                                <i class="fa-brands fa-whatsapp"></i> Send WhatsApp
                                            </a>
                                        <% } %>
                                    </div>
                                </div>
                            <% } %>
                        </div>
                    </div>
                <% } %>

                <div style="margin-top:1.25rem; display:flex; justify-content:center; gap:1rem;">
                    <a href="teacher_home.jsp" class="btn btn-primary"><i class="fa-solid fa-house"></i> Return to Dashboard</a>
                    <a href="parent_notifications.jsp" class="btn btn-outline"><i class="fa-solid fa-envelope-open-text"></i> View Dispatch Center</a>
                    <a href="teacher_report.jsp?rdate=<%= date %>&show=1" class="btn btn-outline"><i class="fa-solid fa-chart-simple"></i> View Day Report</a>
                </div>
            </div>
        <% } %>

        <%
            // Check if attendance already exists
            PreparedStatement checkExists = con.prepareStatement(
                "SELECT COUNT(*) AS cnt FROM attendance a JOIN students s ON a.student_id=s.id WHERE a.date=? AND a.subject=? AND s.division=? AND s.department=?");
            checkExists.setString(1, date);
            checkExists.setString(2, subject);
            checkExists.setString(3, division);
            checkExists.setString(4, subjectDept);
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
                    <strong>Editing Existing Attendance:</strong> Records have already been taken for this session. Modifying statuses below will update records and dispatch notifications to newly marked absentees.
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
            <input type="hidden" name="capture_mode" value="Manual">

            <div class="card">
                <div class="card-header">
                    <h2><i class="fa-solid fa-clipboard-user"></i> <%= subjectDept %> Student Attendance Sheet</h2>
                    <span style="font-size:0.85rem; color:var(--text-muted); font-weight:600;">Mark 'P' for Present or 'A' for Absent (Triggers Multi-Language Parent Alert)</span>
                </div>
                <div class="table-responsive">
                    <table class="custom-table" id="rollCallTable">
                        <thead>
                            <tr>
                                <th style="width: 80px;">Roll No</th>
                                <th>Student Name</th>
                                <th>Parent Details</th>
                                <th style="width: 120px;">Notice Lang</th>
                                <th style="text-align: center; width: 180px;">Roll Call Status</th>
                            </tr>
                        </thead>
                        <tbody>
                            <%
                                int totalStudents = 0;
                                try {
                                    String sql = "SELECT s.id, s.roll_no, s.name, s.division, s.parent_name, s.parent_phone, s.preferred_language, a.status, a.marking_method " +
                                                 "FROM students s " +
                                                 "LEFT JOIN attendance a ON s.id = a.student_id AND a.date = ? AND a.subject = ? " +
                                                 "WHERE s.division = ? AND s.department = ? " +
                                                 "ORDER BY s.roll_no";
                                    PreparedStatement ps = con.prepareStatement(sql);
                                    ps.setString(1, date);
                                    ps.setString(2, subject);
                                    ps.setString(3, division);
                                    ps.setString(4, subjectDept);
                                    ResultSet rs = ps.executeQuery();

                                    while (rs.next()) {
                                        totalStudents++;
                                        int id = rs.getInt("id");
                                        int roll = rs.getInt("roll_no");
                                        String name = rs.getString("name");
                                        String div = rs.getString("division");
                                        String pName = rs.getString("parent_name");
                                        String pPhone = rs.getString("parent_phone");
                                        String pLang = rs.getString("preferred_language") != null ? rs.getString("preferred_language") : "English";
                                        String markMethod = rs.getString("marking_method");

                                        String status = rs.getString("status");
                                        if (status == null || status.trim().isEmpty()) {
                                            status = "P"; // default Present for quick workflow
                                        }

                                        String initials = (name.length() >= 2) ? name.substring(0, 2).toUpperCase() : name.toUpperCase();
                            %>
                            <tr class="student-item <%= "A".equals(status) ? "is-absent" : "" %>" id="row_<%= id %>" data-name="<%= name.toLowerCase() %>" data-roll="<%= roll %>">
                                <td>
                                    <span class="roll-badge">#<%= roll %></span>
                                </td>
                                <td>
                                    <div style="display:flex; align-items:center;">
                                        <div class="student-avatar"><%= initials %></div>
                                        <div>
                                            <strong style="font-size:0.95rem; color:var(--text-main);"><%= name %></strong>
                                            <div style="font-size:0.75rem; color:var(--text-muted);">
                                                Div <%= div %>
                                                <% if ("FACE".equalsIgnoreCase(markMethod)) { %>
                                                    &nbsp;<span class="badge badge-info" style="font-size:0.65rem;">AI Face Marked</span>
                                                <% } %>
                                            </div>
                                        </div>
                                    </div>
                                </td>
                                <td>
                                    <div style="font-size:0.82rem;">
                                        <% if (pName != null && !pName.trim().isEmpty()) { %>
                                            <strong><%= pName %></strong>
                                            <% if (pPhone != null && !pPhone.trim().isEmpty()) { %>
                                                <div style="font-size:0.75rem; color:var(--text-muted);"><i class="fa-solid fa-phone" style="color:var(--success);"></i> <%= pPhone %></div>
                                            <% } %>
                                        <% } else { %>
                                            <span style="color:#94a3b8; font-size:0.75rem; font-style:italic;">Not registered</span>
                                        <% } %>
                                    </div>
                                </td>
                                <td>
                                    <span class="lang-pill <%= "Kannada".equalsIgnoreCase(pLang) ? "lang-kn" : ("Hindi".equalsIgnoreCase(pLang) ? "lang-hi" : ("Telugu".equalsIgnoreCase(pLang) ? "lang-te" : "lang-en")) %>">
                                        <i class="fa-solid fa-language"></i> <%= pLang %>
                                    </span>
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
                                    out.println("<tr><td colspan='5' style='color:red;'>Error loading roster: " + e.getMessage() + "</td></tr>");
                                }

                                if (totalStudents == 0) {
                            %>
                            <tr>
                                <td colspan="5" style="text-align:center; padding:2.5rem; color:var(--text-muted);">
                                    <i class="fa-solid fa-user-slash" style="font-size:2.2rem; margin-bottom:0.6rem; display:block; opacity:0.35; color:#2563eb;"></i>
                                    <strong>No students found in <%= subjectDept %> — Division <%= division %>.</strong>
                                    <p style="font-size:0.85rem; margin-top:0.3rem;">Please enroll students in <%= subjectDept %> (Division <%= division %>) before taking roll call.</p>
                                    <div style="margin-top:1rem;">
                                        <a href="manage_students.jsp" class="btn btn-primary btn-sm"><i class="fa-solid fa-user-plus"></i> Go to Manage Students</a>
                                    </div>
                                </td>
                            </tr>
                            <% } %>
                        </tbody>
                    </table>
                </div>
            </div>

            <!-- Sticky Bottom Action Bar with Real-Time Live Counters -->
            <% if (totalStudents > 0) { %>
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
                    <div>
                        <button type="submit" name="save" value="1" class="btn btn-primary" style="padding:0.75rem 2rem; font-size:1rem;">
                            <i class="fa-solid fa-floppy-disk"></i> Save & Dispatch Parent Alerts
                        </button>
                    </div>
                </div>
            <% } %>

        </form>
        <% } %>

    </main>

    <!-- Modal to Preview Parent Alert -->
    <div class="modal-overlay" id="alertModal">
        <div class="modal-box" style="max-width:580px;">
            <div class="modal-header">
                <h3><i class="fa-solid fa-envelope-open-text" style="color:var(--primary);"></i> Dispatched Parent Notice Preview</h3>
                <button type="button" class="modal-close" onclick="closeModal('alertModal')">&times;</button>
            </div>
            <div class="modal-body">
                <div style="background:#f8fafc; border:1px solid #cbd5e1; border-radius:8px; padding:0.85rem; margin-bottom:0.75rem; font-size:0.84rem;">
                    <div><strong>To:</strong> <span id="modalParent"></span> (<span id="modalPhone"></span>, <span id="modalEmail"></span>)</div>
                    <div style="margin-top:0.25rem;"><strong>Student:</strong> <span id="modalStudent"></span></div>
                    <div style="margin-top:0.25rem;"><strong>Language:</strong> <span id="modalLang" class="lang-pill lang-en"></span></div>
                    <div style="margin-top:0.25rem;"><strong>Email Subject:</strong> <span id="modalSubject"></span></div>
                </div>
                <div style="white-space:pre-wrap; background:#ffffff; border:1.5px solid #bfdbfe; border-radius:8px; padding:1rem; font-size:0.88rem; line-height:1.6; color:#0f172a;" id="modalBody">
                </div>
            </div>
            <div class="modal-footer">
                <button type="button" class="btn btn-primary" onclick="closeModal('alertModal')">Close Preview</button>
            </div>
        </div>
    </div>

    <script>
        const alertsData = [
            <% for (Map<String, String> al : dispatchedAlerts) { %>
                {
                    student: "<%= al.get("student_name").replace("\"", "\\\"") %> (#<%= al.get("roll_no") %>)",
                    parent: "<%= al.get("parent_name").replace("\"", "\\\"") %>",
                    email: "<%= al.get("parent_email").replace("\"", "\\\"") %>",
                    phone: "<%= al.get("parent_phone").replace("\"", "\\\"") %>",
                    lang: "<%= al.get("language") %>",
                    subject: "<%= al.get("email_subject").replace("\"", "\\\"") %>",
                    body: `<%= al.get("message_body").replace("`", "\\`") %>`
                },
            <% } %>
        ];

        function viewAlert(idx) {
            if (alertsData[idx]) {
                const item = alertsData[idx];
                document.getElementById('modalStudent').innerText = item.student;
                document.getElementById('modalParent').innerText = item.parent;
                document.getElementById('modalEmail').innerText = item.email;
                document.getElementById('modalPhone').innerText = item.phone;
                document.getElementById('modalLang').innerText = item.lang;
                document.getElementById('modalSubject').innerText = item.subject;
                document.getElementById('modalBody').innerText = item.body;
                document.getElementById('alertModal').classList.add('active');
            }
        }

        function closeModal(id) {
            document.getElementById(id).classList.remove('active');
        }

        function setStatus(studentId, status) {
            const radioP = document.getElementById('p_' + studentId);
            const radioA = document.getElementById('a_' + studentId);
            const row = document.getElementById('row_' + studentId);
            const btnP = row.querySelector('.btn-p');
            const btnA = row.querySelector('.btn-a');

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
            const rows = document.querySelectorAll('#rollCallTable tbody tr.student-item');
            rows.forEach(row => {
                const id = row.id.replace('row_', '');
                setStatus(id, status);
            });
        }

        function updateCounters() {
            const rows = document.querySelectorAll('#rollCallTable tbody tr.student-item');
            let total = rows.length;
            let present = 0;
            let absent = 0;

            rows.forEach(row => {
                const id = row.id.replace('row_', '');
                const radioP = document.getElementById('p_' + id);
                if (radioP && radioP.checked) {
                    present++;
                } else {
                    absent++;
                }
            });

            const rate = total > 0 ? Math.round((present / total) * 100) : 0;

            const elTotal = document.getElementById('counterTotal');
            const elPresent = document.getElementById('counterPresent');
            const elAbsent = document.getElementById('counterAbsent');
            const elRate = document.getElementById('counterRate');

            if (elTotal) elTotal.innerText = total;
            if (elPresent) elPresent.innerText = present;
            if (elAbsent) elAbsent.innerText = absent;
            if (elRate) elRate.innerText = rate + '%';
        }

        function filterRollCall() {
            const query = document.getElementById('filterStudent').value.toLowerCase().trim();
            const rows = document.querySelectorAll('#rollCallTable tbody tr.student-item');
            rows.forEach(row => {
                const name = row.getAttribute('data-name') || '';
                const roll = row.getAttribute('data-roll') || '';
                if (name.includes(query) || roll.includes(query)) {
                    row.style.display = '';
                } else {
                    row.style.display = 'none';
                }
            });
        }

        // Initialize counters on load
        document.addEventListener('DOMContentLoaded', updateCounters);
    </script>
</body>
</html>
