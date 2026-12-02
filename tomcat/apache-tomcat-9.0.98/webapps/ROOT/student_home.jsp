<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, java.text.*, java.util.*" %>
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
  String subjectFilter = request.getParameter("subject_filter");
  if (subjectFilter == null) subjectFilter = "ALL";

  // Load institution settings (including configurable minimum attendance threshold)
  String institutionName = "SmartAttend College ERP";
  double minRequiredPct = 75.0;
  try {
      Statement stC = con.createStatement();
      ResultSet rsC = stC.executeQuery("SELECT setting_key, setting_value FROM college_settings");
      while (rsC.next()) {
          String k = rsC.getString("setting_key");
          String v = rsC.getString("setting_value");
          if ("institution_name".equals(k) && v != null) {
              institutionName = v;
          }
          if ("min_attendance_pct".equals(k) && v != null) {
              try { minRequiredPct = Double.parseDouble(v.trim()); } catch (Exception ignored) {}
          }
      }
      rsC.close();
      stC.close();
  } catch (Exception e) {}

  // Load student's registered parent details & language (Read-Only for students)
  String studentParentName = "";
  String studentParentEmail = "";
  String studentParentPhone = "";
  String studentParentLang = "English";
  String studentDepartment = "Master of Computer Applications";

  try {
      PreparedStatement psStu = con.prepareStatement(
          "SELECT parent_name, parent_email, parent_phone, preferred_language, department FROM students WHERE id=?");
      psStu.setInt(1, studentId);
      ResultSet rsStu = psStu.executeQuery();
      if (rsStu.next()) {
          studentParentName = rsStu.getString("parent_name") != null ? rsStu.getString("parent_name") : "";
          studentParentEmail = rsStu.getString("parent_email") != null ? rsStu.getString("parent_email") : "";
          studentParentPhone = rsStu.getString("parent_phone") != null ? rsStu.getString("parent_phone") : "";
          studentParentLang = rsStu.getString("preferred_language") != null ? rsStu.getString("preferred_language") : "English";
          if (rsStu.getString("department") != null && !rsStu.getString("department").trim().isEmpty()) {
              studentDepartment = rsStu.getString("department");
          }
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
  boolean isEligible = totalAll == 0 || overallPct >= minRequiredPct;
  int overallClassesNeeded = 0;
  if (totalAll > 0 && overallPct < minRequiredPct && minRequiredPct < 100.0) {
      overallClassesNeeded = (int) Math.ceil((minRequiredPct * totalAll - 100.0 * presentAll) / (100.0 - minRequiredPct));
      if (overallClassesNeeded < 0) overallClassesNeeded = 0;
  }

  // Monthly Attendance Breakdown
  List<Map<String, String>> monthlySummary = new ArrayList<>();
  try {
      PreparedStatement psMon = con.prepareStatement(
          "SELECT DATE_FORMAT(date, '%Y-%m') AS ym, DATE_FORMAT(date, '%b %Y') AS mlabel, " +
          "COUNT(*) AS tot, SUM(status='P') AS pres FROM attendance WHERE student_id=? " +
          "GROUP BY ym, mlabel ORDER BY ym DESC");
      psMon.setInt(1, studentId);
      ResultSet rsMon = psMon.executeQuery();
      while (rsMon.next()) {
          Map<String, String> mm = new HashMap<>();
          int mt = rsMon.getInt("tot");
          int mp = rsMon.getInt("pres");
          double mpct = mt > 0 ? (mp * 100.0 / mt) : 0.0;
          mm.put("label", rsMon.getString("mlabel"));
          mm.put("tot", String.valueOf(mt));
          mm.put("pres", String.valueOf(mp));
          mm.put("abs", String.valueOf(mt - mp));
          mm.put("pct", String.format("%.1f", mpct));
          mm.put("ok", mpct >= minRequiredPct ? "true" : "false");
          monthlySummary.add(mm);
      }
      rsMon.close(); psMon.close();
  } catch (Exception e) {}

  // Build Subject-Wise Attendance Drops map (preserves all curriculum subjects + any recorded subject)
  Map<String, String> subjectFacultyMap = new LinkedHashMap<>();
  Map<String, int[]> subjectCounts = new LinkedHashMap<>(); // [total, present, absent]
  Map<String, List<Map<String, String>>> subjectDrops = new LinkedHashMap<>();
  try {
      PreparedStatement psSubList = con.prepareStatement("SELECT subject_name, faculty_name FROM subjects WHERE department=? ORDER BY subject_name");
      psSubList.setString(1, studentDepartment);
      ResultSet rsSubList = psSubList.executeQuery();
      while (rsSubList.next()) {
          String sNameKey = rsSubList.getString("subject_name");
          String fNameVal = rsSubList.getString("faculty_name") != null ? rsSubList.getString("faculty_name") : "Course Faculty";
          subjectFacultyMap.put(sNameKey, fNameVal);
          subjectCounts.put(sNameKey, new int[]{0, 0, 0});
          subjectDrops.put(sNameKey, new ArrayList<Map<String, String>>());
      }
      rsSubList.close();
      psSubList.close();

      PreparedStatement psSubAtt = con.prepareStatement(
          "SELECT subject, date, status, marked_by, COALESCE(capture_mode, 'Manual') AS cap_mode " +
          "FROM attendance WHERE student_id=? ORDER BY date DESC, id DESC");
      psSubAtt.setInt(1, studentId);
      ResultSet rsSubAtt = psSubAtt.executeQuery();
      while (rsSubAtt.next()) {
          String sNameKey = rsSubAtt.getString("subject");
          if (sNameKey == null) continue;
          if (!subjectCounts.containsKey(sNameKey)) {
              subjectFacultyMap.put(sNameKey, "Course Faculty");
              subjectCounts.put(sNameKey, new int[]{0, 0, 0});
              subjectDrops.put(sNameKey, new ArrayList<Map<String, String>>());
          }
          int[] c = subjectCounts.get(sNameKey);
          String stVal = rsSubAtt.getString("status");
          c[0]++;
          if ("P".equalsIgnoreCase(stVal)) c[1]++;
          else c[2]++;

          Map<String, String> rec = new HashMap<>();
          rec.put("date", rsSubAtt.getString("date"));
          rec.put("status", stVal);
          rec.put("marked_by", rsSubAtt.getString("marked_by") != null ? rsSubAtt.getString("marked_by") : "Faculty");
          rec.put("cap_mode", rsSubAtt.getString("cap_mode") != null ? rsSubAtt.getString("cap_mode") : "Manual");
          subjectDrops.get(sNameKey).add(rec);
      }
      rsSubAtt.close();
      psSubAtt.close();
  } catch (Exception e) {}

  // Order subjects so conducted subjects appear first, then alphabetical
  List<String> sortedSubjects = new ArrayList<>(subjectCounts.keySet());
  Collections.sort(sortedSubjects, new Comparator<String>() {
      public int compare(String a, String b) {
          int totA = subjectCounts.get(a)[0];
          int totB = subjectCounts.get(b)[0];
          if ((totA > 0) != (totB > 0)) return totB > 0 ? 1 : -1;
          return a.compareToIgnoreCase(b);
      }
  });
  int conductedSubCount = 0;
  for (String sK : sortedSubjects) { if (subjectCounts.get(sK)[0] > 0) conductedSubCount++; }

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

    .subject-cards-grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(360px, 1fr));
      gap: 1rem;
    }

    .subject-card-tile {
      background: #ffffff;
      border: 1.5px solid #e2e8f0;
      border-radius: 12px;
      padding: 1rem 1.15rem;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      gap: 0.7rem;
      transition: border-color 0.2s ease, box-shadow 0.2s ease;
    }

    .subject-card-tile:hover {
      border-color: #93c5fd;
      box-shadow: 0 6px 16px -4px rgba(37, 99, 235, 0.1);
    }

    .subject-card-tile.has-classes {
      border-color: #cbd5e1;
    }

    details.subject-drop-inner {
      border-top: 1px dashed #e2e8f0;
      padding-top: 0.6rem;
    }

    details.subject-drop-inner summary {
      list-style: none;
      cursor: pointer;
      display: flex;
      justify-content: space-between;
      align-items: center;
      font-size: 0.78rem;
      font-weight: 700;
      color: var(--primary);
      user-select: none;
    }

    details.subject-drop-inner summary::-webkit-details-marker {
      display: none;
    }

    details.subject-drop-inner summary .drop-chevron {
      transition: transform 0.2s ease;
    }

    details.subject-drop-inner[open] summary .drop-chevron {
      transform: rotate(180deg);
    }

    .sub-filter-tabs {
      display: inline-flex;
      background: #ffffff;
      border: 1px solid #bfdbfe;
      border-radius: 8px;
      padding: 2px;
      gap: 2px;
    }

    .sub-filter-tab {
      border: none;
      background: transparent;
      padding: 0.3rem 0.7rem;
      border-radius: 6px;
      font-size: 0.76rem;
      font-weight: 700;
      color: #475569;
      cursor: pointer;
    }

    .sub-filter-tab.active {
      background: var(--primary);
      color: #ffffff;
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
                <i class="fa-solid fa-book-bookmark"></i> Department: <strong><%= studentDepartment %></strong>
              </span>
              <span class="meta-chip">
                <i class="fa-regular fa-calendar-check"></i> Institution: <strong><%= institutionName %></strong>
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
              College Academic Regulation (Minimum <%= String.format("%.0f", minRequiredPct) %>% Requirement)
            </span>
            <h2 style="font-size:1.3rem; font-weight:800; margin-top:0.45rem; color:<%= isEligible ? "#065f46" : "#991b1b" %>;">
              <i class="fa-solid <%= isEligible ? "fa-circle-check" : "fa-triangle-exclamation" %>"></i>
              <%= totalAll == 0 ? "No Lectures Conducted Yet" : (isEligible ? "Eligible for Semester Examinations" : "Attendance Shortage Warning") %>
            </h2>
            <p style="font-size:0.88rem; color:var(--text-muted); margin-top:0.25rem;">
              <% if (totalAll == 0) { %>
                Your percentage updates dynamically as soon as course faculty conduct sessions.
              <% } else if (isEligible) { %>
                Your cumulative attendance (<%= String.format("%.1f", overallPct) %>%) meets the <%= String.format("%.0f", minRequiredPct) %>% institutional requirement.
              <% } else { %>
                Your attendance is below <%= String.format("%.0f", minRequiredPct) %>%.
                <% if (overallClassesNeeded > 0) { %>
                  Attend the next <strong><%= overallClassesNeeded %> consecutive lecture(s)</strong> to reach <%= String.format("%.0f", minRequiredPct) %>% eligibility.
                <% } %>
              <% } %>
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

    <!-- Registered Parent / Guardian Contact Card (Read-Only) -->
    <div class="card" style="margin-bottom:1.5rem; border:1.5px solid #cbd5e1; box-shadow:0 2px 6px rgba(0,0,0,0.03);">
      <div class="card-header" style="background:#f8fafc; border-bottom:1px solid #e2e8f0; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.75rem;">
        <div>
          <h2 style="font-size:1.1rem; color:#0f172a; margin:0;">
            <i class="fa-solid fa-envelope-open-text" style="color:var(--primary);"></i> Registered Parent / Guardian Notification Details
          </h2>
          <p style="font-size:0.8rem; color:var(--text-muted); margin:0.2rem 0 0 0;">
            <i class="fa-solid fa-lock" style="color:#64748b;"></i> Read-Only — Contact your Faculty Advisor or HOD to register or update parent details.
          </p>
        </div>
        <div>
          <span class="badge" style="background:#eff6ff; color:#1e40af; border:1px solid #bfdbfe; font-size:0.78rem;">
            Alert Language: <strong><%= studentParentLang %></strong>
          </span>
        </div>
      </div>
      <div class="card-body" style="padding:1.25rem 1.75rem;">
        <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(210px, 1fr)); gap:1rem;">
          <div style="background:#f8fafc; border:1px solid #e2e8f0; border-radius:8px; padding:0.85rem 1rem;">
            <div style="font-size:0.74rem; font-weight:700; color:#64748b; text-transform:uppercase; margin-bottom:0.25rem;">
              <i class="fa-solid fa-user-shield" style="color:#7c3aed;"></i> Parent / Guardian Name
            </div>
            <div style="font-size:0.95rem; font-weight:700; color:#0f172a;">
              <%= !studentParentName.isEmpty() ? studentParentName : "<span style='color:#94a3b8; font-style:italic; font-weight:500;'>Not registered yet</span>" %>
            </div>
          </div>

          <div style="background:#f8fafc; border:1px solid #e2e8f0; border-radius:8px; padding:0.85rem 1rem;">
            <div style="font-size:0.74rem; font-weight:700; color:#64748b; text-transform:uppercase; margin-bottom:0.25rem;">
              <i class="fa-solid fa-phone" style="color:var(--success);"></i> Parent Mobile (SMS)
            </div>
            <div style="font-size:0.95rem; font-weight:700; color:#0f172a;">
              <%= !studentParentPhone.isEmpty() ? studentParentPhone : "<span style='color:#94a3b8; font-style:italic; font-weight:500;'>Not registered yet</span>" %>
            </div>
          </div>

          <div style="background:#f8fafc; border:1px solid #e2e8f0; border-radius:8px; padding:0.85rem 1rem;">
            <div style="font-size:0.74rem; font-weight:700; color:#64748b; text-transform:uppercase; margin-bottom:0.25rem;">
              <i class="fa-solid fa-envelope" style="color:var(--primary);"></i> Parent Email (Notice)
            </div>
            <div style="font-size:0.95rem; font-weight:700; color:#0f172a; word-break:break-all;">
              <%= !studentParentEmail.isEmpty() ? studentParentEmail : "<span style='color:#94a3b8; font-style:italic; font-weight:500;'>Not registered yet</span>" %>
            </div>
          </div>

          <div style="background:#f8fafc; border:1px solid #e2e8f0; border-radius:8px; padding:0.85rem 1rem;">
            <div style="font-size:0.74rem; font-weight:700; color:#64748b; text-transform:uppercase; margin-bottom:0.25rem;">
              <i class="fa-solid fa-language" style="color:#2563eb;"></i> Notice Language
            </div>
            <div style="font-size:0.95rem; font-weight:700; color:#0f172a;">
              <%= studentParentLang %>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Subject-Wise Attendance Drops & Percentages (Structured 2-Column Card Grid) -->
    <div class="card" style="margin-bottom:1.5rem; border:1.5px solid #cbd5e1;">
      <div class="card-header" style="background:#f8fafc; border-bottom:1.5px solid #e2e8f0; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.75rem;">
        <div>
          <h2 style="margin:0; color:#0f172a;"><i class="fa-solid fa-layer-group" style="color:var(--primary);"></i> Subject-Wise Attendance Breakdown</h2>
          <p style="font-size:0.8rem; color:#64748b; margin:0.2rem 0 0 0;">
            Track attendance rate per subject and expand any subject drop to inspect lecture dates.
          </p>
        </div>
        <div style="display:flex; align-items:center; gap:0.65rem; flex-wrap:wrap;">
          <div class="sub-filter-tabs">
            <button type="button" class="sub-filter-tab active" onclick="filterSubjectCards('ALL', this)">All Subjects (<%= sortedSubjects.size() %>)</button>
            <button type="button" class="sub-filter-tab" onclick="filterSubjectCards('ACTIVE', this)">Active Only (<%= conductedSubCount %>)</button>
          </div>
        </div>
      </div>
      <div class="card-body" style="padding:1.25rem 1.5rem; background:#f8fafc;">
        <% if (sortedSubjects.isEmpty()) { %>
          <div style="text-align:center; padding:1.5rem; color:var(--text-muted); font-size:0.9rem;">
            No curriculum subjects registered yet for <%= studentDepartment %>.
          </div>
        <% } else { %>
          <div class="subject-cards-grid" id="subjectCardsGrid">
            <% for (String subName : sortedSubjects) {
                 int[] cnt = subjectCounts.get(subName);
                 int sTot = cnt[0];
                 int sPres = cnt[1];
                 int sAbs = cnt[2];
                 double sPct = sTot > 0 ? (sPres * 100.0 / sTot) : 0.0;
                 String sFac = subjectFacultyMap.getOrDefault(subName, "Course Faculty");
                 List<Map<String, String>> drops = subjectDrops.get(subName);
                 int subNeeded = 0;
                 if (sTot > 0 && sPct < minRequiredPct && minRequiredPct < 100.0) {
                     subNeeded = (int) Math.ceil((minRequiredPct * sTot - 100.0 * sPres) / (100.0 - minRequiredPct));
                     if (subNeeded < 0) subNeeded = 0;
                 }
                 String barColor = sTot == 0 ? "#cbd5e1" : (sPct >= minRequiredPct ? "#10b981" : (sPct >= (minRequiredPct - 15.0) ? "#f59e0b" : "#ef4444"));
                 String pillBg = sTot == 0 ? "#f1f5f9" : (sPct >= minRequiredPct ? "#ecfdf5" : (sPct >= (minRequiredPct - 15.0) ? "#fffbeb" : "#fff1f2"));
                 String pillColor = sTot == 0 ? "#475569" : (sPct >= minRequiredPct ? "#065f46" : (sPct >= (minRequiredPct - 15.0) ? "#b45309" : "#be123c"));
                 String pillBorder = sTot == 0 ? "#cbd5e1" : (sPct >= minRequiredPct ? "#a7f3d0" : (sPct >= (minRequiredPct - 15.0) ? "#fde68a" : "#fecdd3"));
            %>
              <div class="subject-card-tile <%= sTot > 0 ? "has-classes" : "" %>" data-conducted="<%= sTot > 0 ? "1" : "0" %>">
                <div style="display:flex; justify-content:space-between; align-items:flex-start; gap:0.75rem;">
                  <div>
                    <div style="font-size:1.02rem; font-weight:800; color:#0f172a;"><%= subName %></div>
                    <div style="font-size:0.78rem; color:#64748b; margin-top:0.15rem;">
                      <i class="fa-solid fa-chalkboard-user" style="color:var(--primary);"></i> <%= sFac %>
                    </div>
                  </div>
                  <span style="display:inline-flex; align-items:center; padding:0.3rem 0.75rem; border-radius:99px; font-size:0.84rem; font-weight:800; background:<%= pillBg %>; color:<%= pillColor %>; border:1px solid <%= pillBorder %>; white-space:nowrap;">
                    <%= sTot > 0 ? (String.format("%.1f", sPct) + "%") : "Not Started" %>
                  </span>
                </div>

                <div>
                  <div style="display:flex; justify-content:space-between; font-size:0.76rem; font-weight:700; margin-bottom:0.35rem;">
                    <% if (sTot > 0) { %>
                      <span style="color:#334155;"><strong style="color:#059669;"><%= sPres %></strong> Attended / <strong><%= sTot %></strong> Conducted</span>
                      <span style="color:<%= sAbs > 0 ? "#dc2626" : "#64748b" %>;"><%= sAbs %> Missed</span>
                    <% } else { %>
                      <span style="color:#94a3b8;">0 Attended / 0 Conducted</span>
                      <span style="color:#94a3b8;">Pending</span>
                    <% } %>
                  </div>
                  <div style="width:100%; height:8px; background:#e2e8f0; border-radius:99px; overflow:hidden;">
                    <div style="height:100%; width:<%= String.format(java.util.Locale.US, "%.1f", sTot > 0 ? sPct : 0.0) %>%; background:<%= barColor %>; border-radius:99px;"></div>
                  </div>
                </div>

                <details class="subject-drop-inner">
                  <summary>
                    <span>
                      <% if (sTot > 0 && sPct < minRequiredPct && subNeeded > 0) { %>
                        <span style="color:#b91c1c;"><i class="fa-solid fa-triangle-exclamation"></i> Attend +<%= subNeeded %> class<%= subNeeded > 1 ? "es" : "" %> for <%= String.format("%.0f", minRequiredPct) %>%</span>
                      <% } else if (sTot > 0) { %>
                        <span style="color:#059669;"><i class="fa-solid fa-circle-check"></i> Meets <%= String.format("%.0f", minRequiredPct) %>% Target</span>
                      <% } else { %>
                        <span style="color:#64748b;">Lecture Drops (0)</span>
                      <% } %>
                    </span>
                    <span style="display:inline-flex; align-items:center; gap:0.3rem;">
                      View Drops (<%= sTot %>) <i class="fa-solid fa-chevron-down drop-chevron"></i>
                    </span>
                  </summary>

                  <div style="margin-top:0.65rem; max-height:200px; overflow-y:auto;">
                    <% if (drops == null || drops.isEmpty()) { %>
                      <div style="text-align:center; padding:0.6rem; color:#94a3b8; font-size:0.78rem;">
                        No lectures conducted for <strong><%= subName %></strong> yet.
                      </div>
                    <% } else { %>
                      <table class="custom-table" style="font-size:0.78rem; margin-bottom:0;">
                        <thead>
                          <tr>
                            <th style="padding:0.45rem 0.5rem;">Date</th>
                            <th style="padding:0.45rem 0.5rem;">Mode</th>
                            <th style="padding:0.45rem 0.5rem; text-align:right;">Status</th>
                          </tr>
                        </thead>
                        <tbody>
                          <% for (Map<String, String> rec : drops) {
                               boolean isP = "P".equalsIgnoreCase(rec.get("status"));
                          %>
                            <tr>
                              <td style="padding:0.4rem 0.5rem;"><strong><%= rec.get("date") %></strong></td>
                              <td style="padding:0.4rem 0.5rem; color:#64748b;"><%= rec.get("cap_mode") %></td>
                              <td style="padding:0.4rem 0.5rem; text-align:right;">
                                <span class="badge <%= isP ? "badge-present" : "badge-absent" %>" style="font-size:0.7rem;">
                                  <%= isP ? "Present" : "Absent" %>
                                </span>
                              </td>
                            </tr>
                          <% } %>
                        </tbody>
                      </table>
                    <% } %>
                  </div>
                </details>
              </div>
            <% } %>
          </div>
          <script>
            function filterSubjectCards(mode, btn) {
              document.querySelectorAll('.sub-filter-tab').forEach(b => b.classList.remove('active'));
              btn.classList.add('active');
              document.querySelectorAll('#subjectCardsGrid .subject-card-tile').forEach(card => {
                if (mode === 'ACTIVE') {
                  card.style.display = card.getAttribute('data-conducted') === '1' ? 'flex' : 'none';
                } else {
                  card.style.display = 'flex';
                }
              });
            }
          </script>
        <% } %>
      </div>
    </div>

    <!-- Monthly Attendance Report -->
    <% if (!monthlySummary.isEmpty()) { %>
    <div class="card" style="margin-bottom:1.5rem;">
      <div class="card-header" style="background:#f8fafc; border-bottom:1px solid #e2e8f0;">
        <h2 style="margin:0;"><i class="fa-solid fa-calendar-days" style="color:var(--primary);"></i> Monthly Attendance Report</h2>
        <span style="font-size:0.8rem; color:var(--text-muted); font-weight:600;">Target: &ge; <%= String.format("%.0f", minRequiredPct) %>%</span>
      </div>
      <div class="table-responsive">
        <table class="custom-table">
          <thead>
            <tr>
              <th>Month</th>
              <th>Conducted</th>
              <th>Attended</th>
              <th>Missed</th>
              <th>Percentage</th>
              <th style="text-align:right;">Status</th>
            </tr>
          </thead>
          <tbody>
            <% for (Map<String, String> mm : monthlySummary) {
                 boolean mok = "true".equals(mm.get("ok"));
            %>
            <tr>
              <td><strong><%= mm.get("label") %></strong></td>
              <td><%= mm.get("tot") %></td>
              <td><span class="badge badge-present"><%= mm.get("pres") %></span></td>
              <td><span class="badge badge-absent"><%= mm.get("abs") %></span></td>
              <td><strong style="color:<%= mok ? "var(--success)" : "var(--danger)" %>;"><%= mm.get("pct") %>%</strong></td>
              <td style="text-align:right;">
                <span class="badge <%= mok ? "badge-present" : "badge-absent" %>"><%= mok ? "On Track" : "Low" %></span>
              </td>
            </tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>
    <% } %>

    <!-- Attendance History Ledger with Integrated Filter Controls -->
    <div class="card">
      <div class="card-header" style="background:#f8fafc; border-bottom:1px solid #e2e8f0; display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.75rem;">
        <div>
          <h2 style="margin:0;"><i class="fa-solid fa-clock-rotate-left" style="color:var(--primary);"></i> Verified Lecture History Ledger</h2>
          <span style="font-size:0.78rem; color:var(--text-muted); font-weight:600;">Recorded officially by course faculty</span>
        </div>
        <form method="get" style="display:flex; align-items:center; gap:0.55rem; flex-wrap:wrap;">
          <select name="subject_filter" class="form-control" style="width:175px; height:36px; padding:0.25rem 0.6rem; font-size:0.82rem; background:#fff;" onchange="this.form.submit()">
            <option value="ALL" <%= "ALL".equalsIgnoreCase(subjectFilter) ? "selected" : "" %>>All Subjects</option>
            <% for (String sOpt : sortedSubjects) { %>
              <option value="<%= sOpt %>" <%= sOpt.equalsIgnoreCase(subjectFilter) ? "selected" : "" %>><%= sOpt %></option>
            <% } %>
          </select>
          <input type="date" name="from_date" class="form-control" style="width:142px; height:36px; padding:0.25rem 0.5rem; font-size:0.82rem; background:#fff;" value="<%= fromDate != null ? fromDate : "" %>" title="From Date">
          <input type="date" name="to_date" class="form-control" style="width:142px; height:36px; padding:0.25rem 0.5rem; font-size:0.82rem; background:#fff;" value="<%= toDate != null ? toDate : "" %>" title="To Date">
          <button type="submit" class="btn btn-primary btn-sm" style="height:36px;">
            <i class="fa-solid fa-magnifying-glass"></i> Filter
          </button>
          <% if ((fromDate != null && !fromDate.isEmpty()) || !"ALL".equalsIgnoreCase(subjectFilter)) { %>
            <a href="student_home.jsp" class="btn btn-outline btn-sm" style="height:36px; display:inline-flex; align-items:center;">Reset</a>
          <% } %>
        </form>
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
                boolean hasDateRange = (fromDate != null && !fromDate.trim().isEmpty() && toDate != null && !toDate.trim().isEmpty());
                boolean hasSubFilter = (subjectFilter != null && !"ALL".equalsIgnoreCase(subjectFilter.trim()));
                String q = "SELECT a.date, a.subject, a.status, a.marked_by " +
                           "FROM attendance a WHERE a.student_id=? ";
                if (hasDateRange) {
                  q += "AND a.date BETWEEN ? AND ? ";
                }
                if (hasSubFilter) {
                  q += "AND a.subject = ? ";
                }
                q += "ORDER BY a.date DESC, a.subject ASC";

                PreparedStatement psHist = con.prepareStatement(q);
                int hIdx = 1;
                psHist.setInt(hIdx++, studentId);
                if (hasDateRange) {
                  psHist.setString(hIdx++, fromDate);
                  psHist.setString(hIdx++, toDate);
                }
                if (hasSubFilter) {
                  psHist.setString(hIdx++, subjectFilter);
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
