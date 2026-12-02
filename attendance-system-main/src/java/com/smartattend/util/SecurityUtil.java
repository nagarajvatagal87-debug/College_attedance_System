package com.smartattend.util;

import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpSession;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class SecurityUtil {

    private static final SecureRandom RNG = new SecureRandom();

    public static String getOrCreateCsrfToken(HttpSession session) {
        if (session == null) return "";
        Object existing = session.getAttribute("csrf_token");
        if (existing != null && !existing.toString().isEmpty()) {
            return existing.toString();
        }
        byte[] buf = new byte[24];
        RNG.nextBytes(buf);
        String tok = Base64.getUrlEncoder().withoutPadding().encodeToString(buf);
        session.setAttribute("csrf_token", tok);
        return tok;
    }

    public static boolean isValidCsrf(HttpServletRequest req) {
        HttpSession session = req.getSession(false);
        if (session == null) return false;
        Object expectedObj = session.getAttribute("csrf_token");
        if (expectedObj == null) return false;
        String expected = expectedObj.toString();

        String provided = req.getHeader("X-CSRF-Token");
        if (provided == null || provided.trim().isEmpty()) {
            provided = req.getParameter("csrf_token");
        }
        if (provided == null) return false;
        return MessageDigest.isEqual(
            expected.getBytes(StandardCharsets.UTF_8),
            provided.trim().getBytes(StandardCharsets.UTF_8)
        );
    }

    public static String jsonEscape(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char ch = s.charAt(i);
            switch (ch) {
                case '"': sb.append("\\\""); break;
                case '\\': sb.append("\\\\"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '\n': sb.append("\\n"); break;
                case '\r': sb.append("\\r"); break;
                case '\t': sb.append("\\t"); break;
                default:
                    if (ch < 0x20) {
                        sb.append(String.format("\\u%04x", (int) ch));
                    } else {
                        sb.append(ch);
                    }
            }
        }
        return sb.toString();
    }

    public static String htmlEscape(String s) {
        if (s == null) return "";
        return s.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&#39;");
    }

    public static String extractJsonString(String json, String key) {
        if (json == null || key == null) return null;
        String target = "\"" + key + "\"";
        int idx = 0;
        while (idx < json.length()) {
            int pos = json.indexOf(target, idx);
            if (pos < 0) return null;
            int afterKey = pos + target.length();
            while (afterKey < json.length() && Character.isWhitespace(json.charAt(afterKey))) afterKey++;
            if (afterKey < json.length() && json.charAt(afterKey) == ':') {
                int valStart = afterKey + 1;
                while (valStart < json.length() && Character.isWhitespace(json.charAt(valStart))) valStart++;
                if (valStart < json.length() && json.charAt(valStart) == '"') {
                    StringBuilder sb = new StringBuilder();
                    int i = valStart + 1;
                    while (i < json.length()) {
                        char c = json.charAt(i);
                        if (c == '\\' && i + 1 < json.length()) {
                            char n = json.charAt(++i);
                            switch (n) {
                                case '"': sb.append('"'); break;
                                case '\\': sb.append('\\'); break;
                                case '/': sb.append('/'); break;
                                case 'b': sb.append('\b'); break;
                                case 'f': sb.append('\f'); break;
                                case 'n': sb.append('\n'); break;
                                case 'r': sb.append('\r'); break;
                                case 't': sb.append('\t'); break;
                                case 'u':
                                    if (i + 4 < json.length()) {
                                        try {
                                            sb.append((char) Integer.parseInt(json.substring(i + 1, i + 5), 16));
                                            i += 4;
                                        } catch (NumberFormatException ignored) { sb.append("\\u"); }
                                    }
                                    break;
                                default: sb.append(n);
                            }
                        } else if (c == '"') {
                            return sb.toString();
                        } else {
                            sb.append(c);
                        }
                        i++;
                    }
                    return sb.toString();
                }
            }
            idx = pos + target.length();
        }
        return null;
    }

    public static boolean extractJsonBoolean(String json, String key, boolean defVal) {
        if (json == null || key == null) return defVal;
        Pattern p = Pattern.compile("\"" + Pattern.quote(key) + "\"\\s*:\\s*(true|false)");
        Matcher m = p.matcher(json);
        if (m.find()) {
            return Boolean.parseBoolean(m.group(1));
        }
        return defVal;
    }

    public static double extractJsonDouble(String json, String key, double defVal) {
        if (json == null || key == null) return defVal;
        Pattern p = Pattern.compile("\"" + Pattern.quote(key) + "\"\\s*:\\s*(-?[0-9]+(?:\\.[0-9]+)?)");
        Matcher m = p.matcher(json);
        if (m.find()) {
            try { return Double.parseDouble(m.group(1)); } catch (NumberFormatException ignored) {}
        }
        return defVal;
    }

    public static int extractJsonInt(String json, String key, int defVal) {
        if (json == null || key == null) return defVal;
        Pattern p = Pattern.compile("\"" + Pattern.quote(key) + "\"\\s*:\\s*(-?[0-9]+)");
        Matcher m = p.matcher(json);
        if (m.find()) {
            try { return Integer.parseInt(m.group(1)); } catch (NumberFormatException ignored) {}
        }
        return defVal;
    }

    public static List<String> parseImageDataArray(String[] multiParam) {
        List<String> list = new ArrayList<>();
        if (multiParam != null) {
            for (String item : multiParam) {
                if (item != null && !item.trim().isEmpty()) {
                    list.add(item.trim());
                }
            }
        }
        return list;
    }

    private static String unescapeJson(String s) {
        StringBuilder sb = new StringBuilder(s.length());
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '\\' && i + 1 < s.length()) {
                char n = s.charAt(++i);
                switch (n) {
                    case '"': sb.append('"'); break;
                    case '\\': sb.append('\\'); break;
                    case '/': sb.append('/'); break;
                    case 'b': sb.append('\b'); break;
                    case 'f': sb.append('\f'); break;
                    case 'n': sb.append('\n'); break;
                    case 'r': sb.append('\r'); break;
                    case 't': sb.append('\t'); break;
                    case 'u':
                        if (i + 4 < s.length()) {
                            try {
                                sb.append((char) Integer.parseInt(s.substring(i + 1, i + 5), 16));
                                i += 4;
                            } catch (NumberFormatException ignored) {
                                sb.append("\\u");
                            }
                        }
                        break;
                    default: sb.append(n);
                }
            } else {
                sb.append(c);
            }
        }
        return sb.toString();
    }

    public static void logAudit(Connection con, String actor, String role, String actionType,
                                String targetEntity, Integer targetId, Integer sessionId,
                                String details, String ipAddress) {
        if (con == null) return;
        String sql = "INSERT INTO attendance_audit_logs " +
                     "(actor_username, actor_role, action_type, target_entity, target_id, session_id, details, ip_address) " +
                     "VALUES (?, ?, ?, ?, ?, ?, ?, ?)";
        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, actor != null ? actor : "system");
            ps.setString(2, role != null ? role : "unknown");
            ps.setString(3, actionType);
            ps.setString(4, targetEntity);
            if (targetId != null) ps.setInt(5, targetId); else ps.setNull(5, java.sql.Types.INTEGER);
            if (sessionId != null) ps.setInt(6, sessionId); else ps.setNull(6, java.sql.Types.INTEGER);
            ps.setString(7, details);
            ps.setString(8, ipAddress);
            ps.executeUpdate();
        } catch (Exception ignored) {
        }
    }
}
