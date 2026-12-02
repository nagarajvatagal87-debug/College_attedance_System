<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.List, java.util.ArrayList, java.util.Map, java.util.HashMap" %>
<%@ include file="db.jsp" %>
<%
String message = "";

// 1. Authenticate strictly from the database (ZERO hardcoding)
if (request.getParameter("login") != null) {
    String username = request.getParameter("username") != null ? request.getParameter("username").trim() : "";
    String password = request.getParameter("password") != null ? request.getParameter("password").trim() : "";

    try {
        if (con == null) {
            message = "Database service unavailable. Please check database connection.";
        } else {
            String sql = "SELECT id, username, role, full_name, department, is_super_admin, COALESCE(is_active, 1) AS is_active FROM users WHERE username=? AND password=?";
            try (PreparedStatement ps = con.prepareStatement(sql)) {
                ps.setString(1, username);
                ps.setString(2, password);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        if (rs.getInt("is_active") == 0) {
                            message = "Account is deactivated by your HOD/Administrator. Contact your department office.";
                        } else {
                        String role = rs.getString("role");
                        int userId = rs.getInt("id");
                        String fullName = rs.getString("full_name");
                        String dept = rs.getString("department");
                        boolean isSuperAdmin = rs.getInt("is_super_admin") == 1;

                        session.setAttribute("username", username);
                        session.setAttribute("userid", userId);
                        session.setAttribute("role", role);
                        session.setAttribute("full_name", fullName != null ? fullName : username);
                        session.setAttribute("department", dept != null ? dept : "Master of Computer Applications");
                        session.setAttribute("is_super_admin", isSuperAdmin);

                        if ("principal".equalsIgnoreCase(role)) {
                            response.sendRedirect("principal_panel.jsp");
                        } else if ("student".equalsIgnoreCase(role)) {
                            response.sendRedirect("student_home.jsp");
                        } else {
                            response.sendRedirect("teacher_home.jsp");
                        }
                        return;
                        }
                    } else {
                        message = "Invalid username or password. Please verify credentials.";
                    }
                }
            }
        }
    } catch (Exception e) {
        message = "Login error: " + e.getMessage();
    }
}

// 2. Dynamically load institution details, departments, subjects, and faculty from the database
String institutionName = "SmartAttend College ERP";
String deptName = "Master of Computer Applications";
String deptCode = "MCA";
String adminName = "Dr. Manjula Sanjay Koti";
int countSubjects = 0;
int countFaculty = 0;
int countStudents = 0;
int countDepartments = 0;

List<String> subjectList = new ArrayList<>();
List<String> deptBadgeList = new ArrayList<>();

