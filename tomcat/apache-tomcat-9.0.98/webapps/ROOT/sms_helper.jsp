<%@ page import="java.net.URL, java.net.HttpURLConnection, java.net.URLEncoder, java.io.OutputStream, java.io.BufferedReader, java.io.InputStreamReader, java.nio.charset.StandardCharsets, java.util.Base64" %>
<%!
    public static class SmsService {
        public static String normalizePhone(String raw) {
            if (raw == null) return "";
            String digits = raw.replaceAll("[^0-9+]", "");
            if (digits.startsWith("+91") && digits.length() == 13) return digits.substring(3);
            if (digits.startsWith("91") && digits.length() == 12) return digits.substring(2);
            if (digits.startsWith("0") && digits.length() == 11) return digits.substring(1);
            return digits;
        }

        public static String sendSms(String provider, String apiKey, String senderId, String toPhone, String messageText) {
            if (toPhone == null || toPhone.trim().isEmpty() || toPhone.equalsIgnoreCase("Not Registered")) {
                return "No Parent Phone Registered";
            }
            String cleanDigits = toPhone.replaceAll("[^0-9]", "");
            if (cleanDigits.length() < 10) {
                return "Invalid Parent Phone Number";
            }
            if (provider == null || provider.trim().isEmpty() || "none".equalsIgnoreCase(provider.trim())
                    || apiKey == null || apiKey.trim().isEmpty()) {
                return "SMS Gateway Not Configured";
            }

            try {
                if ("msg91".equalsIgnoreCase(provider.trim())) {
                    String num10 = normalizePhone(toPhone);
                    String cleanPhone = num10.length() == 10 ? ("91" + num10) : num10.replace("+", "");
                    String flowTpl = System.getenv("MSG91_TEMPLATE_ID");
                    String sender = (senderId != null && !senderId.isEmpty()) ? senderId.trim() : "SMRTAT";
                    String safeMsg = messageText.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", " ").replace("\r", "");
                    String endpoint = (flowTpl != null && !flowTpl.trim().isEmpty())
                        ? "https://control.msg91.com/api/v5/flow"
                        : "https://api.msg91.com/api/v2/sendsms";
                    String payload = (flowTpl != null && !flowTpl.trim().isEmpty())
                        ? ("{\"template_id\":\"" + flowTpl.trim() + "\",\"short_url\":\"0\",\"recipients\":[{\"mobiles\":\"" + cleanPhone + "\",\"message\":\"" + safeMsg + "\"}]}")
                        : ("{\"sender\":\"" + sender + "\",\"route\":\"4\",\"country\":\"91\",\"sms\":[{\"message\":\"" + safeMsg + "\",\"to\":[\"" + cleanPhone + "\"]}]}");
                    URL url = new URL(endpoint);
                    HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                    conn.setRequestMethod("POST");
                    conn.setRequestProperty("authkey", apiKey.trim());
                    conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8");
                    conn.setConnectTimeout(8000);
                    conn.setReadTimeout(10000);
                    conn.setDoOutput(true);
                    try (OutputStream os = conn.getOutputStream()) { os.write(payload.getBytes(StandardCharsets.UTF_8)); }
                    int code = conn.getResponseCode();
                    BufferedReader br = new BufferedReader(new InputStreamReader(code >= 400 ? conn.getErrorStream() : conn.getInputStream(), StandardCharsets.UTF_8));
                    StringBuilder sb = new StringBuilder();
                    String l;
                    while ((l = br.readLine()) != null) sb.append(l);
                    br.close();
                    if (code >= 200 && code < 300 && !sb.toString().toLowerCase().contains("\"type\":\"error\"")) return "SUCCESS";
                    return "MSG91 HTTP " + code;
                } else if ("fast2sms".equalsIgnoreCase(provider.trim())) {
                    String num10 = normalizePhone(toPhone);
                    URL url = new URL("https://www.fast2sms.com/dev/bulkV2");
                    HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                    conn.setRequestMethod("POST");
                    conn.setRequestProperty("authorization", apiKey.trim());
                    conn.setRequestProperty("Content-Type", "application/json");
                    conn.setConnectTimeout(10000);
                    conn.setReadTimeout(10000);
                    conn.setDoOutput(true);

                    String safeMsg = messageText.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", " ");
                    String payload = "{\"route\":\"q\",\"message\":\"" + safeMsg + "\",\"language\":\"english\",\"flash\":0,\"numbers\":\"" + num10 + "\"}";
                    try (OutputStream os = conn.getOutputStream()) {
                        os.write(payload.getBytes(StandardCharsets.UTF_8));
                    }
                    int code = conn.getResponseCode();
                    BufferedReader br = new BufferedReader(new InputStreamReader(
                        code >= 400 ? conn.getErrorStream() : conn.getInputStream(), StandardCharsets.UTF_8));
                    StringBuilder sb = new StringBuilder();
                    String line;
                    while ((line = br.readLine()) != null) sb.append(line);
                    br.close();
                    if (code >= 200 && code < 300 && sb.toString().contains("\"return\":true")) {
                        return "SUCCESS";
                    }
                    return "SMS Error (" + code + "): " + sb.toString();

                } else if ("twilio".equalsIgnoreCase(provider.trim())) {
                    // apiKey formatted as ACCOUNT_SID:AUTH_TOKEN
                    String[] parts = apiKey.trim().split(":", 2);
                    if (parts.length < 2) return "Twilio Key must be ACCOUNT_SID:AUTH_TOKEN";
                    String sid = parts[0].trim();
                    String token = parts[1].trim();
                    String e164 = toPhone.trim().startsWith("+") ? toPhone.trim().replaceAll("\\s+", "")
                                : ("+91" + normalizePhone(toPhone));
                    URL url = new URL("https://api.twilio.com/2010-04-01/Accounts/" + URLEncoder.encode(sid, "UTF-8") + "/Messages.json");
                    HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                    conn.setRequestMethod("POST");
                    String auth = Base64.getEncoder().encodeToString((sid + ":" + token).getBytes(StandardCharsets.UTF_8));
                    conn.setRequestProperty("Authorization", "Basic " + auth);
                    conn.setRequestProperty("Content-Type", "application/x-www-form-urlencoded");
                    conn.setConnectTimeout(10000);
                    conn.setReadTimeout(10000);
                    conn.setDoOutput(true);

                    String body = "To=" + URLEncoder.encode(e164, "UTF-8")
                                + "&From=" + URLEncoder.encode(senderId.trim(), "UTF-8")
                                + "&Body=" + URLEncoder.encode(messageText, "UTF-8");
                    try (OutputStream os = conn.getOutputStream()) {
                        os.write(body.getBytes(StandardCharsets.UTF_8));
                    }
                    int code = conn.getResponseCode();
                    if (code >= 200 && code < 300) return "SUCCESS";
                    BufferedReader br = new BufferedReader(new InputStreamReader(conn.getErrorStream(), StandardCharsets.UTF_8));
                    StringBuilder sb = new StringBuilder();
                    String line;
                    while ((line = br.readLine()) != null) sb.append(line);
                    br.close();
                    return "Twilio Error (" + code + "): " + sb.toString();

                } else if ("webhook".equalsIgnoreCase(provider.trim())) {
                    // Custom HTTP JSON Webhook URL passed in apiKey
                    URL url = new URL(apiKey.trim());
                    HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                    conn.setRequestMethod("POST");
                    conn.setRequestProperty("Content-Type", "application/json");
                    conn.setConnectTimeout(10000);
                    conn.setReadTimeout(10000);
                    conn.setDoOutput(true);
                    String safeMsg = messageText.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n");
                    String payload = "{\"phone\":\"" + toPhone.trim() + "\",\"message\":\"" + safeMsg + "\"}";
                    try (OutputStream os = conn.getOutputStream()) {
                        os.write(payload.getBytes(StandardCharsets.UTF_8));
                    }
                    int code = conn.getResponseCode();
                    return (code >= 200 && code < 300) ? "SUCCESS" : ("Webhook Error (" + code + ")");
                }
                return "Unsupported SMS Provider";
            } catch (Throwable ex) {
                String msg = ex.getMessage();
                return "SMS Error: " + (msg != null ? msg.replaceAll("\\s+", " ").trim() : ex.getClass().getSimpleName());
            }
        }
    }
%>
