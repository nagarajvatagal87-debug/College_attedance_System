<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ include file="db.jsp" %>
<%
String message = "";

if (request.getMethod().equalsIgnoreCase("POST")) {
    try {
        String rollParam = request.getParameter("roll_no");
        String divParam = request.getParameter("division");

        if (rollParam != null && divParam != null) {
            int roll = Integer.parseInt(rollParam.trim());
            String div = divParam.trim().toUpperCase();

            PreparedStatement ps = con.prepareStatement("SELECT * FROM students WHERE roll_no=? AND UPPER(division)=?");
            ps.setInt(1, roll);
            ps.setString(2, div);
            ResultSet rs = ps.executeQuery();

            if (rs.next()) {
                session.setAttribute("student_id", rs.getInt("id"));
                session.setAttribute("student_name", rs.getString("name"));
                session.setAttribute("roll_no", roll);
                session.setAttribute("division", div);
                session.setAttribute("role", "student");
                response.sendRedirect("student_home.jsp");
                return;
            } else {
                message = "No student found with Roll #" + roll + " in Division " + div + ". Please check details.";
            }
            rs.close();
            ps.close();
        }
    } catch (Exception e) {
        message = "Login error: " + e.getMessage();
    }
}
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SmartAttend - Student Attendance Portal</title>
    <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
    <style>
        body {
            background-color: #f1f5f9;
            background-image: 
                radial-gradient(at 10% 10%, #dcfce7 0px, transparent 45%),
                radial-gradient(at 90% 15%, #dbeafe 0px, transparent 45%),
                radial-gradient(at 85% 85%, #fef3c7 0px, transparent 40%),
                radial-gradient(at 15% 90%, #ede9fe 0px, transparent 45%);
            background-attachment: fixed;
            min-height: 100vh;
            display: flex;
            flex-direction: column;
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
            color: #0f172a;
        }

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
            background: #f0fdf4;
            color: #047857;
            border: 1px solid #a7f3d0;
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

        .showcase-brand {
            display: flex;
            align-items: center;
            gap: 1rem;
            margin-bottom: 1rem;
        }

        .brand-icon-box {
            width: 58px;
            height: 58px;
            background: linear-gradient(135deg, #059669 0%, #10b981 100%);
            border-radius: 16px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1.7rem;
            color: #ffffff;
            box-shadow: 0 10px 20px -5px rgba(16, 185, 129, 0.35);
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
            background: linear-gradient(135deg, #059669 0%, #10b981 100%);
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

        .feature-card.f-green {
            background: #f0fdf4;
            border: 1.5px solid #bbf7d0;
        }
        .feature-card.f-blue {
            background: #f0f7ff;
            border: 1.5px solid #bfdbfe;
        }
        .feature-card.f-purple {
            background: #faf5ff;
            border: 1.5px solid #e9d5ff;
        }
        .feature-card.f-rose {
            background: #fff1f2;
            border: 1.5px solid #fecdd3;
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

        .f-green .feature-icon { color: #059669; border: 1px solid #a7f3d0; }
        .f-blue .feature-icon { color: #2563eb; border: 1px solid #bfdbfe; }
        .f-purple .feature-icon { color: #7c3aed; border: 1px solid #ddd6fe; }
        .f-rose .feature-icon { color: #e11d48; border: 1px solid #fecdd3; }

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
            background: #f0fdf4;
            color: #059669;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 0.85rem;
            border: 1px solid #a7f3d0;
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

        .login-card {
            background: #ffffff;
            border: 1.5px solid #cbd5e1;
            border-radius: 22px;
            box-shadow: 
                0 20px 40px -15px rgba(5, 150, 105, 0.08),
                0 0 0 1px rgba(226, 232, 240, 0.9);
            overflow: hidden;
            animation: fadeInCard 0.3s ease-out;
        }

        @keyframes fadeInCard {
            from { opacity: 0; transform: translateY(12px); }
            to { opacity: 1; transform: translateY(0); }
        }

        .login-card-top {
            background: #f0fdf4;
            border-bottom: 1.5px solid #bbf7d0;
            padding: 1.5rem 1.75rem 1.25rem;
            text-align: center;
        }

        .login-card-badge {
            display: inline-flex;
            align-items: center;
            gap: 0.4rem;
            background: #ffffff;
            border: 1px solid #a7f3d0;
            color: #065f46;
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
            color: #064e3b;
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
            color: #059669;
            box-shadow: 0 2px 6px rgba(0, 0, 0, 0.06);
            border: 1px solid #a7f3d0;
        }

        .role-tab-btn:hover:not(.active) {
            color: #064e3b;
        }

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
        }

        .demo-login-card:hover {
            transform: translateY(-2px);
            box-shadow: 0 6px 12px -2px rgba(0, 0, 0, 0.06);
        }

        .demo-login-card.demo-student-main {
            background: #f0fdf4;
            border: 1.5px solid #86efac;
        }
        .demo-login-card.demo-student-main:hover {
            border-color: #10b981;
            background: #dcfce7;
        }

        .demo-login-card.demo-student-alt {
            background: #eff6ff;
            border: 1.5px solid #93c5fd;
        }
        .demo-login-card.demo-student-alt:hover {
            border-color: #3b82f6;
            background: #dbeafe;
        }

        .demo-card-role {
            font-size: 0.78rem;
            font-weight: 800;
            display: flex;
            align-items: center;
            gap: 0.4rem;
        }
        .demo-student-main .demo-card-role { color: #065f46; }
        .demo-student-alt .demo-card-role { color: #1e40af; }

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
        .demo-student-main .demo-card-action { color: #059669; }
        .demo-student-alt .demo-card-action { color: #2563eb; }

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

        .input-floating-group input,
        .input-floating-group select {
            width: 100%;
            padding: 0.85rem 1rem 0.85rem 2.85rem;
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

        .input-floating-group input:focus,
        .input-floating-group select:focus {
            background: #ffffff;
            border-color: #059669;
            box-shadow: 0 0 0 3px rgba(16, 185, 129, 0.15);
        }

        .btn-portal-submit {
            width: 100%;
            padding: 0.9rem;
            background: linear-gradient(135deg, #059669 0%, #047857 100%);
            color: #ffffff;
            border: none;
            border-radius: 12px;
            font-size: 1rem;
            font-weight: 800;
            letter-spacing: -0.01em;
            cursor: pointer;
            box-shadow: 0 8px 18px -4px rgba(16, 185, 129, 0.4);
            transition: all 0.2s ease;
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 0.55rem;
            margin-top: 0.5rem;
        }

        .btn-portal-submit:hover {
            background: linear-gradient(135deg, #047857 0%, #064e3b 100%);
            transform: translateY(-2px);
            box-shadow: 0 12px 22px -4px rgba(16, 185, 129, 0.5);
        }

        .faculty-link-banner {
            margin-top: 1.25rem;
            padding: 0.85rem 1rem;
            background: #eff6ff;
            border: 1.5px solid #bfdbfe;
            border-radius: 12px;
            display: flex;
            align-items: center;
            justify-content: space-between;
            text-decoration: none;
            color: #1e40af;
            transition: all 0.2s ease;
        }

        .faculty-link-banner:hover {
            background: #dbeafe;
            border-color: #60a5fa;
            transform: translateY(-1px);
        }

        .sp-info {
            display: flex;
            align-items: center;
            gap: 0.65rem;
        }

        .sp-info i {
            font-size: 1.2rem;
            color: #2563eb;
        }

        .sp-text strong {
            display: block;
            font-size: 0.84rem;
            font-weight: 800;
        }

        .sp-text span {
            font-size: 0.74rem;
            color: #3b82f6;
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
            <i class="fa-solid fa-graduation-cap" style="color:#059669;"></i>
            <span>SmartAttend Student Self-Service Portal</span>
            <span class="top-inst-badge">Accredited Academic Suite</span>
        </div>
        <div class="top-inst-right">
            <span><i class="fa-regular fa-calendar-check" style="color:#059669;"></i> Session: 2026–2027</span>
            <span><span class="status-dot"></span> Student Portal Online</span>
        </div>
    </div>

    <!-- Main Showcase & Authentication Container -->
    <div class="portal-container">
        
        <!-- Left Column: Student Showcase & Light Pastel Feature Cards -->
        <div class="showcase-column">
            
            <div class="showcase-brand">
                <div class="brand-icon-box">
                    <i class="fa-solid fa-user-graduate"></i>
                </div>
                <div class="showcase-title-block">
                    <h1>Student<span>Portal</span></h1>
                    <span style="font-size:0.85rem; font-weight:700; color:#475569; text-transform:uppercase; letter-spacing:0.04em;">Personal Attendance Ledger & 75% Criteria Tracker</span>
                </div>
            </div>

            <p class="showcase-subtitle">
                Access your real-time college attendance record. Monitor mandatory 75% university eligibility for term examination hall tickets, view subject-wise breakdowns, and check daily lecture presence.
            </p>

            <!-- 4 Structured Light-Colored Cards with Crisp Borders -->
            <div class="features-grid">
                
                <!-- Card 1: Soft Light Green -->
                <div class="feature-card f-green">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-shield-halved"></i>
                        </div>
                        <h3>75% University Gauge</h3>
                    </div>
                    <p>Live eligibility calculator shows if you meet mandatory exam criteria with instant safe-margin indicators.</p>
                </div>

                <!-- Card 2: Soft Light Blue -->
                <div class="feature-card f-blue">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-book-open"></i>
                        </div>
                        <h3>Subject Breakdown</h3>
                    </div>
                    <p>Track attendance per subject: Data Structures, Database Systems, Computer Networks, OS, and Java.</p>
                </div>

                <!-- Card 3: Soft Light Purple -->
                <div class="feature-card f-purple">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-clock-rotate-left"></i>
                        </div>
                        <h3>Daily Lecture Ledger</h3>
                    </div>
                    <p>Filter full attendance records by subject or date with verified Present (P) and Absent (A) timestamps.</p>
                </div>

                <!-- Card 4: Soft Light Rose -->
                <div class="feature-card f-rose">
                    <div class="feature-card-header">
                        <div class="feature-icon">
                            <i class="fa-solid fa-triangle-exclamation"></i>
                        </div>
                        <h3>Deficit Early Warning</h3>
                    </div>
                    <p>Automated alerts notify you whenever your overall rate drops below 75% so you can take remedial action.</p>
                </div>

            </div>

            <!-- Student Body Stats Ribbon -->
            <div class="stats-ribbon">
                <div class="stat-item">
                    <div class="stat-item-icon"><i class="fa-solid fa-users"></i></div>
                    <div class="stat-item-text">
                        <strong>50+ Students</strong>
                        <span>Class Roster</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#eff6ff; color:#2563eb; border-color:#bfdbfe;"><i class="fa-solid fa-door-open"></i></div>
                    <div class="stat-item-text">
                        <strong>Divisions A & B</strong>
                        <span>CS Department</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#faf5ff; color:#7c3aed; border-color:#ddd6fe;"><i class="fa-solid fa-calendar-days"></i></div>
                    <div class="stat-item-text">
                        <strong>Odd Semester</strong>
                        <span>2026–2027</span>
                    </div>
                </div>
                <div class="stat-item">
                    <div class="stat-item-icon" style="background:#fffdf5; color:#d97706; border-color:#fde68a;"><i class="fa-solid fa-award"></i></div>
                    <div class="stat-item-text">
                        <strong>75% Threshold</strong>
                        <span>Mandatory</span>
                    </div>
                </div>
            </div>

        </div>

        <!-- Right Column: Student Sign-In Card -->
        <div class="login-column">
            
            <div class="login-card">
                
                <div class="login-card-top">
                    <div class="login-card-badge">
                        <i class="fa-solid fa-id-card"></i> Student Self-Service
                    </div>
                    <h2>Student Portal Sign In</h2>
                    <p>Enter your University Roll Number and Division to access your ledger</p>
                </div>

                <div class="login-card-body">

                    <!-- Role Navigation Tabs -->
                    <div class="role-tabs">
                        <a href="login.jsp" class="role-tab-btn">
                            <i class="fa-solid fa-chalkboard-user"></i> Faculty & Dean
                        </a>
                        <a href="student_login.jsp" class="role-tab-btn active">
                            <i class="fa-solid fa-user-graduate"></i> Student Portal
                        </a>
                    </div>

                    <!-- 1-Click Interactive Demo Student Cards in Light Pastel Colors -->
                    <div class="demo-sandbox-block">
                        <div class="demo-sandbox-title">
                            <i class="fa-solid fa-bolt" style="color:#059669;"></i> 1-Click Demo Quick Fill:
                        </div>
                        <div class="demo-cards-row">
                            
                            <!-- Student 1: Nagaraj Vatagal (Roll #52, Div A) -->
                            <div class="demo-login-card demo-student-main" onclick="fillStudentDemo('52', 'A')">
                                <div class="demo-card-role">
                                    <i class="fa-solid fa-star" style="color:#f59e0b;"></i> Nagaraj Vatagal
                                </div>
                                <div class="demo-card-cred">Roll #52 | Division A</div>
                                <div class="demo-card-action">
                                    <i class="fa-solid fa-circle-arrow-right"></i> Auto-Fill Nagaraj
                                </div>
                            </div>

                            <!-- Student 2: Aarav Sharma (Roll #1, Div A) -->
                            <div class="demo-login-card demo-student-alt" onclick="fillStudentDemo('1', 'A')">
                                <div class="demo-card-role">
                                    <i class="fa-solid fa-user-check"></i> Aarav Sharma
                                </div>
                                <div class="demo-card-cred">Roll #1 | Division A</div>
                                <div class="demo-card-action">
                                    <i class="fa-solid fa-circle-arrow-right"></i> Auto-Fill Aarav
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

                    <!-- Main Student Login Form -->
                    <form method="post">
                        <div class="input-floating-group">
                            <input type="number" name="roll_no" id="roll_no" placeholder="Roll Number (e.g. 52)" required min="1" max="100">
                            <i class="fa-solid fa-hashtag field-icon"></i>
                        </div>

                        <div class="input-floating-group">
                            <select name="division" id="division" required>
                                <option value="A" selected>Division A (Class CS-A)</option>
                                <option value="B">Division B (Class CS-B)</option>
                            </select>
                            <i class="fa-solid fa-layer-group field-icon"></i>
                        </div>

                        <button type="submit" class="btn-portal-submit">
                            <i class="fa-solid fa-arrow-right-to-bracket"></i> Access My Attendance Ledger
                        </button>
                    </form>

                    <!-- Faculty Portal Link Banner (Pastel Blue) -->
                    <a href="login.jsp" class="faculty-link-banner">
                        <div class="sp-info">
                            <i class="fa-solid fa-chalkboard-user"></i>
                            <div class="sp-text">
                                <strong>Faculty or Administrator?</strong>
                                <span>Sign in to take roll call or view analytics →</span>
                            </div>
                        </div>
                        <i class="fa-solid fa-arrow-right" style="color:#2563eb;"></i>
                    </a>

                </div>

            </div>

        </div>

    </div>

    <!-- Institutional Footer -->
    <footer class="inst-footer">
        <strong>SmartAttend College ERP</strong> • Student Self-Service Attendance Ledger • Academic Session 2026–2027
    </footer>

    <script>
        function fillStudentDemo(roll, div) {
            document.getElementById('roll_no').value = roll;
            document.getElementById('division').value = div;
        }
    </script>
</body>
</html>