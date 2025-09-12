const admin = require('firebase-admin');

class TeamScoreService {
  constructor() {
    this.db = admin.firestore();
  }

  /**
   * Calculate team score for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Object} Team score calculation result
   */
  async calculateTeamScore(userId, gameweek, season = '2025-26') {
    try {
      console.log(`🏆 Calculating team score for user ${userId}, gameweek ${gameweek}, season ${season}`);

      // 1. Get user team data
      const teamData = await this.getUserTeam(userId);
      if (!teamData) {
        throw new Error('User team not found');
      }

      // 2. Get player points for the gameweek
      const playerPoints = await this.getPlayerPointsForGameweek(gameweek, season);
      
      // 3. Calculate team score based on formation and player points
      const teamScore = await this.computeTeamScore(teamData, playerPoints, gameweek, season);

      // 4. Store team score
      await this.storeTeamScore(userId, gameweek, season, teamScore);

      console.log(`✅ Team score calculated: ${teamScore.totalScore} points`);

      return {
        success: true,
        data: {
          userId,
          gameweek,
          season,
          teamScore,
          calculatedAt: new Date()
        }
      };
    } catch (error) {
      console.error('❌ Error calculating team score:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Get user team data from Firestore
   * @param {String} userId - User ID
   * @returns {Object} User team data
   */
  async getUserTeam(userId) {
    try {
      const teamDoc = await this.db
        .collection('userTeams')
        .doc(userId)
        .get();

      if (!teamDoc.exists) {
        return null;
      }

      return teamDoc.data();
    } catch (error) {
      console.error('❌ Error getting user team:', error);
      throw error;
    }
  }

  /**
   * Get player points for a specific gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Array} Array of player points
   */
  async getPlayerPointsForGameweek(gameweek, season) {
    try {
      const safeSeason = season.replace('/', '-');
      const pointsSnapshot = await this.db
        .collection('weekly_player_points')
        .where('gameweek', '==', gameweek)
        .where('season', '==', safeSeason)
        .get();

      const playerPoints = {};
      pointsSnapshot.forEach(doc => {
        const data = doc.data();
        playerPoints[data.playerId] = {
          playerId: data.playerId,
          playerName: data.playerName || `Player ${data.playerId}`,
          position: data.position || 'Unknown',
          points: data.pointsTotal || 0,
          breakdown: data.breakdown || {}
        };
      });

      return playerPoints;
    } catch (error) {
      console.error('❌ Error getting player points:', error);
      throw error;
    }
  }

  /**
   * Compute team score based on formation and player points
   * @param {Object} teamData - User team data
   * @param {Object} playerPoints - Player points data
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Object} Calculated team score
   */
  async computeTeamScore(teamData, playerPoints, gameweek, season) {
    try {
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];
      const captain = teamData.captain;
      const viceCaptain = teamData.viceCaptain;
      const formation = teamData.formation || {};

      let startingXIPoints = 0;
      let benchPoints = 0;
      let captainPoints = 0;
      let viceCaptainPoints = 0;
      const playerBreakdown = [];

      // Calculate points for starting XI
      selectedPlayers.forEach(playerId => {
        const playerData = playerPoints[playerId];
        if (playerData) {
          let points = playerData.points;
          
          // Apply captain multiplier (2x)
          if (playerId === captain) {
            points *= 2;
            captainPoints = points;
          }
          // Apply vice-captain multiplier (1.5x) if captain didn't play
          else if (playerId === viceCaptain && captainPoints === 0) {
            points *= 1.5;
            viceCaptainPoints = points;
          }

          startingXIPoints += points;
          
          // Debug logging
          if (playerData.playerName === undefined) {
            console.log(`⚠️ Starting XI - Undefined playerName for player ${playerId}:`, playerData);
          }
          if (playerData.position === undefined) {
            console.log(`⚠️ Starting XI - Undefined position for player ${playerId}:`, playerData);
          }
          
          playerBreakdown.push({
            playerId,
            playerName: playerData.playerName || `Player ${playerId}`,
            position: playerData.position || 'Unknown',
            points,
            isStarter: true,
            isCaptain: playerId === captain,
            isViceCaptain: playerId === viceCaptain
          });
        } else {
          console.log(`⚠️ Starting XI - No player data found for player ${playerId}`);
        }
      });

      // Calculate points for substitutes
      substitutes.forEach(playerId => {
        const playerData = playerPoints[playerId];
        if (playerData) {
          benchPoints += playerData.points;
          
          // Debug logging
          if (playerData.playerName === undefined) {
            console.log(`⚠️ Substitutes - Undefined playerName for player ${playerId}:`, playerData);
          }
          if (playerData.position === undefined) {
            console.log(`⚠️ Substitutes - Undefined position for player ${playerId}:`, playerData);
          }
          
          playerBreakdown.push({
            playerId,
            playerName: playerData.playerName || `Player ${playerId}`,
            position: playerData.position || 'Unknown',
            points: playerData.points,
            isStarter: false,
            isCaptain: false,
            isViceCaptain: false
          });
        } else {
          console.log(`⚠️ Substitutes - No player data found for player ${playerId}`);
        }
      });

      const totalScore = startingXIPoints + benchPoints;

      return {
        totalScore,
        startingXIPoints,
        benchPoints,
        captainPoints,
        viceCaptainPoints,
        formation: formation.name || 'Unknown',
        playerBreakdown,
        gameweek,
        season,
        calculatedAt: new Date()
      };
    } catch (error) {
      console.error('❌ Error computing team score:', error);
      throw error;
    }
  }

  /**
   * Store team score in Firestore
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @param {Object} teamScore - Team score data
   */
  async storeTeamScore(userId, gameweek, season, teamScore) {
    try {
      const safeSeason = season.replace('/', '-');
      const docId = `${userId}_${gameweek}_${safeSeason}`;
      
      // Clean playerBreakdown to ensure no undefined values
      const cleanPlayerBreakdown = teamScore.playerBreakdown.map((player, index) => {
        // Debug logging for undefined values
        if (player.playerName === undefined) {
          console.log(`⚠️ Undefined playerName for player ${index}:`, player);
        }
        if (player.position === undefined) {
          console.log(`⚠️ Undefined position for player ${index}:`, player);
        }
        
        return {
          playerId: player.playerId || '',
          playerName: player.playerName || `Player ${player.playerId || 'Unknown'}`,
          position: player.position || 'Unknown',
          points: player.points || 0,
          isStarter: Boolean(player.isStarter),
          isCaptain: Boolean(player.isCaptain),
          isViceCaptain: Boolean(player.isViceCaptain)
        };
      });

      const scoreData = {
        userId,
        gameweek,
        season: safeSeason,
        teamName: teamScore.teamName || 'My Team',
        totalScore: teamScore.totalScore || 0,
        startingXIPoints: teamScore.startingXIPoints || 0,
        benchPoints: teamScore.benchPoints || 0,
        captainPoints: teamScore.captainPoints || 0,
        viceCaptainPoints: teamScore.viceCaptainPoints || 0,
        formation: teamScore.formation || 'Unknown',
        playerBreakdown: cleanPlayerBreakdown,
        calculatedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await this.db
        .collection('teamScores')
        .doc(docId)
        .set(scoreData);

      console.log(`💾 Team score stored: ${docId}`);
    } catch (error) {
      console.error('❌ Error storing team score:', error);
      throw error;
    }
  }

  /**
   * Get team score for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Object} Team score data
   */
  async getTeamScore(userId, gameweek, season = '2025-26') {
    try {
      const safeSeason = season.replace('/', '-');
      const docId = `${userId}_${gameweek}_${safeSeason}`;
      
      const scoreDoc = await this.db
        .collection('teamScores')
        .doc(docId)
        .get();

      if (!scoreDoc.exists) {
        return null;
      }

      return scoreDoc.data();
    } catch (error) {
      console.error('❌ Error getting team score:', error);
      throw error;
    }
  }

  /**
   * Get all team scores for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @returns {Array} Array of team scores
   */
  async getAllTeamScores(userId, season = '2025-26') {
    try {
      const safeSeason = season.replace('/', '-');
      const scoresSnapshot = await this.db
        .collection('teamScores')
        .where('userId', '==', userId)
        .where('season', '==', safeSeason)
        .orderBy('gameweek', 'asc')
        .get();

      const scores = [];
      scoresSnapshot.forEach(doc => {
        scores.push({
          id: doc.id,
          ...doc.data()
        });
      });

      return scores;
    } catch (error) {
      console.error('❌ Error getting all team scores:', error);
      throw error;
    }
  }

  /**
   * Calculate seasonal team statistics
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @returns {Object} Seasonal team statistics
   */
  async calculateSeasonalStats(userId, season = '2025-26') {
    try {
      const scores = await this.getAllTeamScores(userId, season);
      
      if (scores.length === 0) {
        return {
          totalPoints: 0,
          averagePoints: 0,
          bestWeek: null,
          worstWeek: null,
          totalGameweeks: 0,
          consistency: 0
        };
      }

      const totalPoints = scores.reduce((sum, score) => sum + score.totalScore, 0);
      const averagePoints = totalPoints / scores.length;
      
      const bestWeek = scores.reduce((best, current) => 
        current.totalScore > best.totalScore ? current : best
      );
      
      const worstWeek = scores.reduce((worst, current) => 
        current.totalScore < worst.totalScore ? current : worst
      );

      // Calculate consistency (standard deviation)
      const variance = scores.reduce((sum, score) => 
        sum + Math.pow(score.totalScore - averagePoints, 2), 0
      ) / scores.length;
      const consistency = Math.sqrt(variance);

      return {
          totalPoints,
          averagePoints: Math.round(averagePoints * 100) / 100,
          bestWeek: {
            gameweek: bestWeek.gameweek,
            points: bestWeek.totalScore
          },
          worstWeek: {
            gameweek: worstWeek.gameweek,
            points: worstWeek.totalScore
          },
          totalGameweeks: scores.length,
          consistency: Math.round(consistency * 100) / 100,
          scores: scores.map(score => ({
            gameweek: score.gameweek,
            totalScore: score.totalScore,
            startingXIPoints: score.startingXIPoints,
            benchPoints: score.benchPoints
          }))
        };
    } catch (error) {
      console.error('❌ Error calculating seasonal stats:', error);
      throw error;
    }
  }

  /**
   * Calculate team scores for all users in a gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Object} Batch calculation result
   */
  async calculateAllTeamScores(gameweek, season = '2025-26') {
    try {
      console.log(`🏆 Calculating team scores for all users, gameweek ${gameweek}`);

      // Get all user teams
      const teamsSnapshot = await this.db
        .collection('userTeams')
        .get();

      const results = [];
      let successCount = 0;
      let errorCount = 0;

      for (const teamDoc of teamsSnapshot.docs) {
        try {
          const userId = teamDoc.id;
          const result = await this.calculateTeamScore(userId, gameweek, season);
          
          if (result.success) {
            successCount++;
            results.push({
              userId,
              success: true,
              totalScore: result.data.teamScore.totalScore
            });
          } else {
            errorCount++;
            results.push({
              userId,
              success: false,
              error: result.error
            });
          }
        } catch (error) {
          errorCount++;
          results.push({
            userId: teamDoc.id,
            success: false,
            error: error.message
          });
        }
      }

      console.log(`✅ Team scores calculated: ${successCount} successful, ${errorCount} errors`);

      return {
        success: true,
        data: {
          gameweek,
          season,
          results,
          summary: {
            totalTeams: teamsSnapshot.size,
            successful: successCount,
            errors: errorCount
          }
        }
      };
    } catch (error) {
      console.error('❌ Error calculating all team scores:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Get team leaderboard for a season
   * @param {String} season - Season identifier
   * @returns {Array} Team leaderboard
   */
  async getTeamLeaderboard(season = '2025-26') {
    try {
      const safeSeason = season.replace('/', '-');
      const scoresSnapshot = await this.db
        .collection('teamScores')
        .where('season', '==', safeSeason)
        .get();

      // Group scores by user
      const userScores = {};
      scoresSnapshot.forEach(doc => {
        const data = doc.data();
        if (!userScores[data.userId]) {
          userScores[data.userId] = {
            userId: data.userId,
            teamName: data.teamName,
            totalPoints: 0,
            gameweeks: 0,
            scores: []
          };
        }
        userScores[data.userId].totalPoints += data.totalScore;
        userScores[data.userId].gameweeks++;
        userScores[data.userId].scores.push({
          gameweek: data.gameweek,
          points: data.totalScore
        });
      });

      // Convert to array and sort by total points
      const leaderboard = Object.values(userScores)
        .map(user => ({
          ...user,
          averagePoints: user.totalPoints / user.gameweeks
        }))
        .sort((a, b) => b.totalPoints - a.totalPoints);

      // Add rankings
      leaderboard.forEach((user, index) => {
        user.rank = index + 1;
      });

      return leaderboard;
    } catch (error) {
      console.error('❌ Error getting team leaderboard:', error);
      throw error;
    }
  }
}

module.exports = TeamScoreService;
