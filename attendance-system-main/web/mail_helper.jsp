<%@ page import="com.smartattend.util.NotificationService" %>
<%!
    public static class MailService {
        public static String sendEmail(String host, String port, final String user, final String pass,
                                       String fromName, String toEmail, String subject, String body) {
            return NotificationService.sendEmail(host, port, user, pass, fromName, toEmail, subject, body);
        }
    }
%>
