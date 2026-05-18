const admin = require('firebase-admin');
const appConfig = require("../config/app_config");
const FixtureProcessingService = require("./FixtureProcessingService");

class WeeklyEmailDataService {
  constructor() {
    this.db = admin.firestore();
    this.fixtureService = new FixtureProcessingService();
  }

  /**
   * Generate complete email data for a user
   * @param {string} userId - User ID
   * @param {number} gameweek - Current gameweek
   * @returns {Object} Complete email data object
   */
  async generateEmailDataForUser(userId, gameweek) {
    try {
      // Get user data from userPoints collection (NEW APPROACH)
      const userPointsData = await this.getUserPointsData(userId);
      if (!userPointsData) {
        console.error(`[ERROR] User points data not found for ${userId}`);
        return null;
      }

      // Get weekly stats from gameweekBreakdown
      const weeklyStats = await this.getWeeklyStats(userId, gameweek);

      // Get team performance (keep for player details)
      const teamPerformance = await this.getTeamPerformance(userId, gameweek);

      // Get upcoming fixtures
      const upcomingFixtures = await this.getUpcomingFixtures(gameweek + 1);

      return {
        // User Personalization
        displayName: userPointsData.displayName || "Manager",
        email: userPointsData.email || "unknown@example.com",

        // Gameweek Info
        gameweek: gameweek,
        gameweekDates: await this.formatGameweekDates(gameweek),

        // User Stats (NEW: Using userPoints data)
        weeklyPoints: weeklyStats.weeklyPoints || 0,
        totalPoints: userPointsData.totalPoints || 0,
        weeklyPosition: weeklyStats.weeklyPosition || "0", // CHANGED: weekly position instead of league position
        rankChange: weeklyStats.rankChange || "0",

        // Team Performance
        teamName: userPointsData.teamName || "No Team",
        players: teamPerformance.players || [],

        // Upcoming Fixtures
        nextGameweek: gameweek + 1,
        nextGameweekDates: await this.formatGameweekDates(gameweek + 1),
        fixtures: upcomingFixtures || [],

        // Unsubscribe link
        unsubscribeLink: `https://gospeedhub.com/unsubscribe?token=${await this.generateUnsubscribeToken(userId)}`
      };
    } catch (error) {
      console.error(`[ERROR] Error generating email data for user ${userId}:`, error);
      return null;
    }
  }

  /**
   * Get user data from userPoints collection (NEW METHOD)
   * @param {string} userId - User ID
   * @returns {Object} User points data
   */
  async getUserPointsData(userId) {
    try {
      const userPointsDoc = await this.db.collection('userPoints').doc(userId).get();
      if (!userPointsDoc.exists) {
        console.warn(`[WARNING] User points document not found for ${userId}`);
        return null;
      }
      return userPointsDoc.data();
    } catch (error) {
      console.error(`[ERROR] Error getting user points data for ${userId}:`, error);
      return null;
    }
  }

  /**
   * Get weekly stats from gameweekBreakdown (NEW METHOD)
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @returns {Object} Weekly stats including position and rank change
   */
  async getWeeklyStats(userId, gameweek) {
    try {
      const userPointsData = await this.getUserPointsData(userId);
      if (!userPointsData || !userPointsData.gameweekBreakdown) {
        return {
          weeklyPoints: 0,
          weeklyPosition: "-",
          rankChange: "-"
        };
      }

      const gameweekData = userPointsData.gameweekBreakdown[gameweek.toString()];
      const prevGameweekData = userPointsData.gameweekBreakdown[(gameweek - 1).toString()];

      // Calculate rank change
      let rankChange = "-";
      if (gameweekData && prevGameweekData && gameweekData.rank && prevGameweekData.rank) {
        const change = prevGameweekData.rank - gameweekData.rank;
        rankChange = change > 0 ? `+${change}` : change.toString();
      }

      return {
        weeklyPoints: gameweekData?.points || 0,
        weeklyPosition: gameweekData?.rank || "-",
        rankChange: rankChange
      };
    } catch (error) {
      console.error(`[ERROR] Error getting weekly stats for ${userId}:`, error);
      return {
        weeklyPoints: 0,
        weeklyPosition: "-",
        rankChange: "-"
      };
    }
  }

