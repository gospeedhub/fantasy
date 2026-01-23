const admin = require('firebase-admin');

class WeeklyEmailDataService {
  constructor() {
    this.db = admin.firestore();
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
        weeklyPosition: weeklyStats.weeklyPosition || "N/A", // CHANGED: weekly position instead of league position
        rankChange: weeklyStats.rankChange || "N/A",
        
        // Team Performance
        teamName: userPointsData.teamName || "Your Team",
        players: teamPerformance.players || [],
        
        // Upcoming Fixtures
        nextGameweek: gameweek + 1,
        nextGameweekDates: await this.formatGameweekDates(gameweek + 1),
        fixtures: upcomingFixtures || [],
        
        // Unsubscribe link
        unsubscribeLink: `https://your-app.com/unsubscribe?token=${await this.generateUnsubscribeToken(userId)}`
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
          weeklyPosition: "N/A",
          rankChange: "N/A"
        };
      }

      const gameweekData = userPointsData.gameweekBreakdown[gameweek.toString()];
      const prevGameweekData = userPointsData.gameweekBreakdown[(gameweek - 1).toString()];

      // Calculate rank change
      let rankChange = "N/A";
      if (gameweekData && prevGameweekData && gameweekData.rank && prevGameweekData.rank) {
        const change = prevGameweekData.rank - gameweekData.rank;
        rankChange = change > 0 ? `+${change}` : change.toString();
      }

      return {
        weeklyPoints: gameweekData?.points || 0,
        weeklyPosition: gameweekData?.rank || "N/A",
        rankChange: rankChange
      };
    } catch (error) {
      console.error(`[ERROR] Error getting weekly stats for ${userId}:`, error);
      return {
        weeklyPoints: 0,
        weeklyPosition: "N/A",
        rankChange: "N/A"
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
        return { teamName: "Your Team", weeklyPoints: 0, players: [] };
      }

      const teamData = teamDoc.data();
      const teamName = teamData.teamName || "Your Team";
      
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
          const safeSeason = currentSeason.replace(/\//g, '-'); // Convert 2025/26 to 2025-26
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
            isViceCaptain: isViceCaptain
          });

          weeklyPoints += finalPoints;

        } catch (error) {
          console.error(`[ERROR] Error getting points for player ${playerId}:`, error);
        }
      }

      return {
        teamName,
        weeklyPoints,
        players: players.sort((a, b) => b.points - a.points) // Sort by points descending
      };

    } catch (error) {
      console.error(`[ERROR] Error getting team performance for ${userId}:`, error);
      return { teamName: "Your Team", weeklyPoints: 0, players: [] };
    }
  }

  /**
   * Get league standings for a user
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @returns {Object} League standings data
   */
  async getLeagueStandings(userId, gameweek) {
    try {
      // Get current season from gameweek or default
      const currentSeason = await this.getCurrentSeason();
      const safeSeason = currentSeason.replace(/\//g, '-');
      
      // Get current gameweek standings document: {gameweek}_{season}
      const standingsDocId = `${gameweek}_${safeSeason}`;
      const standingsDoc = await this.db
        .collection('gameweekStandings')
        .doc(standingsDocId)
        .get();

      if (!standingsDoc.exists) {
        console.log(`[WARNING] No standings found for gameweek ${gameweek} (${standingsDocId})`);
        return { position: "N/A", rankChange: "N/A" };
      }

      const standingsData = standingsDoc.data();
      const standings = standingsData.standings || [];

      // Find user's position in current standings
      const userIndex = standings.findIndex(entry => entry.userId === userId);
      
      if (userIndex === -1) {
        console.log(`[WARNING] User ${userId} not found in gameweek ${gameweek} standings`);
        return { position: "N/A", rankChange: "N/A" };
      }

      const currentPosition = userIndex + 1; // Array index + 1 = rank

      // Get previous gameweek position for rank change
      let rankChange = "N/A";
      if (gameweek > 1) {
        const prevGameweek = gameweek - 1;
        const prevStandingsDocId = `${prevGameweek}_${safeSeason}`;
        const prevStandingsDoc = await this.db
          .collection('gameweekStandings')
          .doc(prevStandingsDocId)
          .get();

        if (prevStandingsDoc.exists) {
          const prevStandingsData = prevStandingsDoc.data();
          const prevStandings = prevStandingsData.standings || [];
          const prevUserIndex = prevStandings.findIndex(entry => entry.userId === userId);
          
          if (prevUserIndex !== -1) {
            const prevPosition = prevUserIndex + 1;
            const change = prevPosition - currentPosition;
            rankChange = change > 0 ? `+${change}` : change.toString();
          }
        }
      }

      return {
        position: currentPosition,
        rankChange
      };

    } catch (error) {
      console.error(`[ERROR] Error getting league standings for ${userId}:`, error);
      return { position: "N/A", rankChange: "N/A" };
    }
  }

  /**
   * Get upcoming fixtures for next gameweek
   * @param {number} gameweek - Next gameweek number
   * @returns {Array} Array of fixture objects
   */
  async getUpcomingFixtures(gameweek) {
    try {
      // Get fixtures for the gameweek (using correct field name 'week')
      const fixturesQuery = await this.db
        .collection('fixtures')
        .where('week', '==', gameweek)
        .get();

      if (fixturesQuery.empty) {
        console.log(`[INFO] No fixtures found for gameweek ${gameweek}`);
        return [];
      }

      // Get all unique team IDs from fixtures
      const teamIds = new Set();
      const fixtures = [];
      
      for (const doc of fixturesQuery.docs) {
        const fixture = doc.data();
        teamIds.add(fixture.homeTeamId);
        teamIds.add(fixture.awayTeamId);
        fixtures.push({ doc, fixture });
      }

      // Batch fetch all team names
      const teamNames = await this.getTeamNamesBatch(Array.from(teamIds));
      
      const processedFixtures = [];
      
      for (const { doc, fixture } of fixtures) {
        try {
          // Get team names from cached data
          const homeTeamName = teamNames[fixture.homeTeamId] || `Team ${fixture.homeTeamId}`;
          const awayTeamName = teamNames[fixture.awayTeamId] || `Team ${fixture.awayTeamId}`;
          
          // Format kickoff time
          let kickoffFormatted = 'TBD';
          if (fixture.kickoff) {
            const kickoffDate = new Date(fixture.kickoff);
            kickoffFormatted = kickoffDate.toLocaleString('en-GB', {
              weekday: 'short',
              month: 'short',
              day: 'numeric',
              hour: '2-digit',
              minute: '2-digit'
            });
          }
          
          processedFixtures.push({
            homeTeam: homeTeamName,
            awayTeam: awayTeamName,
            kickoff: kickoffFormatted,
            matchId: fixture.matchId || doc.id,
            status: fixture.status || 'SCHEDULED'
          });
          
        } catch (error) {
          console.error(`[ERROR] Error processing fixture ${doc.id}:`, error);
          // Add fixture with fallback names
          processedFixtures.push({
            homeTeam: `Team ${fixture.homeTeamId}`,
            awayTeam: `Team ${fixture.awayTeamId}`,
            kickoff: 'TBD',
            matchId: fixture.matchId || doc.id,
            status: fixture.status || 'SCHEDULED'
          });
        }
      }

      // Sort fixtures by kickoff time if available
      processedFixtures.sort((a, b) => {
        if (a.kickoff === 'TBD' && b.kickoff === 'TBD') return 0;
        if (a.kickoff === 'TBD') return 1;
        if (b.kickoff === 'TBD') return -1;
        return a.kickoff.localeCompare(b.kickoff);
      });

      console.log(`[SUCCESS] Found ${processedFixtures.length} fixtures for gameweek ${gameweek}`);
      return processedFixtures;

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
      // Try to get actual gameweek dates from fixtures first
      const fixturesSnapshot = await this.db
        .collection('fixtures')
        .where('week', '==', gameweek)
        .limit(1)
        .get();

      if (!fixturesSnapshot.empty) {
        const fixtureData = fixturesSnapshot.docs[0].data();
        if (fixtureData.kickoff) {
          const kickoffDate = new Date(fixtureData.kickoff);
          const gameweekStart = new Date(kickoffDate);
          gameweekStart.setDate(gameweekStart.getDate() - kickoffDate.getDay()); // Start of week
          
          const gameweekEnd = new Date(gameweekStart);
          gameweekEnd.setDate(gameweekEnd.getDate() + 6);

          return `${gameweekStart.toLocaleDateString('en-GB', { month: 'short', day: 'numeric' })}-${gameweekEnd.toLocaleDateString('en-GB', { month: 'short', day: 'numeric' })}, ${gameweekStart.getFullYear()}`;
        }
      }

      // Fallback: calculate based on current season
      const currentSeason = await this.getCurrentSeason();
      const seasonYear = parseInt(currentSeason.split('/')[0]); // e.g., 2025 from "2025/26"
      
      // Premier League typically starts in August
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
    try {
      if (!teamIds || teamIds.length === 0) {
        return {};
      }

      const teamNames = {};
      
      // Process in batches of 10 to avoid Firestore limits
      const batchSize = 10;
      for (let i = 0; i < teamIds.length; i += batchSize) {
        const batch = teamIds.slice(i, i + batchSize);
        const promises = batch.map(async (teamId) => {
          try {
            const teamDoc = await this.db.collection('teams').doc(teamId.toString()).get();
            if (teamDoc.exists) {
              const teamData = teamDoc.data();
              const teamName = teamData.name || 
                     teamData.teamName || 
                     teamData.displayName || 
                     teamData.shortName || 
                     teamData.fullName || 
                     null;
              teamNames[teamId] = teamName;
            }
          } catch (error) {
            console.warn(`[WARNING] Could not get team name for ${teamId}:`, error.message);
          }
        });
        
        await Promise.all(promises);
      }
      
      return teamNames;
    } catch (error) {
      console.error(`[ERROR] Error getting team names batch:`, error);
      return {};
    }
  }

  /**
   * Get team name by team ID
   * @param {string} teamId - Team ID
   * @returns {string|null} Team name or null if not found
   */
  async getTeamNameById(teamId) {
    try {
      if (!teamId) {
        return null;
      }

      const teamDoc = await this.db.collection('teams').doc(teamId.toString()).get();
      
      if (teamDoc.exists) {
        const teamData = teamDoc.data();
        
        // Try multiple possible field names for team name
        const teamName = teamData.name || 
               teamData.teamName || 
               teamData.displayName || 
               teamData.shortName || 
               teamData.fullName || 
               null;
        
        return teamName;
      } else {
        return null;
      }
    } catch (error) {
      console.warn(`[WARNING] Could not get team name for ${teamId}:`, error.message);
      return null;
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
        return seasonDoc.data().season || '2025/26';
      }

      // Try to get season from gameweekStandings collection
      const standingsSnapshot = await this.db
        .collection('gameweekStandings')
        .limit(1)
        .get();

      if (!standingsSnapshot.empty) {
        const standingsData = standingsSnapshot.docs[0].data();
        if (standingsData.originalSeason) {
          return standingsData.originalSeason; // e.g., "2025/26"
        }
        if (standingsData.season) {
          // Convert "2025-26" back to "2025/26"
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

      // Fallback: calculate based on current date
      const now = new Date();
      const year = now.getFullYear();
      const month = now.getMonth() + 1; // 0-based
      
      // Premier League season runs August to May
      if (month >= 8) {
        return `${year}/${(year + 1).toString().slice(-2)}`;
      } else {
        return `${year - 1}/${year.toString().slice(-2)}`;
      }

    } catch (error) {
      console.error('[ERROR] Error getting current season:', error);
      return '2025/26'; // Fallback - Updated to correct season
    }
  }

  /**
   * Generate unsubscribe token
   * @param {string} userId - User ID
   * @returns {string} Unsubscribe token
   */
  async generateUnsubscribeToken(userId) {
    // Simple token generation - you might want to implement proper JWT or similar
    return Buffer.from(`${userId}_${Date.now()}`).toString('base64');
  }

  /**
   * Get current gameweek from API-based system config
   * @returns {number} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      // NEW APPROACH: Get from API-based system config
      const systemConfigDoc = await this.db.collection('systemConfig').doc('gameweekConfig').get();
      
      if (systemConfigDoc.exists) {
        const currentGameweek = systemConfigDoc.data().currentGameweek;
        if (currentGameweek && currentGameweek > 0) {
          console.log(`[INFO] Current gameweek from API: ${currentGameweek}`);
          return currentGameweek;
        }
      }

      console.log(`[WARNING] No API gameweek found, trying legacy gameweeks collection...`);
      
      // LEGACY: Try old gameweek collection
      const gameweekDoc = await this.db.collection('gameweeks').doc('current').get();
      if (gameweekDoc.exists) {
        const legacyGameweek = gameweekDoc.data().gameweek || 1;
        console.log(`[INFO] Using legacy gameweek: ${legacyGameweek}`);
        return legacyGameweek;
      }

      console.log(`[WARNING] No gameweek config found, calculating from date...`);
      
      // FALLBACK: Calculate based on current date
      const currentSeason = await this.getCurrentSeason();
      const seasonYear = parseInt(currentSeason.split('/')[0]); // e.g., 2025 from "2025/26"
      const seasonStart = new Date(`${seasonYear}-08-17`); // Premier League start
      const now = new Date();
      const weeksSinceStart = Math.floor((now - seasonStart) / (7 * 24 * 60 * 60 * 1000));
      const calculatedGameweek = Math.max(1, weeksSinceStart + 1);
      
      console.log(`[WARNING] Using calculated gameweek: ${calculatedGameweek}`);
      return calculatedGameweek;

    } catch (error) {
      console.error('[ERROR] Error getting current gameweek:', error);
      console.log(`[ERROR] Falling back to gameweek 1`);
      return 1; // Final fallback
    }
  }
}

module.exports = WeeklyEmailDataService;
