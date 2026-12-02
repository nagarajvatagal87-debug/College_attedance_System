package com.smartattend.util;

import javax.mail.Message;
import javax.mail.PasswordAuthentication;
import javax.mail.Session;
import javax.mail.Transport;
import javax.mail.internet.InternetAddress;
import javax.mail.internet.MimeBodyPart;
import javax.mail.internet.MimeMessage;
import javax.mail.internet.MimeMultipart;
import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.Base64;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Properties;

public class NotificationService {

    public static String normalizePhone(String raw) {
        if (raw == null) return "";
        String digits = raw.replaceAll("[^0-9+]", "");
        if (digits.startsWith("+91") && digits.length() == 13) return digits.substring(3);
        if (digits.startsWith("91") && digits.length() == 12) return digits.substring(2);
        if (digits.startsWith("0") && digits.length() == 11) return digits.substring(1);
        return digits;
    }

    public static String sendEmail(String host, String port, final String user, final String pass,
                                   String fromName, String toEmail, String subject, String body) {
        if (user == null || user.trim().isEmpty() || pass == null || pass.trim().isEmpty()) {
            return "SMTP credentials not configured.";
        }
        if (toEmail == null || !toEmail.contains("@")) {
            return "No Parent Email Registered";
        }
        try {
            Properties props = new Properties();
            props.put("mail.smtp.auth", "true");
            props.put("mail.smtp.starttls.enable", "true");
            props.put("mail.smtp.host", (host != null && !host.isEmpty()) ? host.trim() : "smtp.gmail.com");
            props.put("mail.smtp.port", (port != null && !port.isEmpty()) ? port.trim() : "587");
            props.put("mail.smtp.ssl.protocols", "TLSv1.2");
            props.put("mail.smtp.ssl.trust", "*");
            props.put("mail.smtp.connectiontimeout", "10000");
            props.put("mail.smtp.timeout", "10000");

            final String cleanPass = pass.trim().replaceAll("\\s+", "");
            Session mailSession = Session.getInstance(props, new javax.mail.Authenticator() {
                @Override
                protected PasswordAuthentication getPasswordAuthentication() {
                    return new PasswordAuthentication(user.trim(), cleanPass);
                }
            });

            MimeMessage message = new MimeMessage(mailSession);
            String dispFrom = (fromName != null && !fromName.isEmpty()) ? fromName : "SmartAttend Portal";
            message.setFrom(new InternetAddress(user.trim(), dispFrom));
            message.setRecipients(Message.RecipientType.TO, InternetAddress.parse(toEmail.trim()));
            message.setSubject(subject, "UTF-8");

            MimeBodyPart textPart = new MimeBodyPart();
            textPart.setText(body != null ? body : "", "UTF-8");

            MimeBodyPart htmlPart = new MimeBodyPart();
            htmlPart.setContent(buildHtmlEmail(dispFrom, subject, body), "text/html; charset=UTF-8");

            MimeMultipart multipart = new MimeMultipart("alternative");
            multipart.addBodyPart(textPart);
            multipart.addBodyPart(htmlPart);
            message.setContent(multipart);

            Transport.send(message);
            return "SUCCESS";
        } catch (Throwable t) {
            return "SMTP Error: " + (t.getMessage() != null ? t.getMessage().replaceAll("\\s+", " ").trim() : t.getClass().getSimpleName());
        }
    }

