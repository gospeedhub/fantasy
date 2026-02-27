const admin = require('firebase-admin');
const ScoringEngineService = require('./ScoringEngineService');
const UserTeamService = require('./UserTeamService');
const UserPointsService = require('./UserPointsService');
const GameweekService = require('./GameweekService');

class WeeklyPointsService {
  constructor() {
    this.db = admin.firestore();
    this.scoringEngine = new ScoringEngineService();
    this.userTeamService = new UserTeamService();
    this.userPointsService = new UserPointsService();
    this.gameweekService = new GameweekService();

    // Pause/Resume functionality
    this.isPaused = false;
    this.pauseReason = null;
    this.currentProcess = null; // Track current assignment process
  }

  /**
   * Pause the current weekly points assignment process
   * @param {string} reason - Reason for pausing
   */
  pauseProcess(reason = 'Manual pause') {
    this.isPaused = true;
    this.pauseReason = reason;
    console.log(`[PAUSE] Weekly points assignment paused: ${reason}`);
  }

  /**
   * Resume the paused weekly points assignment process
   */
  resumeProcess() {
    this.isPaused = false;
    this.pauseReason = null;
    console.log(`[RESUME] Weekly points assignment resumed`);
  }

  /**
   * Get the current status of the assignment process
   * @returns {Object} Process status
   */
  getProcessStatus() {
    return {
      isPaused: this.isPaused,
      pauseReason: this.pauseReason,
      isRunning: this.currentProcess !== null,
      currentProcess: this.currentProcess
    };
  }

  /**
   * Stop the current assignment process
   */
  stopProcess() {
    this.isPaused = false;
    this.pauseReason = null;
    this.currentProcess = null;
    console.log(`[STOP] Weekly points assignment stopped`);
  }

