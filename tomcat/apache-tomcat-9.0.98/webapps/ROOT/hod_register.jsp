<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ include file="db.jsp" %>
<%
String errorMsg = "";
String institutionName = "College Attendance ERP";
try {
    if (con != null) {
        Statement st = con.createStatement();
        ResultSet rs = st.executeQuery("SELECT setting_value FROM college_settings WHERE setting_key='institution_name'");
        if (rs.next() && rs.getString("setting_value") != null) institutionName = rs.getString("setting_value");
        rs.close();
        st.close();
    }
} catch (Exception e) {}

if ("POST".equalsIgnoreCase(request.getMethod())) {
    request.setCharacterEncoding("UTF-8");
    String deptCode = request.getParameter("dept_code") != null ? request.getParameter("dept_code").trim().toUpperCase() : "";
    String deptName = request.getParameter("dept_name") != null ? request.getParameter("dept_name").trim() : "";
    String hodName = request.getParameter("hod_name") != null ? request.getParameter("hod_name").trim() : "";
    String hodEmail = request.getParameter("hod_email") != null ? request.getParameter("hod_email").trim() : "";
    String hodUser = request.getParameter("username") != null ? request.getParameter("username").trim().toLowerCase() : "";
    String hodPass = request.getParameter("password") != null ? request.getParameter("password").trim() : "";

    if (deptCode.isEmpty() || deptName.isEmpty() || hodName.isEmpty() || hodUser.isEmpty() || hodPass.isEmpty()) {
        errorMsg = "Please fill in all required Department and HOD Account fields.";
    } else if (con == null) {
        errorMsg = "Database connection unavailable.";
    } else {
        try {
            // Check duplicate department code or name
            PreparedStatement psChkD = con.prepareStatement("SELECT id FROM departments WHERE UPPER(dept_code)=? OR LOWER(dept_name)=LOWER(?)");
            psChkD.setString(1, deptCode);
            psChkD.setString(2, deptName);
            ResultSet rsChkD = psChkD.executeQuery();
            boolean deptExists = rsChkD.next();
            rsChkD.close();
            psChkD.close();

            // Check duplicate username
            PreparedStatement psChkU = con.prepareStatement("SELECT id FROM users WHERE LOWER(username)=LOWER(?)");
            psChkU.setString(1, hodUser);
            ResultSet rsChkU = psChkU.executeQuery();
            boolean userExists = rsChkU.next();
            rsChkU.close();
            psChkU.close();

            if (deptExists) {
                errorMsg = "Department '" + deptName + " (" + deptCode + ")' is already registered. Please choose a different department or contact Admin.";
            } else if (userExists) {
                errorMsg = "Username '" + hodUser + "' is already taken. Please choose a unique HOD username.";
            } else {
                PreparedStatement psInsD = con.prepareStatement("INSERT INTO departments (dept_code, dept_name, hod_name) VALUES (?, ?, ?)");
                psInsD.setString(1, deptCode);
                psInsD.setString(2, deptName);
                psInsD.setString(3, hodName);
                psInsD.executeUpdate();
                psInsD.close();

                PreparedStatement psInsU = con.prepareStatement(
                    "INSERT INTO users (username, password, role, full_name, department, email, is_super_admin) VALUES (?, ?, 'principal', ?, ?, ?, 0)",
                    Statement.RETURN_GENERATED_KEYS);
                psInsU.setString(1, hodUser);
                psInsU.setString(2, hodPass);
                psInsU.setString(3, hodName);
                psInsU.setString(4, deptName);
                psInsU.setString(5, hodEmail.isEmpty() ? null : hodEmail);
                psInsU.executeUpdate();

                ResultSet rsKey = psInsU.getGeneratedKeys();
                int newUserId = rsKey.next() ? rsKey.getInt(1) : 0;
                rsKey.close();
                psInsU.close();

                // Log new HOD straight into their Department Control Panel
                session.setAttribute("username", hodUser);
                session.setAttribute("userid", newUserId);
                session.setAttribute("role", "principal");
                session.setAttribute("full_name", hodName);
                session.setAttribute("department", deptName);
                session.setAttribute("is_super_admin", false);

                response.sendRedirect("principal_panel.jsp?welcome=1");
                return;
            }
        } catch (Exception ex) {
            errorMsg = "Registration error: " + ex.getMessage();
        }
    }
}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Create Department & HOD Account</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        body {
            background-color: #f1f5f9;
            background-image:
                radial-gradient(at 10% 10%, #ede9fe 0px, transparent 45%),
                radial-gradient(at 90% 15%, #dbeafe 0px, transparent 45%),
                radial-gradient(at 85% 85%, #dcfce7 0px, transparent 40%);
            background-attachment: fixed;
            min-height: 100vh;
            display: flex;
            flex-direction: column;
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
            color: #0f172a;
        }
        .reg-container {
            max-width: 620px;
            width: 94%;
            margin: 2rem auto;
        }
        .reg-card {
            background: #ffffff;
            border: 1px solid #cbd5e1;
            border-radius: 20px;
            box-shadow: 0 18px 36px -12px rgba(15, 23, 42, 0.12);
            overflow: hidden;
        }
        .reg-header {
            background: linear-gradient(135deg, #6d28d9 0%, #4f46e5 100%);
            padding: 1.75rem 2rem;
            color: #ffffff;
        }
        .reg-header h1 {
            font-size: 1.45rem;
            font-weight: 800;
            margin: 0.4rem 0 0.25rem;
        }
        .reg-header p {
            font-size: 0.86rem;
            opacity: 0.9;
            margin: 0;
        }
        .reg-body {
            padding: 1.75rem 2rem;
        }
    </style>
</head>
<body>

    <div style="background:rgba(255,255,255,0.9); border-bottom:1px solid #cbd5e1; padding:0.7rem 2rem; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.75rem;">
        <a href="login.jsp" style="display:flex; align-items:center; gap:0.65rem; text-decoration:none; color:#0f172a; font-weight:800;">
            <i class="fa-solid fa-building-columns" style="color:#6d28d9;"></i>
            <span><%= institutionName %></span>
        </a>
        <a href="login.jsp" class="btn btn-outline btn-sm">
            <i class="fa-solid fa-arrow-left"></i> Back to Sign In
        </a>
    </div>

    <div class="reg-container">
        <div class="reg-card">
            <div class="reg-header">
                <span style="display:inline-flex; align-items:center; gap:0.4rem; background:rgba(255,255,255,0.2); padding:0.25rem 0.7rem; border-radius:9999px; font-size:0.72rem; font-weight:800; text-transform:uppercase; letter-spacing:0.04em;">
                    <i class="fa-solid fa-sitemap"></i> New Department Setup
                </span>
                <h1>Create Department &amp; HOD Account</h1>
                <p>Register your academic department and instantly manage faculty, courses, students, and attendance.</p>
            </div>

            <div class="reg-body">
                <% if (!errorMsg.isEmpty()) { %>
                    <div style="background:#fff1f2; border:1.5px solid #fecdd3; color:#be123c; padding:0.8rem 1rem; border-radius:10px; margin-bottom:1.25rem; font-size:0.86rem; font-weight:700; display:flex; align-items:center; gap:0.55rem;">
                        <i class="fa-solid fa-circle-exclamation"></i>
                        <span><%= errorMsg %></span>
                    </div>
                <% } %>

                <form method="post">
                    <div style="background:#faf5ff; border:1px solid #e9d5ff; border-radius:12px; padding:1rem 1.15rem; margin-bottom:1.15rem;">
                        <div style="font-size:0.78rem; font-weight:800; color:#6b21a8; text-transform:uppercase; margin-bottom:0.7rem;">
                            <i class="fa-solid fa-building-columns"></i> 1. Department Details
                        </div>
                        <div style="display:grid; grid-template-columns: 1fr 2fr; gap:0.75rem;">
                            <div class="form-group" style="margin-bottom:0;">
                                <label>Dept Code *</label>
                                <input type="text" name="dept_code" class="form-control" placeholder="e.g. CSE" required maxlength="20">
                            </div>
                            <div class="form-group" style="margin-bottom:0;">
                                <label>Department Full Name *</label>
                                <input type="text" name="dept_name" class="form-control" placeholder="e.g. Computer Science &amp; Engineering" required>
                            </div>
                        </div>
                    </div>

                    <div style="background:#f8fafc; border:1px solid #cbd5e1; border-radius:12px; padding:1rem 1.15rem; margin-bottom:1.25rem;">
                        <div style="font-size:0.78rem; font-weight:800; color:#1e293b; text-transform:uppercase; margin-bottom:0.7rem;">
                            <i class="fa-solid fa-user-shield"></i> 2. HOD Account Credentials
                        </div>
                        <div style="display:grid; grid-template-columns: 1fr 1fr; gap:0.75rem;">
                            <div class="form-group">
                                <label>HOD Full Name *</label>
                                <input type="text" name="hod_name" class="form-control" placeholder="e.g. Dr. Kavitha Rao" required>
                            </div>
                            <div class="form-group">
                                <label>HOD Official Email</label>
                                <input type="email" name="hod_email" class="form-control" placeholder="hod.cse@college.edu">
                            </div>
                        </div>
                        <div style="display:grid; grid-template-columns: 1fr 1fr; gap:0.75rem;">
                            <div class="form-group" style="margin-bottom:0;">
                                <label>HOD Username *</label>
                                <input type="text" name="username" class="form-control" placeholder="e.g. cse_hod" required>
                            </div>
                            <div class="form-group" style="margin-bottom:0;">
                                <label>Password *</label>
                                <input type="password" name="password" class="form-control" placeholder="Create password" required>
                            </div>
                        </div>
                    </div>

                    <button type="submit" class="btn btn-primary" style="width:100%; padding:0.9rem; font-size:0.98rem; background:linear-gradient(135deg,#6d28d9 0%,#4f46e5 100%); border:none;">
                        <i class="fa-solid fa-rocket"></i> Create Department &amp; Launch HOD Portal
                    </button>
                </form>

                <div style="text-align:center; margin-top:1.15rem; font-size:0.84rem; color:#475569;">
                    Already created your department? <a href="login.jsp" style="color:#4f46e5; font-weight:700; text-decoration:none;">Sign In Here →</a>
                </div>
            </div>
        </div>
    </div>

</body>
</html>