  /**
   * Get user data from Firestore (LEGACY METHOD - kept for backward compatibility)
   * @param {string} userId - User ID
   * @returns {Object} User data
   */
  async getUserData(userId) {
    try {
      const userDoc = await this.db.collection('users').doc(userId).get();
      return userDoc.exists ? userDoc.data() : null;
    } catch (error) {
      console.error(`[ERROR] Error getting user data for ${userId}:`, error);
      return null;
    }
  }

  /**
   * Get team performance data for a specific gameweek
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @returns {Object} Team performance data
   */
  async getTeamPerformance(userId, gameweek) {
    try {
      // Get user's team - try both document ID formats
      const currentSeason = await this.getCurrentSeason();
      const safeSeason = currentSeason.replace(/\//g, '-');

      // First try the season-specific format: userId_season
      let teamDoc = await this.db.collection('userTeams').doc(`${userId}_${safeSeason}`).get();

      // If not found, try the simple userId format
      if (!teamDoc.exists) {
        teamDoc = await this.db.collection('userTeams').doc(userId).get();
      }
      if (!teamDoc.exists) {
        return { teamName: "No Team", weeklyPoints: 0, players: [] };
      }

      const teamData = teamDoc.data();
      const teamName = teamData.teamName || "No Team";

      // Get selected players
      const selectedPlayers = teamData.selectedPlayers || [];
      const captain = teamData.captain;
      const viceCaptain = teamData.viceCaptain;

      // Get player points for this gameweek
      const players = [];
      let weeklyPoints = 0;

      for (const playerId of selectedPlayers) {
        try {
          // Get player points for this gameweek using correct document ID format
          const currentSeason = await this.getCurrentSeason();
          const safeSeason = currentSeason.replace(/\//g, "-"); // Convert to Firestore-safe format
          const pointsDoc = await this.db
            .collection('weekly_player_points')
            .doc(`${playerId}_${gameweek}_${safeSeason}`)
            .get();

          let playerPoints = 0;
          let playerName = `Player ${playerId}`;

          if (pointsDoc.exists) {
            const pointsData = pointsDoc.data();
            playerPoints = pointsData.pointsTotal || 0; // Fixed: was points, now pointsTotal
            playerName = pointsData.playerName || playerName;
          } else {
            // If no points data, try to get player name from players collection
            try {
              const playerDoc = await this.db.collection('players').doc(playerId).get();
              if (playerDoc.exists) {
                const playerData = playerDoc.data();
                playerName = playerData.name || playerData.playerName || playerName;
              }
            } catch (playerError) {
              console.warn(`[WARNING] Could not get player name for ${playerId}:`, playerError.message);
            }
          }

          // Apply captain/vice-captain multiplier
          const isCaptain = captain === playerId;
          const isViceCaptain = viceCaptain === playerId;
          const multiplier = isCaptain ? 2 : (isViceCaptain ? 1.5 : 1);
          const finalPoints = Math.round(playerPoints * multiplier);

          players.push({
            name: playerName,
            points: finalPoints,
            isCaptain: isCaptain,
            isViceCaptain: isViceCaptain,
          });

          weeklyPoints += finalPoints;
        } catch (error) {
          console.error(`[ERROR] Error getting points for player ${playerId}:`, error);
        }
      }

      return {
        teamName,
        weeklyPoints,
        players: players.sort((a, b) => b.points - a.points), // Sort by points descending
      };
    } catch (error) {
      console.error(`[ERROR] Error getting team performance for ${userId}:`, error);
      return { teamName: "No Team", weeklyPoints: 0, players: [] };
    }
  }

  /**
   * Get current season
   * @returns {string} Current season identifier
   */
  async getCurrentSeason() {
    try {
      // Try to get from a season collection or config
      const seasonDoc = await this.db.collection('config').doc('currentSeason').get();

      if (seasonDoc.exists) {
        return seasonDoc.data().season || appConfig.getCurrentSeasonString();
      }

      // Try to get season from gameweekRankings collection
      const standingsSnapshot = await this.db
        .collection('gameweekRankings')
        .limit(1)
        .get();

      if (!standingsSnapshot.empty) {
        const standingsData = standingsSnapshot.docs[0].data();
        if (standingsData.originalSeason) {
          return standingsData.originalSeason; // e.g., Current season format
        }
        if (standingsData.season) {
          // Convert back to original season format
          return standingsData.season.replace(/-/g, '/');
        }
      }

      // Try to get season from fixtures collection
      const fixturesSnapshot = await this.db
        .collection('fixtures')
        .limit(1)
        .get();

      if (!fixturesSnapshot.empty) {
        const fixtureData = fixturesSnapshot.docs[0].data();
        if (fixtureData.season) {
          return fixtureData.season;
        }
      }

      return appConfig.getCurrentSeasonString();
    } catch (error) {
      console.error('[ERROR] Error getting current season:', error);
      return appConfig.getCurrentSeasonString(); // Fallback
    }
  }

  /**
   * Get upcoming fixtures for next gameweek
   * @param {number} gameweek - Next gameweek number
   * @returns {Array} Array of fixture objects
   */
  async getUpcomingFixtures(gameweek) {
    try {
      // Use FixtureProcessingService to get correctly normalized fixtures
      const fixtures = await this.fixtureService.getFixturesByGameweek(gameweek);

      if (!fixtures || fixtures.length === 0) {
        console.log(`[INFO] No fixtures found for gameweek ${gameweek}`);
        return [];
      }

      const processedFixtures = [];

      for (const fixture of fixtures) {
        try {
          const homeTeamName = fixture.homeTeamName || fixture.homeTeam?.name || `Team ${fixture.homeTeamId}`;
          const awayTeamName = fixture.awayTeamName || fixture.awayTeam?.name || `Team ${fixture.awayTeamId}`;
          
          // Extract logos
          const homeTeamLogo = fixture.homeTeam?.logoUrl || fixture.homeTeam?.logo || fixture.homeTeamLogo || null;
          const awayTeamLogo = fixture.awayTeam?.logoUrl || fixture.awayTeam?.logo || fixture.awayTeamLogo || null;

          let kickoffDay = "TBD";
          let kickoffTime = "TBD";
          let kickoffDateObj = null;

          if (fixture.kickoff) {
            const kickoffDate = new Date(fixture.kickoff);
            kickoffDateObj = kickoffDate;
            
            // Format Day: "Saturday 9 May"
            const weekday = kickoffDate.toLocaleDateString('en-GB', { weekday: 'long' });
            const dayNum = kickoffDate.toLocaleDateString('en-GB', { day: 'numeric' });
            const monthStr = kickoffDate.toLocaleDateString('en-GB', { month: 'long' });
            kickoffDay = `${weekday} ${dayNum} ${monthStr}`;
            
            // Format Time: "15:00"
            kickoffTime = kickoffDate.toLocaleTimeString('en-GB', {
              hour: '2-digit',
              minute: '2-digit',
            });
          }

          processedFixtures.push({
            homeTeam: homeTeamName,
            homeTeamLogo: homeTeamLogo,
            awayTeam: awayTeamName,
            awayTeamLogo: awayTeamLogo,
            kickoffDay: kickoffDay,
            kickoffTime: kickoffTime,
            kickoffDateObj: kickoffDateObj,
            matchId: fixture.matchId || fixture.id,
            status: fixture.status || 'SCHEDULED'
          });
        } catch (error) {
          console.error(`[ERROR] Error processing fixture ${fixture.id}:`, error);
        }
      }

      // Sort by kickoff date natively
      processedFixtures.sort((a, b) => {
        if (!a.kickoffDateObj && !b.kickoffDateObj) return 0;
        if (!a.kickoffDateObj) return 1;
        if (!b.kickoffDateObj) return -1;
        return a.kickoffDateObj.getTime() - b.kickoffDateObj.getTime();
      });

      // Group by day
      const groupedFixtures = [];
      let currentDay = null;
      let currentGroup = null;

      for (const fixture of processedFixtures) {
        if (fixture.kickoffDay !== currentDay) {
          currentDay = fixture.kickoffDay;
          currentGroup = {
            day: currentDay,
            matches: []
          };
          groupedFixtures.push(currentGroup);
        }
        currentGroup.matches.push(fixture);
      }

      return groupedFixtures;
    } catch (error) {
      console.error(`[ERROR] Error getting upcoming fixtures for gameweek ${gameweek}:`, error);
      return [];
    }
  }

  /**
   * Format gameweek dates
   * @param {number} gameweek - Gameweek number
   * @returns {string} Formatted date range
   */
  async formatGameweekDates(gameweek) {
    try {
      const fixtures = await this.fixtureService.getFixturesByGameweek(gameweek);

      if (fixtures && fixtures.length > 0) {
        // Find the latest kickoff
        let latestDate = new Date(fixtures[0].kickoff);

        for (const fixture of fixtures) {
          if (fixture.kickoff) {
            const kickoffDate = new Date(fixture.kickoff);
            if (kickoffDate > latestDate) latestDate = kickoffDate;
          }
        }

        // Calculate weekly range spanning 7 days ending on the latest kickoff
        const weekStartDate = new Date(latestDate);
        weekStartDate.setDate(latestDate.getDate() - 6);
        
        const startStr = weekStartDate.toLocaleDateString('en-GB', { month: 'short', day: 'numeric' });
        const endStr = latestDate.toLocaleDateString('en-GB', { month: 'short', day: 'numeric' });
        return `${startStr}-${endStr}, ${latestDate.getFullYear()}`;
      }

      // Fallback if no fixtures are found
      const currentSeason = await this.getCurrentSeason();
      const seasonYear = parseInt(currentSeason.split('/')[0]);
      const seasonStart = new Date(`${seasonYear}-08-17`);
      const gameweekStart = new Date(seasonStart);
      gameweekStart.setDate(gameweekStart.getDate() + (gameweek - 1) * 7);

      const gameweekEnd = new Date(gameweekStart);
      gameweekEnd.setDate(gameweekEnd.getDate() + 6);

      return `${gameweekStart.toLocaleDateString('en-GB', { month: 'short', day: 'numeric' })}-${gameweekEnd.toLocaleDateString('en-GB', { month: 'short', day: 'numeric' })}, ${gameweekStart.getFullYear()}`;
    } catch (error) {
      console.error(`[ERROR] Error formatting gameweek dates for ${gameweek}:`, error);
      return `Gameweek ${gameweek}`;
    }
  }

  /**
   * Get team names in batch for multiple team IDs
   * @param {Array} teamIds - Array of team IDs
   * @returns {Object} Object mapping team ID to team name
   */
  async getTeamNamesBatch(teamIds) {
    if (!teamIds || teamIds.length === 0) return {};
    const teamNames = {};
    const batchSize = 10;
    for (let i = 0; i < teamIds.length; i += batchSize) {
      const batch = teamIds.slice(i, i + batchSize);
      await Promise.all(batch.map(async (teamId) => {
        try {
          const teamDoc = await this.db.collection('teams').doc(teamId.toString()).get();
          if (teamDoc.exists) {
            const data = teamDoc.data();
            teamNames[teamId] = data.name || data.teamName || data.displayName || data.shortName || data.fullName || null;
          }
        } catch (error) {
          console.warn(`[WARNING] Could not get team name for ${teamId}:`, error.message);
        }
      }));
    }
    return teamNames;
  }

  /**
   * Get current gameweek
   * @returns {number} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      const systemConfigDoc = await this.db.collection('systemConfig').doc('gameweekConfig').get();
      if (systemConfigDoc.exists) {
        const currentGameweek = systemConfigDoc.data().currentGameweek;
        if (currentGameweek && currentGameweek > 0) return currentGameweek;
      }
      return 1;
    } catch (error) {
      console.error("[ERROR] Error getting current gameweek:", error);
      return 1;
    }
  }

  /**
   * Send weekly summaries to all users with valid email
   * @returns {Promise<Object>} Summary of execution
   */
  async sendWeeklySummaries() {
    try {
      console.log("[EMAIL] WeeklyEmailDataService: Starting weekly summary distribution...");
      const gameweek = await this.getCurrentGameweek();
      const season = await this.getCurrentSeason();

      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService(this.db);
      const isComplete = await gameweekService.isGameweekComplete(gameweek, season);

      const safeSeason = season.replace(/\//g, "-");
      const rankingsDoc = await this.db.collection("gameweekRankings").doc(`${gameweek}_${safeSeason}`).get();
      const rankingsExist = rankingsDoc.exists && rankingsDoc.data().rankings && rankingsDoc.data().rankings.length > 0;

      if (!isComplete) {
        console.log(`[EMAIL] Postponing weekly summary: matches are not yet completed.`);
        
        // Calculate dynamic schedule time: day after the last kickoff
        const fixtures = await this.fixtureService.getFixturesByGameweek(gameweek);
        const validFixtures = fixtures.filter(f => f.kickoff && !isNaN(new Date(f.kickoff).getTime()));
        
        let nextRun = new Date();
        nextRun.setDate(nextRun.getDate() + 1);
        nextRun.setHours(9, 0, 0, 0);

        if (validFixtures.length > 0) {
          let latestKickoff = new Date(validFixtures[0].kickoff);
          for (const fixture of validFixtures) {
            const kickoffDate = new Date(fixture.kickoff);
            if (kickoffDate > latestKickoff) {
              latestKickoff = kickoffDate;
            }
          }
          
          const dayAfter = new Date(latestKickoff);
          dayAfter.setDate(dayAfter.getDate() + 1);
          dayAfter.setHours(9, 0, 0, 0);
          
          if (dayAfter > new Date()) {
            nextRun = dayAfter;
          }
        }

        await this.db.collection("cronJobs").doc("send-weekly-summary").set({
          manualNextExecutionTime: admin.firestore.Timestamp.fromDate(nextRun),
          lastTriggerSource: "auto_reschedule_waiting_for_completion",
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        }, { merge: true });
        
        console.log(`[EMAIL] Rescheduled weekly summary execution for ${nextRun.toISOString()}`);
        return { 
          success: false, 
          message: `Gameweek matches are not completed. Rescheduled for ${nextRun.toISOString()}` 
        };
      }

      if (!rankingsExist) {
        console.log(`[EMAIL] Postponing weekly summary: rankings are not yet calculated.`);
        
        const nextRun = new Date();
        nextRun.setDate(nextRun.getDate() + 1);
        nextRun.setHours(9, 0, 0, 0);

        await this.db.collection("cronJobs").doc("send-weekly-summary").set({
          manualNextExecutionTime: admin.firestore.Timestamp.fromDate(nextRun),
          lastTriggerSource: "auto_reschedule_waiting_for_rankings",
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        }, { merge: true });
        
        console.log(`[EMAIL] Rescheduled weekly summary execution for ${nextRun.toISOString()} (waiting for rankings)`);
        return { 
          success: false, 
          message: `Rankings are not calculated. Rescheduled for ${nextRun.toISOString()}` 
        };
      }

      // Get all users who have an email
      const usersSnapshot = await this.db.collection('users')
        .where('email', '!=', null)
        .get();

      if (usersSnapshot.empty) {
        console.log("[INFO] No users found with valid email addresses");
        return { success: true, count: 0 };
      }

      console.log(`[STATUS] Found ${usersSnapshot.size} users with valid emails`);

      const EmailService = require("../email-service");
      const WeeklyEmailTemplateService = require("./WeeklyEmailTemplateService");
      
      const emailService = new EmailService();
      const templateService = new WeeklyEmailTemplateService();

      let successCount = 0;
      let errorCount = 0;

      for (const userDoc of usersSnapshot.docs) {
        const userId = userDoc.id;
        const userData = userDoc.data();
        
        const optedOut = userData.emailNotifications && userData.emailNotifications.weeklySummary === false;
        if (optedOut) {
          continue;
        }
        
        try {
          const emailData = await this.generateEmailDataForUser(userId, gameweek);
          if (!emailData) continue;

          if (emailService.isConfigured()) {
            const htmlContent = templateService.generateHTMLTemplate(emailData, userData.displayName);
            const textContent = templateService.generateTextVersion(emailData, userData.displayName);
            const subject = `GoSpeed Hub: Gameweek ${gameweek} Summary`;

            await emailService.sendWeeklySummary(
              userData.email,
              userData.displayName,
              htmlContent,
              textContent,
              subject
            );
            successCount++;
          } else {
            console.log(`[DRY-RUN] Would send weekly summary to ${userData.email}`);
            successCount++;
          }
        } catch (error) {
          console.error(`[ERROR] Failed to send summary to ${userData.email}:`, error);
          errorCount++;
        }
      }

      console.log(`[SUCCESS] Weekly summary distribution completed: ${successCount} sent, ${errorCount} failed`);
      return {
        success: true,
        sentCount: successCount,
        failedCount: errorCount,
        gameweek,
        season
      };
    } catch (error) {
      console.error("[ERROR] WeeklyEmailDataService: Error sending weekly summaries:", error);
      throw error;
    }
  }

  /**
   * Generate unsubscribe token
   * @param {string} userId - User ID
   * @returns {string} Unsubscribe token
   */
  async generateUnsubscribeToken(userId) {
    return Buffer.from(`${userId}_${Date.now()}`).toString('base64');
  }
}

module.exports = WeeklyEmailDataService;
