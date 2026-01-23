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
      
      const standings = [];
      let processedCount = 0;
      let errorCount = 0;
      
      // Step 2: Calculate points for each user's team using unified points system
      for (const doc of userTeamsSnapshot.docs) {
        try {
          const teamData = doc.data();
          const userId = doc.id;
          
          console.log(`[REFRESHING] Processing team for user: ${userId}`);
          console.log(`📋 Team data structure:`, JSON.stringify(teamData, null, 2));
          
          // Fetch user's display name from users collection
          let userDisplayName = 'Unknown User';
          try {
            const userDoc = await this.db.collection('users').doc(userId).get();
            if (userDoc.exists) {
              const userData = userDoc.data();
              userDisplayName = userData.displayName || userData.email || 'Unknown User';
              console.log(`👤 User display name: ${userDisplayName}`);
            } else {
              console.log(`[WARNING] User document not found for userId: ${userId}`);
            }
          } catch (userError) {
            console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
          }
          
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
          const playerPoints = [];
          
          // Process selected players (starting XI)
          for (const playerId of selectedPlayers) {
            try {
              console.log(`[SOCCER] Processing selected player: ${playerId}`);
              
              // Get player's weekly points
              const playerPointsData = await this.getPlayerPointsForGameweek(
                [playerId], 
                gameweek, 
                season
              );
              
              if (playerPointsData && playerPointsData.length > 0) {
                const points = playerPointsData[0].pointsTotal || 0;
                totalPoints += points;
                
                playerPoints.push({
                  playerId: playerId,
                  playerName: playerPointsData[0].playerName || `Player ${playerId}`,
                  position: playerPointsData[0].position || 'Unknown',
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
              console.log(`[SUBSTITUTE] Processing substitute player: ${playerId}`);
              
              // Get player's weekly points
              const playerPointsData = await this.getPlayerPointsForGameweek(
                [playerId], 
                gameweek, 
                season
              );
              
              if (playerPointsData && playerPointsData.length > 0) {
                const points = playerPointsData[0].pointsTotal || 0;
                benchPoints += points;
                
                playerPoints.push({
                  playerId: playerId,
                  playerName: playerPointsData[0].playerName || `Player ${playerId}`,
                  position: playerPointsData[0].position || 'Unknown',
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
            benchPoints,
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
      standings.sort((a, b) => b.totalPoints - a.totalPoints);
      
      standings.forEach((standing, index) => {
        standing.rank = index + 1;
      });
      
      // Step 4: Store the real standings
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
  async isWeeklyPlayerPointsComplete(gameweek, season = '2025/26') {
    try {
      const safeSeason = season.replace(/\//g, '-');
      
      // Check if ANY weekly_player_points exist for this gameweek using composite IDs
      // We need to check a few sample composite IDs to see if data exists
      const MockDataService = require('./MockDataService');
      const mockDataService = new MockDataService();
      const allPlayers = await mockDataService.getPlayers();
      
      // Check first few players to see if any data exists
      let hasData = false;
      let totalPlayersWithPoints = 0;
      
      for (let i = 0; i < Math.min(5, allPlayers.length); i++) {
        const player = allPlayers[i];
        const existingDoc = await this.db
          .collection('weekly_player_points')
          .doc(`${player.id}_${gameweek}_${safeSeason}`)
          .get();
        
        if (existingDoc.exists) {
          hasData = true;
          break; // Found at least one, that's enough to know data exists
        }
      }
      
      if (hasData) {
        // Count all players with points for this gameweek
        for (const player of allPlayers) {
          const existingDoc = await this.db
            .collection('weekly_player_points')
            .doc(`${player.id}_${gameweek}_${safeSeason}`)
            .get();
          
          if (existingDoc.exists) {
            totalPlayersWithPoints++;
          }
        }
        
        const totalPlayers = allPlayers.length;
        
        const completionRate = totalPlayersWithPoints / totalPlayers;
        const isComplete = completionRate >= 0.9; // 90% threshold
        
        console.log(`[STATS] Gameweek ${gameweek} completion check: ${totalPlayersWithPoints}/${totalPlayers} players have points (${(completionRate * 100).toFixed(1)}%) - ${isComplete ? 'COMPLETE' : 'INCOMPLETE'}`);
        
        return isComplete;
      } else {
        console.log(`[STATS] Gameweek ${gameweek} completion check: 0 players have points - INCOMPLETE`);
        return false;
      }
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
      benchPoints += playerPoints;
      totalPoints += playerPoints;

      playerContributions.push({
        playerId,
        points: playerPoints,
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
          .collection('gameweekStandings')
          .doc(standingsDocId)
          .set({
            gameweek,
            season: safeSeason,
            originalSeason: season,
            standings: [],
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
          standings,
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
      return Array.from({length: 10}, (_, i) => i + 1);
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
      
      // Step 1: Fetch all players (from mock data)
      console.log(`📋 Step 1: Fetching all players from mock data`);
      const MockDataService = require('./MockDataService');
      const mockDataService = new MockDataService();
      const allPlayers = await mockDataService.getPlayers();
      
      console.log(`[SUCCESS] Found ${allPlayers.length} players to process`);
      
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
          // OPTIMIZATION: Check if points already exist BEFORE doing expensive calculations
          const safeSeason = season.replace(/\//g, '-');
          const existingDoc = await this.db
            .collection('weekly_player_points')
            .doc(`${player.id}_${gameweek}_${safeSeason}`)
            .get();
          
          if (existingDoc.exists) {
            console.log(`[SKIP] Skipping player ${player.name} (ID: ${player.id}) - points already assigned`);
            continue; // Skip this player entirely
          }
          
          console.log(`[REFRESHING] Processing player: ${player.name} (ID: ${player.id})`);
          
          // Step 2: Fetch player statistics for the week from mock data ONLY
          const playerStats = await this.fetchPlayerStatsForGameweek(player.id, gameweek, season);
          
          if (!playerStats) {
            console.log(`[WARNING] No stats found in mock data for player ${player.name} in Gameweek ${gameweek} - skipping`);
            errorCount++;
            continue;
          }
          
          // Step 3: Calculate points based on performance
          const pointsResult = await this.calculatePlayerPoints(player.id, playerStats, player.position, season);
          
          if (pointsResult.success) {
            // Step 4: Store player points in Firebase
            await this.storePlayerPointsInFirebase(
              player.id,
              gameweek,
              season,
              pointsResult.data,
              playerStats,
              player // Pass player info for name and position
            );
            
            results.push({
              playerId: player.id,
              playerName: player.name,
              points: pointsResult.data.pointsTotal,
              success: true
            });
            successCount++;
            
            console.log(`[SUCCESS] ${player.name}: ${pointsResult.data.pointsTotal} points assigned`);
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
   * Step 2: Fetch player statistics for a specific gameweek
   * ONLY uses mock data from player_match_stats.json
   * @param {string} playerId - Player ID
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object|null>} Player statistics for the gameweek (aggregated from all matches)
   */
  async fetchPlayerStatsForGameweek(playerId, gameweek, season = '2025/26') {
    try {
      const MockDataService = require('./MockDataService');
      const mockDataService = new MockDataService();
      
      // Get all player match stats for this player in this gameweek from mock data
      const matchStats = await mockDataService.getPlayerMatchStats(playerId, gameweek);
      
      if (!matchStats || matchStats.length === 0) {
        console.log(`[WARNING] No match stats found in mock data for player ${playerId} in Gameweek ${gameweek}`);
        return null;
      }
      
      // Aggregate stats from all matches in the gameweek
      const aggregatedStats = {
        minutes: 0,
        goals: 0,
        assists: 0,
        shotsOnTarget: 0,
        keyPasses: 0,
        cleanSheet: false, // True if at least one clean sheet
        tackles: 0,
        blocks: 0,
        interceptions: 0,
        clearances: 0,
        saves: 0,
        penaltySaves: 0,
        goalsAgainst: 0,
        yellowCards: 0,
        redCards: 0
      };
      
      // Sum up stats from all matches
      matchStats.forEach(match => {
        aggregatedStats.minutes += match.minutes || 0;
        aggregatedStats.goals += match.goals || 0;
        aggregatedStats.assists += match.assists || 0;
        aggregatedStats.shotsOnTarget += match.shotsOnTarget || 0;
        aggregatedStats.keyPasses += match.keyPasses || 0;
        aggregatedStats.cleanSheet = aggregatedStats.cleanSheet || (match.cleanSheet === true);
        aggregatedStats.tackles += match.tackles || 0;
        aggregatedStats.blocks += match.blocks || 0;
        aggregatedStats.interceptions += match.interceptions || 0;
        aggregatedStats.clearances += match.clearances || 0;
        aggregatedStats.saves += match.saves || 0;
        aggregatedStats.penaltySaves += match.penaltySaves || 0;
        aggregatedStats.goalsAgainst += match.goalsAgainst || 0;
        aggregatedStats.yellowCards += match.yellowCards || 0;
        aggregatedStats.redCards += match.redCards || 0;
      });
      
      console.log(`[SUCCESS] Aggregated stats for player ${playerId} in Gameweek ${gameweek}: ${matchStats.length} matches, ${aggregatedStats.minutes} minutes, ${aggregatedStats.goals} goals`);
      
      return aggregatedStats;
    } catch (error) {
      console.error(`[ERROR] Error fetching stats for player ${playerId} from mock data:`, error);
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
      
      console.log(`💾 Stored weekly points for player ${playerId} (${playerInfo?.name || 'Unknown'}) in Gameweek ${gameweek}: ${pointsData.pointsTotal} points`);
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
  async updateTeamPerformanceHistory(userId, season = '2025/26') {
    try {
      console.log(`[UPDATE] Updating team performance history for user ${userId}`);

      // Get all weekly performances for this user
      const snapshot = await this.db
        .collection('userWeeklyPerformance')
        .where('userId', '==', userId)
        .where('season', '==', season)
        .orderBy('gameweek', 'asc')
        .get();

      const gameweekHistory = [];
      let totalPoints = 0;
      let bestGameweek = { gameweek: 0, points: 0 };
      let worstGameweek = { gameweek: 0, points: 999999 };

      snapshot.forEach(doc => {
        const data = doc.data();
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
   * Populate player match stats to Firestore from mock data when gameweek is finished
   * This ensures data is available for point calculations
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Population result
   */
  async populatePlayerMatchStatsForGameweek(gameweek, season = '2025/26') {
    try {
      console.log(`[POPULATE] Populating player match stats for Gameweek ${gameweek} from mock data...`);
      
      // Get all players
      const playersSnapshot = await this.db.collection('players').get();
      if (playersSnapshot.empty) {
        console.log(`[WARNING] No players found in Firestore`);
        return {
          success: false,
          error: 'No players found',
          populated: 0
        };
      }
      
      // Get fixtures for this gameweek
      const fixtures = await this.gameweekService.getGameweekFixtures(gameweek, season);
      if (fixtures.length === 0) {
        console.log(`[WARNING] No fixtures found for Gameweek ${gameweek}`);
        return {
          success: false,
          error: 'No fixtures found',
          populated: 0
        };
      }
      
      const MockDataService = require('./MockDataService');
      const mockDataService = new MockDataService();
      
      let populatedCount = 0;
      let skippedCount = 0;
      let errorCount = 0;
      
      // Process players in batches
      const batchSize = 50;
      const players = [];
      playersSnapshot.forEach(doc => {
        players.push({ id: doc.id, ...doc.data() });
      });
      
      for (let i = 0; i < players.length; i += batchSize) {
        const batch = players.slice(i, i + batchSize);
        
        const batchPromises = batch.map(async (player) => {
          try {
            // Check if stats already exist for this player in this gameweek
            const existingStats = await this.db
              .collection('player_match_stats')
              .where('playerId', '==', parseInt(player.id))
              .where('gameweek', '==', gameweek)
              .where('season', '==', season)
              .limit(1)
              .get();
            
            if (!existingStats.empty) {
              skippedCount++;
              return; // Skip if already exists
            }
            
            // Get player's team
            const teamId = player.teamId;
            if (!teamId) {
              console.log(`[WARNING] Player ${player.id} has no teamId, skipping`);
              return;
            }
            
            // Find matches where player's team played
            const teamMatches = fixtures.filter(f => 
              f.homeTeamId === teamId || f.awayTeamId === teamId
            );
            
            if (teamMatches.length === 0) {
              // Player's team didn't play in this gameweek
              // Check mock data first to see if player has zero stats there
              let shouldUseZero = true;
              
              try {
                const mockPlayerStats = await mockDataService.getPlayerStatistics(player.id);
                if (mockPlayerStats && (mockPlayerStats.minutesPlayed > 0 || mockPlayerStats.goals > 0 || mockPlayerStats.assists > 0)) {
                  // Player has stats in mock data, but team didn't play this gameweek
                  // This is valid - player might not have played in this specific gameweek
                  shouldUseZero = true;
                }
              } catch (mockError) {
                // Mock data not found or error - continue with zero stats
                console.log(`[INFO] Could not check mock data for player ${player.id}, using zero stats`);
              }
              
              // Use zero stats (player's team didn't play or player has zero stats in mock data)
              const zeroStats = {
                playerId: parseInt(player.id),
                playerName: player.name || `Player ${player.id}`,
                position: player.position || 'MID',
                matchId: `no_match_${gameweek}`,
                teamId: teamId,
                season: season,
                gameweek: gameweek,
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
                source: 'mock_data_zero',
                populatedAt: admin.firestore.FieldValue.serverTimestamp()
              };
              
              await this.db.collection('player_match_stats').add(zeroStats);
              populatedCount++;
              return;
            }
            
            // Get mock data for player
            let playerStats = null;
            try {
              playerStats = await mockDataService.getPlayerStatistics(player.id);
            } catch (mockError) {
              // Mock data not found - continue with zero stats for this match
              console.log(`[INFO] Could not get mock data for player ${player.id}, using zero stats for match`);
              playerStats = null;
            }
            
            // For each match, create player stats
            for (const match of teamMatches) {
              // Check if stats already exist for this player-match combination
              const matchIdForQuery = String(match.matchId || match.id || `match_${match.id}`);
              const existingMatchStats = await this.db
                .collection('player_match_stats')
                .where('playerId', '==', parseInt(player.id))
                .where('matchId', '==', matchIdForQuery)
                .where('gameweek', '==', gameweek)
                .limit(1)
                .get();
              
              if (!existingMatchStats.empty) {
                continue; // Skip if already exists
              }
              
              // Create realistic gameweek stats from mock data (scaled season stats)
              const gameweeksInSeason = 38;
              const baseMultiplier = 1 / gameweeksInSeason;
              const position = player.position || 'MID';
              
              // Check if player has zero stats in mock data
              let useZeroStats = false;
              if (!playerStats || 
                  (playerStats.minutesPlayed === 0 && 
                   playerStats.goals === 0 && 
                   playerStats.assists === 0 &&
                   playerStats.tackles === 0 &&
                   playerStats.saves === 0)) {
                // Player has zero stats in mock data - use zero stats for this match
                useZeroStats = true;
              }
              
              const matchStats = {
                playerId: parseInt(player.id),
                playerName: player.name || `Player ${player.id}`,
                position: position,
                matchId: String(match.matchId || match.id || `match_${match.id}`), // Ensure matchId is always a string
                teamId: teamId,
                season: season,
                gameweek: gameweek,
                minutes: useZeroStats ? 0 : Math.min(90, Math.floor((playerStats?.minutesPlayed || 0) * baseMultiplier * (0.8 + Math.random() * 0.4))),
                goals: useZeroStats ? 0 : Math.floor((playerStats?.goals || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                assists: useZeroStats ? 0 : Math.floor((playerStats?.assists || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                shotsOnTarget: useZeroStats ? 0 : Math.floor((playerStats?.shotsOnTarget || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                keyPasses: useZeroStats ? 0 : Math.floor((playerStats?.keyPasses || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                cleanSheet: false,
                tackles: useZeroStats ? 0 : Math.floor((playerStats?.tackles || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                blocks: useZeroStats ? 0 : Math.floor((playerStats?.blocks || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                interceptions: useZeroStats ? 0 : Math.floor((playerStats?.interceptions || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                clearances: useZeroStats ? 0 : Math.floor((playerStats?.clearances || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                saves: useZeroStats ? 0 : Math.floor((playerStats?.saves || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                penaltySaves: useZeroStats ? 0 : Math.floor((playerStats?.penaltySaves || 0) * baseMultiplier),
                goalsAgainst: useZeroStats ? 0 : Math.floor((playerStats?.goalsAgainst || 0) * baseMultiplier * (0.5 + Math.random() * 1.0)),
                yellowCards: Math.random() < 0.1 ? 1 : 0,
                redCards: Math.random() < 0.02 ? 1 : 0,
                source: useZeroStats ? 'mock_data_zero' : 'mock_data',
                populatedAt: admin.firestore.FieldValue.serverTimestamp()
              };
              
              // Set clean sheet for DEF/GK if goals against is 0 and minutes >= 60
              if ((position === 'DEF' || position === 'GK') && matchStats.goalsAgainst === 0 && matchStats.minutes >= 60) {
                matchStats.cleanSheet = true;
              }
              
              // Store in Firestore
              await this.db.collection('player_match_stats').add(matchStats);
              populatedCount++;
            }
          } catch (error) {
            console.error(`[ERROR] Error populating stats for player ${player.id}:`, error);
            errorCount++;
          }
        });
        
        await Promise.allSettled(batchPromises);
        console.log(`[PROGRESS] Processed batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(players.length / batchSize)}`);
      }
      
      console.log(`[SUCCESS] Populated player match stats for Gameweek ${gameweek}: ${populatedCount} new stats, ${skippedCount} already existed, ${errorCount} errors`);
      
      return {
        success: true,
        gameweek,
        season,
        populated: populatedCount,
        skipped: skippedCount,
        errors: errorCount
      };
    } catch (error) {
      console.error(`[ERROR] Error populating player match stats for Gameweek ${gameweek}:`, error);
      return {
        success: false,
        error: error.message,
        populated: 0
      };
    }
  }
}

module.exports = WeeklyPointsService;