  /**
   * Calculate real weekly standings based on user teams and player points
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Real standings result
   */
  async calculateRealWeeklyStandings(gameweek, season = '2025/26') {
    const processingKey = `calculate_standings_${gameweek}_${season}`;

    // Check if already processing this gameweek
    if (this.processingQueue && this.processingQueue.has(processingKey)) {
      console.log(`[SKIP] Skipping duplicate standings calculation for Gameweek ${gameweek} - already processing`);
      return {
        success: true,
        data: { message: 'Already processing this gameweek' }
      };
    }

    // Add to processing queue
    if (!this.processingQueue) {
      this.processingQueue = new Set();
    }
    this.processingQueue.add(processingKey);

    try {
      console.log(`[CALCULATE] Calculating real weekly standings for Gameweek ${gameweek}`);

      // Step 1: Fetch all user teams from Firestore
      console.log(`📋 Step 1: Fetching all user teams from Firestore`);
      const userTeamsSnapshot = await this.db.collection('userTeams').get();

      if (userTeamsSnapshot.empty) {
        console.log('[WARNING] No user teams found in Firestore');
        return {
          success: false,
          error: 'No user teams found. Please create teams first.',
          data: null
        };
      }

      console.log(`[SUCCESS] Found ${userTeamsSnapshot.docs.length} user teams`);

      // Step 1.5: Fetch Unified userPoints (app-wide true total points including bonuses)
      const userPointsSnapshot = await this.db.collection('userPoints').get();
      const truePointsMap = new Map();

      userPointsSnapshot.forEach(doc => {
        const data = doc.data();
        let trueGwPoints = 0;
        if (data.gameweekBreakdown && data.gameweekBreakdown[gameweek]) {
          trueGwPoints = data.gameweekBreakdown[gameweek].total || data.gameweekBreakdown[gameweek].points || 0;
        }
        truePointsMap.set(data.userId || doc.id, trueGwPoints);
      });

      // OPTIMIZATION: Fetch all player points for this gameweek once
      console.log(`📋 Step 1.6: Fetching all player points for Gameweek ${gameweek} once`);
      const safeSeason = season.replace(/\//g, '-');
      const playerPointsSnapshot = await this.db
        .collection('weekly_player_points')
        .where('gameweek', '==', gameweek)
        .where('season', '==', safeSeason)
        .get();

      const globalPlayerPointsMap = new Map();
      playerPointsSnapshot.forEach(doc => {
        const data = doc.data();
        globalPlayerPointsMap.set(data.playerId, {
          playerId: data.playerId,
          gameweek: data.gameweek,
          pointsTotal: data.pointsTotal,
          breakdown: data.breakdown,
          stats: data.stats
        });
      });
      console.log(`[SUCCESS] Cached points for ${globalPlayerPointsMap.size} players`);

      // OPTIMIZATION: Fetch all user profiles in batches to avoid N reads
      console.log(`📋 Step 1.7: Fetching all user profiles in batches`);
      const userIds = userTeamsSnapshot.docs.map(doc => doc.id);
      const userProfileMap = new Map();

      const batchSize = 100;
      for (let i = 0; i < userIds.length; i += batchSize) {
        const batchIds = userIds.slice(i, i + batchSize);
        const docRefs = batchIds.map(id => this.db.collection('users').doc(id));
        const profileDocs = await this.db.getAll(...docRefs);

        profileDocs.forEach(doc => {
          if (doc.exists) {
            const data = doc.data();
            userProfileMap.set(doc.id, data.displayName || data.email || 'Unknown User');
          }
        });
      }
      console.log(`[SUCCESS] Cached profiles for ${userProfileMap.size} users`);

      const standings = [];
      let processedCount = 0;
      let errorCount = 0;

      // Step 2: Calculate points for each user's team using unified points system
      for (const doc of userTeamsSnapshot.docs) {
        try {
          const teamData = doc.data();
          const userId = doc.id;

          console.log(`[REFRESHING] Processing team for user: ${userId}`);

          // Fetch user's display name from cache
          const userDisplayName = userProfileMap.get(userId) || 'Unknown User';
          console.log(`👤 User display name: ${userDisplayName}`);

          // Get the user's team players from selectedPlayers and substitutes
          const selectedPlayers = teamData.selectedPlayers || [];
          const substitutes = teamData.substitutes || [];
          const allTeamPlayers = [...selectedPlayers, ...substitutes];

          console.log(`👥 Selected players: ${selectedPlayers.length}, Substitutes: ${substitutes.length}, Total: ${allTeamPlayers.length}`);

          if (allTeamPlayers.length === 0) {
            console.log(`[WARNING] No players found for user ${userId}, skipping`);
            continue;
          }

          // Calculate total points for this team
          let totalPoints = 0;
          let benchPoints = 0;
          let totalGoals = 0;
          let totalAssists = 0;
          let totalRedCards = 0;
          let totalYellowCards = 0;
          const playerPoints = [];

          // Process selected players (starting XI)
          for (const playerId of selectedPlayers) {
            try {
              // OPTIMIZATION: Use global player points map
              const playerPointsData = globalPlayerPointsMap.get(playerId);

              if (playerPointsData) {
                const points = playerPointsData.pointsTotal || 0;
                totalPoints += points;

                // Track tie breaker stats
                if (playerPointsData.stats) {
                  totalGoals += playerPointsData.stats.goals || 0;
                  totalAssists += playerPointsData.stats.assists || 0;
                  totalRedCards += playerPointsData.stats.redCards || 0;
                  totalYellowCards += playerPointsData.stats.yellowCards || 0;
                }

                playerPoints.push({
                  playerId: playerId,
                  playerName: playerPointsData.playerName || `Player ${playerId}`,
                  position: playerPointsData.position || 'Unknown',
                  points: points,
                  isStarter: true
                });

                console.log(`[SUCCESS] Selected player ${playerId}: ${points} points`);
              } else {
                console.log(`[WARNING] No points found for selected player ${playerId} in Gameweek ${gameweek}`);
              }
            } catch (error) {
              console.error(`[ERROR] Error getting points for selected player ${playerId}:`, error);
            }
          }

          // Process substitute players (bench)
          for (const playerId of substitutes) {
            try {
              // OPTIMIZATION: Use global player points map
              const playerPointsData = globalPlayerPointsMap.get(playerId);

              if (playerPointsData) {
                // Apply 50% weight for substitute players
                const basePoints = playerPointsData.pointsTotal || 0;
                const points = Math.floor(basePoints * 0.5); // Substitutes get 50% points
                benchPoints += points;

                playerPoints.push({
                  playerId: playerId,
                  playerName: playerPointsData.playerName || `Player ${playerId}`,
                  position: playerPointsData.position || 'Unknown',
                  points: points,
                  isStarter: false
                });

                console.log(`[SUCCESS] Substitute player ${playerId}: ${points} points`);
              } else {
                console.log(`[WARNING] No points found for substitute player ${playerId} in Gameweek ${gameweek}`);
              }
            } catch (error) {
              console.error(`[ERROR] Error getting points for substitute player ${playerId}:`, error);
            }
          }

          // Add to standings
          standings.push({
            userId,
            userDisplayName,
            teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
            totalPoints,
            trueTotalPoints: truePointsMap.has(userId) ? truePointsMap.get(userId) : totalPoints, // Comprehensive app-wide points
            benchPoints,
            totalGoals,
            totalAssists,
            totalRedCards,
            totalYellowCards,
            playerPoints,
            gameweek,
            season: season.replace(/\//g, '-'),
            originalSeason: season,
            processedAt: new Date()
          });

          processedCount++;
          console.log(`[SUCCESS] User ${userId}: ${totalPoints} points (${benchPoints} bench)`);

        } catch (error) {
          console.error(`[ERROR] Error processing team for user ${doc.id}:`, error);
          errorCount++;
        }
      }

      // Step 3: Sort by total points (descending) and assign ranks
      // Tie-breakers: 1) True Total Points (App-wide), 2) Fantasy Points (Team), 3) Goals, 4) Assists, 5) Red Cards (asc), 6) Yellow Cards (asc)
      standings.sort((a, b) => {
        // Priority 1: True Total Gameweek Points (App-wide points including predictions, signups etc) (Descending)
        if (b.trueTotalPoints !== a.trueTotalPoints) return b.trueTotalPoints - a.trueTotalPoints;

        // Priority 2: Fantasy Team Gameweek Points (Descending)
        if (b.totalPoints !== a.totalPoints) return b.totalPoints - a.totalPoints;

        // Priority 3: Total Goals (Descending)
        if (b.totalGoals !== a.totalGoals) return b.totalGoals - a.totalGoals;

        // Priority 4: Total Assists (Descending)
        if (b.totalAssists !== a.totalAssists) return b.totalAssists - a.totalAssists;

        // Priority 5: Red Cards (Ascending - Fewer is better)
        if (a.totalRedCards !== b.totalRedCards) return a.totalRedCards - b.totalRedCards;

        // Priority 6: Yellow Cards (Ascending - Fewer is better)
        if (a.totalYellowCards !== b.totalYellowCards) return a.totalYellowCards - b.totalYellowCards;

        // Fallback: lexicographical ID
        return a.userId.localeCompare(b.userId);
      });

      standings.forEach((standing, index) => {
        standing.rank = index + 1;
      });

      // Step 4: Store the real standings
      const standingsDocId = `${gameweek}_${safeSeason}`;

      await this.db
        .collection('gameweekRankings')
        .doc(standingsDocId)
        .set({
          gameweek,
          season: safeSeason,
          originalSeason: season,
          standings,
          totalParticipants: standings.length,
          averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + s.totalPoints, 0) / standings.length : 0,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          isRealData: true,
          processedCount,
          errorCount
        });

      console.log(`[SUCCESS] Real standings calculated: ${standings.length} teams ranked`);
      console.log(`[STATS] Average points: ${standings.reduce((sum, s) => sum + s.totalPoints, 0) / standings.length}`);

      return {
        success: true,
        data: {
          gameweek,
          season,
          standings,
          totalParticipants: standings.length,
          averagePoints: standings.reduce((sum, s) => sum + s.totalPoints, 0) / standings.length,
          processedCount,
          errorCount
        }
      };
    } catch (error) {
      console.error('[ERROR] Error calculating real weekly standings:', error);
      return {
        success: false,
        error: error.message
      };
    } finally {
      // Always remove from processing queue
      if (this.processingQueue) {
        this.processingQueue.delete(processingKey);
      }
    }
  }

  /**
   * Generate mock standings for a gameweek (for testing)
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Mock standings result
   */
  async generateMockStandings(gameweek, season = '2025/26') {
    try {
      console.log(`[INFO] Generating mock standings for Gameweek ${gameweek}`);

      // Get all user teams from Firestore
      const userTeamsSnapshot = await this.db.collection('userTeams').get();

      if (userTeamsSnapshot.empty) {
        console.log('[WARNING] No user teams found, creating mock teams for testing');
        return await this.createMockTeamsAndStandings(gameweek, season);
      }

      const standings = [];
      let rank = 1;

      // Generate mock points for each team
      for (const doc of userTeamsSnapshot.docs) {
        const teamData = doc.data();
        const userId = doc.id;

        // Fetch user's display name from users collection
        let userDisplayName = 'Unknown User';
        try {
          const userDoc = await this.db.collection('users').doc(userId).get();
          if (userDoc.exists) {
            const userData = userDoc.data();
            userDisplayName = userData.displayName || userData.email || 'Unknown User';
          }
        } catch (userError) {
          console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
        }

        // Generate realistic fantasy points (40-120 range)
        const points = Math.floor(Math.random() * 80) + 40;
        const benchPoints = Math.floor(Math.random() * 20) + 5;

        standings.push({
          userId,
          userDisplayName,
          teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
          points,
          benchPoints,
          rank: rank++,
          gameweek,
          season: season.replace(/\//g, '-'), // Safe season format
          originalSeason: season
        });
      }

      // Sort by points (descending)
      standings.sort((a, b) => b.points - a.points);

      // Update ranks
      standings.forEach((standing, index) => {
        standing.rank = index + 1;
      });

      // Store mock standings
      const safeSeason = season.replace(/\//g, '-');
      const standingsDocId = `${gameweek}_${safeSeason}`;

      await this.db
        .collection('gameweekRankings')
        .doc(standingsDocId)
        .set({
          gameweek,
          season: safeSeason,
          originalSeason: season,
          standings,
          totalParticipants: standings.length,
          averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + s.points, 0) / standings.length : 0,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          isMockData: true
        });

      console.log(`[SUCCESS] Mock standings generated: ${standings.length} teams ranked`);

      return {
        success: true,
        data: {
          gameweek,
          season,
          standings,
          totalParticipants: standings.length,
          averagePoints: standings.reduce((sum, s) => sum + s.points, 0) / standings.length
        }
      };
    } catch (error) {
      console.error('[ERROR] Error generating mock standings:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Create mock teams and standings for testing
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Mock standings result
   */
  async createMockTeamsAndStandings(gameweek, season = '2025/26') {
    try {
      console.log(`[INFO] Creating mock teams and standings for Gameweek ${gameweek}`);

      const mockTeams = [
        { name: 'Arsenal FC', userId: 'mock_user_1', displayName: 'Arsenal Fan' },
        { name: 'Chelsea FC', userId: 'mock_user_2', displayName: 'Chelsea Fan' },
        { name: 'Liverpool FC', userId: 'mock_user_3', displayName: 'Liverpool Fan' },
        { name: 'Manchester City', userId: 'mock_user_4', displayName: 'City Fan' },
        { name: 'Manchester United', userId: 'mock_user_5', displayName: 'United Fan' },
        { name: 'Tottenham Hotspur', userId: 'mock_user_6', displayName: 'Spurs Fan' },
        { name: 'Newcastle United', userId: 'mock_user_7', displayName: 'Newcastle Fan' },
        { name: 'Brighton & Hove Albion', userId: 'mock_user_8', displayName: 'Brighton Fan' }
      ];

      const standings = [];

      // Generate mock points for each team
      for (let i = 0; i < mockTeams.length; i++) {
        const team = mockTeams[i];
        const points = Math.floor(Math.random() * 80) + 40;
        const benchPoints = Math.floor(Math.random() * 20) + 5;

        standings.push({
          userId: team.userId,
          userDisplayName: team.displayName,
          teamName: team.name,
          points,
          benchPoints,
          rank: i + 1,
          gameweek,
          season: season.replace(/\//g, '-'),
          originalSeason: season
        });
      }

      // Sort by points (descending)
      standings.sort((a, b) => b.points - a.points);

      // Update ranks
      standings.forEach((standing, index) => {
        standing.rank = index + 1;
      });

      // Store mock standings
      const safeSeason = season.replace(/\//g, '-');
      const standingsDocId = `${gameweek}_${safeSeason}`;

      await this.db
        .collection('gameweekRankings')
        .doc(standingsDocId)
        .set({
          gameweek,
          season: safeSeason,
          originalSeason: season,
          standings,
          totalParticipants: standings.length,
          averagePoints: standings.reduce((sum, s) => sum + s.points, 0) / standings.length,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          isMockData: true
        });

      console.log(`[SUCCESS] Mock teams and standings created: ${standings.length} teams ranked`);

      return {
        success: true,
        data: {
          gameweek,
          season,
          standings,
          totalParticipants: standings.length,
          averagePoints: standings.reduce((sum, s) => sum + s.points, 0) / standings.length
        }
      };
    } catch (error) {
      console.error('[ERROR] Error creating mock teams and standings:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Check if weekly player points are already complete for a gameweek
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<boolean>} Whether points are already complete
   */
  /**
   * Check if weekly player points are already complete for a gameweek
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<boolean>} Whether points are already complete
   */
  async isWeeklyPlayerPointsComplete(gameweek, season = '2025/26') {
    try {
      const safeSeason = season.replace(/\//g, '-');

      // Efficiently check completion by comparing counts
      const playersSnapshot = await this.db.collection('players').get();
      const totalPlayers = playersSnapshot.size;

      if (totalPlayers === 0) {
        console.log('[WARNING] No players found in Firestore DB');
        return false;
      }

      // Count how many players have points assigned for this gameweek
      const pointsSnapshot = await this.db
        .collection('weekly_player_points')
        .where('gameweek', '==', gameweek)
        .where('season', '==', safeSeason)
        .count()
        .get();

      const totalPlayersWithPoints = pointsSnapshot.data().count;

      const completionRate = totalPlayersWithPoints / totalPlayers;
      const isComplete = completionRate >= 0.95; // 95% threshold to account for potential sync lags

      console.log(`[STATS] Gameweek ${gameweek} completion check: ${totalPlayersWithPoints}/${totalPlayers} players have points (${(completionRate * 100).toFixed(1)}%) - ${isComplete ? 'COMPLETE' : 'INCOMPLETE'}`);

      return isComplete;
    } catch (error) {
      console.error(`[ERROR] Error checking gameweek ${gameweek} completion:`, error);
      return false; // Assume incomplete if we can't check
    }
  }

  /**
   * Calculate weekly points for all users in a specific gameweek
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier (default: '2025/26')
   * @returns {Promise<Object>} Result object with calculation summary
   */
  async calculateWeeklyPoints(gameweek, season = '2025/26') {
    try {
      console.log(`[STARTUP] WeeklyPointsService: Starting weekly points calculation for Gameweek ${gameweek}`);

      // Step 1: Assign weekly points to all players
      // Always process - newly completed gameweeks will have no data
      console.log(`📋 Step 1: Assigning weekly points to all players for Gameweek ${gameweek}`);
      const playerAssignmentResult = await this.assignWeeklyPlayerPoints(gameweek, season);

      if (!playerAssignmentResult.success) {
        return {
          success: false,
          error: `Failed to assign player points: ${playerAssignmentResult.error}`,
          data: null
        };
      }

      console.log(`[SUCCESS] Player points processing completed: ${playerAssignmentResult.data.totalPlayers} players checked, ${playerAssignmentResult.data.successful} successful, ${playerAssignmentResult.data.errors} errors`);

      // Step 2: Calculate user team performances
      console.log(`[STEP] Step 2: Calculating user team performances for Gameweek ${gameweek}`);
      const userTeams = await this.getAllUserTeamsForGameweek(gameweek, season);
      console.log(`[DATA] Found ${userTeams.length} user teams for Gameweek ${gameweek}`);

      const results = [];
      let successCount = 0;
      let errorCount = 0;

      // Process each user team
      for (const userTeam of userTeams) {
        try {
          const userPerformance = await this.calculateUserTeamPerformance(
            userTeam.userId,
            gameweek,
            season
          );

          if (userPerformance.success) {
            // Save weekly performance
            await this.saveWeeklyPerformance(userPerformance.data);

            // CRITICAL FIX: Update UserPoints collection to sync with weekly performance
            try {
              const UserPointsService = require('./UserPointsService');
              const userPointsService = new UserPointsService();
              await userPointsService.updateUserPoints(userTeam.userId, 'teamPerformance', userPerformance.data.totalPoints, {
                gameweek: gameweek,
                season: season,
                source: 'weekly_points_calculation',
                teamName: userTeam.teamName || 'My Team'
              });
              console.log(`[UNIFIED] Updated UserPoints for user ${userTeam.userId}: +${userPerformance.data.totalPoints} team performance points`);
            } catch (userPointsError) {
              console.error(`[ERROR] Failed to update UserPoints for user ${userTeam.userId}:`, userPointsError);
              // Don't fail the entire operation if UserPoints update fails
            }

            results.push({
              userId: userTeam.userId,
              success: true,
              totalPoints: userPerformance.data.totalPoints,
              rank: userPerformance.data.rank
            });
            successCount++;
          } else {
            results.push({
              userId: userTeam.userId,
              success: false,
              error: userPerformance.error
            });
            errorCount++;
          }
        } catch (error) {
          console.error(`[ERROR] Error processing user ${userTeam.userId}:`, error);
          results.push({
            userId: userTeam.userId,
            success: false,
            error: error.message
          });
          errorCount++;
        }
      }

      // Update gameweek standings
      await this.updateGameweekStandings(gameweek, season);

      console.log(`[SUCCESS] WeeklyPointsService: Completed Gameweek ${gameweek} calculation`);
      console.log(`[STATS] Success: ${successCount}, Errors: ${errorCount}`);

      return {
        success: true,
        gameweek,
        season,
        totalUsers: userTeams.length,
        successCount,
        errorCount,
        results,
        data: {
          summary: {
            totalTeams: userTeams.length,
            successCount,
            errorCount
          }
        }
      };
    } catch (error) {
      console.error('[ERROR] WeeklyPointsService: Error calculating weekly points:', error);
      throw error;
    }
  }

  /**
   * Calculate team performance for a specific user in a gameweek
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} User team performance data
   */
  async calculateUserTeamPerformance(userId, gameweek, season = '2025/26') {
    try {
      console.log(`[CALCULATE] Calculating performance for user ${userId} in Gameweek ${gameweek}`);

      // Get user's team for the gameweek
      const userTeam = await this.getUserTeamForGameweek(userId, gameweek, season);
      if (!userTeam) {
        return {
          success: false,
          error: 'No team found for user in this gameweek'
        };
      }

      // Get player match points for all players in the team
      const playerPoints = await this.getPlayerPointsForGameweek(
        [...userTeam.selectedPlayers, ...userTeam.substitutes],
        gameweek,
        season
      );

      // Calculate team points with captain/vice-captain multipliers
      const teamCalculation = this.calculateTeamPoints(
        userTeam,
        playerPoints
      );

      // Get user's rank for this gameweek
      const rank = await this.calculateUserRank(userId, gameweek, season);

      const performanceData = {
        userId,
        gameweek,
        season,
        totalPoints: teamCalculation.totalPoints,
        captainPoints: teamCalculation.captainPoints,
        viceCaptainPoints: teamCalculation.viceCaptainPoints,
        benchPoints: teamCalculation.benchPoints,
        startingXIPoints: teamCalculation.startingXIPoints,
        breakdown: teamCalculation.breakdown,
        playerContributions: teamCalculation.playerContributions,
        rank,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      return {
        success: true,
        data: performanceData
      };
    } catch (error) {
      console.error(`[ERROR] Error calculating user team performance:`, error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Calculate team points with captain/vice-captain multipliers
   * @param {Object} userTeam - User team data
   * @param {Array} playerPoints - Player points data
   * @returns {Object} Team calculation result
   */
  calculateTeamPoints(userTeam, playerPoints) {
    let totalPoints = 0;
    let captainPoints = 0;
    let viceCaptainPoints = 0;
    let benchPoints = 0;
    let startingXIPoints = 0;
    const breakdown = {
      goals: 0,
      assists: 0,
      cleanSheets: 0,
      cards: 0,
      redCards: 0,
      yellowCards: 0,
      saves: 0
    };
    const playerContributions = [];

    // Process starting XI
    for (const playerId of userTeam.selectedPlayers) {
      const playerPointData = playerPoints.find(p => p.playerId === playerId);
      if (!playerPointData) continue;

      let playerPoints = playerPointData.pointsTotal || 0;
      let isCaptain = false;
      let isViceCaptain = false;

      // Apply captain multiplier
      if (userTeam.captain === playerId) {
        playerPoints *= 2;
        captainPoints = playerPoints;
        isCaptain = true;
      }
      // Apply vice-captain multiplier (if captain didn't play)
      else if (userTeam.viceCaptain === playerId && playerPointData.minutes === 0) {
        playerPoints *= 2;
        viceCaptainPoints = playerPoints;
        isViceCaptain = true;
      }

      startingXIPoints += playerPoints;
      totalPoints += playerPoints;

      // Update breakdown
      if (playerPointData.breakdownJson) {
        breakdown.goals += playerPointData.breakdownJson.goals || 0;
        breakdown.assists += playerPointData.breakdownJson.assists || 0;
        breakdown.cleanSheets += playerPointData.breakdownJson.cleanSheet || 0;
        breakdown.cards += (playerPointData.breakdownJson.yellow || 0) + (playerPointData.breakdownJson.red || 0);
        breakdown.redCards += playerPointData.breakdownJson.red || 0;
        breakdown.yellowCards += playerPointData.breakdownJson.yellow || 0;
        breakdown.saves += playerPointData.breakdownJson.saves || 0;
      }

      playerContributions.push({
        playerId,
        points: playerPoints,
        isCaptain,
        isViceCaptain,
        isStarter: true,
        basePoints: playerPointData.pointsTotal || 0
      });
    }

    // Process bench players
    for (const playerId of userTeam.substitutes) {
      const playerPointData = playerPoints.find(p => p.playerId === playerId);
      if (!playerPointData) continue;

      const playerPoints = playerPointData.pointsTotal || 0;
      // Apply 50% weight for substitute players
      const weightedPoints = Math.floor(playerPoints * 0.5);
      benchPoints += weightedPoints;
      totalPoints += weightedPoints;

      playerContributions.push({
        playerId,
        points: weightedPoints,
        isCaptain: false,
        isViceCaptain: false,
        isStarter: false,
        basePoints: playerPoints
      });
    }

    return {
      totalPoints,
      captainPoints,
      viceCaptainPoints,
      benchPoints,
      startingXIPoints,
      breakdown,
      playerContributions
    };
  }

  /**
   * Get all user teams for a specific gameweek
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Array of user teams
   */
  async getAllUserTeamsForGameweek(gameweek, season = '2025/26') {
    try {
      // Get all teams that belong to this season and were created before or in this gameweek
      const snapshot = await this.db
        .collection('userTeams')
        .where('season', '==', season)
        .where('isComplete', '==', true)
        .get();

      const userTeams = [];
      snapshot.forEach(doc => {
        const data = doc.data();
        const creationGameweek = data.creationGameweek || 1;

        // Only include teams that were created before or in this gameweek
        if (creationGameweek <= gameweek) {
          userTeams.push({
            userId: data.userId,
            teamName: data.teamName,
            selectedPlayers: data.selectedPlayers || [],
            substitutes: data.substitutes || [],
            captain: data.captain,
            viceCaptain: data.viceCaptain,
            formation: data.formation,
            creationGameweek: creationGameweek
          });
        }
      });

      return userTeams;
    } catch (error) {
      console.error('[ERROR] Error getting user teams for gameweek:', error);
      throw error;
    }
  }

  /**
   * Get user team for a specific gameweek
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object|null>} User team data or null
   */
  async getUserTeamForGameweek(userId, gameweek, season = '2025/26') {
    try {
      // Use userId as document ID (consistent with UserTeamService)
      // Filter by season field if needed
      const doc = await this.db
        .collection('userTeams')
        .doc(userId)
        .get();

      if (!doc.exists) {
        return null;
      }

      const data = doc.data();

      // Check if team belongs to this season and creation gameweek is valid
      const teamSeason = data.season || season;
      const creationGameweek = data.creationGameweek || 1;

      // Only return team if it belongs to this season and was created before or in this gameweek
      if (teamSeason !== season) {
        return null;
      }

      if (creationGameweek > gameweek) {
        // Team wasn't created yet for this gameweek
        return null;
      }

      return {
        userId: data.userId,
        teamName: data.teamName,
        selectedPlayers: data.selectedPlayers || [],
        substitutes: data.substitutes || [],
        captain: data.captain,
        viceCaptain: data.viceCaptain,
        formation: data.formation,
        creationGameweek: creationGameweek
      };
    } catch (error) {
      console.error('[ERROR] Error getting user team for gameweek:', error);
      throw error;
    }
  }

  /**
   * Get player points for a gameweek
   * @param {Array} playerIds - Array of player IDs
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Array of player points
   */
  async getPlayerPointsForGameweek(playerIds, gameweek, season = '2025/26') {
    try {
      const playerPoints = [];

      for (const playerId of playerIds) {
        // First try to get from weekly_player_points collection (new system)
        const safeSeason = season.replace(/\//g, '-'); // Replace / with - for Firestore compatibility
        const weeklyDoc = await this.db
          .collection('weekly_player_points')
          .doc(`${playerId}_${gameweek}_${safeSeason}`)
          .get();

        if (weeklyDoc.exists) {
          const data = weeklyDoc.data();
          playerPoints.push({
            playerId: data.playerId,
            gameweek: data.gameweek,
            pointsTotal: data.pointsTotal,
            breakdown: data.breakdown,
            stats: data.stats,
            assignedAt: data.assignedAt
          });
        } else {
          // Fallback to old system (player_match_points)
          const snapshot = await this.db
            .collection('player_match_points')
            .where('playerId', '==', playerId)
            .where('gameweek', '==', gameweek)
            .where('season', '==', season)
            .get();

          snapshot.forEach(doc => {
            const data = doc.data();
            playerPoints.push({
              playerId: data.playerId,
              matchId: data.matchId,
              pointsTotal: data.pointsTotal,
              breakdownJson: data.breakdownJson,
              minutes: data.minutes || 0
            });
          });
        }
      }

      return playerPoints;
    } catch (error) {
      console.error('[ERROR] Error getting player points for gameweek:', error);
      throw error;
    }
  }

  /**
   * Calculate user's rank for a gameweek
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<number>} User's rank
   */
  async calculateUserRank(userId, gameweek, season = '2025/26') {
    try {
      // Get all weekly performances for this gameweek
      const snapshot = await this.db
        .collection('userWeeklyPerformance')
        .where('gameweek', '==', gameweek)
        .where('season', '==', season)
        .orderBy('totalPoints', 'desc')
        .get();

      let rank = 1;
      snapshot.forEach(doc => {
        const data = doc.data();
        if (data.userId === userId) {
          return rank;
        }
        rank++;
      });

      return rank;
    } catch (error) {
      console.error('[ERROR] Error calculating user rank:', error);
      return 1; // Default rank
    }
  }

  /**
   * Save weekly performance data
   * @param {Object} performanceData - Performance data to save
   * @returns {Promise<void>}
   */
  async saveWeeklyPerformance(performanceData) {
    try {
      const docId = `${performanceData.userId}_${performanceData.gameweek}_${performanceData.season}`;
      await this.db
        .collection('userWeeklyPerformance')
        .doc(docId)
        .set(performanceData);

      console.log(`💾 Saved weekly performance for user ${performanceData.userId} in Gameweek ${performanceData.gameweek}`);
    } catch (error) {
      console.error('[ERROR] Error saving weekly performance:', error);
      throw error;
    }
  }

  /**
   * Update gameweek standings
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<void>}
   */
  async updateGameweekStandings(gameweek, season = '2025/26') {
    try {
      console.log(`[UPDATE] Updating gameweek standings for Gameweek ${gameweek}`);

      // Get the calculated performances (assuming they already exist from calculateWeeklyPoints)
      const snapshot = await this.db
        .collection('userWeeklyPerformance')
        .where('gameweek', '==', gameweek)
        .where('season', '==', season)
        .orderBy('totalPoints', 'desc')
        .get();

      if (snapshot.empty) {
        console.log(`[WARNING] No user weekly performance data found for Gameweek ${gameweek}. Creating empty standings.`);

        // Create empty standings document
        const safeSeason = season.replace(/\//g, '-');
        const standingsDocId = `${gameweek}_${safeSeason}`;
        await this.db
          .collection('gameweekRankings')
          .doc(standingsDocId)
          .set({
            gameweek,
            season: safeSeason,
            originalSeason: season,
            rankings: [],
            totalParticipants: 0,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp()
          });

        console.log(`[SUCCESS] Created empty gameweek standings for Gameweek ${gameweek}`);
        return;
      }

      const standings = [];
      let rank = 1;

      snapshot.forEach(doc => {
        const data = doc.data();
        standings.push({
          userId: data.userId,
          teamName: data.teamName || 'My Team',
          points: data.totalPoints,
          rank: rank,
          captainPoints: data.captainPoints,
          benchPoints: data.benchPoints
        });
        rank++;
      });

      // Save gameweek standings
      const safeSeason = season.replace(/\//g, '-'); // Replace / with - for Firestore compatibility
      const standingsDocId = `${gameweek}_${safeSeason}`;
      await this.db
        .collection('gameweekRankings')
        .doc(standingsDocId)
        .set({
          gameweek,
          season: safeSeason, // Store the safe season format
          originalSeason: season, // Keep original season for reference
          rankings: standings,
          totalParticipants: standings.length,
          averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + s.points, 0) / standings.length : 0,
          createdAt: admin.firestore.FieldValue.serverTimestamp()
        });

      console.log(`[SUCCESS] Updated gameweek standings for Gameweek ${gameweek} with ${standings.length} participants`);
    } catch (error) {
      console.error('[ERROR] Error updating gameweek standings:', error);
      throw error;
    }
  }

  /**
   * Get user's weekly performance
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object|null>} Weekly performance data or null
   */
  async getUserWeeklyPerformance(userId, gameweek, season = '2025/26') {
    try {
      const docId = `${userId}_${gameweek}_${season}`;
      const doc = await this.db
        .collection('userWeeklyPerformance')
        .doc(docId)
        .get();

      if (!doc.exists) {
        return null;
      }

      return doc.data();
    } catch (error) {
      console.error('[ERROR] Error getting user weekly performance:', error);
      throw error;
    }
  }

  /**
   * Get team performance history
   * @param {string} userId - User ID
   * @param {string} season - Season identifier
   * @returns {Promise<Object|null>} Team performance history or null
   */
  async getTeamPerformanceHistory(userId, season = '2025/26') {
    try {
      // First check if we have stored performance history
      const doc = await this.db
        .collection('teamPerformanceHistory')
        .doc(`${userId}_${season}`)
        .get();

      if (doc.exists) {
        return doc.data();
      }

      // If no stored history, calculate from user team data
      console.log(`[INFO] No performance history found for user ${userId}, calculating from user team data`);
      return await this.calculateTeamPerformanceFromUserTeam(userId, season);
    } catch (error) {
      console.error('[ERROR] Error getting team performance history:', error);
      throw error;
    }
  }

  /**
   * Calculate team performance from user team data
   * @param {string} userId - User ID
   * @param {string} season - Season identifier
   * @returns {Promise<Object|null>} Calculated team performance or null
   */
  async calculateTeamPerformanceFromUserTeam(userId, season = '2025/26') {
    try {
      console.log(`[CALCULATE] Calculating team performance for user ${userId} from user team data`);

      // Get user team from Firestore
      const userTeamDoc = await this.db
        .collection('userTeams')
        .doc(userId)
        .get();

      if (!userTeamDoc.exists) {
        console.log(`[ERROR] No user team found for user ${userId}`);
        return null;
      }

      const userTeam = userTeamDoc.data();
      console.log(`📋 Found user team: ${userTeam.teamName} with ${userTeam.selectedPlayers?.length || 0} players`);

      // Get all player IDs from the team
      const allPlayerIds = [
        ...(userTeam.selectedPlayers || []),
        ...(userTeam.substitutes || [])
      ];

      if (allPlayerIds.length === 0) {
        console.log(`[ERROR] No players found in user team ${userId}`);
        return null;
      }

      // Calculate performance for each gameweek
      const gameweeks = [];
      let totalPoints = 0;
      let bestWeek = null;
      let worstWeek = null;
      let highestRank = 999;
      let lowestRank = 1;

      // Get available gameweeks (we'll use the first 10 for now)
      const availableGameweeks = await this.getAvailableGameweeks(season);
      const gameweeksToProcess = availableGameweeks.slice(0, 10);

      for (const gameweek of gameweeksToProcess) {
        try {
          // Calculate team points for this gameweek
          const teamPoints = await this.calculateTeamPointsForGameweek(
            allPlayerIds,
            gameweek,
            season
          );

          if (teamPoints > 0) {
            // Generate a realistic rank (this would normally come from standings)
            const rank = Math.floor(Math.random() * 100) + 1;

            totalPoints += teamPoints;

            if (!bestWeek || teamPoints > bestWeek.points) {
              bestWeek = { gameweek, points: teamPoints, rank };
            }

            if (!worstWeek || teamPoints < worstWeek.points) {
              worstWeek = { gameweek, points: teamPoints, rank };
            }

            if (rank < highestRank) highestRank = rank;
            if (rank > lowestRank) lowestRank = rank;

            gameweeks.push({
              gameweek,
              points: teamPoints,
              rank,
              date: new Date(`2024-08-${17 + (gameweek - 1) * 7}`).toISOString(),
              status: 'completed'
            });
          }
        } catch (error) {
          console.error(`[ERROR] Error calculating points for gameweek ${gameweek}:`, error);
        }
      }

      if (gameweeks.length === 0) {
        console.log(`[ERROR] No gameweek data calculated for user ${userId}`);
        return null;
      }

      const averagePoints = totalPoints / gameweeks.length;

      const performanceData = {
        userId,
        season,
        teamName: userTeam.teamName,
        totalPoints,
        averagePoints: Math.round(averagePoints * 10) / 10,
        totalGameweeks: gameweeks.length,
        currentRank: gameweeks[gameweeks.length - 1]?.rank || 50,
        highestRank,
        lowestRank,
        bestGameweek: bestWeek,
        worstGameweek: worstWeek,
        gameweekHistory: gameweeks,
        lastUpdated: new Date().toISOString(),
        calculatedFromUserTeam: true // Flag to indicate this was calculated from user team
      };

      // Store the calculated performance data for future use
      await this.db
        .collection('teamPerformanceHistory')
        .doc(`${userId}_${season}`)
        .set(performanceData);

      console.log(`[SUCCESS] Calculated and stored team performance for user ${userId}`);
      return performanceData;

    } catch (error) {
      console.error('[ERROR] Error calculating team performance from user team:', error);
      throw error;
    }
  }

  /**
   * Calculate team points for a specific gameweek
   * @param {Array} playerIds - Array of player IDs
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<number>} Total team points
   */
  async calculateTeamPointsForGameweek(playerIds, gameweek, season = '2025/26') {
    try {
      let totalPoints = 0;

      for (const playerId of playerIds) {
        try {
          // Get player statistics for this gameweek using scoring engine
          const playerStats = await this.scoringEngine.getPlayerStatistics(playerId, season);

          if (playerStats && playerStats.success) {
            // Extract fantasy points from the player stats
            const fantasyPoints = playerStats.fantasy?.pointsTotal || 0;
            totalPoints += fantasyPoints;
          }
        } catch (error) {
          console.error(`[ERROR] Error getting stats for player ${playerId}:`, error);
          // Continue with other players even if one fails
        }
      }

      return totalPoints;
    } catch (error) {
      console.error('[ERROR] Error calculating team points for gameweek:', error);
      return 0;
    }
  }

  /**
   * Get available gameweeks for a season
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Array of available gameweeks
   */
  async getAvailableGameweeks(season = '2025/26') {
    try {
      // Use GameweekService to get available gameweeks
      const GameweekService = require('./GameweekService');
      const gameweekService = new GameweekService();
      return await gameweekService.getAvailableGameweeks(season);
    } catch (error) {
      console.error('[ERROR] Error getting available gameweeks:', error);
      // Fallback to default gameweeks
      return Array.from({ length: 10 }, (_, i) => i + 1);
    }
  }

  /**
   * Get gameweeks that have standings data
   * @param {string} season - Season identifier
   * @returns {Promise<Array<number>>} Array of gameweeks with standings
   */
  async getGameweeksWithStandings(season = '2025/26') {
    try {
      console.log(`[INFO] Getting gameweeks with standings for season: ${season}`);

      // Since documents are stored with IDs like "1_2025-26", "2_2025-26", etc.
      // we'll get all documents and filter by document ID pattern
      const snapshot = await this.db
        .collection('gameweekRankings')
        .get();

      let gameweeks = [];
      const safeSeason = season.replace(/\//g, '-');

      snapshot.forEach(doc => {
        const data = doc.data();
        const docId = doc.id;

        // Check if document has standings data
        if (data.gameweek && data.standings && data.standings.length > 0) {
          gameweeks.push(data.gameweek);
          console.log(`[FOUND] Gameweek ${data.gameweek} has ${data.standings.length} standings entries`);
        } else if (docId.includes('_')) {
          // Try to extract gameweek from document ID (format: gameweek_season)
          const parts = docId.split('_');
          if (parts.length >= 2) {
            const gameweekFromId = parseInt(parts[0]);
            const seasonFromId = parts[1];

            // Only include if it matches the requested season
            if (!isNaN(gameweekFromId) && gameweekFromId > 0 && seasonFromId === safeSeason) {
              gameweeks.push(gameweekFromId);
              console.log(`[FOUND] Gameweek ${gameweekFromId} found from document ID: ${docId}`);
            }
          }
        }
      });

      // Remove duplicates and sort
      const uniqueGameweeks = [...new Set(gameweeks)].sort((a, b) => a - b);
      console.log(`[INFO] Found ${uniqueGameweeks.length} gameweeks with standings: [${uniqueGameweeks.join(', ')}]`);

      return uniqueGameweeks;
    } catch (error) {
      console.error('[ERROR] Error getting gameweeks with standings:', error);
      return [];
    }
  }

  /**
   * Assign weekly points to all players (Your 5-step flow)
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Assignment result
   */
  /**
   * Assign weekly points to all players (Your 5-step flow)
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Assignment result
   */
  async assignWeeklyPlayerPoints(gameweek, season = '2025/26') {
    const processingKey = `assign_points_${gameweek}_${season}`;

    // Check if already processing this gameweek
    if (this.processingQueue && this.processingQueue.has(processingKey)) {
      console.log(`[SKIP] Skipping duplicate assignment for Gameweek ${gameweek} - already processing`);
      return {
        success: true,
        data: { message: 'Already processing this gameweek' }
      };
    }

    // Add to processing queue
    if (!this.processingQueue) {
      this.processingQueue = new Set();
    }
    this.processingQueue.add(processingKey);

    try {
      console.log(`[STARTUP] Starting weekly player points assignment for Gameweek ${gameweek}`);

      // Set current process
      this.currentProcess = {
        gameweek,
        season,
        startTime: new Date(),
        status: 'running'
      };

      // Step 1: Fetch all players from Firestore
      console.log(`📋 Step 1: Fetching all players from Firestore`);

      // Use PremierLeagueService or direct DB query
      let allPlayers = [];
      try {
        const playersSnapshot = await this.db.collection('players').get();
        if (!playersSnapshot.empty) {
          playersSnapshot.forEach(doc => {
            allPlayers.push({ id: doc.id, ...doc.data() });
          });
        }
      } catch (dbError) {
        console.error(`[ERROR] Failed to fetch players from Firestore:`, dbError);
        // Fail gracefully
        return { success: false, error: dbError.message };
      }

      console.log(`[SUCCESS] Found ${allPlayers.length} players to process`);

      const safeSeason = season.replace(/\//g, '-');

      // OPTIMIZATION: Fetch all player match stats for this gameweek once
      console.log(`📋 Step 1.5: Fetching all player match stats for Gameweek ${gameweek} once`);
      const statsSnapshot = await this.db
        .collection('player_match_stats')
        .where('gameweek', '==', gameweek)
        .where('season', '==', season)
        .get();

      const statsMap = new Map();
      statsSnapshot.forEach(doc => {
        const data = doc.data();
        const pId = data.playerId;
        if (!statsMap.has(pId)) {
          statsMap.set(pId, []);
        }
        statsMap.get(pId).push(data);
      });
      console.log(`[SUCCESS] Cached match stats for ${statsMap.size} players`);

      // OPTIMIZATION: Check which players already have points assigned
      console.log(`📋 Step 1.6: Checking for existing weekly points`);
      const existingPointsSnapshot = await this.db
        .collection('weekly_player_points')
        .where('gameweek', '==', gameweek)
        .where('season', '==', safeSeason)
        .get();

      const existingPointsIds = new Set();
      existingPointsSnapshot.forEach(doc => {
        const data = doc.data();
        existingPointsIds.add(data.playerId);
      });
      console.log(`[SUCCESS] Found ${existingPointsIds.size} existing weekly point records`);

      const results = [];
      let successCount = 0;
      let errorCount = 0;

      // Step 2: Process each player
      for (let i = 0; i < allPlayers.length; i++) {
        const player = allPlayers[i];

        // Check for pause before processing each player
        if (this.isPaused) {
          console.log(`[PAUSE] Process paused at player ${i + 1}/${allPlayers.length}: ${player.name}`);
          this.currentProcess.status = 'paused';
          this.currentProcess.pausedAt = new Date();
          this.currentProcess.processedCount = i;
          this.currentProcess.totalCount = allPlayers.length;

          // Wait for resume
          while (this.isPaused) {
            await new Promise(resolve => setTimeout(resolve, 1000)); // Check every second
          }

          console.log(`[RESUME] Process resumed, continuing from player ${i + 1}/${allPlayers.length}: ${player.name}`);
          this.currentProcess.status = 'running';
        }

        try {
          // Verify player ID is valid
          if (!player.id) continue;

          // OPTIMIZATION: Use local Set to check if exists
          if (existingPointsIds.has(player.id)) {
            // Already processed
            // successCount++; // Count as success if we wanted a full report
            // continue;
          }

          // Step 2: Get player statistics from CACHED memory map
          const playerMatchStats = statsMap.get(parseInt(player.id)) || null;

          let aggregatedStats = null;
          if (playerMatchStats && playerMatchStats.length > 0) {
            // Aggregate in memory if there are multiple matches
            aggregatedStats = this.aggregatePlayerStats(playerMatchStats);
          }

          // Step 3: Calculate points based on performance
          // If no stats, pass empty stats to get 0 points but valid structure
          const statsToScore = aggregatedStats || { minutes: 0 };
          const pointsResult = await this.calculatePlayerPoints(player.id, statsToScore, player.position, season);

          if (pointsResult.success) {
            // Step 4: Store player points in Firebase
            await this.storePlayerPointsInFirebase(
              player.id,
              gameweek,
              season,
              pointsResult.data,
              statsToScore,
              player // Pass player info for name and position
            );

            results.push({
              playerId: player.id,
              playerName: player.name,
              points: pointsResult.data.pointsTotal,
              success: true
            });
            successCount++;

            if (pointsResult.data.pointsTotal > 0) {
              console.log(`[SUCCESS] ${player.name}: ${pointsResult.data.pointsTotal} points assigned`);
            }
          } else {
            console.error(`[ERROR] Failed to calculate points for ${player.name}: ${pointsResult.error}`);
            errorCount++;
          }
        } catch (error) {
          console.error(`[ERROR] Error processing player ${player.name}:`, error);
          errorCount++;
        }
      }

      console.log(`[COMPLETED] Weekly player points assignment completed: ${successCount} successful, ${errorCount} errors`);

      // Clear current process
      this.currentProcess = null;

      return {
        success: true,
        data: {
          gameweek,
          season,
          totalPlayers: allPlayers.length,
          successful: successCount,
          errors: errorCount,
          results
        }
      };
    } catch (error) {
      console.error('[ERROR] Error in assignWeeklyPlayerPoints:', error);

      // Clear current process on error
      this.currentProcess = null;

      return {
        success: false,
        error: error.message
      };
    } finally {
      // Always remove from processing queue
      if (this.processingQueue) {
        this.processingQueue.delete(processingKey);
      }
    }
  }

  /**
   * Calculate points specifically for a list of players (e.g., after a match finishes)
   * Forces update even if points already exist.
   * @param {Array<string|number>} playerIds - Array of player IDs
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Calculation result
   */
  async calculatePointsForSpecificPlayers(playerIds, gameweek, season = '2025/26') {
    try {
      console.log(`[CALCULATE] Calculating points for ${playerIds.length} specific players in Gameweek ${gameweek}`);

      let successCount = 0;
      let errorCount = 0;
      const results = [];

      // Process each player
      for (const playerId of playerIds) {
        try {
          // fetch player details for name/position
          const playerDoc = await this.db.collection('players').doc(String(playerId)).get();
          let playerInfo = { name: `Player ${playerId}`, position: 'Unknown' };

          if (playerDoc.exists) {
            playerInfo = playerDoc.data();
          }

          // Fetch stats (forces refetch from DB which might have new data)
          const playerStats = await this.fetchPlayerStatsForGameweek(playerId, gameweek, season);

          // If no stats, we still process to update points (e.g. if they played 0 mins but were selected)
          // Or if they previously had points but now we want to update.
          const statsToScore = playerStats || { minutes: 0 };

          // Calculate points
          const pointsResult = await this.calculatePlayerPoints(playerId, statsToScore, playerInfo.position, season);

          if (pointsResult.success) {
            // Store points (overwrite existing)
            await this.storePlayerPointsInFirebase(
              playerId,
              gameweek,
              season,
              pointsResult.data,
              statsToScore,
              playerInfo
            );

            results.push({
              playerId,
              points: pointsResult.data.pointsTotal,
              success: true
            });
            successCount++;

            // console.log(`[SUCCESS] Updated ${playerInfo.name}: ${pointsResult.data.pointsTotal} points`);
          } else {
            console.error(`[ERROR] Failed to calculate points for ${playerInfo.name}: ${pointsResult.error}`);
            errorCount++;
          }
        } catch (error) {
          console.error(`[ERROR] Error processing player ${playerId}:`, error);
          errorCount++;
        }
      }

      console.log(`[COMPLETED] Specific player points calculation: ${successCount} updated, ${errorCount} errors`);

      return {
        success: true,
        updated: successCount,
        errors: errorCount,
        results
      };
    } catch (error) {
      console.error('[ERROR] Error in calculatePointsForSpecificPlayers:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Aggregate match stats into gameweek stats
   * @param {Array} playerMatchStats - Array of match stats for a player
   * @returns {Object} Aggregated stats
   */
  aggregatePlayerStats(playerMatchStats) {
    const aggregatedStats = {
      minutes: 0,
      goals: 0,
      assists: 0,
      shotsOnTarget: 0,
      keyPasses: 0,
      cleanSheet: false,
      tackles: 0,
      blocks: 0,
      interceptions: 0,
      clearances: 0,
      saves: 0,
      penaltySaves: 0,
      goalsAgainst: 0,
      yellowCards: 0,
      redCards: 0,
      ownGoals: 0,
      penaltyMissed: 0,
      matchesPlayed: 0
    };

    playerMatchStats.forEach(match => {
      aggregatedStats.matchesPlayed++;
      aggregatedStats.minutes += match.minutes || 0;
      aggregatedStats.goals += match.goals || 0;
      aggregatedStats.assists += match.assists || 0;
      aggregatedStats.shotsOnTarget += match.shotsOnTarget || 0;
      aggregatedStats.keyPasses += match.keyPasses || 0;

      if (match.cleanSheet && (match.minutes || 0) >= 60) {
        aggregatedStats.cleanSheet = true;
      }

      aggregatedStats.tackles += match.tackles || 0;
      aggregatedStats.blocks += match.blocks || 0;
      aggregatedStats.interceptions += match.interceptions || 0;
      aggregatedStats.clearances += match.clearances || 0;
      aggregatedStats.saves += match.saves || 0;
      aggregatedStats.penaltySaves += match.penaltySaves || 0;
      aggregatedStats.goalsAgainst += match.goalsAgainst || 0;
      aggregatedStats.yellowCards += match.yellowCards || 0;
      aggregatedStats.redCards += match.redCards || 0;
      aggregatedStats.ownGoals += match.ownGoals || 0;
      aggregatedStats.penaltyMissed += match.penaltyMissed || 0;
    });

    return aggregatedStats;
  }

  /**
   * Step 2: Fetch player statistics for a specific gameweek
   * Uses REAL DATA from 'player_match_stats' collection
   * @param {string} playerId - Player ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object|null>} Player statistics for the gameweek (aggregated from all matches)
   */
  async fetchPlayerStatsForGameweek(playerId, gameweek, season = '2025/26') {
    try {
      const pId = parseInt(playerId);

      const querySnapshot = await this.db
        .collection('player_match_stats')
        .where('playerId', '==', pId)
        .where('gameweek', '==', gameweek)
        .where('season', '==', season)
        .get();

      if (querySnapshot.empty) {
        return null;
      }

      const playerMatchStats = [];
      querySnapshot.forEach(doc => playerMatchStats.push(doc.data()));

      return this.aggregatePlayerStats(playerMatchStats);
    } catch (error) {
      console.error(`[ERROR] Error fetching stats for player ${playerId} from Firestore:`, error);
      return null;
    }
  }

  /**
   * Step 3: Calculate player points based on performance
   * @param {string} playerId - Player ID
   * @param {Object} stats - Player statistics
   * @param {string} position - Player position
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Points calculation result
   */
  async calculatePlayerPoints(playerId, stats, position, season = '2025/26') {
    try {
      // Use the existing scoring engine to calculate points
      const ruleset = await this.scoringEngine.getActiveRuleset(season);
      const { pointsTotal, breakdown } = this.scoringEngine.scorePlayer(stats, position, ruleset);

      return {
        success: true,
        data: {
          playerId,
          pointsTotal,
          breakdown,
          stats,
          position,
          rulesetId: ruleset.id
        }
      };
    } catch (error) {
      console.error(`[ERROR] Error calculating points for player ${playerId}:`, error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Step 4: Assign points to player (validation and preparation)
   * @param {string} playerId - Player ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @param {Object} pointsData - Points data
   * @returns {Promise<Object>} Assignment result
   */
  async assignPointsToPlayer(playerId, gameweek, season, pointsData) {
    try {
      // Validate the points data
      if (!pointsData || typeof pointsData.pointsTotal !== 'number') {
        return {
          success: false,
          error: 'Invalid points data'
        };
      }

      // Check if points already assigned for this gameweek
      const safeSeason = season.replace(/\//g, '-'); // Replace / with - for Firestore compatibility
      const existingDoc = await this.db
        .collection('weekly_player_points')
        .doc(`${playerId}_${gameweek}_${safeSeason}`)
        .get();

      if (existingDoc.exists) {
        console.log(`[WARNING] Points already assigned for player ${playerId} in Gameweek ${gameweek}`);
        return {
          success: true,
          data: existingDoc.data(),
          message: 'Points already assigned'
        };
      }

      return {
        success: true,
        data: pointsData
      };
    } catch (error) {
      console.error(`[ERROR] Error assigning points to player ${playerId}:`, error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Step 5: Store player points in Firebase
   * @param {string} playerId - Player ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @param {Object} pointsData - Points data
   * @param {Object} stats - Player statistics
   * @returns {Promise<void>}
   */
  async storePlayerPointsInFirebase(playerId, gameweek, season, pointsData, stats, playerInfo = null) {
    try {
      const safeSeason = season.replace(/\//g, '-'); // Replace / with - for Firestore compatibility
      const weeklyPlayerPoints = {
        playerId,
        gameweek,
        season: safeSeason, // Store the safe season format
        originalSeason: season, // Keep original season for reference
        playerName: playerInfo?.name || `Player ${playerId}`,
        position: playerInfo?.position || 'Unknown',
        pointsTotal: pointsData.pointsTotal,
        breakdown: pointsData.breakdown,
        stats: stats,
        rulesetId: pointsData.rulesetId,
        assignedAt: admin.firestore.FieldValue.serverTimestamp(),
        status: 'assigned'
      };
      await this.db
        .collection('weekly_player_points')
        .doc(`${playerId}_${gameweek}_${safeSeason}`)
        .set(weeklyPlayerPoints);

      // console.log(`💾 Stored weekly points for player ${playerId} (${playerInfo?.name || 'Unknown'}) in Gameweek ${gameweek}: ${pointsData.pointsTotal} points`);
    } catch (error) {
      console.error(`[ERROR] Error storing points for player ${playerId}:`, error);
      throw error;
    }
  }

  /**
   * Update team performance history
   * @param {string} userId - User ID
   * @param {string} season - Season identifier
   * @returns {Promise<void>}
   */
  async updateTeamPerformanceHistory(userId, season = '2025/26', performanceSnapshot = null) {
    try {
      console.log(`[UPDATE] Updating team performance history for user ${userId}`);

      let snapshot;
      if (performanceSnapshot) {
        // Use provided performance data (optimization for batch updates)
        snapshot = performanceSnapshot.filter(data => data.userId === userId);
      } else {
        // Get all weekly performances for this user from Firestore
        const querySnapshot = await this.db
          .collection('userWeeklyPerformance')
          .where('userId', '==', userId)
          .where('season', '==', season)
          .orderBy('gameweek', 'asc')
          .get();
        snapshot = [];
        querySnapshot.forEach(doc => snapshot.push(doc.data()));
      }

      const gameweekHistory = [];
      let totalPoints = 0;
      let bestGameweek = { gameweek: 0, points: 0 };
      let worstGameweek = { gameweek: 0, points: 999999 };

      snapshot.forEach(data => {
        gameweekHistory.push({
          gameweek: data.gameweek,
          points: data.totalPoints,
          rank: data.rank,
          captainPoints: data.captainPoints,
          benchPoints: data.benchPoints
        });

        totalPoints += data.totalPoints;

        if (data.totalPoints > bestGameweek.points) {
          bestGameweek = { gameweek: data.gameweek, points: data.totalPoints };
        }

        if (data.totalPoints < worstGameweek.points) {
          worstGameweek = { gameweek: data.gameweek, points: data.totalPoints };
        }
      });

      const averagePoints = gameweekHistory.length > 0 ? totalPoints / gameweekHistory.length : 0;

      // Get current rank (latest gameweek)
      const currentRank = gameweekHistory.length > 0 ? gameweekHistory[gameweekHistory.length - 1].rank : 0;

      // Calculate highest and lowest ranks
      const ranks = gameweekHistory.map(gw => gw.rank);
      const highestRank = ranks.length > 0 ? Math.min(...ranks) : 0;
      const lowestRank = ranks.length > 0 ? Math.max(...ranks) : 0;

      const historyData = {
        userId,
        season,
        totalGameweeks: gameweekHistory.length,
        totalPoints,
        averagePoints,
        bestGameweek,
        worstGameweek,
        currentRank,
        highestRank,
        lowestRank,
        gameweekHistory,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await this.db
        .collection('teamPerformanceHistory')
        .doc(`${userId}_${season}`)
        .set(historyData);

      console.log(`[SUCCESS] Updated team performance history for user ${userId}`);
    } catch (error) {
      console.error('[ERROR] Error updating team performance history:', error);
      throw error;
    }
  }

  /**
   * Get gameweek standings
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object|null>} Gameweek standings or null
   */
  async getGameweekStandings(gameweek, season = '2025/26') {
    try {
      const safeSeason = season.replace(/\//g, '-'); // Replace / with - for Firestore compatibility
      const docId = `${gameweek}_${safeSeason}`;
      const doc = await this.db
        .collection('gameweekRankings')
        .doc(docId)
        .get();

      if (!doc.exists) {
        return null;
      }

      return doc.data();
    } catch (error) {
      console.error('[ERROR] Error getting gameweek standings:', error);
      throw error;
    }
  }

  /**
   * Update unified points system with team performance points
   * @param {string} userId - User ID
   * @param {number} gameweek - Gameweek number
   * @param {number} gameweekPoints - Points earned this gameweek
   * @param {string} season - Season identifier
   * @returns {Promise<void>}
   */
  async updateUnifiedPointsWithTeamPerformance(userId, gameweek, gameweekPoints, season = '2025/26') {
    try {
      console.log(`[UNIFIED] Updating unified points for user ${userId}: +${gameweekPoints} team performance points (Gameweek ${gameweek})`);

      // Update unified points system with gameweek metadata
      await this.userPointsService.updateUserPoints(userId, 'teamPerformance', gameweekPoints, {
        gameweek,
        season,
        source: 'weekly_calculation',
        description: `Team Performance - Gameweek ${gameweek}`
      });

      console.log(`[SUCCESS] Updated unified points for user ${userId} with team performance points`);

      // Trigger gameweek ranking update for this gameweek (optional - can be done in batch later)
      // Note: This could be optimized to batch update rankings after all users are processed
      console.log(`[INFO] Team performance points updated for Gameweek ${gameweek} - rankings will be updated in batch`);

    } catch (error) {
      console.error(`[ERROR] Error updating unified points for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Trigger gameweek ranking update after weekly calculation
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Update result
   */
  async triggerGameweekRankingUpdate(gameweek, season = '2025/26') {
    try {
      console.log(`[GAMEWEEK] Triggering gameweek ranking update for Gameweek ${gameweek}`);

      const UserPointsService = require('./UserPointsService');
      const userPointsService = new UserPointsService();

      // Calculate and store gameweek rankings
      const rankings = await userPointsService.getGameweekRankings(gameweek, season);
      await userPointsService.storeGameweekRankings(gameweek, season, rankings);

      console.log(`[SUCCESS] Gameweek ranking update completed for Gameweek ${gameweek}: ${rankings.length} users ranked`);

      return {
        success: true,
        gameweek,
        season,
        rankingsCount: rankings.length
      };
    } catch (error) {
      console.error(`[ERROR] Error triggering gameweek ranking update for Gameweek ${gameweek}:`, error);
      return {
        success: false,
        error: error.message
      };
    }
  }
  /**
   * Recalculate all user points in unified system
   * @param {string} userId - User ID
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Recalculation result
   */
  async recalculateUserUnifiedPoints(userId, season = '2025/26') {
    try {
      console.log(`[RECALCULATE] Recalculating unified points for user ${userId}`);

      // Use UserPointsService to recalculate all points sources
      const result = await this.userPointsService.recalculateUserPoints(userId, season);

      console.log(`[SUCCESS] Recalculated unified points for user ${userId}`);
      return result;
    } catch (error) {
      console.error(`[ERROR] Error recalculating unified points for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * DEPRECATED: Use FixtureCompletionService + FirestoreSyncService stack instead
   * This method is kept for legacy compatibility but now just logs a warning.
   */
  async populatePlayerMatchStatsForGameweek(gameweek, season = '2025/26') {
    console.warn(`[DEPRECATED] populatePlayerMatchStatsForGameweek called. Use real API sync instead.`);
    return { success: true, populated: 0, message: 'Deprecated - using real data flow' };
  }
}

module.exports = WeeklyPointsService;


