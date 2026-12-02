package com.smartattend.servlet;

import com.smartattend.util.AiClient;
import com.smartattend.util.DbUtil;
import com.smartattend.util.SecurityUtil;

import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.List;
import java.util.Map;

@WebServlet("/api/face-register")
public class FaceRegistrationServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        resp.setContentType("application/json; charset=UTF-8");
        PrintWriter out = resp.getWriter();
        HttpSession session = req.getSession(false);
        if (!isAuthorizedStaff(session)) {
            resp.setStatus(403);
            out.print("{\"success\":false,\"message\":\"Unauthorized: Faculty or HOD login required.\"}");
            return;
        }

        String action = req.getParameter("action");
        String username = (String) session.getAttribute("username");
        String role = (String) session.getAttribute("role");
        boolean isSuperAdmin = Boolean.TRUE.equals(session.getAttribute("is_super_admin"));
        String userDept = session.getAttribute("department") != null ? session.getAttribute("department").toString() : "Master of Computer Applications";

        try (Connection con = DbUtil.getConnection()) {
            Map<String, String> settings = DbUtil.loadSettings(con);

            if ("health".equalsIgnoreCase(action)) {
                AiClient.AiResponse health = AiClient.getHealth(settings.get("ai_service_url"));
                resp.setStatus(health.httpStatus);
                out.print(health.body);
                return;
            }

            if ("lookup".equalsIgnoreCase(action)) {
                String dept = req.getParameter("department");
                if (!("principal".equalsIgnoreCase(role) && isSuperAdmin) || dept == null || dept.trim().isEmpty()) {
                    dept = userDept;
                }
                String semester = req.getParameter("semester");
                String division = req.getParameter("division");
                String rollStr = req.getParameter("roll_no");

                if (rollStr == null || rollStr.trim().isEmpty()) {
                    resp.setStatus(400);
                    out.print("{\"success\":false,\"message\":\"Roll number is required.\"}");
                    return;
                }
                int roll = Integer.parseInt(rollStr.trim());

                StringBuilder sql = new StringBuilder(
                    "SELECT s.id, s.roll_no, s.name, s.division, s.semester, s.department, s.parent_name, s.parent_email, s.parent_phone, " +
                    "f.id AS face_id, f.model_version, f.sample_count, f.quality_score, f.consent_given, f.registered_by, f.registered_at, f.is_active " +
                    "FROM students s LEFT JOIN student_face_data f ON s.id = f.student_id AND f.is_active = 1 " +
                    "WHERE s.roll_no = ? AND s.department = ? ");
                if (division != null && !division.trim().isEmpty() && !"ALL".equalsIgnoreCase(division)) {
                    sql.append("AND UPPER(s.division) = ? ");
                }
                if (semester != null && !semester.trim().isEmpty() && !"ALL".equalsIgnoreCase(semester)) {
                    sql.append("AND s.semester = ? ");
                }

                try (PreparedStatement ps = con.prepareStatement(sql.toString())) {
                    int idx = 1;
                    ps.setInt(idx++, roll);
                    ps.setString(idx++, dept);
                    if (division != null && !division.trim().isEmpty() && !"ALL".equalsIgnoreCase(division)) {
                        ps.setString(idx++, division.trim().toUpperCase());
                    }
                    if (semester != null && !semester.trim().isEmpty() && !"ALL".equalsIgnoreCase(semester)) {
                        ps.setString(idx++, semester.trim());
                    }

                    try (ResultSet rs = ps.executeQuery()) {
                        if (!rs.next()) {
                            resp.setStatus(404);
                            out.print("{\"success\":false,\"message\":\"No student found with Roll #" + roll + " in " + SecurityUtil.jsonEscape(dept) + ".\"}");
                            return;
                        }
                        boolean registered = rs.getObject("face_id") != null && rs.getInt("is_active") == 1;
                        StringBuilder json = new StringBuilder("{");
                        json.append("\"success\":true,");
                        json.append("\"student\":{");
                        json.append("\"id\":").append(rs.getInt("id")).append(",");
                        json.append("\"roll_no\":").append(rs.getInt("roll_no")).append(",");
                        json.append("\"name\":\"").append(SecurityUtil.jsonEscape(rs.getString("name"))).append("\",");
                        json.append("\"division\":\"").append(SecurityUtil.jsonEscape(rs.getString("division"))).append("\",");
                        json.append("\"semester\":\"").append(SecurityUtil.jsonEscape(rs.getString("semester"))).append("\",");
                        json.append("\"department\":\"").append(SecurityUtil.jsonEscape(rs.getString("department"))).append("\",");
                        json.append("\"parent_name\":\"").append(SecurityUtil.jsonEscape(rs.getString("parent_name"))).append("\",");
                        json.append("\"face_registered\":").append(registered).append(",");
                        json.append("\"model_version\":\"").append(SecurityUtil.jsonEscape(rs.getString("model_version"))).append("\",");
                        json.append("\"sample_count\":").append(registered ? rs.getInt("sample_count") : 0).append(",");
                        json.append("\"quality_score\":").append(registered ? rs.getDouble("quality_score") : 0.0).append(",");
                        json.append("\"registered_by\":\"").append(SecurityUtil.jsonEscape(rs.getString("registered_by"))).append("\",");
                        json.append("\"registered_at\":\"").append(registered && rs.getTimestamp("registered_at") != null ? SecurityUtil.jsonEscape(rs.getTimestamp("registered_at").toString()) : "").append("\"");
                        json.append("}}");
                        out.print(json.toString());
                        return;
                    }
                }
            }

            resp.setStatus(400);
            out.print("{\"success\":false,\"message\":\"Unsupported GET action.\"}");
        } catch (Exception e) {
            resp.setStatus(500);
            out.print("{\"success\":false,\"message\":\"" + SecurityUtil.jsonEscape(e.getMessage()) + "\"}");
        }
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        req.setCharacterEncoding("UTF-8");
        resp.setContentType("application/json; charset=UTF-8");
        PrintWriter out = resp.getWriter();
        HttpSession session = req.getSession(false);

        if (!isAuthorizedStaff(session)) {
            resp.setStatus(403);
            out.print("{\"success\":false,\"message\":\"Access denied: Faculty or HOD privileges required.\"}");
            return;
        }
        if (!SecurityUtil.isValidCsrf(req)) {
            resp.setStatus(403);
            out.print("{\"success\":false,\"message\":\"Security token invalid or expired. Please reload page.\"}");
            return;
        }

        String action = req.getParameter("action");
        String username = (String) session.getAttribute("username");
        String role = (String) session.getAttribute("role");
        boolean isSuperAdmin = Boolean.TRUE.equals(session.getAttribute("is_super_admin"));
        String userDept = session.getAttribute("department") != null ? session.getAttribute("department").toString() : "Master of Computer Applications";

        try (Connection con = DbUtil.getConnection()) {
            int studentId = Integer.parseInt(req.getParameter("student_id").trim());

            // Verify student exists and check department authorization
            String stuDept = "";
            String stuName = "";
            int stuRoll = 0;
            try (PreparedStatement psS = con.prepareStatement("SELECT roll_no, name, department FROM students WHERE id=?")) {
                psS.setInt(1, studentId);
                try (ResultSet rsS = psS.executeQuery()) {
                    if (!rsS.next()) {
                        resp.setStatus(404);
                        out.print("{\"success\":false,\"message\":\"Student record not found.\"}");
                        return;
                    }
                    stuRoll = rsS.getInt("roll_no");
                    stuName = rsS.getString("name");
                    stuDept = rsS.getString("department");
                }
            }

            if (!("principal".equalsIgnoreCase(role) && isSuperAdmin) && !userDept.equalsIgnoreCase(stuDept)) {
                resp.setStatus(403);
                out.print("{\"success\":false,\"message\":\"Authorization denied: Student belongs to " + SecurityUtil.jsonEscape(stuDept) + ".\"}");
                return;
            }

            if ("delete".equalsIgnoreCase(action)) {
                try (PreparedStatement psDel = con.prepareStatement("DELETE FROM student_face_data WHERE student_id=?")) {
                    psDel.setInt(1, studentId);
                    psDel.executeUpdate();
                }
                try (PreparedStatement psClr = con.prepareStatement("UPDATE students SET face_photo=NULL, face_descriptor=NULL WHERE id=?")) {
                    psClr.setInt(1, studentId);
                    psClr.executeUpdate();
                }
                SecurityUtil.logAudit(con, username, role, "FACE_DATA_DELETED", "student_face_data", studentId, null,
                    "Biometric template removed/consent revoked for #" + stuRoll + " " + stuName, req.getRemoteAddr());
                out.print("{\"success\":true,\"message\":\"Biometric face template deleted for " + SecurityUtil.jsonEscape(stuName) + ".\"}");
                return;
            }

            if ("register".equalsIgnoreCase(action)) {
                String consent = req.getParameter("consent_given");
                if (!"true".equalsIgnoreCase(consent) && !"1".equals(consent) && !"on".equalsIgnoreCase(consent)) {
                    resp.setStatus(400);
                    out.print("{\"success\":false,\"message\":\"Student biometric consent verification is mandatory before registration.\"}");
                    return;
                }

                boolean allowUpdate = "true".equalsIgnoreCase(req.getParameter("allow_update"));
                if (!allowUpdate) {
                    try (PreparedStatement psChk = con.prepareStatement("SELECT id FROM student_face_data WHERE student_id=? AND is_active=1")) {
                        psChk.setInt(1, studentId);
                        try (ResultSet rsChk = psChk.executeQuery()) {
                            if (rsChk.next()) {
                                resp.setStatus(409);
                                out.print("{\"success\":false,\"message\":\"Student already has an active face registration. Enable Update mode to re-register.\"}");
                                return;
                            }
                        }
                    }
                }

                List<String> samples = SecurityUtil.parseImageDataArray(req.getParameterValues("samples"));
                if (samples.isEmpty()) {
                    resp.setStatus(400);
                    out.print("{\"success\":false,\"message\":\"No face sample images captured.\"}");
                    return;
                }

                // Build other_students array so Python performs duplicate biometric face check across all other students
                StringBuilder others = new StringBuilder("[");
                try (PreparedStatement psO = con.prepareStatement(
                        "SELECT s.id, s.roll_no, s.name, f.encrypted_embedding " +
                        "FROM student_face_data f JOIN students s ON f.student_id = s.id " +
                        "WHERE f.is_active=1 AND f.student_id <> ?")) {
                    psO.setInt(1, studentId);
                    try (ResultSet rsO = psO.executeQuery()) {
                        boolean first = true;
                        while (rsO.next()) {
                            if (!first) others.append(",");
                            first = false;
                            others.append("{\"student_id\":").append(rsO.getInt("id"))
                                  .append(",\"roll_no\":").append(rsO.getInt("roll_no"))
                                  .append(",\"name\":\"").append(SecurityUtil.jsonEscape(rsO.getString("name"))).append("\"")
                                  .append(",\"encrypted_embedding\":\"").append(SecurityUtil.jsonEscape(rsO.getString("encrypted_embedding"))).append("\"}");
                        }
                    }
                }
                others.append("]");

                Map<String, String> settings = DbUtil.loadSettings(con);
                AiClient.AiResponse aiRes = AiClient.registerFace(settings.get("ai_service_url"), studentId, samples, others.toString());

                boolean aiSuccess = SecurityUtil.extractJsonBoolean(aiRes.body, "success", false);
                if (aiRes.unreachable || !aiSuccess) {
                    resp.setStatus(aiRes.httpStatus >= 400 ? aiRes.httpStatus : 422);
                    out.print(aiRes.body);
                    SecurityUtil.logAudit(con, username, role, "FACE_REGISTER_REJECTED", "student_face_data", studentId, null,
                        "Registration rejected for #" + stuRoll + ": " + SecurityUtil.extractJsonString(aiRes.body, "message"), req.getRemoteAddr());
                    return;
                }

                String encEmbedding = SecurityUtil.extractJsonString(aiRes.body, "encrypted_embedding");
                String modelVer = SecurityUtil.extractJsonString(aiRes.body, "model_version");
                int sampleCount = SecurityUtil.extractJsonInt(aiRes.body, "sample_count", samples.size());
                double qualScore = SecurityUtil.extractJsonDouble(aiRes.body, "quality_score", 0.0);

                if (encEmbedding == null || encEmbedding.isEmpty()) {
                    resp.setStatus(500);
                    out.print("{\"success\":false,\"message\":\"AI service returned empty encrypted template.\"}");
                    return;
                }

                String upsert =
                    "INSERT INTO student_face_data (student_id, encrypted_embedding, model_version, sample_count, quality_score, consent_given, registered_by, is_active) " +
                    "VALUES (?, ?, ?, ?, ?, 1, ?, 1) " +
                    "ON DUPLICATE KEY UPDATE encrypted_embedding=VALUES(encrypted_embedding), model_version=VALUES(model_version), " +
                    "sample_count=VALUES(sample_count), quality_score=VALUES(quality_score), consent_given=1, registered_by=VALUES(registered_by), is_active=1, updated_at=CURRENT_TIMESTAMP";

                try (PreparedStatement psUp = con.prepareStatement(upsert)) {
                    psUp.setInt(1, studentId);
                    psUp.setString(2, encEmbedding);
                    psUp.setString(3, modelVer != null ? modelVer : "SFace-2021dec+YuNet-2023mar");
                    psUp.setInt(4, sampleCount);
                    psUp.setDouble(5, qualScore);
                    psUp.setString(6, username);
                    psUp.executeUpdate();
                }

                // Store status marker without exposing biometric embeddings in students table
                try (PreparedStatement psMark = con.prepareStatement("UPDATE students SET face_descriptor='ENCRYPTED_SFACE_REGISTERED' WHERE id=?")) {
                    psMark.setInt(1, studentId);
                    psMark.executeUpdate();
                }

                SecurityUtil.logAudit(con, username, role, allowUpdate ? "FACE_UPDATED" : "FACE_REGISTERED",
                    "student_face_data", studentId, null,
                    "Registered biometric template for #" + stuRoll + " " + stuName + " (" + sampleCount + " samples, quality=" + qualScore + ")", req.getRemoteAddr());

                out.print("{\"success\":true,\"student_id\":" + studentId + ",\"model_version\":\"" + SecurityUtil.jsonEscape(modelVer)
                    + "\",\"sample_count\":" + sampleCount + ",\"quality_score\":" + qualScore
                    + ",\"message\":\"Encrypted biometric face profile saved for " + SecurityUtil.jsonEscape(stuName) + " (Roll #" + stuRoll + ").\"}");
                return;
            }

            resp.setStatus(400);
            out.print("{\"success\":false,\"message\":\"Unknown action.\"}");
        } catch (Exception e) {
            resp.setStatus(500);
            out.print("{\"success\":false,\"message\":\"" + SecurityUtil.jsonEscape(e.getMessage()) + "\"}");
        }
    }

    private boolean isAuthorizedStaff(HttpSession session) {
        if (session == null || session.getAttribute("username") == null) return false;
        Object r = session.getAttribute("role");
        if (r == null) return false;
        String role = r.toString();
        return "teacher".equalsIgnoreCase(role) || "principal".equalsIgnoreCase(role);
    }
}
