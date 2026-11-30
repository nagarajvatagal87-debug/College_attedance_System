<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, java.text.*" %>
<%@ include file="db.jsp" %>
<%
  Integer studentId = (Integer) session.getAttribute("student_id");
  String studentName = (String) session.getAttribute("student_name");
  Integer rollNo = (Integer) session.getAttribute("roll_no");
  String division = (String) session.getAttribute("division");

  if (studentId == null) {
    response.sendRedirect("student_login.jsp");
    return;
  }

  String fromDate = request.getParameter("from_date");
  String toDate = request.getParameter("to_date");

  String prefSuccessMsg = "";
  String prefErrorMsg = "";

  // Handle Parent Preferences Update
  if ("POST".equalsIgnoreCase(request.getMethod()) && "update_parent_preferences".equals(request.getParameter("action"))) {
      request.setCharacterEncoding("UTF-8");
      String newPName = request.getParameter("parent_name") != null ? request.getParameter("parent_name").trim() : "";
      String newPMail = request.getParameter("parent_email") != null ? request.getParameter("parent_email").trim() : "";
      String newPPhone = request.getParameter("parent_phone") != null ? request.getParameter("parent_phone").trim() : "";
      String newPLang = request.getParameter("preferred_language") != null ? request.getParameter("preferred_language").trim() : "English";
      if (newPLang.isEmpty()) newPLang = "English";

      try {
          PreparedStatement psUpd = con.prepareStatement(
              "UPDATE students SET parent_name=?, parent_email=?, parent_phone=?, preferred_language=? WHERE id=?");
          psUpd.setString(1, newPName.isEmpty() ? null : newPName);
          psUpd.setString(2, newPMail.isEmpty() ? null : newPMail);
          psUpd.setString(3, newPPhone.isEmpty() ? null : newPPhone);
          psUpd.setString(4, newPLang);
          psUpd.setInt(5, studentId);
          psUpd.executeUpdate();
          psUpd.close();
          prefSuccessMsg = "Parent notification details and language updated successfully to " + newPLang + "!";
      } catch (Exception ex) {
          prefErrorMsg = "Error updating preferences: " + ex.getMessage();
      }
  }

  // Load student's registered parent details & language
  String studentParentName = "";
  String studentParentEmail = "";
  String studentParentPhone = "";
  String studentParentLang = "English";

  try {
      PreparedStatement psStu = con.prepareStatement(
          "SELECT parent_name, parent_email, parent_phone, preferred_language FROM students WHERE id=?");
      psStu.setInt(1, studentId);
      ResultSet rsStu = psStu.executeQuery();
      if (rsStu.next()) {
          studentParentName = rsStu.getString("parent_name") != null ? rsStu.getString("parent_name") : "";
          studentParentEmail = rsStu.getString("parent_email") != null ? rsStu.getString("parent_email") : "";
          studentParentPhone = rsStu.getString("parent_phone") != null ? rsStu.getString("parent_phone") : "";
          studentParentLang = rsStu.getString("preferred_language") != null ? rsStu.getString("preferred_language") : "English";
      }
      rsStu.close();
      psStu.close();
  } catch (Exception e) {}

  // Calculate student overall attendance
  int totalAll = 0, presentAll = 0;
  try {
      PreparedStatement psAll = con.prepareStatement(
          "SELECT COUNT(*) AS tot, SUM(status='P') AS pres FROM attendance WHERE student_id=?");
      psAll.setInt(1, studentId);
      ResultSet rsAll = psAll.executeQuery();
      if (rsAll.next()) {
          totalAll = rsAll.getInt("tot");
          presentAll = rsAll.getInt("pres");
      }
      rsAll.close();
      psAll.close();
  } catch (Exception e) {}

  double overallPct = (totalAll > 0) ? (presentAll * 100.0 / totalAll) : 0.0;
  boolean isEligible = overallPct >= 75.0;

  // Student initials
  String initials = "";
  if (studentName != null && !studentName.isEmpty()) {
      String[] parts = studentName.trim().split(" ");
      if (parts.length >= 2) {
          initials = parts[0].substring(0, 1) + parts[1].substring(0, 1);
      } else {
          initials = studentName.substring(0, Math.min(2, studentName.length()));
      }
  }