    public static String buildHtmlEmail(String fromName, String subject, String plainBody) {
        String safeFrom = SecurityUtil.htmlEscape(fromName != null ? fromName : "SmartAttend College ERP");
        String safeSubj = SecurityUtil.htmlEscape(subject != null ? subject : "Attendance Notification");
        String raw = plainBody != null ? plainBody.replace("\r\n", "\n") : "";
        String lower = (raw + " " + (subject != null ? subject : "")).toLowerCase();
        boolean isAbsentAlert = lower.contains("absent") || lower.contains("ಗೈರು") || lower.contains("अनुपस्थित") || lower.contains("గైర్హాజరు");

        String bannerBg = isAbsentAlert ? "background:linear-gradient(135deg,#1e3a8a 0%,#1d4ed8 100%);" : "background:linear-gradient(135deg,#0f766e 0%,#059669 100%);";
        String pillBg = isAbsentAlert ? "#fee2e2" : "#dbeafe";
        String pillColor = isAbsentAlert ? "#b91c1c" : "#1d4ed8";
        String pillText = isAbsentAlert ? "ATTENDANCE ALERT &bull; ABSENT NOTICE" : "VERIFIED OFFICIAL NOTICE";
        String stripBg = isAbsentAlert ? "#fff1f2" : "#eff6ff";
        String stripBorder = isAbsentAlert ? "#e11d48" : "#2563eb";

        String[] lines = raw.split("\n");
        StringBuilder metaRows = new StringBuilder();
        StringBuilder proseHtml = new StringBuilder();
        StringBuilder sigHtml = new StringBuilder();
        boolean inSig = false;

        for (String line : lines) {
            String trimmed = line.trim();
            if (trimmed.isEmpty()) continue;

            if (trimmed.startsWith("Regards,") || trimmed.startsWith("ಗೌರವಗಳೊಂದಿಗೆ") || trimmed.startsWith("सादर") || trimmed.startsWith("ఇట్లు")) {
                inSig = true;
            }

            if (inSig) {
                sigHtml.append("<div>").append(SecurityUtil.htmlEscape(trimmed)).append("</div>");
                continue;
            }

            int colon = trimmed.indexOf(':');
            if (colon > 0 && colon <= 22 && !trimmed.contains("http")) {
                String k = trimmed.substring(0, colon).trim();
                String v = trimmed.substring(colon + 1).trim();
                if (!v.isEmpty() && (k.equalsIgnoreCase("Student") || k.equalsIgnoreCase("Roll No") || k.equalsIgnoreCase("Subject")
                        || k.equalsIgnoreCase("Course") || k.equalsIgnoreCase("Date") || k.equalsIgnoreCase("Department")
                        || k.equalsIgnoreCase("Semester") || k.equalsIgnoreCase("Division") || k.equalsIgnoreCase("Remarks"))) {
                    metaRows.append("<tr>")
                            .append("<td style='padding:8px 12px;font-size:13px;font-weight:700;color:#475569;background:#f8fafc;border-bottom:1px solid #e2e8f0;width:34%;'>")
                            .append(SecurityUtil.htmlEscape(k))
                            .append("</td>")
                            .append("<td style='padding:8px 12px;font-size:13px;font-weight:700;color:#0f172a;background:#ffffff;border-bottom:1px solid #e2e8f0;'>")
                            .append(SecurityUtil.htmlEscape(v))
                            .append("</td>")
                            .append("</tr>");
                    continue;
                }
            }

            String escLine = SecurityUtil.htmlEscape(trimmed)
                .replace("ABSENT", "<span style='display:inline-block;padding:1px 7px;border-radius:4px;background:#fee2e2;color:#b91c1c;font-weight:800;'>ABSENT</span>");

            if (trimmed.contains("75%") || trimmed.contains("mandatory") || trimmed.contains("ಕಡ್ಡಾಯ") || trimmed.contains("अनिवार्य") || trimmed.contains("తప్పనిసరి")) {
                proseHtml.append("<div style='margin:14px 0;padding:12px 14px;background:#fffbeb;border-left:4px solid #f59e0b;border-radius:6px;color:#92400e;font-size:13px;line-height:1.55;font-weight:600;'>")
                         .append(escLine)
                         .append("</div>");
            } else if (proseHtml.length() == 0 && (trimmed.startsWith("Dear ") || trimmed.startsWith("ಗೌರವಾನ್ವಿತ") || trimmed.startsWith("आदरणीय"))) {
                proseHtml.append("<p style='margin:0 0 12px 0;font-size:15px;font-weight:700;color:#0f172a;'>")
                         .append(escLine)
                         .append("</p>");
            } else {
                proseHtml.append("<p style='margin:0 0 12px 0;font-size:14px;line-height:1.65;color:#334155;'>")
                         .append(escLine)
                         .append("</p>");
            }
        }

        StringBuilder html = new StringBuilder();
        html.append("<!DOCTYPE html><html><body style='margin:0;padding:0;background:#f1f5f9;font-family:\"Segoe UI\",Arial,sans-serif;'>");
        html.append("<table role='presentation' width='100%' cellspacing='0' cellpadding='0' style='background:#f1f5f9;padding:24px 12px;'>");
        html.append("<tr><td align='center'>");
        html.append("<table role='presentation' width='600' cellspacing='0' cellpadding='0' style='max-width:600px;width:100%;background:#ffffff;border-radius:14px;overflow:hidden;border:1px solid #cbd5e1;'>");
        // Header
        html.append("<tr><td style='background-color:#1e3a8a;").append(bannerBg).append("padding:22px 26px;color:#ffffff;'>");
        html.append("<div style='font-size:11px;font-weight:700;letter-spacing:0.08em;text-transform:uppercase;color:#bfdbfe;'>").append(safeFrom).append("</div>");
        html.append("<div style='font-size:20px;font-weight:800;margin-top:4px;color:#ffffff;'>").append(safeSubj).append("</div>");
        html.append("</td></tr>");
        // Status strip
        html.append("<tr><td style='padding:12px 26px;background:").append(stripBg).append(";border-left:5px solid ").append(stripBorder).append(";'>");
        html.append("<span style='display:inline-block;padding:4px 10px;border-radius:999px;background:").append(pillBg).append(";color:").append(pillColor).append(";font-size:11px;font-weight:800;letter-spacing:0.04em;'>")
            .append(pillText).append("</span>");
        html.append("</td></tr>");
        // Main body
        html.append("<tr><td style='padding:22px 26px;'>");
        html.append(proseHtml);
        if (metaRows.length() > 0) {
            html.append("<table role='presentation' width='100%' cellspacing='0' cellpadding='0' style='margin:14px 0;border:1px solid #cbd5e1;border-radius:8px;overflow:hidden;border-collapse:collapse;'>")
                .append(metaRows)
                .append("</table>");
        }
        if (sigHtml.length() > 0) {
            html.append("<div style='margin-top:18px;padding-top:14px;border-top:1px dashed #cbd5e1;font-size:13px;line-height:1.55;color:#1e293b;font-weight:600;'>")
                .append(sigHtml)
                .append("</div>");
        }
        html.append("</td></tr>");
        // Footer
        html.append("<tr><td style='padding:14px 26px;background:#f8fafc;border-top:1px solid #e2e8f0;font-size:11px;color:#64748b;text-align:center;'>")
            .append("This is an automated academic notification generated by SmartAttend Attendance ERP.")
            .append("</td></tr>");
        html.append("</table></td></tr></table></body></html>");
        return html.toString();
    }