try {
    if (con != null) {
        Statement st = con.createStatement();
        ResultSet rsSet = st.executeQuery("SELECT setting_key, setting_value FROM college_settings");
        while (rsSet.next()) {
            String k = rsSet.getString("setting_key");
            String v = rsSet.getString("setting_value");
            if (v == null) continue;
            if ("institution_name".equals(k)) institutionName = v;
            if ("department_name".equals(k)) deptName = v;
            if ("department_code".equals(k)) deptCode = v;
            if ("admin_name".equals(k)) adminName = v;
        }
        rsSet.close();

        ResultSet rsDep = st.executeQuery("SELECT dept_code, dept_name FROM departments ORDER BY dept_name");
        while (rsDep.next()) {
            deptBadgeList.add(rsDep.getString("dept_name") + " (" + rsDep.getString("dept_code") + ")");
        }
        rsDep.close();
        countDepartments = deptBadgeList.size();

        ResultSet rsSub = st.executeQuery("SELECT subject_name FROM subjects ORDER BY subject_name");
        while (rsSub.next()) {
            subjectList.add(rsSub.getString("subject_name"));
        }
        rsSub.close();
        countSubjects = subjectList.size();

        ResultSet rsFacCount = st.executeQuery("SELECT COUNT(*) FROM users WHERE role='teacher'");
        if (rsFacCount.next()) countFaculty = rsFacCount.getInt(1);
        rsFacCount.close();

        ResultSet rsStuCount = st.executeQuery("SELECT COUNT(*) FROM students");
        if (rsStuCount.next()) countStudents = rsStuCount.getInt(1);
        rsStuCount.close();
        st.close();
    }
} catch (Exception e) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - <%= deptName %> Portal</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        body {
            background-color: #f1f5f9;
            background-image: 
                radial-gradient(at 10% 10%, #dbeafe 0px, transparent 45%),
                radial-gradient(at 90% 15%, #ede9fe 0px, transparent 45%),
                radial-gradient(at 85% 85%, #fef3c7 0px, transparent 40%),
                radial-gradient(at 15% 90%, #dcfce7 0px, transparent 45%);
            background-attachment: fixed;
            min-height: 100vh;
            display: flex;
            flex-direction: column;
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
            color: #0f172a;
        }

        .top-inst-bar {
            width: 100%;
            background: rgba(255, 255, 255, 0.9);
            backdrop-filter: blur(8px);
            -webkit-backdrop-filter: blur(8px);
            border-bottom: 1px solid #cbd5e1;
            padding: 0.7rem 2rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
            flex-wrap: wrap;
            gap: 0.75rem;
            font-size: 0.82rem;
            color: #475569;
        }

        .top-inst-left {
            display: flex;
            align-items: center;
            gap: 0.75rem;
            font-weight: 700;
        }

        .top-inst-badge {
            background: #eff6ff;
            color: #1d4ed8;
            border: 1px solid #bfdbfe;
            padding: 0.2rem 0.65rem;
            border-radius: 9999px;
            font-size: 0.72rem;
            text-transform: uppercase;
            letter-spacing: 0.05em;
            white-space: nowrap;
        }

        .top-inst-right {
            display: flex;
            align-items: center;
            gap: 1.25rem;
            font-weight: 600;
        }

        .top-inst-right > span {
            display: inline-flex;
            align-items: center;
            gap: 0.45rem;
        }

        .status-dot {
            width: 8px;
            height: 8px;
            background: #10b981;
            border-radius: 50%;
            display: inline-block;
            box-shadow: 0 0 0 3px rgba(16, 185, 129, 0.2);
            flex-shrink: 0;
        }

        .portal-container {
            max-width: 1220px;
            width: 94%;
            margin: auto;
            padding: 2.25rem 0 3rem;
            display: grid;
            grid-template-columns: 1.18fr 0.92fr;
            gap: 2.75rem;
            align-items: center;
        }

        @media (max-width: 960px) {
            .portal-container {
                grid-template-columns: 1fr;
                gap: 2rem;
                padding-top: 1.5rem;
            }
            .top-inst-bar {
                flex-direction: column;
                gap: 0.4rem;
                text-align: center;
            }
        }

        .showcase-brand {
            display: flex;
            align-items: center;
            gap: 1rem;
            margin-bottom: 0.75rem;
        }

        .brand-icon-box {
            width: 58px;
            height: 58px;
            background: linear-gradient(135deg, #1e40af 0%, #3b82f6 100%);
            border-radius: 16px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1.7rem;
            color: #ffffff;
            box-shadow: 0 10px 20px -5px rgba(37, 99, 235, 0.35);
            border: 2px solid #ffffff;
        }

        .showcase-title-block h1 {
            font-size: 2.1rem;
            font-weight: 800;
            color: #0f172a;
            letter-spacing: -0.03em;
            line-height: 1.15;
            margin: 0;
        }

        .showcase-title-block h1 span {
            background: linear-gradient(135deg, #2563eb 0%, #4f46e5 100%);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
        }

        .dept-banner-chip {
            display: inline-flex;
            align-items: center;
            gap: 0.45rem;
            background: #ede9fe;
            color: #5b21b6;
            border: 1px solid #ddd6fe;
            padding: 0.35rem 0.85rem;
            border-radius: 9999px;
            font-size: 0.8rem;
            font-weight: 800;
            margin-top: 0.4rem;
        }

        .showcase-subtitle {
            font-size: 0.94rem;
            color: #475569;
            line-height: 1.6;
            margin: 0.85rem 0 1.25rem;
            font-weight: 500;
        }

        /* Subjects pill cloud */
        .subjects-cloud {
            display: flex;
            flex-wrap: wrap;
            gap: 0.5rem;
            margin-bottom: 1.35rem;
        }

        .sub-pill {
            background: #ffffff;
            border: 1.5px solid #cbd5e1;
            padding: 0.35rem 0.75rem;
            border-radius: 8px;
            font-size: 0.78rem;
            font-weight: 700;
            color: #1e293b;
            display: inline-flex;
            align-items: center;
            gap: 0.35rem;
            box-shadow: 0 1px 2px rgba(0, 0, 0, 0.04);
        }

        .sub-pill i {
            color: #2563eb;
            font-size: 0.75rem;
        }

        /* 4 Structured Light Feature Cards */
        .features-grid {
            display: grid;
            grid-template-columns: 1fr 1fr;
            gap: 0.9rem;
            margin-bottom: 1.35rem;
        }

        @media (max-width: 600px) {
            .features-grid {
                grid-template-columns: 1fr;
            }
        }

        .feature-card {
            padding: 1rem 1.1rem;
            border-radius: 14px;
            display: flex;
            flex-direction: column;
            gap: 0.4rem;
            transition: all 0.2s ease;
        }

        .feature-card:hover {
            transform: translateY(-2px);
            box-shadow: 0 8px 16px -4px rgba(0, 0, 0, 0.08);
        }

        .feature-card.f-blue { background: #f0f7ff; border: 1.5px solid #bfdbfe; }
        .feature-card.f-purple { background: #faf5ff; border: 1.5px solid #e9d5ff; }
        .feature-card.f-green { background: #f0fdf4; border: 1.5px solid #bbf7d0; }
        .feature-card.f-amber { background: #fffdf5; border: 1.5px solid #fde68a; }

        .feature-card-header {
            display: flex;
            align-items: center;
            gap: 0.6rem;
        }

        .feature-icon {
            width: 32px;
            height: 32px;
            border-radius: 8px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 0.9rem;
            flex-shrink: 0;
            background: #ffffff;
        }

        .f-blue .feature-icon { color: #2563eb; border: 1px solid #bfdbfe; }
        .f-purple .feature-icon { color: #7c3aed; border: 1px solid #ddd6fe; }
        .f-green .feature-icon { color: #059669; border: 1px solid #a7f3d0; }
        .f-amber .feature-icon { color: #d97706; border: 1px solid #fde68a; }

        .feature-card h3 {
            font-size: 0.88rem;
            font-weight: 800;
            color: #0f172a;
            margin: 0;
        }

        .feature-card p {
            font-size: 0.78rem;
            color: #475569;
            line-height: 1.45;
            margin: 0;
        }

        .stats-ribbon {
            background: #ffffff;
            border: 1.5px solid #cbd5e1;
            border-radius: 14px;
            padding: 0.85rem 1.25rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
            flex-wrap: wrap;
            gap: 0.75rem;
            box-shadow: 0 2px 4px rgba(0, 0, 0, 0.03);
        }

        .stat-item {
            display: flex;
            align-items: center;
            gap: 0.65rem;
        }

        .stat-item-icon {
            width: 32px;
            height: 32px;
            border-radius: 8px;
            background: #eff6ff;
            color: #2563eb;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 0.85rem;
            border: 1px solid #bfdbfe;
        }

        .stat-item-text strong {
            display: block;
            font-size: 0.95rem;
            font-weight: 800;
            color: #0f172a;
            line-height: 1.1;
        }

        .stat-item-text span {
            font-size: 0.72rem;
            color: #64748b;
            font-weight: 600;
            text-transform: uppercase;
        }

        /* Right Column Login Card */
        .login-card {
            background: #ffffff;
            border: 1.5px solid #cbd5e1;
            border-radius: 22px;
            box-shadow: 
                0 20px 40px -15px rgba(30, 58, 138, 0.08),
                0 0 0 1px rgba(226, 232, 240, 0.9);
            overflow: hidden;
            animation: fadeInCard 0.3s ease-out;
        }

        @keyframes fadeInCard {
            from { opacity: 0; transform: translateY(12px); }
            to { opacity: 1; transform: translateY(0); }
        }

        .login-card-top {
            background: #f0f7ff;
            border-bottom: 1.5px solid #bfdbfe;
            padding: 1.4rem 1.75rem 1.2rem;
            text-align: center;
        }

        .login-card-badge {
            display: inline-flex;
            align-items: center;
            gap: 0.4rem;
            background: #ffffff;
            border: 1px solid #bfdbfe;
            color: #1e40af;
            font-size: 0.74rem;
            font-weight: 800;
            text-transform: uppercase;
            letter-spacing: 0.05em;
            padding: 0.25rem 0.75rem;
            border-radius: 9999px;
            margin-bottom: 0.55rem;
        }

        .login-card-top h2 {
            font-size: 1.45rem;
            font-weight: 800;
            color: #0f172a;
            margin: 0;
            letter-spacing: -0.02em;
        }

        .login-card-top p {
            font-size: 0.82rem;
            color: #64748b;
            margin-top: 0.25rem;
            font-weight: 600;
        }

        .login-card-body {
            padding: 1.5rem 1.75rem 1.75rem;
        }

        .role-tabs {
            display: flex;
            background: #f1f5f9;
            border: 1.5px solid #cbd5e1;
            padding: 4px;
            border-radius: 12px;
            margin-bottom: 1.35rem;
            gap: 4px;
        }

        .role-tab-btn {
            flex: 1;
            padding: 0.6rem 0.5rem;
            text-align: center;
            border: none;
            background: transparent;
            font-size: 0.84rem;
            font-weight: 700;
            color: #64748b;
            border-radius: 9px;
            cursor: pointer;
            transition: all 0.18s ease;
            text-decoration: none;
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 0.45rem;
        }

        .role-tab-btn.active {
            background: #ffffff;
            color: #2563eb;
            box-shadow: 0 2px 6px rgba(0, 0, 0, 0.06);
            border: 1px solid #bfdbfe;
        }

        .input-floating-group {
            position: relative;
            margin-bottom: 1.15rem;
        }

        .input-floating-group i.field-icon {
            position: absolute;
            left: 1.1rem;
            top: 50%;
            transform: translateY(-50%);
            color: #64748b;
            font-size: 1rem;
        }

        .input-floating-group input {
            width: 100%;
            padding: 0.85rem 2.85rem 0.85rem 2.85rem;
            background: #f8fafc;
            border: 1.5px solid #cbd5e1;
            border-radius: 12px;
            font-size: 0.95rem;
            color: #0f172a;
            font-family: inherit;
            outline: none;
            transition: all 0.18s ease;
            box-sizing: border-box;
        }

        .input-floating-group input:focus {
            background: #ffffff;
            border-color: #2563eb;
            box-shadow: 0 0 0 3px rgba(37, 99, 235, 0.15);
        }

        .pwd-eye-btn {
            position: absolute;
            right: 1.1rem;
            top: 50%;
            transform: translateY(-50%);
            background: transparent;
            border: none;
            color: #64748b;
            cursor: pointer;
            font-size: 0.95rem;
        }

        .btn-portal-submit {
            width: 100%;
            padding: 0.9rem;
            background: linear-gradient(135deg, #2563eb 0%, #1d4ed8 100%);
            color: #ffffff;
            border: none;
            border-radius: 12px;
            font-size: 1rem;
            font-weight: 800;
            letter-spacing: -0.01em;
            cursor: pointer;
            box-shadow: 0 8px 18px -4px rgba(37, 99, 235, 0.4);
            transition: all 0.2s ease;
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 0.55rem;
            margin-top: 0.5rem;
        }

        .btn-portal-submit:hover {
            background: linear-gradient(135deg, #1d4ed8 0%, #1e40af 100%);
            transform: translateY(-2px);
            box-shadow: 0 12px 22px -4px rgba(37, 99, 235, 0.5);
        }

        .student-portal-banner {
            margin-top: 1.25rem;
            padding: 0.85rem 1rem;
            background: #f0fdf4;
            border: 1.5px solid #a7f3d0;
            border-radius: 12px;
            display: flex;
            align-items: center;
            justify-content: space-between;
            text-decoration: none;
            color: #065f46;
            transition: all 0.2s ease;
        }

        .student-portal-banner:hover {
            background: #dcfce7;
            border-color: #34d399;
            transform: translateY(-1px);
        }

        .login-alert {
            background: #fff1f2;
            border: 1.5px solid #fecdd3;
            color: #be123c;
            padding: 0.75rem 1rem;
            border-radius: 12px;
            margin-bottom: 1.25rem;
            font-size: 0.85rem;
            font-weight: 700;
            display: flex;
            align-items: center;
            gap: 0.55rem;
        }

        .inst-footer {
            margin-top: auto;
            background: #ffffff;
            border-top: 1px solid #cbd5e1;
            padding: 1rem 2rem;
            text-align: center;
            font-size: 0.78rem;
            color: #64748b;
        }
    </style>
</head>
<body>

    <!-- Top Institutional Information Bar -->
    <div class="top-inst-bar">
        <div class="top-inst-left">
            <i class="fa-solid fa-building-columns" style="color:#2563eb;"></i>
            <span>SmartAttend &bull; <%= institutionName %></span>
            <span class="top-inst-badge"><%= countDepartments > 1 ? (countDepartments + " Departments") : "Faculty & HOD Portal" %></span>
        </div>
        <div class="top-inst-right">
            <span><i class="fa-regular fa-calendar-check" style="color:#2563eb;"></i> Session: 2026–2027</span>
            <span><span class="status-dot"></span> System Live</span>
        </div>
    </div>

    <!-- Main Showcase & Authentication Container -->
    <div class="portal-container">
        
        <!-- Left Column: Department Overview & Dynamic Subjects -->
        <div class="showcase-column">
            
            <div class="showcase-brand">
                <div class="brand-icon-box">
                    <i class="fa-solid fa-graduation-cap"></i>
                </div>
                <div class="showcase-title-block">
                    <h1>Smart<span>Attend</span></h1>
                    <div class="dept-banner-chip">
                        <i class="fa-solid fa-chalkboard"></i> <%= countDepartments > 1 ? institutionName : (deptName + " (" + deptCode + ")") %>
                    </div>
                </div>
            </div>

            <p class="showcase-subtitle">
                Official college attendance &amp; academic management ERP for <strong><%= institutionName %></strong>. Empowering course faculty with subject-isolated roll call, multi-department management, automated parent/faculty email alerts, and analytics under <strong><%= adminName %></strong>.
            </p>

            <!-- Dynamic Courses Cloud -->
            <div style="margin-bottom:0.45rem; font-size:0.76rem; font-weight:800; color:#64748b; text-transform:uppercase; letter-spacing:0.05em;">
                <i class="fa-solid fa-book-open" style="color:#2563eb;"></i> Active Curriculum Courses (<%= countSubjects %>):
            </div>
            <div class="subjects-cloud">
                <% for (String sub : subjectList) { %>
                    <span class="sub-pill"><i class="fa-solid fa-circle-check"></i> <%= sub %></span>
                <% } %>
            </div>

            <!-- 4 Structured Light Feature Cards -->
            <div class="features-grid">
                
                <div class="feature-card f-blue">
                    <div class="feature-card-header">
                        <div class="feature-icon"><i class="fa-solid fa-list-check"></i></div>
                        <h3>1-Click Rapid Roll Call</h3>
                    </div>
                    <p>Subject-locked attendance for every faculty, quick P/A status toggles, and automatic absentee alerts.</p>
                </div>

                <div class="feature-card f-purple">
                    <div class="feature-card-header">
                        <div class="feature-icon"><i class="fa-solid fa-chart-line"></i></div>
                        <h3>Department Analytics</h3>
                    </div>
                    <p>Executive reporting for <strong><%= adminName %></strong>, faculty attendance, and multi-dept trends.</p>
                </div>

                <div class="feature-card f-green">
                    <div class="feature-card-header">
                        <div class="feature-icon"><i class="fa-solid fa-shield-halved"></i></div>
                        <h3>75% University Gauge</h3>
                    </div>
                    <p>Automated criteria tracking ensuring students satisfy mandatory exam hall ticket thresholds.</p>
                </div>

                <div class="feature-card f-amber">
                    <div class="feature-card-header">
                        <div class="feature-icon"><i class="fa-solid fa-users-gear"></i></div>
                        <h3>Multi-Dept Roster</h3>
                    </div>
                    <p>Enroll, manage, and filter student lists across departments and divisions with live attendance ledgers.</p>
                </div>

            </div>

            <!-- Live Department Statistics Ribbon -->
            <div class="stats-ribbon">
                <div class="stat-item">
                    <div class="stat-item-icon"><i class="fa-solid fa-book-bookmark"></i></div>
                    <div class="stat-item-text">
                        <strong><%= countSubjects %> Courses</strong>
                        <span>Active Syllabus</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#faf5ff; color:#7c3aed; border-color:#ddd6fe;"><i class="fa-solid fa-chalkboard-user"></i></div>
                    <div class="stat-item-text">
                        <strong><%= countFaculty %> Faculty</strong>
                        <span>Active Staff</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#f0fdf4; color:#059669; border-color:#a7f3d0;"><i class="fa-solid fa-user-graduate"></i></div>
                    <div class="stat-item-text">
                        <strong><%= countStudents %> Students</strong>
                        <span>Class Roster</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#fffdf5; color:#d97706; border-color:#fde68a;"><i class="fa-solid fa-circle-check"></i></div>
                    <div class="stat-item-text">
                        <strong>DB Live</strong>
                        <span>MySQL 8.0</span>
                    </div>
                </div>
            </div>

        </div>

        <!-- Right Column: Interactive Sign In Card with Dynamic Database Demos -->
        <div class="login-column">
            
            <div class="login-card">
                
                <div class="login-card-top">
                    <div class="login-card-badge">
                        <i class="fa-solid fa-shield-check"></i> Staff & Administration Access
                    </div>
                    <h2>College Portal Sign In</h2>
                    <p>Authorized access for Faculty &amp; Administration</p>
                </div>

                <div class="login-card-body">

                    <!-- Role Navigation Tabs -->
                    <div class="role-tabs">
                        <a href="login.jsp" class="role-tab-btn active">
                            <i class="fa-solid fa-chalkboard-user"></i> Faculty & Dean
                        </a>
                        <a href="student_login.jsp" class="role-tab-btn">
                            <i class="fa-solid fa-user-graduate"></i> Student Portal
                        </a>
                    </div>

                    <!-- Error Alert -->
                    <% if (!message.isEmpty()) { %>
                        <div class="login-alert">
                            <i class="fa-solid fa-circle-exclamation"></i>
                            <span><%= message %></span>
                        </div>
                    <% } %>

                    <!-- Main Login Form -->
                    <form method="post">
                        <div class="input-floating-group">
                            <input type="text" name="username" id="username" placeholder="Username (e.g. manjula, priya, ushashree)" required autocomplete="username">
                            <i class="fa-solid fa-user field-icon"></i>
                        </div>

                        <div class="input-floating-group">
                            <input type="password" name="password" id="password" placeholder="Password" required autocomplete="current-password">
                            <i class="fa-solid fa-lock field-icon"></i>
                            <button type="button" class="pwd-eye-btn" onclick="togglePasswordVisibility()" title="Show/Hide Password">
                                <i class="fa-regular fa-eye" id="pwdToggleIcon"></i>
                            </button>
                        </div>

                        <button type="submit" name="login" value="1" class="btn-portal-submit">
                            <i class="fa-solid fa-arrow-right-to-bracket"></i> Sign In to Portal
                        </button>
                    </form>

                    <!-- New Department HOD Self-Registration Banner -->
                    <a href="hod_register.jsp" style="margin-top:0.85rem; display:flex; align-items:center; justify-content:space-between; background:#faf5ff; border:1.5px solid #ddd6fe; border-radius:14px; padding:0.85rem 1.05rem; text-decoration:none; color:#5b21b6; transition:all 0.2s ease;">
                        <div style="display:flex; align-items:center; gap:0.65rem;">
                            <i class="fa-solid fa-building-circle-plus" style="font-size:1.15rem; color:#7c3aed;"></i>
                            <div>
                                <strong style="display:block; font-size:0.84rem;">New Department HOD?</strong>
                                <span style="font-size:0.74rem; color:#6d28d9;">Create your department &amp; HOD account instantly</span>
                            </div>
                        </div>
                        <i class="fa-solid fa-arrow-right" style="color:#7c3aed;"></i>
                    </a>

                    <!-- Student Portal Link Banner -->
                    <a href="student_login.jsp" class="student-portal-banner">
                        <div style="display:flex; align-items:center; gap:0.65rem;">
                            <i class="fa-solid fa-graduation-cap" style="font-size:1.2rem; color:#059669;"></i>
                            <div>
                                <strong style="display:block; font-size:0.84rem;">Student Self-Service Portal</strong>
                                <span style="font-size:0.74rem; color:#047857;">Check attendance ledger & 75% exam eligibility</span>
                            </div>
                        </div>
                        <i class="fa-solid fa-arrow-right" style="color:#059669;"></i>
                    </a>

                </div>

            </div>

        </div>

    </div>

    <!-- Institutional Footer -->
    <footer class="inst-footer">
        <strong><%= institutionName %></strong> • <%= countDepartments %> Active Department(s) • Head / Admin: <strong><%= adminName %></strong> • Session 2026–2027
    </footer>

    <script>
        function togglePasswordVisibility() {
            const pwd = document.getElementById('password');
            const icon = document.getElementById('pwdToggleIcon');
            if (pwd.type === 'password') {
                pwd.type = 'text';
                icon.classList.remove('fa-eye');
                icon.classList.add('fa-eye-slash');
            } else {
                pwd.type = 'password';
                icon.classList.remove('fa-eye-slash');
                icon.classList.add('fa-eye');
            }
        }
    </script>
</body>
</html>