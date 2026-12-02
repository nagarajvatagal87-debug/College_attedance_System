package com.smartattend.util;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.List;

public class AiClient {

    public static class AiResponse {
        public final int httpStatus;
        public final String body;
        public final boolean unreachable;

        public AiResponse(int httpStatus, String body, boolean unreachable) {
            this.httpStatus = httpStatus;
            this.body = body;
            this.unreachable = unreachable;
        }
    }

    private static String resolveApiKey() {
        String k = System.getenv("AI_SERVICE_API_KEY");
        if (k != null && !k.trim().isEmpty()) return k.trim();
        return "smartattend-internal-ai-key-2026";
    }

    public static String resolveServiceUrl(String configuredUrl) {
        String envUrl = System.getenv("AI_SERVICE_URL");
        String picked = (envUrl != null && !envUrl.trim().isEmpty())
            ? envUrl.trim()
            : ((configuredUrl != null && !configuredUrl.trim().isEmpty()) ? configuredUrl.trim() : "http://127.0.0.1:5001");
        if (!picked.startsWith("http://") && !picked.startsWith("https://")) {
            picked = "http://" + picked;
        }
        return picked.replaceAll("/+$", "");
    }

    public static AiResponse getHealth(String baseUrl) {
        String urlStr = resolveServiceUrl(baseUrl) + "/health";
        HttpURLConnection conn = null;
        try {
            URL url = new URL(urlStr);
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("GET");
            conn.setConnectTimeout(2500);
            conn.setReadTimeout(3000);
            int code = conn.getResponseCode();
            String resp = readStream(code >= 400 ? conn.getErrorStream() : conn.getInputStream());
            return new AiResponse(code, resp, false);
        } catch (Exception e) {
            return new AiResponse(503, "{\"status\":\"offline\",\"message\":\"" + SecurityUtil.jsonEscape(e.getMessage()) + "\"}", true);
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    public static AiResponse registerFace(String baseUrl, int studentId, List<String> samples, String otherStudentsJsonArray) {
        StringBuilder payload = new StringBuilder();
        payload.append("{");
        payload.append("\"student_id\":").append(studentId).append(",");
        payload.append("\"samples\":[");
        for (int i = 0; i < samples.size(); i++) {
            if (i > 0) payload.append(",");
            payload.append("\"").append(SecurityUtil.jsonEscape(samples.get(i))).append("\"");
        }
        payload.append("]");
        if (otherStudentsJsonArray != null && !otherStudentsJsonArray.isEmpty()) {
            payload.append(",\"other_students\":").append(otherStudentsJsonArray);
        }
        payload.append("}");
        return postJson(resolveServiceUrl(baseUrl) + "/api/face/register", payload.toString());
    }

    public static AiResponse recognizeFace(String baseUrl, String primaryImage, List<String> burstFrames,
                                           String candidatesJsonArray, double threshold) {
        StringBuilder payload = new StringBuilder();
        payload.append("{");
        payload.append("\"image\":\"").append(SecurityUtil.jsonEscape(primaryImage)).append("\",");
        payload.append("\"threshold\":").append(threshold).append(",");
        payload.append("\"burst_frames\":[");
        if (burstFrames != null) {
            for (int i = 0; i < burstFrames.size(); i++) {
                if (i > 0) payload.append(",");
                payload.append("\"").append(SecurityUtil.jsonEscape(burstFrames.get(i))).append("\"");
            }
        }
        payload.append("],");
        payload.append("\"candidates\":").append(candidatesJsonArray != null ? candidatesJsonArray : "[]");
        payload.append("}");
        return postJson(resolveServiceUrl(baseUrl) + "/api/face/recognize", payload.toString());
    }

    private static AiResponse postJson(String urlStr, String jsonBody) {
        HttpURLConnection conn = null;
        try {
            URL url = new URL(urlStr);
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setDoOutput(true);
            conn.setConnectTimeout(4000);
            conn.setReadTimeout(18000);
            conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8");
            conn.setRequestProperty("X-AI-API-Key", resolveApiKey());

            try (OutputStream os = conn.getOutputStream()) {
                os.write(jsonBody.getBytes(StandardCharsets.UTF_8));
            }

            int code = conn.getResponseCode();
            String resp = readStream(code >= 400 ? conn.getErrorStream() : conn.getInputStream());
            return new AiResponse(code, resp, false);
        } catch (Exception e) {
            return new AiResponse(503,
                "{\"success\":false,\"matched\":false,\"error_code\":\"AI_SERVICE_UNAVAILABLE\",\"message\":\"Python AI Service unavailable: " + SecurityUtil.jsonEscape(e.getMessage()) + "\"}",
                true);
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static String readStream(InputStream is) {
        if (is == null) return "{}";
        StringBuilder sb = new StringBuilder();
        try (BufferedReader br = new BufferedReader(new InputStreamReader(is, StandardCharsets.UTF_8))) {
            String line;
            while ((line = br.readLine()) != null) {
                sb.append(line);
            }
        } catch (Exception ignored) {
        }
        return sb.toString();
    }
}