    public static String sendSms(String provider, String apiKey, String senderId, String toPhone, String messageText) {
        if (toPhone == null || toPhone.trim().isEmpty() || "Not Registered".equalsIgnoreCase(toPhone.trim())) {
            return "No Parent Phone Registered";
        }
        String phone10 = normalizePhone(toPhone);
        if (phone10.replaceAll("[^0-9]", "").length() < 10) {
            return "Invalid Parent Phone Number";
        }
        if (provider == null || provider.trim().isEmpty() || "none".equalsIgnoreCase(provider.trim())) {
            return "SMS Gateway Not Configured";
        }
        if (apiKey == null || apiKey.trim().isEmpty()) {
            return "SMS API Key Missing";
        }

        String p = provider.trim().toLowerCase();
        try {
            if ("msg91".equals(p)) {
                String cleanPhone = phone10.length() == 10 ? ("91" + phone10) : phone10.replace("+", "");
                String flowTemplateId = System.getenv("MSG91_TEMPLATE_ID");
                String sender = (senderId != null && !senderId.isEmpty()) ? senderId.trim() : "SMRTAT";
                String json;
                String endpoint;
                if (flowTemplateId != null && !flowTemplateId.trim().isEmpty()) {
                    endpoint = "https://control.msg91.com/api/v5/flow";
                    json = "{\"template_id\":\"" + SecurityUtil.jsonEscape(flowTemplateId.trim()) + "\",\"short_url\":\"0\",\"recipients\":[{\"mobiles\":\"" + SecurityUtil.jsonEscape(cleanPhone) + "\",\"message\":\"" + SecurityUtil.jsonEscape(messageText) + "\"}]}";
                } else {
                    endpoint = "https://api.msg91.com/api/v2/sendsms";
                    json = "{\"sender\":\"" + SecurityUtil.jsonEscape(sender) + "\",\"route\":\"4\",\"country\":\"91\",\"sms\":[{\"message\":\"" + SecurityUtil.jsonEscape(messageText) + "\",\"to\":[\"" + SecurityUtil.jsonEscape(cleanPhone) + "\"]}]}";
                }
                HttpURLConnection conn = (HttpURLConnection) new URL(endpoint).openConnection();
                conn.setRequestMethod("POST");
                conn.setDoOutput(true);
                conn.setConnectTimeout(8000);
                conn.setReadTimeout(10000);
                conn.setRequestProperty("authkey", apiKey.trim());
                conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8");
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(json.getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                String resp = readBody(code >= 400 ? conn.getErrorStream() : conn.getInputStream());
                if (code >= 200 && code < 300 && !resp.toLowerCase().contains("\"type\":\"error\"")) {
                    return "SUCCESS";
                }
                return "MSG91 Error (" + code + ")";
            } else if ("fast2sms".equals(p)) {
                URL url = new URL("https://www.fast2sms.com/dev/bulkV2");
                HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setDoOutput(true);
                conn.setConnectTimeout(8000);
                conn.setReadTimeout(10000);
                conn.setRequestProperty("authorization", apiKey.trim());
                conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8");
                String payload = "{\"route\":\"q\",\"message\":\"" + SecurityUtil.jsonEscape(messageText) + "\",\"language\":\"english\",\"flash\":0,\"numbers\":\"" + SecurityUtil.jsonEscape(phone10) + "\"}";
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(payload.getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                String resp = readBody(code >= 400 ? conn.getErrorStream() : conn.getInputStream());
                if (code >= 200 && code < 300 && resp.contains("\"return\":true")) return "SUCCESS";
                return "Fast2SMS Error (" + code + ")";
            } else if ("twilio".equals(p)) {
                String[] parts = apiKey.trim().split(":", 2);
                if (parts.length < 2) return "Twilio requires ACCOUNT_SID:AUTH_TOKEN";
                String sid = parts[0].trim();
                String tok = parts[1].trim();
                String e164 = phone10.startsWith("+") ? phone10 : ("+91" + phone10);
                String fromNum = (senderId != null && !senderId.isEmpty()) ? senderId.trim() : "";
                String form = "To=" + URLEncoder.encode(e164, "UTF-8")
                            + "&From=" + URLEncoder.encode(fromNum, "UTF-8")
                            + "&Body=" + URLEncoder.encode(messageText, "UTF-8");
                HttpURLConnection conn = (HttpURLConnection) new URL("https://api.twilio.com/2010-04-01/Accounts/" + URLEncoder.encode(sid, "UTF-8") + "/Messages.json").openConnection();
                conn.setRequestMethod("POST");
                conn.setDoOutput(true);
                conn.setConnectTimeout(8000);
                conn.setReadTimeout(10000);
                String auth = Base64.getEncoder().encodeToString((sid + ":" + tok).getBytes(StandardCharsets.UTF_8));
                conn.setRequestProperty("Authorization", "Basic " + auth);
                conn.setRequestProperty("Content-Type", "application/x-www-form-urlencoded");
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(form.getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                return (code >= 200 && code < 300) ? "SUCCESS" : ("Twilio Error (" + code + ")");
            } else if ("webhook".equals(p)) {
                HttpURLConnection conn = (HttpURLConnection) new URL(apiKey.trim()).openConnection();
                conn.setRequestMethod("POST");
                conn.setDoOutput(true);
                conn.setConnectTimeout(8000);
                conn.setReadTimeout(10000);
                conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8");
                String payload = "{\"to\":\"" + SecurityUtil.jsonEscape(phone10) + "\",\"sender\":\"" + SecurityUtil.jsonEscape(senderId != null ? senderId : "SMRTAT") + "\",\"message\":\"" + SecurityUtil.jsonEscape(messageText) + "\"}";
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(payload.getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                return (code >= 200 && code < 300) ? "SUCCESS" : ("Webhook HTTP " + code);
            }
            return "Unsupported SMS Provider: " + provider;
        } catch (Exception e) {
            return "SMS Dispatch Error: " + e.getMessage();
        }
    }

    public static List<Map<String, String>> dispatchSessionAbsenceAlerts(
            Connection con, int sessionId, String department, String semester,
            String division, String subject, String dateStr, List<Integer> absentStudentIds) {

        List<Map<String, String>> results = new ArrayList<>();
        if (con == null || absentStudentIds == null || absentStudentIds.isEmpty()) return results;

        Map<String, String> cfg = DbUtil.loadSettings(con);
        String institutionName = cfg.getOrDefault("institution_name", "SmartAttend College ERP");
        String adminName = cfg.getOrDefault("admin_name", "Head of Department");
        String adminRole = cfg.getOrDefault("admin_role", "HOD / Principal");

        String smtpHost = cfg.getOrDefault("mail_smtp_host", "smtp.gmail.com");
        String smtpPort = cfg.getOrDefault("mail_smtp_port", "587");
        String smtpUser = envOrDefault("SMTP_USER", cfg.getOrDefault("mail_sender_email", ""));
        String smtpPass = envOrDefault("SMTP_PASS", cfg.getOrDefault("mail_sender_password", ""));
        String senderName = cfg.getOrDefault("mail_sender_name", institutionName + " - " + department);

        String smsProv = envOrDefault("SMS_PROVIDER", cfg.getOrDefault("sms_provider", "none"));
        String smsKey = envOrDefault("SMS_API_KEY", cfg.getOrDefault("sms_api_key", ""));
        String smsSender = envOrDefault("SMS_SENDER_ID", cfg.getOrDefault("sms_sender_id", "SMRTAT"));
        String smsTemplate = cfg.getOrDefault("sms_template_absent",
            "Dear Parent, Your ward {student_name}, Roll Number {roll_no}, was marked ABSENT for {subject} on {date}. Please contact the respective faculty for further information.");

        List<Thread> workers = new ArrayList<>();

        for (Integer sid : absentStudentIds) {
            if (sid == null) continue;
            try {
                // Duplicate alert prevention strictly per attendance session (prevents double-send in same session while allowing re-tests/new sessions)
                try (PreparedStatement psDup = con.prepareStatement(
                        "SELECT id FROM parent_notifications WHERE student_id=? AND session_id=? LIMIT 1")) {
                    psDup.setInt(1, sid);
                    psDup.setInt(2, sessionId);
                    try (ResultSet rsDup = psDup.executeQuery()) {
                        if (rsDup.next()) {
                            continue;
                        }
                    }
                }

                String sName = "", sDiv = division, pName = "", pEmail = "", pPhone = "", pLang = "English";
                int sRoll = 0;
                try (PreparedStatement psSt = con.prepareStatement(
                        "SELECT roll_no, name, division, parent_name, parent_email, parent_phone, preferred_language FROM students WHERE id=?")) {
                    psSt.setInt(1, sid);
                    try (ResultSet rsSt = psSt.executeQuery()) {
                        if (!rsSt.next()) continue;
                        sRoll = rsSt.getInt("roll_no");
                        sName = rsSt.getString("name");
                        sDiv = rsSt.getString("division");
                        pName = rsSt.getString("parent_name") != null ? rsSt.getString("parent_name").trim() : "";
                        pEmail = rsSt.getString("parent_email") != null ? rsSt.getString("parent_email").trim() : "";
                        pPhone = rsSt.getString("parent_phone") != null ? rsSt.getString("parent_phone").trim() : "";
                        pLang = rsSt.getString("preferred_language") != null && !rsSt.getString("preferred_language").isEmpty()
                              ? rsSt.getString("preferred_language") : "English";
                    }
                }

                String mailSubject;
                String mailBody;
                if ("Kannada".equalsIgnoreCase(pLang)) {
                    mailSubject = "ತುರ್ತು ಹಾಜರಾತಿ ಸೂಚನೆ: " + sName + " " + subject + " ತರಗತಿಗೆ ಗೈರುಹಾಜರಾಗಿದ್ದಾರೆ (" + dateStr + ")";
                    mailBody = (!pName.isEmpty() ? "ಗೌರವಾನ್ವಿತ " + pName + " ರವರಿಗೆ,\n\n" : "ಗೌರವಾನ್ವಿತ ಪೋಷಕರೇ (" + sName + "),\n\n")
                             + institutionName + " (" + department + ") ವಿಭಾಗದಿಂದ ಪ್ರಮುಖ ಹಾಜರಾತಿ ಸೂಚನೆ.\n"
                             + "ನಿಮ್ಮ ಮಗ/ಮಗಳು " + sName + " (ರೋಲ್ ನಂ: #" + sRoll + ", " + semester + ", ವಿಭಾಗ " + sDiv + ") ದಿನಾಂಕ " + dateStr + " ರಂದು ನಡೆದ " + subject + " ತರಗತಿಗೆ ಗೈರುಹಾಜರಾಗಿದ್ದಾರೆ (ABSENT).\n\n"
                             + "ಗೌರವಗಳೊಂದಿಗೆ,\n" + adminName + "\n" + adminRole;
                } else if ("Hindi".equalsIgnoreCase(pLang)) {
                    mailSubject = "महत्वपूर्ण उपस्थिति सूचना: " + sName + " " + subject + " कक्षा में अनुपस्थित (" + dateStr + ")";
                    mailBody = (!pName.isEmpty() ? "आदरणीय " + pName + " जी,\n\n" : "आदरणीय अभिभावक (" + sName + "),\n\n")
                             + institutionName + " (" + department + ") विभाग की आधिकारिक सूचना।\n"
                             + "आपका पाल्य " + sName + " (रोल नं: #" + sRoll + ", " + semester + ", वर्ग " + sDiv + ") दिनांक " + dateStr + " को " + subject + " कक्षा में अनुपस्थित (ABSENT) रहा है।\n\n"
                             + "सादर,\n" + adminName + "\n" + adminRole;
                } else if ("Telugu".equalsIgnoreCase(pLang)) {
                    mailSubject = "హాజరు నోటీసు: " + sName + " " + subject + " తరగతికి గైర్హాజరు (" + dateStr + ")";
                    mailBody = (!pName.isEmpty() ? "గౌరవనీయులైన " + pName + " గారికి,\n\n" : "గౌరవనీయులైన తల్లిదండ్రులకు (" + sName + "),\n\n")
                             + institutionName + " (" + department + ") విభాగం నుండి ముఖ్య సమాచారం.\n"
                             + "మీ విద్యార్థి " + sName + " (రోల్ నెం: #" + sRoll + ", " + semester + ", విభాగం " + sDiv + ") తేది " + dateStr + " నాడు " + subject + " తరగతికి గైర్హాజరు (ABSENT) అయ్యారు.\n\n"
                             + "ఇట్లు,\n" + adminName + "\n" + adminRole;
                } else {
                    mailSubject = "Attendance Alert - Student Absence Notification (" + subject + ", " + dateStr + ")";
                    mailBody = (!pName.isEmpty() ? "Dear " + pName + ",\n\n" : "Dear Parent / Guardian of " + sName + ",\n\n")
                             + "This is to inform you that your ward " + sName + " was marked ABSENT for " + subject + " on " + dateStr + ".\n\n"
                             + "Student: " + sName + "\n"
                             + "Roll No: #" + sRoll + "\n"
                             + "Subject: " + subject + "\n"
                             + "Date: " + dateStr + "\n"
                             + "Department: " + department + "\n"
                             + "Semester: " + semester + "\n"
                             + "Division: " + sDiv + "\n\n"
                             + "As per university regulations, 75% minimum attendance is mandatory for semester exam eligibility.\n\n"
                             + "Regards,\n" + adminName + "\n" + adminRole + "\n" + institutionName;
                }

                String smsBody = smsTemplate
                    .replace("{student_name}", sName)
                    .replace("{roll_no}", String.valueOf(sRoll))
                    .replace("{subject}", subject)
                    .replace("{date}", dateStr)
                    .replace("{department}", department)
                    .replace("{division}", sDiv);

                boolean canEmail = pEmail.contains("@") && !smtpUser.isEmpty() && !smtpPass.isEmpty();
                boolean canSms = !pPhone.isEmpty() && !"none".equalsIgnoreCase(smsProv) && !smsKey.isEmpty();

                String initEmailSt = canEmail ? "Sending via Gmail SMTP..." : (pEmail.contains("@") ? "Pending (SMTP Credentials Not Configured)" : "No Parent Email Registered");
                String initSmsSt = canSms ? ("Sending SMS via " + smsProv.toUpperCase() + "...") : (pPhone.isEmpty() ? "No Parent Phone Registered" : ("WhatsApp Alert Ready (" + pPhone + ")"));
                String initCombined = canEmail ? initEmailSt : initSmsSt;

                int notifId = 0;
                try (PreparedStatement psIns = con.prepareStatement(
                        "INSERT INTO parent_notifications " +
                        "(student_id, student_name, roll_no, division, department, parent_name, parent_email, parent_phone, language, subject, date, session_id, email_subject, message_body, channel, status, email_status, sms_status) " +
                        "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'Email & SMS', ?, ?, ?)",
                        Statement.RETURN_GENERATED_KEYS)) {
                    psIns.setInt(1, sid);
                    psIns.setString(2, sName);
                    psIns.setInt(3, sRoll);
                    psIns.setString(4, sDiv);
                    psIns.setString(5, department);
                    psIns.setString(6, pName.isEmpty() ? "Parent / Guardian" : pName);
                    psIns.setString(7, pEmail.isEmpty() ? "Not Registered" : pEmail);
                    psIns.setString(8, pPhone.isEmpty() ? "Not Registered" : pPhone);
                    psIns.setString(9, pLang);
                    psIns.setString(10, subject);
                    psIns.setString(11, dateStr);
                    psIns.setInt(12, sessionId);
                    psIns.setString(13, mailSubject);
                    psIns.setString(14, mailBody);
                    psIns.setString(15, initCombined);
                    psIns.setString(16, initEmailSt);
                    psIns.setString(17, initSmsSt);
                    psIns.executeUpdate();
                    try (ResultSet rsK = psIns.getGeneratedKeys()) {
                        if (rsK.next()) notifId = rsK.getInt(1);
                    }
                }

                final Map<String, String> rowMap = new HashMap<>();
                rowMap.put("student_id", String.valueOf(sid));
                rowMap.put("student_name", sName);
                rowMap.put("roll_no", String.valueOf(sRoll));
                rowMap.put("parent_phone", pPhone.isEmpty() ? "Not Registered" : pPhone);
                rowMap.put("parent_email", pEmail.isEmpty() ? "Not Registered" : pEmail);
                rowMap.put("sms_body", smsBody);
                rowMap.put("email_status", initEmailSt);
                rowMap.put("sms_status", initSmsSt);
                results.add(rowMap);

                if ((canEmail || canSms) && notifId > 0) {
                    final boolean fDoEmail = canEmail;
                    final boolean fDoSms = canSms;
                    final String fToEmail = pEmail, fToPhone = pPhone, fInitEm = initEmailSt, fInitSm = initSmsSt;
                    final int fNotifId = notifId;

                    Thread t = new Thread(() -> {
                        String finalEm = fInitEm;
                        String finalSm = fInitSm;
                        if (fDoEmail) {
                            String res = sendEmail(smtpHost, smtpPort, smtpUser, smtpPass, senderName, fToEmail, mailSubject, mailBody);
                            finalEm = "SUCCESS".equals(res) ? ("Delivered to " + fToEmail) : ("Failed: " + res);
                            if (finalEm.length() > 250) finalEm = finalEm.substring(0, 247) + "...";
                        }
                        if (fDoSms) {
                            String res = sendSms(smsProv, smsKey, smsSender, fToPhone, smsBody);
                            finalSm = "SUCCESS".equals(res) ? ("SMS Delivered to " + fToPhone) : ("SMS Failed: " + res);
                            if (finalSm.length() > 250) finalSm = finalSm.substring(0, 247) + "...";
                        }
                        rowMap.put("email_status", finalEm);
                        rowMap.put("sms_status", finalSm);
                        String comb = fDoEmail ? finalEm : finalSm;
                        try (Connection cAsync = DbUtil.getConnection();
                             PreparedStatement psU = cAsync.prepareStatement("UPDATE parent_notifications SET status=?, email_status=?, sms_status=? WHERE id=?")) {
                            psU.setString(1, comb);
                            psU.setString(2, finalEm);
                            psU.setString(3, finalSm);
                            psU.setInt(4, fNotifId);
                            psU.executeUpdate();
                        } catch (Exception ignored) {
                        }
                    });
                    t.start();
                    workers.add(t);
                }
            } catch (Exception ignored) {
            }
        }

        for (Thread t : workers) {
            try { t.join(10000); } catch (InterruptedException ignored) {}
        }
        return results;
    }

    private static String envOrDefault(String envName, String defVal) {
        String v = System.getenv(envName);
        if (v != null && !v.trim().isEmpty()) return v.trim();
        return defVal != null ? defVal.trim() : "";
    }

    private static String readBody(InputStream is) {
        if (is == null) return "";
        StringBuilder sb = new StringBuilder();
        try (BufferedReader br = new BufferedReader(new InputStreamReader(is, StandardCharsets.UTF_8))) {
            String line;
            while ((line = br.readLine()) != null) sb.append(line);
        } catch (Exception ignored) {}
        return sb.toString();
    }
}
