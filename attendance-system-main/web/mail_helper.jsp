<%@ page import="java.util.Properties, javax.mail.*, javax.mail.internet.*" %>
<%!
    public static class MailService {
        public static String sendEmail(String host, String port, final String user, final String pass, 
                                       String fromName, String toEmail, String subject, String body) {
            if (user == null || user.trim().isEmpty() || pass == null || pass.trim().isEmpty()) {
                return "SMTP credentials not configured. Please enter Sender Gmail and Google App Password in Settings.";
            }
            if (toEmail == null || toEmail.trim().isEmpty() || !toEmail.contains("@")) {
                return "Recipient email not registered or invalid.";
            }

            try {
                Properties props = new Properties();
                props.put("mail.smtp.auth", "true");
                props.put("mail.smtp.starttls.enable", "true");
                props.put("mail.smtp.host", (host != null && !host.trim().isEmpty()) ? host.trim() : "smtp.gmail.com");
                props.put("mail.smtp.port", (port != null && !port.trim().isEmpty()) ? port.trim() : "587");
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
                message.setFrom(new InternetAddress(user.trim(), (fromName != null && !fromName.isEmpty()) ? fromName : "SmartAttend Portal"));
                message.setRecipients(Message.RecipientType.TO, InternetAddress.parse(toEmail.trim()));
                message.setSubject(subject, "UTF-8");
                message.setText(body, "UTF-8");

                Transport.send(message);
                return "SUCCESS";
            } catch (Throwable ex) {
                String msg = ex.getMessage();
                return "SMTP Error: " + (msg != null ? msg.replaceAll("\\s+", " ").trim() : ex.getClass().getSimpleName());
            }
        }
    }
%>
