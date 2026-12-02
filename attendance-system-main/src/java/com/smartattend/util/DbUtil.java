package com.smartattend.util;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.HashMap;
import java.util.Map;

public class DbUtil {

    static {
        try {
            Class.forName("com.mysql.cj.jdbc.Driver");
        } catch (ClassNotFoundException e) {
            throw new RuntimeException("MySQL JDBC driver not found", e);
        }
    }

    public static Connection getConnection() throws SQLException {
        String dbURL = System.getenv("DB_URL");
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
        return DriverManager.getConnection(dbURL, dbUser, dbPass);
    }

    public static Map<String, String> loadSettings(Connection con) {
        Map<String, String> map = new HashMap<>();
        try (Statement st = con.createStatement();
             ResultSet rs = st.executeQuery("SELECT setting_key, setting_value FROM college_settings")) {
            while (rs.next()) {
                String k = rs.getString("setting_key");
                String v = rs.getString("setting_value");
                if (k != null && v != null) {
                    map.put(k, v);
                }
            }
        } catch (SQLException ignored) {
        }
        return map;
    }
}