%>
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>SmartAttend - Student Portal - <%= studentName %></title>
  <link rel="stylesheet" href="style.css?v=<%= System.currentTimeMillis() %>">
  <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">
  <style>
    .progress-bar-container {
      width: 100%;
      height: 12px;
      background: #e2e8f0;
      border-radius: var(--radius-full);
      overflow: hidden;
      margin-top: 0.85rem;
      border: 1px solid var(--border-subtle);
    }

    .progress-bar-fill {
      height: 100%;
      border-radius: var(--radius-full);
      transition: width 0.6s ease;
    }
  </style>
</head>
<body>

  <!-- Top Navbar -->
  <header class="navbar">
    <a href="student_home.jsp" class="nav-brand">
      <div class="nav-logo" style="background:#ecfdf5; border-color:#a7f3d0; color:var(--success);">
        <i class="fa-solid fa-graduation-cap"></i>
      </div>
      <div class="nav-title">
        <h2>SmartAttend</h2>
        <span>Student Attendance Portal</span>
      </div>
    </a>

    <div class="nav-user">
      <div class="user-badge" style="background:#f0fdf4; border-color:#bbf7d0;">
        <div class="user-avatar" style="background:var(--success);"><%= initials.toUpperCase() %></div>
        <span><%= studentName %></span>
      </div>
      <a href="student_logout.jsp" class="btn-logout"><i class="fa-solid fa-arrow-right-from-bracket"></i> Logout</a>
    </div>
  </header>

  <main class="main-content">

    <!-- Structured Student Profile Card in Soft Light Green -->
    <div class="profile-card green">
      <div class="profile-card-inner">
        <div class="profile-main-info">
          <div class="profile-avatar-large green">
            <%= initials.toUpperCase() %>
          </div>
          <div class="profile-name-block">
            <h1>
              Welcome, <%= studentName %>
              <i class="fa-solid fa-graduation-cap" style="color:var(--success); font-size:1.3rem;"></i>
            </h1>
            <div class="profile-meta-chips">
              <span class="meta-chip green">
                <i class="fa-solid fa-id-card"></i> Roll No: <strong>#<%= rollNo %></strong>
              </span>
              <span class="meta-chip green">
                <i class="fa-solid fa-users-rectangle"></i> Division: <strong><%= division != null ? division : "A" %></strong>
              </span>
              <span class="meta-chip">
                <i class="fa-solid fa-book-bookmark"></i> Program: <strong>Master of Computer Applications (MCA)</strong>
              </span>
              <span class="meta-chip">
                <i class="fa-regular fa-calendar-check"></i> Academic Session: <strong>2026 – 2027</strong>
              </span>
            </div>
          </div>
        </div>

        <div class="profile-card-actions">
          <button class="btn btn-outline" onclick="window.print()">
            <i class="fa-solid fa-print"></i> Print Transcript
          </button>
        </div>
      </div>
    </div>

    <!-- University 75% Eligibility Criteria Card with Soft Tint -->
    <div class="card <%= isEligible ? "card-light-green" : "card-light-rose" %>" style="margin-bottom:1.5rem;">
      <div class="card-body" style="padding:1.4rem 1.75rem;">
        <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:1.25rem;">
          <div>
            <span class="badge <%= isEligible ? "badge-present" : "badge-absent" %>" style="font-size:0.75rem; text-transform:uppercase; letter-spacing:0.04em; background:#ffffff;">
              <i class="fa-solid <%= isEligible ? "fa-shield-halved" : "fa-triangle-exclamation" %>"></i>
              University Academic Regulation (Minimum 75% Requirement)
            </span>
            <h2 style="font-size:1.3rem; font-weight:800; margin-top:0.45rem; color:<%= isEligible ? "#065f46" : "#991b1b" %>;">
              <i class="fa-solid <%= isEligible ? "fa-circle-check" : "fa-triangle-exclamation" %>"></i>
              <%= isEligible ? "Eligible for Semester Examinations" : "Attendance Shortage Warning" %>
            </h2>
            <p style="font-size:0.88rem; color:var(--text-muted); margin-top:0.25rem;">
              <%= isEligible ? "Your cumulative attendance meets the mandatory threshold set by the university." : "Your attendance is currently below 75%. Please meet your faculty advisor and attend upcoming lectures regularly." %>
            </p>
          </div>

          <div style="text-align:right;">
            <div style="font-size:2.2rem; font-weight:800; color:<%= isEligible ? "var(--success)" : "var(--danger)" %>; line-height:1.1;">
              <%= String.format("%.1f", overallPct) %>%
            </div>
            <span style="font-size:0.82rem; font-weight:700; color:var(--text-muted);">
              <%= presentAll %> of <%= totalAll %> Lectures Attended
            </span>
          </div>
        </div>

        <div class="progress-bar-container" style="background:#ffffff;">
          <div class="progress-bar-fill" style="width: <%= Math.min(100.0, overallPct) %>%; background: <%= isEligible ? "var(--success)" : "var(--danger)" %>;"></div>
        </div>
      </div>
    </div>

    <!-- Structured KPI Cards Grid in Light Pastel Tints -->
    <div class="stats-grid">
      <div class="stat-card stat-blue">
        <div class="stat-icon blue">
          <i class="fa-solid fa-chalkboard"></i>
        </div>
        <div class="stat-info">
          <h3><%= totalAll %></h3>
          <p>Total Lectures Held</p>
        </div>
      </div>

      <div class="stat-card stat-green">
        <div class="stat-icon green">
          <i class="fa-solid fa-circle-check"></i>
        </div>
        <div class="stat-info">
          <h3><%= presentAll %></h3>
          <p>Lectures Attended</p>
        </div>
      </div>

      <div class="stat-card stat-rose">
        <div class="stat-icon red">
          <i class="fa-solid fa-circle-xmark"></i>
        </div>
        <div class="stat-info">
          <h3><%= (totalAll - presentAll) %></h3>
          <p>Lectures Missed</p>
        </div>
      </div>

      <div class="stat-card stat-purple">
        <div class="stat-icon purple">
          <i class="fa-solid fa-chart-pie"></i>
        </div>
        <div class="stat-info">
          <h3><%= String.format("%.1f", overallPct) %>%</h3>
          <p>Attendance Rate</p>
        </div>
      </div>
    </div>

    <!-- Parent Notification & Alert Language Preferences Card -->
    <div class="card" style="margin-bottom:1.5rem; border:1.5px solid #cbd5e1; box-shadow:0 2px 6px rgba(0,0,0,0.03);">
      <div class="card-header" style="background:#f8fafc; border-bottom:1px solid #e2e8f0; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.75rem;">
        <div>
          <h2 style="font-size:1.1rem; color:#0f172a; margin:0;">
            <i class="fa-solid fa-envelope-open-text" style="color:var(--primary);"></i> Parent Notification & Language Preferences
          </h2>
          <p style="font-size:0.8rem; color:var(--text-muted); margin:0.2rem 0 0 0;">
            Absence notices are delivered in <strong>English by default</strong>. Parents may update contact details and switch preferred language below.
          </p>
        </div>
        <div>
          <span class="badge" style="background:#eff6ff; color:#1e40af; border:1px solid #bfdbfe; font-size:0.78rem;">
            Alert Language: <strong><%= studentParentLang %></strong>
          </span>
        </div>
      </div>
      <div class="card-body" style="padding:1.35rem 1.75rem;">
        <% if (!prefSuccessMsg.isEmpty()) { %>
          <div style="background:#ecfdf5; border:1.5px solid #a7f3d0; color:#065f46; padding:0.75rem 1rem; border-radius:10px; margin-bottom:1.25rem; font-size:0.88rem; font-weight:700; display:flex; align-items:center; gap:0.5rem;">
            <i class="fa-solid fa-circle-check" style="font-size:1.1rem; color:#059669;"></i>
            <span><%= prefSuccessMsg %></span>
          </div>
        <% } %>
        <% if (!prefErrorMsg.isEmpty()) { %>
          <div style="background:#fff1f2; border:1.5px solid #fecdd3; color:#be123c; padding:0.75rem 1rem; border-radius:10px; margin-bottom:1.25rem; font-size:0.88rem; font-weight:700; display:flex; align-items:center; gap:0.5rem;">
            <i class="fa-solid fa-circle-exclamation" style="font-size:1.1rem; color:#e11d48;"></i>
            <span><%= prefErrorMsg %></span>
          </div>
        <% } %>

        <form method="post" style="display:grid; grid-template-columns: repeat(auto-fit, minmax(210px, 1fr)); gap:1rem; align-items:end;">
          <input type="hidden" name="action" value="update_parent_preferences">
          
          <div class="form-group" style="margin-bottom:0;">
            <label style="font-size:0.8rem; font-weight:700; color:#334155; margin-bottom:0.35rem; display:block;">
              <i class="fa-solid fa-user-shield" style="color:#7c3aed;"></i> Parent / Guardian Name
            </label>
            <input type="text" name="parent_name" class="form-control" style="background:#ffffff;" placeholder="e.g. Mr. Shankara / Mrs. Rekha" value="<%= studentParentName %>">
          </div>

          <div class="form-group" style="margin-bottom:0;">
            <label style="font-size:0.8rem; font-weight:700; color:#334155; margin-bottom:0.35rem; display:block;">
              <i class="fa-solid fa-phone" style="color:var(--success);"></i> Parent Mobile (SMS)
            </label>
            <input type="tel" name="parent_phone" class="form-control" style="background:#ffffff;" placeholder="e.g. +91 98765 43210" value="<%= studentParentPhone %>">
          </div>

          <div class="form-group" style="margin-bottom:0;">
            <label style="font-size:0.8rem; font-weight:700; color:#334155; margin-bottom:0.35rem; display:block;">
              <i class="fa-solid fa-envelope" style="color:var(--primary);"></i> Parent Email (Notice)
            </label>
            <input type="email" name="parent_email" class="form-control" style="background:#ffffff;" placeholder="e.g. parent@gmail.com" value="<%= studentParentEmail %>">
          </div>

          <div class="form-group" style="margin-bottom:0;">
            <label style="font-size:0.8rem; font-weight:700; color:#334155; margin-bottom:0.35rem; display:block;">
              <i class="fa-solid fa-language" style="color:#2563eb;"></i> Preferred Notice Language
            </label>
            <select name="preferred_language" class="form-control" style="background:#ffffff; font-weight:700;">
              <option value="English" <%= "English".equalsIgnoreCase(studentParentLang) ? "selected" : "" %>>English (Default)</option>
              <option value="Kannada" <%= "Kannada".equalsIgnoreCase(studentParentLang) ? "selected" : "" %>>Kannada (ಕನ್ನಡ)</option>
              <option value="Hindi" <%= "Hindi".equalsIgnoreCase(studentParentLang) ? "selected" : "" %>>Hindi (हिंदी)</option>
              <option value="Telugu" <%= "Telugu".equalsIgnoreCase(studentParentLang) ? "selected" : "" %>>Telugu (తెలుగు)</option>
            </select>
          </div>

          <div>
            <button type="submit" class="btn btn-primary" style="width:100%; height:42px; display:inline-flex; align-items:center; justify-content:center; gap:0.45rem;">
              <i class="fa-solid fa-floppy-disk"></i> Save Preferences
            </button>
          </div>
        </form>
      </div>
    </div>

    <!-- Filter Bar Card in Soft Light Blue Tint -->
    <div class="card card-light-blue" style="padding:1.15rem 1.5rem; margin-bottom:1.5rem;">
      <form method="get" style="display:flex; align-items:center; gap:1rem; flex-wrap:wrap;">
        <span style="font-weight:700; color:#1e3a8a; font-size:0.9rem;">
          <i class="fa-solid fa-filter" style="color:var(--primary);"></i> Filter Attendance History:
        </span>
        <div style="display:flex; align-items:center; gap:0.4rem;">
          <label style="font-size:0.82rem; font-weight:700; color:var(--text-muted);">From:</label>
          <input type="date" name="from_date" class="form-control" style="width:160px; background:#fff;" value="<%= fromDate != null ? fromDate : "" %>">
        </div>
        <div style="display:flex; align-items:center; gap:0.4rem;">
          <label style="font-size:0.82rem; font-weight:700; color:var(--text-muted);">To:</label>
          <input type="date" name="to_date" class="form-control" style="width:160px; background:#fff;" value="<%= toDate != null ? toDate : "" %>">
        </div>
        <button type="submit" class="btn btn-primary btn-sm">
          <i class="fa-solid fa-magnifying-glass"></i> Filter
        </button>
        <% if (fromDate != null && !fromDate.isEmpty()) { %>
          <a href="student_home.jsp" class="btn btn-outline btn-sm">Reset</a>
        <% } %>
      </form>
    </div>

    <!-- Attendance History Ledger with Soft Blue Header -->
    <div class="card">
      <div class="card-header" style="background:#f0f7ff; border-bottom:1px solid #bfdbfe;">
        <h2><i class="fa-solid fa-clock-rotate-left" style="color:var(--primary);"></i> Verified Lecture History Ledger</h2>
        <span style="font-size:0.82rem; color:var(--text-muted); font-weight:600;">Recorded officially by course faculty</span>
      </div>
      <div class="table-responsive">
        <table class="custom-table">
          <thead>
            <tr>
              <th style="width: 160px;">Date</th>
              <th>Course / Subject</th>
              <th>Faculty</th>
              <th style="text-align: right; width: 140px;">Status</th>
            </tr>
          </thead>
          <tbody>
            <%
              int filteredTotal = 0, filteredPres = 0;
              try {
                String q = "SELECT a.date, a.subject, a.status, a.marked_by " +
                           "FROM attendance a WHERE a.student_id=? ";
                if (fromDate != null && !fromDate.trim().isEmpty() && toDate != null && !toDate.trim().isEmpty()) {
                  q += "AND a.date BETWEEN ? AND ? ";
                }
                q += "ORDER BY a.date DESC, a.subject ASC";

                PreparedStatement psHist = con.prepareStatement(q);
                psHist.setInt(1, studentId);
                if (fromDate != null && !fromDate.trim().isEmpty() && toDate != null && !toDate.trim().isEmpty()) {
                  psHist.setString(2, fromDate);
                  psHist.setString(3, toDate);
                }
                ResultSet rsHist = psHist.executeQuery();

                while (rsHist.next()) {
                  filteredTotal++;
                  String d = rsHist.getString("date");
                  String sub = rsHist.getString("subject");
                  String st = rsHist.getString("status");
                  String marker = rsHist.getString("marked_by");
                  if ("P".equalsIgnoreCase(st)) filteredPres++;
            %>
            <tr>
              <td>
                <i class="fa-regular fa-calendar" style="color:var(--text-muted); margin-right:0.35rem;"></i>
                <strong><%= d %></strong>
              </td>
              <td><strong><%= sub %></strong></td>
              <td style="color:var(--text-muted);"><i class="fa-solid fa-user-tie"></i> <%= marker != null ? marker : "Faculty" %></td>
              <td style="text-align: right;">
                <span class="badge <%= "P".equalsIgnoreCase(st) ? "badge-present" : "badge-absent" %>">
                  <i class="fa-solid <%= "P".equalsIgnoreCase(st) ? "fa-circle-check" : "fa-circle-xmark" %>"></i>
                  <%= "P".equalsIgnoreCase(st) ? "Present" : "Absent" %>
                </span>
              </td>
            </tr>
            <%
                }
                rsHist.close();
                psHist.close();
              } catch (Exception e) {
                out.println("<tr><td colspan='4' style='color:red;'>Error loading ledger: " + e.getMessage() + "</td></tr>");
              }

              if (filteredTotal == 0) {
            %>
            <tr>
              <td colspan="4" style="text-align:center; padding:2rem; color:var(--text-muted);">
                <i class="fa-solid fa-folder-open" style="font-size:2rem; display:block; margin-bottom:0.5rem; opacity:0.5;"></i>
                No attendance sessions recorded yet for this selection.
              </td>
            </tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>

  </main>

</body>
</html>
