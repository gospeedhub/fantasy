class WeeklyEmailTemplateService {
  /**
   * Generate HTML email template with dynamic data
   * @param {Object} emailData - Email data object
   * @param {string} displayName - User's display name
   * @return {string} HTML email content
   */
  generateHTMLTemplate(emailData, displayName) {
    const greeting = displayName || "Manager";
    const hasTeam = Array.isArray(emailData.players) && emailData.players.length > 0;

    return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>GoSpeed Hub Weekly Summary</title>
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, sans-serif;
      background-color: #f0f2f5;
      margin: 0;
      padding: 20px;
    }

    .email-container {
      max-width: 650px;
      margin: 0 auto;
      background-color: #ffffff;
      border-radius: 12px;
      overflow: hidden;
      box-shadow: 0 4px 16px rgba(0,0,0,0.08);
    }

    .email-header {
      background: #1e3c72;
      padding: 25px 20px;
      text-align: center;
      color: white;
    }

    .logo {
      font-size: 26px;
      font-weight: bold;
      margin: 0;
      letter-spacing: -0.5px;
    }

    .week-info {
      background: rgba(255,255,255,0.1);
      padding: 8px 12px;
      margin-top: 12px;
      border-radius: 6px;
      font-size: 14px;
      text-align: center;
    }

    .content-section {
      padding: 25px;
    }

    .greeting {
      font-size: 20px;
      font-weight: 600;
      color: #1a202c;
      margin: 0 0 12px 0;
    }

    .intro-text {
      font-size: 15px;
      color: #4a5568;
      line-height: 1.6;
      margin: 0 0 20px 0;
    }

    .stats-grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(140px, 1fr));
      gap: 15px;
      margin: 20px 0;
    }

    .stat-card {
      background: #f9fafb;
      padding: 14px;
      border-radius: 8px;
      text-align: center;
      border: 1px solid #e2e8f0;
    }

    .stat-number {
      font-size: 22px;
      font-weight: bold;
      color: #2d3748;
      margin: 0 0 5px 0;
    }

    .stat-label {
      font-size: 12px;
      color: #718096;
      text-transform: uppercase;
      font-weight: 500;
    }

    .section-title {
      font-size: 17px;
      font-weight: 600;
      color: #2d3748;
      margin: 25px 0 12px 0;
      padding-bottom: 6px;
      border-bottom: 2px solid #e2e8f0;
    }

    /* Team Performance Table */
    .performance-table {
      width: 100%;
      border-collapse: collapse;
      margin: 10px 0 20px 0;
      font-size: 14px;
    }

    .performance-table th, .performance-table td {
      border: 1px solid #e2e8f0;
      padding: 8px 10px;
      text-align: left;
    }

    .performance-table th {
      background: #f7fafc;
      font-weight: 600;
      color: #2d3748;
    }

    .performance-table td:last-child {
      text-align: right;
      font-weight: 600;
      color: #2f855a;
    }

    /* Matches Table - New Premier League Style */
    .matches-table {
      width: 100%;
      border-collapse: collapse;
      margin: 0;
      font-size: 14px;
    }

    .day-header {
      text-align: center;
      color: #000000;
      font-size: 15px;
      font-weight: 500;
      padding: 15px 0 10px 0;
    }

    .matches-table td {
      padding: 10px 5px;
      vertical-align: middle;
      border-top: 1px solid #e2e8f0;
      border-bottom: 1px solid #e2e8f0;
    }

    .matches-table .team-home {
      text-align: right;
      color: #000000;
      font-weight: 400;
      width: 35%;
    }

    .matches-table .team-away {
      text-align: left;
      color: #000000;
      font-weight: 400;
      width: 35%;
    }

    .matches-table .match-time {
      text-align: center;
      color: #000000;
      font-weight: 500;
      width: 10%;
    }

    .matches-table .badge-cell {
      text-align: center;
      width: 10%;
    }

    .matches-table .team-badge {
      width: 28px;
      height: 28px;
      object-fit: contain;
      vertical-align: middle;
    }

    .footer {
      background-color: #f7fafc;
      padding: 18px;
      text-align: center;
      border-top: 1px solid #e2e8f0;
    }

    .footer a {
      color: #4a5568;
      text-decoration: none;
      font-size: 13px;
      font-weight: 500;
    }

    .footer-text {
      font-size: 12px;
      color: #718096;
      margin: 6px 0;
    }

    .footer-logo {
      height: 30px;
      width: auto;
      max-width: 30px;
      margin-bottom: 10px;
      display: block;
      margin-left: auto;
      margin-right: auto;
    }

    @media print {
      body { background: white; padding: 0; }
      .email-container { box-shadow: none; border: 1px solid #000; }
    }
  </style>
</head>
<body>
  <div class="email-container">
    <!-- Header -->
    <div class="email-header">
      <h1 class="logo">GoSpeed Hub</h1>
      <div class="week-info">
        <strong>Gameweek ${emailData.gameweek} Summary</strong>
        <!-- <br>${emailData.gameweekDates} • Premier League -->
      </div>
    </div>

    <!-- Main Content -->
    <div class="content-section">
      <h2 class="greeting">Hello ${greeting},</h2>
      <p class="intro-text">
        ${hasTeam
        ? "Another exciting gameweek is complete! Here&#8217;s a breakdown of your team&#8217;s performance, points and upcoming fixtures."
        : "Another exciting gameweek is complete! Here&#8217;s a breakdown of your points and upcoming fixtures."
      }
      </p>

      <!-- Performance Stats -->
      <h3 class="section-title">Points Breakdown</h3>
      <div class="stats-grid">
        <div class="stat-card"><div class="stat-number">${emailData.weeklyPoints}</div><div class="stat-label">Points This Week</div></div>
        <div class="stat-card"><div class="stat-number">${emailData.totalPoints.toLocaleString()}</div><div class="stat-label">Total Points</div></div>
        <div class="stat-card"><div class="stat-number">${emailData.weeklyPosition}</div><div class="stat-label">Weekly Position</div></div>
        <div class="stat-card"><div class="stat-number">${emailData.rankChange}</div><div class="stat-label">Rank Change</div></div>
      </div>

      ${hasTeam ? `
      <!-- Team Performance -->
      <h3 class="section-title">Your Squad Performance</h3>
      <table class="performance-table">
        <tr><th>Player</th><th>Points</th></tr>
        ${emailData.players.map((player) => `
          <tr><td>${player.name}${player.isCaptain ? " (C)" : ""}${player.isViceCaptain ? " (VC)" : ""}</td><td>${player.points}</td></tr>
        `).join("")}
      </table>
      ` : ``}

      <!-- Upcoming Matches -->
      <h3 class="section-title" style="text-align:center; color:#000000; font-size: 24px; border-bottom:none; margin-bottom:0; padding-bottom: 0;">Next Gameweek Matches</h3>
      ${emailData.fixtures.map((group) => `
        <div class="day-header">${group.day}</div>
        <table class="matches-table">
          ${group.matches.map((match) => `
            <tr>
              <td class="team-home">${match.homeTeam}</td>
              <td class="badge-cell">
                ${match.homeTeamLogo ? `<img src="${match.homeTeamLogo}" alt="${match.homeTeam}" class="team-badge">` : ''}
              </td>
              <td class="match-time">${match.kickoffTime}</td>
              <td class="badge-cell">
                ${match.awayTeamLogo ? `<img src="${match.awayTeamLogo}" alt="${match.awayTeam}" class="team-badge">` : ''}
              </td>
              <td class="team-away">${match.awayTeam}</td>
            </tr>
          `).join("")}
        </table>
      `).join("")}
    </div>

    <!-- Footer -->
    <div class="footer">
      <img src="https://firebasestorage.googleapis.com/v0/b/gospeed-hub.firebasestorage.app/o/icon.png?alt=media" alt="GoSpeed Hub Logo" class="footer-logo">
      <a href="#">Unsubscribe</a>
      <div class="footer-text">
        You're receiving this because you are subscribed to weekly performance summaries from GoSpeed Hub.
      </div>
      <div class="footer-text">
        © ${new Date().getFullYear()} GoSpeed Hub. All rights reserved.
      </div>
    </div>
  </div>
</body>
</html>`;
  }

  /**
   * Generate plain text version of the email
   * @param {Object} emailData - Email data object
   * @param {string} displayName - User's display name
   * @return {string} Plain text email content
   */
  generateTextVersion(emailData, displayName) {
    const greeting = displayName || "Manager";
    const hasTeam = Array.isArray(emailData.players) && emailData.players.length > 0;

    const squadSection = hasTeam
      ? `\nTeam: ${emailData.teamName}\n${emailData.players.map((p) => `${p.name}${p.isCaptain ? " (C)" : ""}${p.isViceCaptain ? " (VC)" : ""}: ${p.points} pts`).join("\n")}\n`
      : ``;

    const introText = hasTeam
      ? `Another exciting gameweek is complete! Here's a breakdown of your team's performance, points and the upcoming fixtures.`
      : `Another exciting gameweek is complete! Here's a breakdown of your points and the upcoming fixtures.`;

    return `
Hello ${greeting},

Gameweek ${emailData.gameweek} Summary - ${emailData.gameweekDates}

${introText}

Your Performance:
- Points This Week: ${emailData.weeklyPoints}
- Total Points: ${emailData.totalPoints.toLocaleString()}
- League Position: ${emailData.leaguePosition}
- Rank Change: ${emailData.rankChange}
${squadSection}
Next Gameweek ${emailData.nextGameweek}:
${emailData.fixtures.map((f) => `${f.homeTeam} vs ${f.awayTeam} - ${f.kickoff}`).join("\n")}

    Unsubscribe: #

© ${new Date().getFullYear()} GoSpeed Hub. All rights reserved.
    `.trim();
  }
}

module.exports = WeeklyEmailTemplateService;
