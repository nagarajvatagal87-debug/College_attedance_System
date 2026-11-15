<%@ page import="java.sql.*" %>
<%
Connection con = null;
try {
    String dbURL  = System.getenv("DB_URL");
    String dbUser = System.getenv("DB_USER");
    String dbPass = System.getenv("DB_PASS");

    if (dbURL == null || dbURL.trim().isEmpty()) {
        dbURL = "jdbc:mysql://localhost:3306/attendance_db?allowPublicKeyRetrieval=true&useSSL=false&serverTimezone=UTC";
    }
    if (dbUser == null || dbUser.trim().isEmpty()) {
        dbUser = "root";
    }
    if (dbPass == null) {
        dbPass = "abcd";
    }

    Class.forName("com.mysql.cj.jdbc.Driver");
    con = DriverManager.getConnection(dbURL, dbUser, dbPass);

} catch (Exception ex) {
    out.println("<p style='color:red;'>DB connection error: " + ex.getMessage() + "</p>");
}
%>
