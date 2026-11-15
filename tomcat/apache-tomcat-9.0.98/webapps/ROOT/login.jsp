<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ include file="db.jsp" %>
<%
String message = "";

if (request.getParameter("login") != null) {
    String username = request.getParameter("username") != null ? request.getParameter("username").trim() : "";
    String password = request.getParameter("password") != null ? request.getParameter("password").trim() : "";

    try {
        if ("principal".equalsIgnoreCase(username) && "54321".equals(password)) {
            session.setAttribute("username", username);
            session.setAttribute("role", "principal");
            response.sendRedirect("principal_panel.jsp");
            return;
        }

        if (con == null) {
            message = "Database service unavailable. Please check database connection.";
        } else {
            String sql = "SELECT id, role FROM users WHERE username=? AND password=?";
            try (PreparedStatement ps = con.prepareStatement(sql)) {
                ps.setString(1, username);
                ps.setString(2, password);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        String role = rs.getString("role");
                        int userId = rs.getInt("id");
                        session.setAttribute("username", username);
                        session.setAttribute("userid", userId);
                        session.setAttribute("role", role);

                        if ("teacher".equalsIgnoreCase(role)) {
                            response.sendRedirect("teacher_home.jsp");
                        } else if ("student".equalsIgnoreCase(role)) {
                            response.sendRedirect("student_home.jsp");
                        } else if ("principal".equalsIgnoreCase(role)) {
                            response.sendRedirect("principal_panel.jsp");
                        } else {
                            response.sendRedirect("teacher_home.jsp");
                        }
                        return;
                    } else {
                        message = "Invalid username or password. Please try again.";
                    }
                }
            }
        }
    } catch (Exception e) {
        message = "Login failed: " + e.getMessage();
    }
}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - College Attendance Management System</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        /* Ambient Institutional Page Styling with Soft Light Mesh */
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

        /* Top Institutional Banner */
        .top-inst-bar {
            background: rgba(255, 255, 255, 0.85);
            backdrop-filter: blur(8px);
            -webkit-backdrop-filter: blur(8px);
            border-bottom: 1px solid #cbd5e1;
            padding: 0.65rem 2rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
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
            padding: 0.2rem 0.6rem;
            border-radius: 9999px;
            font-size: 0.72rem;
            text-transform: uppercase;
            letter-spacing: 0.05em;
        }

        .top-inst-right {
            display: flex;
            align-items: center;
            gap: 1.25rem;
            font-weight: 600;
        }

        .status-dot {
            width: 8px;
            height: 8px;
            background: #10b981;
            border-radius: 50%;
            display: inline-block;
            box-shadow: 0 0 0 3px rgba(16, 185, 129, 0.2);
        }

        /* Showcase Layout Container */
        .portal-container {
            max-width: 1200px;
            width: 94%;
            margin: auto;
            padding: 2.25rem 0 3rem;
            display: grid;
            grid-template-columns: 1.15fr 0.95fr;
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

        /* Left Showcase Column */
        .showcase-brand {
            display: flex;
            align-items: center;
            gap: 1rem;
            margin-bottom: 1rem;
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

        .showcase-subtitle {
            font-size: 0.95rem;
            color: #475569;
            line-height: 1.6;
            margin: 0.85rem 0 1.5rem;
            font-weight: 500;
        }

        /* Structured Light-Colored Feature Cards */
        .features-grid {
            display: grid;
            grid-template-columns: 1fr 1fr;
            gap: 1rem;
            margin-bottom: 1.5rem;
        }

        @media (max-width: 600px) {
            .features-grid {
                grid-template-columns: 1fr;
            }
        }

        .feature-card {
            padding: 1.1rem 1.15rem;
            border-radius: 14px;
            transition: all 0.2s cubic-bezier(0.4, 0, 0.2, 1);
            display: flex;
            flex-direction: column;
            gap: 0.45rem;
        }

        .feature-card:hover {
            transform: translateY(-2px);
            box-shadow: 0 8px 16px -4px rgba(0, 0, 0, 0.08);
        }

        /* Card Light Color Variants with Defined Crisp Borders */
        .feature-card.f-blue {
            background: #f0f7ff;
            border: 1.5px solid #bfdbfe;
        }
        .feature-card.f-purple {
            background: #faf5ff;
            border: 1.5px solid #e9d5ff;
        }
        .feature-card.f-green {
            background: #f0fdf4;
            border: 1.5px solid #bbf7d0;
        }
        .feature-card.f-amber {
            background: #fffdf5;
            border: 1.5px solid #fde68a;
        }

        .feature-card-header {
            display: flex;
            align-items: center;
            gap: 0.65rem;
        }

        .feature-icon {
            width: 34px;
            height: 34px;
            border-radius: 10px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 0.95rem;
            flex-shrink: 0;
            background: #ffffff;
        }

        .f-blue .feature-icon { color: #2563eb; border: 1px solid #bfdbfe; }
        .f-purple .feature-icon { color: #7c3aed; border: 1px solid #ddd6fe; }
        .f-green .feature-icon { color: #059669; border: 1px solid #a7f3d0; }
        .f-amber .feature-icon { color: #d97706; border: 1px solid #fde68a; }

        .feature-card h3 {
            font-size: 0.92rem;
            font-weight: 800;
            color: #0f172a;
            margin: 0;
        }

        .feature-card p {
            font-size: 0.8rem;
            color: #475569;
            line-height: 1.45;
            margin: 0;
        }

        /* Campus Stats Ribbon */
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

        /* Right Column: Interactive Login Box */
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

        /* Top Accent Card Header with Soft Light Blue */
        .login-card-top {
            background: #f0f7ff;
            border-bottom: 1.5px solid #bfdbfe;
            padding: 1.5rem 1.75rem 1.25rem;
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
            margin-bottom: 0.6rem;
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
            padding: 1.6rem 1.75rem 1.85rem;
        }

        /* Segmented Role Navigation Tabs */
        .role-tabs {
            display: flex;
            background: #f1f5f9;
            border: 1.5px solid #cbd5e1;
            padding: 4px;
            border-radius: 12px;
            margin-bottom: 1.4rem;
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

        .role-tab-btn:hover:not(.active) {
            color: #1e3a8a;
        }

        /* 1-Click Interactive Demo Cards in Pastel Colors */
        .demo-sandbox-block {
            margin-bottom: 1.4rem;
        }

        .demo-sandbox-title {
            font-size: 0.72rem;
            font-weight: 800;
            color: #64748b;
            text-transform: uppercase;
            letter-spacing: 0.06em;
            margin-bottom: 0.55rem;
            display: flex;
            align-items: center;
            gap: 0.35rem;
        }

        .demo-cards-row {
            display: grid;
            grid-template-columns: 1fr 1fr;
            gap: 0.65rem;
        }

        .demo-login-card {
            padding: 0.7rem 0.8rem;
            border-radius: 12px;
            cursor: pointer;
            transition: all 0.2s ease;
            text-align: left;
            position: relative;
        }

        .demo-login-card:hover {
            transform: translateY(-2px);
            box-shadow: 0 6px 12px -2px rgba(0, 0, 0, 0.06);
        }

        .demo-login-card.demo-teacher {
            background: #eff6ff;
            border: 1.5px solid #93c5fd;
        }
        .demo-login-card.demo-teacher:hover {
            border-color: #3b82f6;
            background: #dbeafe;
        }

        .demo-login-card.demo-principal {
            background: #faf5ff;
            border: 1.5px solid #d8b4fe;
        }
        .demo-login-card.demo-principal:hover {
            border-color: #8b5cf6;
            background: #f3e8ff;
        }

        .demo-card-role {
            font-size: 0.78rem;
            font-weight: 800;
            display: flex;
            align-items: center;
            gap: 0.4rem;
        }
        .demo-teacher .demo-card-role { color: #1e40af; }
        .demo-principal .demo-card-role { color: #6b21a8; }

        .demo-card-cred {
            font-size: 0.72rem;
            color: #475569;
            margin-top: 0.2rem;
            font-family: monospace;
            font-weight: 700;
        }

        .demo-card-action {
            margin-top: 0.4rem;
            font-size: 0.7rem;
            font-weight: 800;
            display: inline-flex;
            align-items: center;
            gap: 0.25rem;
        }
        .demo-teacher .demo-card-action { color: #2563eb; }
        .demo-principal .demo-card-action { color: #7c3aed; }

        /* Form Inputs */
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

        .pwd-eye-btn:hover {
            color: #0f172a;
        }

        /* Sign In Button */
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

        /* Student Portal Link Card in Soft Pastel Mint */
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

        .sp-info {
            display: flex;
            align-items: center;
            gap: 0.65rem;
        }

        .sp-info i {
            font-size: 1.2rem;
            color: #059669;
        }

        .sp-text strong {
            display: block;
            font-size: 0.84rem;
            font-weight: 800;
        }

        .sp-text span {
            font-size: 0.74rem;
            color: #047857;
        }

        /* Alert Notification */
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

        /* Institutional Footer */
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
            <span>SmartAttend Higher Education ERP</span>
            <span class="top-inst-badge">Accredited Academic Solution</span>
        </div>
        <div class="top-inst-right">
            <span><i class="fa-regular fa-calendar-check" style="color:#2563eb;"></i> Academic Session: 2026–2027</span>
            <span><span class="status-dot"></span> System Live & Operational</span>
        </div>
    </div>

    <!-- Main Showcase & Authentication Container -->
    <div class="portal-container">
        
        <!-- Left Column: College Pitch & Light Feature Cards -->
        <div class="showcase-column">
            
            <div class="showcase-brand">
                <div class="brand-icon-box">
                    <i class="fa-solid fa-graduation-cap"></i>
                </div>
                <div class="showcase-title-block">
                    <h1>Smart<span>Attend</span></h1>
                    <span style="font-size:0.85rem; font-weight:700; color:#475569; text-transform:uppercase; letter-spacing:0.04em;">College Attendance & Academic Intelligence Suite</span>
                </div>
            </div>

            <p class="showcase-subtitle">
                An institutional-grade attendance system engineered for colleges and universities. Eliminates proxy marking, automates the mandatory 75% university eligibility compliance, and empowers faculty with 1-click batch roll-call.
            </p>

            <!-- 4 Structured Light-Colored Cards with Crisp Borders -->
            <div class="features-grid">
                
                <!-- Card 1: Soft Light Blue -->
                <div class="feature-card f-blue">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-list-check"></i>
                        </div>
                        <h3>1-Click Rapid Roll Call</h3>
                    </div>
                    <p>Batch 'Mark All Present', toggle P/A status pills with real-time present count, and instant division filters.</p>
                </div>

                <!-- Card 2: Soft Light Purple -->
                <div class="feature-card f-purple">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-chart-line"></i>
                        </div>
                        <h3>Dean & Principal Analytics</h3>
                    </div>
                    <p>Monthly attendance trends via Chart.js, department metrics, and 1-click Whole-Day Absentee alert dispatch.</p>
                </div>

                <!-- Card 3: Soft Light Green -->
                <div class="feature-card f-green">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-shield-halved"></i>
                        </div>
                        <h3>75% University Compliance</h3>
                    </div>
                    <p>Automated exam hall ticket eligibility tracker with instant deficit calculations and student self-service.</p>
                </div>

                <!-- Card 4: Soft Light Amber -->
                <div class="feature-card f-amber">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-users-gear"></i>
                        </div>
                        <h3>Student Lifecycle Control</h3>
                    </div>
                    <p>Enroll, update, or remove students across divisions with live per-student attendance rate calculation.</p>
                </div>

            </div>

            <!-- Campus Statistics Ribbon -->
            <div class="stats-ribbon">
                <div class="stat-item">
                    <div class="stat-item-icon"><i class="fa-solid fa-user-graduate"></i></div>
                    <div class="stat-item-text">
                        <strong>50+ Real Students</strong>
                        <span>Div A & Div B</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#faf5ff; color:#7c3aed; border-color:#ddd6fe;"><i class="fa-solid fa-book-bookmark"></i></div>
                    <div class="stat-item-text">
                        <strong>6 Core Subjects</strong>
                        <span>CS Engineering</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#f0fdf4; color:#059669; border-color:#a7f3d0;"><i class="fa-solid fa-database"></i></div>
                    <div class="stat-item-text">
                        <strong>2,000+ Logs</strong>
                        <span>Verified History</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#fffdf5; color:#d97706; border-color:#fde68a;"><i class="fa-solid fa-circle-check"></i></div>
                    <div class="stat-item-text">
                        <strong>99.9% Uptime</strong>
                        <span>Accredited ERP</span>
                    </div>
                </div>
            </div>

        </div>

        <!-- Right Column: Interactive Sign In Card with Light Pastel Sandbox -->
        <div class="login-column">
            
            <div class="login-card">
                
                <div class="login-card-top">
                    <div class="login-card-badge">
                        <i class="fa-solid fa-shield-check"></i> Staff & Administration Access
                    </div>
                    <h2>Faculty & Dean Portal</h2>
                    <p>Enter your institutional credentials to manage classroom attendance</p>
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

                    <!-- 1-Click Interactive Demo Cards in Light Pastel Colors -->
                    <div class="demo-sandbox-block">
                        <div class="demo-sandbox-title">
                            <i class="fa-solid fa-bolt" style="color:#d97706;"></i> 1-Click Demo Quick Fill:
                        </div>
                        <div class="demo-cards-row">
                            
                            <!-- Teacher Demo Card (Pastel Blue) -->
                            <div class="demo-login-card demo-teacher" onclick="fillDemo('teacher1', '12345')">
                                <div class="demo-card-role">
                                    <i class="fa-solid fa-chalkboard-user"></i> Faculty Account
                                </div>
                                <div class="demo-card-cred">user: teacher1 | 12345</div>
                                <div class="demo-card-action">
                                    <i class="fa-solid fa-circle-arrow-right"></i> Auto-Fill Faculty
                                </div>
                            </div>

                            <!-- Principal Demo Card (Pastel Purple) -->
                            <div class="demo-login-card demo-principal" onclick="fillDemo('principal', '54321')">
                                <div class="demo-card-role">
                                    <i class="fa-solid fa-crown"></i> Principal / Dean
                                </div>
                                <div class="demo-card-cred">user: principal | 54321</div>
                                <div class="demo-card-action">
                                    <i class="fa-solid fa-circle-arrow-right"></i> Auto-Fill Dean
                                </div>
                            </div>

                        </div>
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
                            <input type="text" name="username" id="username" placeholder="Username (e.g. teacher1, principal)" required autocomplete="username">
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
                            <i class="fa-solid fa-arrow-right-to-bracket"></i> Sign In to Account
                        </button>
                    </form>

                    <!-- Student Portal Direct Link Banner (Pastel Green) -->
                    <a href="student_login.jsp" class="student-portal-banner">
                        <div class="sp-info">
                            <i class="fa-solid fa-graduation-cap"></i>
                            <div class="sp-text">
                                <strong>Are you a Student?</strong>
                                <span>Check your 75% attendance ledger (e.g. Nagaraj Vatagal #52)</span>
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
        <strong>SmartAttend College ERP</strong> • Institutional Academic Attendance System • Certified for Higher Education Institutions • Session 2026–2027
    </footer>

    <script>
        function fillDemo(username, password) {
            document.getElementById('username').value = username;
            document.getElementById('password').value = password;
        }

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