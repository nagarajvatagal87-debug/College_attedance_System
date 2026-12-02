package com.smartattend.servlet;

import com.smartattend.util.AiClient;
import com.smartattend.util.DbUtil;
import com.smartattend.util.NotificationService;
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
import java.sql.Statement;
import java.sql.Timestamp;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Map;

@WebServlet("/api/attendance-session")
public class AttendanceSessionServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        resp.setContentType("application/json; charset=UTF-8");
        PrintWriter out = resp.getWriter();
        HttpSession session = req.getSession(false);
        if (!isFacultyUser(session)) {
            resp.setStatus(403);
            out.print("{\"success\":false,\"message\":\"Only assigned course faculty may access attendance sessions.\"}");
            return;
        }

        String sidStr = req.getParameter("session_id");
        if (sidStr == null || sidStr.trim().isEmpty()) {
            resp.setStatus(400);
            out.print("{\"success\":false,\"message\":\"session_id is required.\"}");
            return;
        }

        String username = (String) session.getAttribute("username");
        try (Connection con = DbUtil.getConnection()) {
            int sessionId = Integer.parseInt(sidStr.trim());
            if (!verifySessionOwner(con, sessionId, username, false)) {
                resp.setStatus(403);
                out.print("{\"success\":false,\"message\":\"Session not found or not owned by faculty.\"}");
                return;
            }
            out.print(buildSessionStateJson(con, sessionId));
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

        if (!isFacultyUser(session)) {
            resp.setStatus(403);
            out.print("{\"success\":false,\"message\":\"Access denied: Only course faculty can execute attendance sessions.\"}");
            return;
        }
        if (!SecurityUtil.isValidCsrf(req)) {
            resp.setStatus(403);
            out.print("{\"success\":false,\"message\":\"Security token mismatch. Reload the page.\"}");
            return;
        }

        String action = req.getParameter("action");
        String username = (String) session.getAttribute("username");
        String facultyName = session.getAttribute("full_name") != null ? session.getAttribute("full_name").toString() : username;
        String userDept = session.getAttribute("department") != null ? session.getAttribute("department").toString() : "Master of Computer Applications";

        try (Connection con = DbUtil.getConnection()) {
            Map<String, String> settings = DbUtil.loadSettings(con);

            if ("start".equalsIgnoreCase(action)) {
                String subject = trimParam(req.getParameter("subject"));
                String division = trimParam(req.getParameter("division")).toUpperCase();
                String semester = trimParam(req.getParameter("semester"));
                if (semester.isEmpty()) semester = "Sem 1";
                if (division.isEmpty()) division = "A";
                String sessionDate = new java.sql.Date(System.currentTimeMillis()).toString();
                String requestedDate = trimParam(req.getParameter("session_date"));
                if (!requestedDate.isEmpty()) sessionDate = requestedDate;

                // Validate faculty authorization on assigned subject & department
                String subjDept = "";
                try (PreparedStatement psSub = con.prepareStatement("SELECT department, faculty_username FROM subjects WHERE subject_name=?")) {
                    psSub.setString(1, subject);
                    try (ResultSet rsSub = psSub.executeQuery()) {
                        if (!rsSub.next()) {
                            resp.setStatus(404);
                            out.print("{\"success\":false,\"message\":\"Selected subject not found.\"}");
                            return;
                        }
                        subjDept = rsSub.getString("department");
                        String owner = rsSub.getString("faculty_username");
                        if (owner == null || !owner.equalsIgnoreCase(username)) {
                            resp.setStatus(403);
                            out.print("{\"success\":false,\"message\":\"You are not assigned to subject '" + SecurityUtil.jsonEscape(subject) + "'.\"}");
                            return;
                        }
                    }
                }
                if (!subjDept.equalsIgnoreCase(userDept)) {
                    resp.setStatus(403);
                    out.print("{\"success\":false,\"message\":\"Department mismatch for selected subject.\"}");
                    return;
                }

                // Reuse an existing ACTIVE session for the same tuple or create a new one
                int sessionId = 0;
                try (PreparedStatement psEx = con.prepareStatement(
                        "SELECT id FROM attendance_sessions WHERE department=? AND semester=? AND division=? AND subject=? AND session_date=? AND faculty_username=? AND status='ACTIVE' ORDER BY id DESC LIMIT 1")) {
                    psEx.setString(1, subjDept);
                    psEx.setString(2, semester);
                    psEx.setString(3, division);
                    psEx.setString(4, subject);
                    psEx.setString(5, sessionDate);
                    psEx.setString(6, username);
                    try (ResultSet rsEx = psEx.executeQuery()) {
                        if (rsEx.next()) sessionId = rsEx.getInt("id");
                    }
                }

                if (sessionId == 0) {
                    con.setAutoCommit(false);
                    try {
                        List<Integer> eligibleIds = new ArrayList<>();
                        try (PreparedStatement psSt = con.prepareStatement(
                                "SELECT id FROM students WHERE department=? AND semester=? AND division=? ORDER BY roll_no")) {
                            psSt.setString(1, subjDept);
                            psSt.setString(2, semester);
                            psSt.setString(3, division);
                            try (ResultSet rsSt = psSt.executeQuery()) {
                                while (rsSt.next()) eligibleIds.add(rsSt.getInt("id"));
                            }
                        }

                        if (eligibleIds.isEmpty()) {
                            con.rollback();
                            resp.setStatus(404);
                            out.print("{\"success\":false,\"message\":\"No students enrolled in " + SecurityUtil.jsonEscape(subjDept) + " / " + SecurityUtil.jsonEscape(semester) + " / Div " + SecurityUtil.jsonEscape(division) + ".\"}");
                            return;
                        }

                        try (PreparedStatement psCre = con.prepareStatement(
                                "INSERT INTO attendance_sessions (department, semester, division, subject, faculty_username, faculty_name, session_date, status, total_eligible) " +
                                "VALUES (?, ?, ?, ?, ?, ?, ?, 'ACTIVE', ?)", Statement.RETURN_GENERATED_KEYS)) {
                            psCre.setString(1, subjDept);
                            psCre.setString(2, semester);
                            psCre.setString(3, division);
                            psCre.setString(4, subject);
                            psCre.setString(5, username);
                            psCre.setString(6, facultyName);
                            psCre.setString(7, sessionDate);
                            psCre.setInt(8, eligibleIds.size());
                            psCre.executeUpdate();
                            try (ResultSet rsK = psCre.getGeneratedKeys()) {
                                if (rsK.next()) sessionId = rsK.getInt(1);
                            }
                        }

                        // Default all eligible students to ABSENT ('A'); face recognition automatically marks recognized students PRESENT ('P')
                        try (PreparedStatement psSeed = con.prepareStatement(
                                "INSERT INTO attendance_records (session_id, student_id, status, marking_method, marked_by) " +
                                "SELECT ?, s.id, 'A', 'MANUAL', ? " +
                                "FROM students s " +
                                "WHERE s.department=? AND s.semester=? AND s.division=?")) {
                            psSeed.setInt(1, sessionId);
                            psSeed.setString(2, username);
                            psSeed.setString(3, subjDept);
                            psSeed.setString(4, semester);
                            psSeed.setString(5, division);
                            psSeed.executeUpdate();
                        }

                        con.commit();
                    } catch (Exception ex) {
                        con.rollback();
                        throw ex;
                    } finally {
                        con.setAutoCommit(true);
                    }

                    SecurityUtil.logAudit(con, username, "teacher", "SESSION_STARTED", "attendance_sessions", sessionId, sessionId,
                        "Started AI attendance session for " + subject + " (" + subjDept + " " + semester + " Div " + division + " on " + sessionDate + ")", req.getRemoteAddr());
                }

                out.print(buildSessionStateJson(con, sessionId));
                return;
            }

            if ("recognize".equalsIgnoreCase(action)) {
                int sessionId = Integer.parseInt(trimParam(req.getParameter("session_id")));
                if (!verifySessionOwner(con, sessionId, username, true)) {
                    resp.setStatus(403);
                    out.print("{\"success\":false,\"message\":\"Attendance session is closed, invalid, or unauthorized.\"}");
                    return;
                }

                String primaryFrame = trimParam(req.getParameter("image"));
                if (primaryFrame.isEmpty()) {
                    resp.setStatus(400);
                    out.print("{\"success\":false,\"message\":\"Camera frame is empty.\"}");
                    return;
                }
                List<String> burstFrames = SecurityUtil.parseImageDataArray(req.getParameterValues("burst_frames"));

                // Fetch session metadata
                String dept = "", sem = "", div = "", subj = "", sDate = "";
                try (PreparedStatement psSess = con.prepareStatement("SELECT department, semester, division, subject, session_date FROM attendance_sessions WHERE id=?")) {
                    psSess.setInt(1, sessionId);
                    try (ResultSet rsS = psSess.executeQuery()) {
                        if (!rsS.next()) {
                            resp.setStatus(404);
                            out.print("{\"success\":false,\"message\":\"Session not found.\"}");
                            return;
                        }
                        dept = rsS.getString("department");
                        sem = rsS.getString("semester");
                        div = rsS.getString("division");
                        subj = rsS.getString("subject");
                        sDate = rsS.getString("session_date");
                    }
                }

                // Fetch authorized face templates ONLY for students in this session's dept/semester/division
                StringBuilder candJson = new StringBuilder("[");
                int candCount = 0;
                try (PreparedStatement psCand = con.prepareStatement(
                        "SELECT s.id, s.roll_no, s.name, f.encrypted_embedding " +
                        "FROM students s JOIN student_face_data f ON s.id = f.student_id " +
                        "WHERE f.is_active=1 AND s.department=? AND s.semester=? AND s.division=?")) {
                    psCand.setString(1, dept);
                    psCand.setString(2, sem);
                    psCand.setString(3, div);
                    try (ResultSet rsC = psCand.executeQuery()) {
                        while (rsC.next()) {
                            if (candCount > 0) candJson.append(",");
                            candCount++;
                            candJson.append("{\"student_id\":").append(rsC.getInt("id"))
                                    .append(",\"roll_no\":").append(rsC.getInt("roll_no"))
                                    .append(",\"name\":\"").append(SecurityUtil.jsonEscape(rsC.getString("name"))).append("\"")
                                    .append(",\"encrypted_embedding\":\"").append(SecurityUtil.jsonEscape(rsC.getString("encrypted_embedding"))).append("\"}");
                        }
                    }
                }
                candJson.append("]");

                if (candCount == 0) {
                    resp.setStatus(422);
                    out.print("{\"success\":false,\"matched\":false,\"message\":\"No students in " + SecurityUtil.jsonEscape(dept) + " " + SecurityUtil.jsonEscape(sem) + " Div " + SecurityUtil.jsonEscape(div) + " have active face registration. Register faces first or use Manual fallback.\"}");
                    return;
                }

                double threshold = 0.38;
                try {
                    threshold = Double.parseDouble(settings.getOrDefault("face_match_threshold", "0.38"));
                } catch (Exception ignored) {}

                AiClient.AiResponse aiRes = AiClient.recognizeFace(settings.get("ai_service_url"), primaryFrame, burstFrames, candJson.toString(), threshold);
                try (PreparedStatement psInc = con.prepareStatement("UPDATE attendance_sessions SET recognition_attempts=recognition_attempts+1 WHERE id=?")) {
                    psInc.setInt(1, sessionId);
                    psInc.executeUpdate();
                }

                boolean aiOk = SecurityUtil.extractJsonBoolean(aiRes.body, "success", false);
                boolean matched = SecurityUtil.extractJsonBoolean(aiRes.body, "matched", false);
                boolean livenessOk = SecurityUtil.extractJsonBoolean(aiRes.body, "liveness_verified", false);
                int matchedStuId = SecurityUtil.extractJsonInt(aiRes.body, "student_id", -1);
                double matchScore = SecurityUtil.extractJsonDouble(aiRes.body, "match_score", 0.0);
                String aiMsg = SecurityUtil.extractJsonString(aiRes.body, "message");

                if (aiRes.unreachable || !aiOk || !matched || !livenessOk || matchedStuId <= 0) {
                    try (PreparedStatement psFail = con.prepareStatement("UPDATE attendance_sessions SET recognition_failures=recognition_failures+1 WHERE id=?")) {
                        psFail.setInt(1, sessionId);
                        psFail.executeUpdate();
                    }
                    SecurityUtil.logAudit(con, username, "teacher", "AI_RECOGNITION_REJECTED", "attendance_sessions", null, sessionId,
                        "Recognition rejected: " + (aiMsg != null ? aiMsg : "Unknown/Liveness fail"), req.getRemoteAddr());
                    resp.setStatus(aiRes.unreachable ? 503 : 200);
                    out.print("{\"success\":false,\"matched\":false,\"liveness_verified\":" + livenessOk
                        + ",\"match_score\":" + matchScore
                        + ",\"message\":\"" + SecurityUtil.jsonEscape(aiMsg != null ? aiMsg : "Face not recognized.") + "\","
                        + "\"state\":" + buildSessionStateJson(con, sessionId) + "}");
                    return;
                }

                // Java authoritative validation before marking PRESENT
                String stuName = "";
                int stuRoll = 0;
                String stuDept = "";
                try (PreparedStatement psVal = con.prepareStatement(
                        "SELECT s.roll_no, s.name, s.department, f.is_active " +
                        "FROM students s JOIN student_face_data f ON s.id=f.student_id " +
                        "WHERE s.id=? AND s.department=? AND s.semester=? AND s.division=? AND f.is_active=1")) {
                    psVal.setInt(1, matchedStuId);
                    psVal.setString(2, dept);
                    psVal.setString(3, sem);
                    psVal.setString(4, div);
                    try (ResultSet rsV = psVal.executeQuery()) {
                        if (!rsV.next()) {
                            resp.setStatus(403);
                            out.print("{\"success\":false,\"matched\":false,\"message\":\"Matched student is not eligible for this session.\"}");
                            return;
                        }
                        stuRoll = rsV.getInt("roll_no");
                        stuName = rsV.getString("name");
                        stuDept = rsV.getString("department");
                    }
                }

                // Check duplicate present marking inside this session
                try (PreparedStatement psDup = con.prepareStatement("SELECT status FROM attendance_records WHERE session_id=? AND student_id=?")) {
                    psDup.setInt(1, sessionId);
                    psDup.setInt(2, matchedStuId);
                    try (ResultSet rsD = psDup.executeQuery()) {
                        if (rsD.next() && "P".equalsIgnoreCase(rsD.getString("status"))) {
                            String nowTime = new SimpleDateFormat("HH:mm:ss").format(new Date());
                            out.print("{\"success\":true,\"already_marked\":true,\"matched\":true,\"liveness_verified\":true,"
                                + "\"student_id\":" + matchedStuId + ",\"roll_no\":" + stuRoll + ",\"student_name\":\"" + SecurityUtil.jsonEscape(stuName) + "\","
                                + "\"department\":\"" + SecurityUtil.jsonEscape(stuDept) + "\",\"match_score\":" + matchScore
                                + ",\"attendance_status\":\"P\",\"scan_time\":\"" + nowTime + "\","
                                + "\"message\":\"" + SecurityUtil.jsonEscape(stuName) + " (Roll #" + stuRoll + ") is ALREADY marked PRESENT in this session.\","
                                + "\"state\":" + buildSessionStateJson(con, sessionId) + "}");
                            return;
                        }
                    }
                }

                // Atomic transactional update of attendance_records & attendance
                con.setAutoCommit(false);
                try {
                    try (PreparedStatement psUpRec = con.prepareStatement(
                            "INSERT INTO attendance_records (session_id, student_id, status, marking_method, liveness_verified, match_score, marked_by) " +
                            "VALUES (?, ?, 'P', 'FACE', 1, ?, ?) " +
                            "ON DUPLICATE KEY UPDATE status='P', marking_method='FACE', liveness_verified=1, match_score=VALUES(match_score), marked_by=VALUES(marked_by), marked_at=CURRENT_TIMESTAMP")) {
                        psUpRec.setInt(1, sessionId);
                        psUpRec.setInt(2, matchedStuId);
                        psUpRec.setDouble(3, matchScore);
                        psUpRec.setString(4, username);
                        psUpRec.executeUpdate();
                    }

                    try (PreparedStatement psUpAtt = con.prepareStatement(
                            "INSERT INTO attendance (student_id, date, subject, status, marked_by, session_id, capture_mode, marking_method, confidence_score) " +
                            "VALUES (?, ?, ?, 'P', ?, ?, 'Photo Capture', 'FACE', ?) " +
                            "ON DUPLICATE KEY UPDATE status='P', marked_by=VALUES(marked_by), session_id=VALUES(session_id), capture_mode='Photo Capture', marking_method='FACE', confidence_score=VALUES(confidence_score)")) {
                        psUpAtt.setInt(1, matchedStuId);
                        psUpAtt.setString(2, sDate);
                        psUpAtt.setString(3, subj);
                        psUpAtt.setString(4, username);
                        psUpAtt.setInt(5, sessionId);
                        psUpAtt.setDouble(6, matchScore);
                        psUpAtt.executeUpdate();
                    }
                    con.commit();
                } catch (Exception ex) {
                    con.rollback();
                    throw ex;
                } finally {
                    con.setAutoCommit(true);
                }

                SecurityUtil.logAudit(con, username, "teacher", "AI_ATTENDANCE_MARKED_PRESENT", "attendance_records", matchedStuId, sessionId,
                    "Marked PRESENT via FACE for #" + stuRoll + " " + stuName + " (score=" + matchScore + ")", req.getRemoteAddr());

                String scanTime = new SimpleDateFormat("HH:mm:ss").format(new Date());
                out.print("{\"success\":true,\"already_marked\":false,\"matched\":true,\"liveness_verified\":true,"
                    + "\"student_id\":" + matchedStuId + ",\"roll_no\":" + stuRoll + ",\"student_name\":\"" + SecurityUtil.jsonEscape(stuName) + "\","
                    + "\"department\":\"" + SecurityUtil.jsonEscape(stuDept) + "\",\"match_score\":" + matchScore
                    + ",\"attendance_status\":\"P\",\"scan_time\":\"" + scanTime + "\","
                    + "\"message\":\"SUCCESS: Marked " + SecurityUtil.jsonEscape(stuName) + " (Roll #" + stuRoll + ") PRESENT!\","
                    + "\"state\":" + buildSessionStateJson(con, sessionId) + "}");
                return;
            }

            if ("manual_mark".equalsIgnoreCase(action)) {
                int sessionId = Integer.parseInt(trimParam(req.getParameter("session_id")));
                int studentId = Integer.parseInt(trimParam(req.getParameter("student_id")));
                String status = trimParam(req.getParameter("status")).toUpperCase();
                String remarks = trimParam(req.getParameter("remarks"));
                if (!"P".equals(status) && !"A".equals(status) && !"PENDING".equals(status)) {
                    resp.setStatus(400);
                    out.print("{\"success\":false,\"message\":\"Invalid status. Use P, A, or PENDING.\"}");
                    return;
                }
                if (!verifySessionOwner(con, sessionId, username, true)) {
                    resp.setStatus(403);
                    out.print("{\"success\":false,\"message\":\"Session is closed or unauthorized.\"}");
                    return;
                }

                String subj = "", sDate = "";
                try (PreparedStatement psS = con.prepareStatement("SELECT subject, session_date FROM attendance_sessions WHERE id=?")) {
                    psS.setInt(1, sessionId);
                    try (ResultSet rsS = psS.executeQuery()) {
                        if (rsS.next()) {
                            subj = rsS.getString("subject");
                            sDate = rsS.getString("session_date");
                        }
                    }
                }

                con.setAutoCommit(false);
                try {
                    try (PreparedStatement psUpR = con.prepareStatement(
                            "INSERT INTO attendance_records (session_id, student_id, status, marking_method, liveness_verified, marked_by, remarks) " +
                            "VALUES (?, ?, ?, 'MANUAL', 0, ?, ?) " +
                            "ON DUPLICATE KEY UPDATE status=VALUES(status), marking_method='MANUAL', liveness_verified=0, marked_by=VALUES(marked_by), remarks=VALUES(remarks), marked_at=CURRENT_TIMESTAMP")) {
                        psUpR.setInt(1, sessionId);
                        psUpR.setInt(2, studentId);
                        psUpR.setString(3, status);
                        psUpR.setString(4, username);
                        psUpR.setString(5, remarks);
                        psUpR.executeUpdate();
                    }

                    if ("P".equals(status) || "A".equals(status)) {
                        try (PreparedStatement psUpA = con.prepareStatement(
                                "INSERT INTO attendance (student_id, date, subject, status, marked_by, session_id, capture_mode, marking_method) " +
                                "VALUES (?, ?, ?, ?, ?, ?, 'Manual', 'MANUAL') " +
                                "ON DUPLICATE KEY UPDATE status=VALUES(status), marked_by=VALUES(marked_by), session_id=VALUES(session_id), capture_mode='Manual', marking_method='MANUAL'")) {
                            psUpA.setInt(1, studentId);
                            psUpA.setString(2, sDate);
                            psUpA.setString(3, subj);
                            psUpA.setString(4, status);
                            psUpA.setString(5, username);
                            psUpA.setInt(6, sessionId);
                            psUpA.executeUpdate();
                        }
                    }
                    con.commit();
                } catch (Exception ex) {
                    con.rollback();
                    throw ex;
                } finally {
                    con.setAutoCommit(true);
                }

                SecurityUtil.logAudit(con, username, "teacher", "MANUAL_OVERRIDE", "attendance_records", studentId, sessionId,
                    "Manual fallback marked " + status + (remarks.isEmpty() ? "" : " (" + remarks + ")"), req.getRemoteAddr());
                out.print("{\"success\":true,\"message\":\"Updated status to " + status + ".\",\"state\":" + buildSessionStateJson(con, sessionId) + "}");
                return;
            }

            if ("finalize".equalsIgnoreCase(action)) {
                int sessionId = Integer.parseInt(trimParam(req.getParameter("session_id")));
                boolean confirmed = "true".equalsIgnoreCase(req.getParameter("confirm_finalize"));
                if (!confirmed) {
                    resp.setStatus(400);
                    out.print("{\"success\":false,\"message\":\"Explicit confirmation is required before marking pending students absent and closing the session.\"}");
                    return;
                }
                if (!verifySessionOwner(con, sessionId, username, true)) {
                    resp.setStatus(403);
                    out.print("{\"success\":false,\"message\":\"Session already closed or unauthorized.\"}");
                    return;
                }

                String dept = "", sem = "", div = "", subj = "", sDate = "";
                try (PreparedStatement psS = con.prepareStatement("SELECT department, semester, division, subject, session_date FROM attendance_sessions WHERE id=?")) {
                    psS.setInt(1, sessionId);
                    try (ResultSet rsS = psS.executeQuery()) {
                        if (rsS.next()) {
                            dept = rsS.getString("department");
                            sem = rsS.getString("semester");
                            div = rsS.getString("division");
                            subj = rsS.getString("subject");
                            sDate = rsS.getString("session_date");
                        }
                    }
                }

                List<Integer> absentStudentIds = new ArrayList<>();
                int presentTotal = 0;

                con.setAutoCommit(false);
                try {
                    // Convert remaining PENDING records ONLY after faculty confirmation
                    try (PreparedStatement psFinPend = con.prepareStatement(
                            "UPDATE attendance_records SET status='A', marking_method='MANUAL', marked_by=? WHERE session_id=? AND status='PENDING'")) {
                        psFinPend.setString(1, username);
                        psFinPend.setInt(2, sessionId);
                        psFinPend.executeUpdate();
                    }

                    // Retrieve all finalized A and P records in this session and sync into attendance table atomically
                    try (PreparedStatement psRec = con.prepareStatement("SELECT student_id, status, marking_method, match_score FROM attendance_records WHERE session_id=?")) {
                        psRec.setInt(1, sessionId);
                        try (ResultSet rsR = psRec.executeQuery()) {
                            try (PreparedStatement psSyncAtt = con.prepareStatement(
                                    "INSERT INTO attendance (student_id, date, subject, status, marked_by, session_id, capture_mode, marking_method, confidence_score) " +
                                    "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) " +
                                    "ON DUPLICATE KEY UPDATE status=VALUES(status), marked_by=VALUES(marked_by), session_id=VALUES(session_id), capture_mode=VALUES(capture_mode), marking_method=VALUES(marking_method), confidence_score=VALUES(confidence_score)")) {
                                while (rsR.next()) {
                                    int stId = rsR.getInt("student_id");
                                    String st = rsR.getString("status");
                                    String method = rsR.getString("marking_method");
                                    Double score = rsR.getObject("match_score") != null ? rsR.getDouble("match_score") : null;
                                    if ("P".equalsIgnoreCase(st)) {
                                        presentTotal++;
                                    } else {
                                        absentStudentIds.add(stId);
                                    }
                                    psSyncAtt.setInt(1, stId);
                                    psSyncAtt.setString(2, sDate);
                                    psSyncAtt.setString(3, subj);
                                    psSyncAtt.setString(4, st);
                                    psSyncAtt.setString(5, username);
                                    psSyncAtt.setInt(6, sessionId);
                                    psSyncAtt.setString(7, "FACE".equalsIgnoreCase(method) ? "Photo Capture" : "Manual");
                                    psSyncAtt.setString(8, method);
                                    if (score != null) psSyncAtt.setDouble(9, score); else psSyncAtt.setNull(9, java.sql.Types.DOUBLE);
                                    psSyncAtt.addBatch();
                                }
                                psSyncAtt.executeBatch();
                            }
                        }
                    }

                    try (PreparedStatement psClose = con.prepareStatement(
                            "UPDATE attendance_sessions SET status='FINALIZED', ended_at=CURRENT_TIMESTAMP, present_count=?, absent_count=? WHERE id=?")) {
                        psClose.setInt(1, presentTotal);
                        psClose.setInt(2, absentStudentIds.size());
                        psClose.setInt(3, sessionId);
                        psClose.executeUpdate();
                    }

                    con.commit();
                } catch (Exception ex) {
                    con.rollback();
                    throw ex;
                } finally {
                    con.setAutoCommit(true);
                }

                // Dispatch automated Email & SMS notifications for finalized absences after commit
                List<Map<String, String>> notifResults = NotificationService.dispatchSessionAbsenceAlerts(
                    con, sessionId, dept, sem, div, subj, sDate, absentStudentIds);

                SecurityUtil.logAudit(con, username, "teacher", "SESSION_FINALIZED", "attendance_sessions", sessionId, sessionId,
                    "Finalized session: " + presentTotal + " Present, " + absentStudentIds.size() + " Absent; dispatched " + notifResults.size() + " parent alerts", req.getRemoteAddr());

                StringBuilder notifJson = new StringBuilder("[");
                for (int i = 0; i < notifResults.size(); i++) {
                    if (i > 0) notifJson.append(",");
                    Map<String, String> nr = notifResults.get(i);
                    notifJson.append("{\"student_name\":\"").append(SecurityUtil.jsonEscape(nr.get("student_name"))).append("\",")
                             .append("\"roll_no\":\"").append(SecurityUtil.jsonEscape(nr.get("roll_no"))).append("\",")
                             .append("\"parent_email\":\"").append(SecurityUtil.jsonEscape(nr.get("parent_email"))).append("\",")
                             .append("\"parent_phone\":\"").append(SecurityUtil.jsonEscape(nr.get("parent_phone"))).append("\",")
                             .append("\"sms_body\":\"").append(SecurityUtil.jsonEscape(nr.get("sms_body"))).append("\",")
                             .append("\"email_status\":\"").append(SecurityUtil.jsonEscape(nr.get("email_status"))).append("\",")
                             .append("\"sms_status\":\"").append(SecurityUtil.jsonEscape(nr.get("sms_status"))).append("\"}");
                }
                notifJson.append("]");

                out.print("{\"success\":true,\"finalized\":true,\"present_count\":" + presentTotal
                    + ",\"absent_count\":" + absentStudentIds.size()
                    + ",\"notifications\":" + notifJson.toString()
                    + ",\"state\":" + buildSessionStateJson(con, sessionId)
                    + ",\"message\":\"Session finalized! " + presentTotal + " Present, " + absentStudentIds.size() + " Absent.\"}");
                return;
            }

            resp.setStatus(400);
            out.print("{\"success\":false,\"message\":\"Unknown action parameter.\"}");
        } catch (Exception e) {
            resp.setStatus(500);
            out.print("{\"success\":false,\"message\":\"" + SecurityUtil.jsonEscape(e.getMessage()) + "\"}");
        }
    }

    private boolean isFacultyUser(HttpSession session) {
        if (session == null || session.getAttribute("username") == null) return false;
        Object r = session.getAttribute("role");
        return r != null && "teacher".equalsIgnoreCase(r.toString());
    }

    private boolean verifySessionOwner(Connection con, int sessionId, String username, boolean requireActive) throws Exception {
        String sql = "SELECT faculty_username, status FROM attendance_sessions WHERE id=?";
        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, sessionId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return false;
                if (!username.equalsIgnoreCase(rs.getString("faculty_username"))) return false;
                if (requireActive && !"ACTIVE".equalsIgnoreCase(rs.getString("status"))) return false;
                return true;
            }
        }
    }

    private String buildSessionStateJson(Connection con, int sessionId) throws Exception {
        String dept = "", sem = "", div = "", subj = "", facUser = "", facName = "", sDate = "", status = "";
        int attempts = 0, failures = 0;

        try (PreparedStatement ps = con.prepareStatement("SELECT * FROM attendance_sessions WHERE id=?")) {
            ps.setInt(1, sessionId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return "{}";
                dept = rs.getString("department");
                sem = rs.getString("semester");
                div = rs.getString("division");
                subj = rs.getString("subject");
                facUser = rs.getString("faculty_username");
                facName = rs.getString("faculty_name");
                sDate = String.valueOf(rs.getDate("session_date"));
                status = rs.getString("status");
                attempts = rs.getInt("recognition_attempts");
                failures = rs.getInt("recognition_failures");
            }
        }

        int totalEligible = 0, registeredFaces = 0, present = 0, absent = 0, pending = 0;
        StringBuilder rows = new StringBuilder("[");
        String q = "SELECT s.id, s.roll_no, s.name, s.parent_email, s.parent_phone, " +
                   "(CASE WHEN f.id IS NOT NULL AND f.is_active=1 THEN 1 ELSE 0 END) AS face_reg, " +
                   "COALESCE(r.status, 'PENDING') AS att_status, COALESCE(r.marking_method, 'MANUAL') AS method, " +
                   "r.liveness_verified, r.match_score, r.marked_at, r.remarks " +
                   "FROM students s " +
                   "LEFT JOIN student_face_data f ON s.id=f.student_id " +
                   "LEFT JOIN attendance_records r ON r.session_id=? AND r.student_id=s.id " +
                   "WHERE s.department=? AND s.semester=? AND s.division=? " +
                   "ORDER BY s.roll_no";
        try (PreparedStatement ps = con.prepareStatement(q)) {
            ps.setInt(1, sessionId);
            ps.setString(2, dept);
            ps.setString(3, sem);
            ps.setString(4, div);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    if (totalEligible > 0) rows.append(",");
                    totalEligible++;
                    boolean hasFace = rs.getInt("face_reg") == 1;
                    if (hasFace) registeredFaces++;
                    String st = rs.getString("att_status");
                    if ("P".equalsIgnoreCase(st)) present++;
                    else if ("A".equalsIgnoreCase(st)) absent++;
                    else pending++;

                    Timestamp ts = rs.getTimestamp("marked_at");
                    rows.append("{")
                        .append("\"student_id\":").append(rs.getInt("id")).append(",")
                        .append("\"roll_no\":").append(rs.getInt("roll_no")).append(",")
                        .append("\"name\":\"").append(SecurityUtil.jsonEscape(rs.getString("name"))).append("\",")
                        .append("\"face_registered\":").append(hasFace).append(",")
                        .append("\"status\":\"").append(SecurityUtil.jsonEscape(st)).append("\",")
                        .append("\"marking_method\":\"").append(SecurityUtil.jsonEscape(rs.getString("method"))).append("\",")
                        .append("\"liveness_verified\":").append(rs.getInt("liveness_verified") == 1).append(",")
                        .append("\"match_score\":").append(rs.getObject("match_score") != null ? rs.getDouble("match_score") : 0.0).append(",")
                        .append("\"marked_at\":\"").append(ts != null ? SecurityUtil.jsonEscape(ts.toString()) : "").append("\",")
                        .append("\"remarks\":\"").append(SecurityUtil.jsonEscape(rs.getString("remarks"))).append("\"")
                        .append("}");
                }
            }
        }
        rows.append("]");

        return "{"
            + "\"success\":true,"
            + "\"session_id\":" + sessionId + ","
            + "\"department\":\"" + SecurityUtil.jsonEscape(dept) + "\","
            + "\"semester\":\"" + SecurityUtil.jsonEscape(sem) + "\","
            + "\"division\":\"" + SecurityUtil.jsonEscape(div) + "\","
            + "\"subject\":\"" + SecurityUtil.jsonEscape(subj) + "\","
            + "\"faculty_username\":\"" + SecurityUtil.jsonEscape(facUser) + "\","
            + "\"faculty_name\":\"" + SecurityUtil.jsonEscape(facName) + "\","
            + "\"session_date\":\"" + SecurityUtil.jsonEscape(sDate) + "\","
            + "\"status\":\"" + SecurityUtil.jsonEscape(status) + "\","
            + "\"stats\":{"
                + "\"total_eligible\":" + totalEligible + ","
                + "\"face_registered\":" + registeredFaces + ","
                + "\"present\":" + present + ","
                + "\"pending\":" + pending + ","
                + "\"absent\":" + absent + ","
                + "\"recognition_attempts\":" + attempts + ","
                + "\"recognition_failures\":" + failures
            + "},"
            + "\"students\":" + rows.toString()
            + "}";
    }

    private String trimParam(String v) {
        return v != null ? v.trim() : "";
    }
}
