const admin = require('firebase-admin');

class UserPointsService {
  constructor() {
    this.db = admin.firestore();
    this.batchSize = 500; // Optimized for 1M+ users
    this.cache = new Map(); // Simple in-memory cache
    this.cacheTimeout = 300000; // 5 minutes
  }

  /**
   * Get user's complete points summary in a single query (OPTIMIZED FOR 1M+ USERS)
   * @param {String} userId - User ID
   * @returns {Promise<Object>} Complete points summary
   */
  async getUserPointsSummary(userId) {
    try {
      // Check cache first
      const cacheKey = `user_points:${userId}`;
      const cached = this.getFromCache(cacheKey);
      if (cached) {
        return cached;
      }

      // Single document read - all points data in one place
      const doc = await this.db.collection('userPointsSummary').doc(userId).get();
      
      if (!doc.exists) {
        // Initialize user if doesn't exist
        await this.initializeUserPoints(userId);
        return await this.getUserPointsSummary(userId);
      }

      const data = doc.data();
      
      // Cache the result
      this.setCache(cacheKey, data);
      
      return {
        userId: data.userId,
        totalPoints: data.totalPoints || 0,
        rank: data.rank || 0,
        percentile: data.percentile || 0,
        pointsBreakdown: data.pointsBreakdown || {
          teamPerformance: 0,
          signupBonus: 0,
          draftBonus: 0,
          referralPoints: 0,
          predictionPoints: 0
        },
        lastUpdated: data.lastUpdated,
        season: data.season || '2025/26'
      };
    } catch (error) {
      console.error('[ERROR] Error getting user points summary:', error);
      throw error;
    }
  }

  /**
   * Update user points from any source with optimized batch processing
   * @param {String} userId - User ID
   * @param {String} source - Point source ('team_performance', 'referral', 'prediction', etc.)
   * @param {Number} points - Points to add/subtract
   * @param {Object} metadata - Additional data
   */
  async updateUserPoints(userId, source, points, metadata = {}) {
    try {
      const batch = this.db.batch();
      
      // Update userPointsSummary (NEW UNIFIED COLLECTION)
      const summaryRef = this.db.collection('userPointsSummary').doc(userId);
      batch.update(summaryRef, {
        [`pointsBreakdown.${source}`]: admin.firestore.FieldValue.increment(points),
        totalPoints: admin.firestore.FieldValue.increment(points),
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
        _version: admin.firestore.FieldValue.increment(1)
      });

      // Create transaction record
      const transactionRef = this.db.collection('userPointsTransactions').doc();
      batch.set(transactionRef, {
        id: transactionRef.id,
        userId,
        source,
        points,
        metadata,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });

      await batch.commit();
      
      // Invalidate cache
      this.invalidateUserCache(userId);
      
      console.log(`[SUCCESS] Updated ${points} points for user ${userId} from ${source}`);
      
      return {
        success: true,
        userId,
        pointsAdded: points,
        source,
        newTotal: await this.getUserTotalPoints(userId)
      };
    } catch (error) {
      console.error('[ERROR] Error updating user points:', error);
      throw error;
    }
  }

  /**
   * Initialize user points if they don't exist
   */
  async initializeUserPoints(userId) {
    try {
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error(`User ${userId} not found`);
      }

      const userData = userDoc.data();
      
      const initialPoints = {
        userId,
        totalPoints: userData.totalPoints || 0,
        rank: 0,
        percentile: 0,
        pointsBreakdown: {
          teamPerformance: 0,
          signupBonus: userData.signupBonus || 0,
          draftBonus: userData.draftBonus || 0,
          referralPoints: 0,
          predictionPoints: 0
        },
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
        season: '2025/26',
        _version: 1
      };

      await this.db.collection('userPointsSummary').doc(userId).set(initialPoints);
      
      console.log(`[INIT] Initialized points for user ${userId}`);
    } catch (error) {
      console.error('[ERROR] Error initializing user points:', error);
      throw error;
    }
  }

  /**
   * Get user's total points quickly
   */
  async getUserTotalPoints(userId) {
    try {
      const doc = await this.db.collection('userPointsSummary').doc(userId).get();
      return doc.exists ? doc.data().totalPoints : 0;
    } catch (error) {
      console.error('[ERROR] Error getting user total points:', error);
      return 0;
    }
  }

  // Cache helper methods
  getFromCache(key) {
    const cached = this.cache.get(key);
    if (cached && Date.now() - cached.timestamp < this.cacheTimeout) {
      return cached.data;
    }
    this.cache.delete(key);
    return null;
  }

  setCache(key, data) {
    this.cache.set(key, {
      data,
      timestamp: Date.now()
    });
  }

  invalidateUserCache(userId) {
    const keys = [
      `user_points:${userId}`,
      `user_rank:${userId}`
    ];
    keys.forEach(key => this.cache.delete(key));
  }

  /**
   * Update user team points (OPTIMIZED FOR 1M+ USERS)
   * @param {String} userId - User ID
   * @param {Number} teamPoints - Points to add
   * @param {String} season - Season identifier
   * @param {Number} gameweek - Gameweek number
   * @param {Object} metadata - Additional metadata
   * @returns {Promise<Object>} Update result
   */
  async updateUserTeamPoints(userId, teamPoints, season = '2025/26', gameweek = 0, metadata = {}) {
    try {
      console.log(`[UPDATE] Updating team points for user ${userId}: +${teamPoints} points (Gameweek ${gameweek})`);

      // Use transaction to ensure data consistency
      const result = await this.db.runTransaction(async (transaction) => {
        // Get current user data
        const userRef = this.db.collection('users').doc(userId);
        const userDoc = await transaction.get(userRef);
        
        if (!userDoc.exists) {
          throw new Error(`User ${userId} not found`);
        }

        const userData = userDoc.data();
        const currentTeamPoints = userData.teamPoints || 0;
        const currentSeasonTeamPoints = userData.seasonTeamPoints || 0;
        const currentTotalPoints = userData.totalPoints || 0;

        // Calculate new values
        const newTeamPoints = currentTeamPoints + teamPoints;
        const newSeasonTeamPoints = currentSeasonTeamPoints + teamPoints;
        const newTotalPoints = currentTotalPoints + teamPoints;

        // Update user document
        transaction.update(userRef, {
          teamPoints: newTeamPoints,
          seasonTeamPoints: newSeasonTeamPoints,
          totalPoints: newTotalPoints,
          lastTeamPointsUpdate: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

        // Create transaction record
        const transactionId = `team_perf_${userId}_${gameweek}_${Date.now()}`;
        const transactionRef = this.db.collection('userTransactions').doc(transactionId);
        
        transaction.set(transactionRef, {
          id: transactionId,
          userId: userId,
          type: 'team_performance',
          points: teamPoints,
          description: `Team Performance - Gameweek ${gameweek}`,
          source: 'team_performance',
          referenceId: `gameweek_${gameweek}`,
          metadata: {
            gameweek: gameweek,
            season: season,
            previousTeamPoints: currentTeamPoints,
            previousTotalPoints: currentTotalPoints,
            ...metadata
          },
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          season: season,
          gameweek: gameweek,
          isActive: true
        });

        return {
          success: true,
          data: {
            userId,
            previousTeamPoints: currentTeamPoints,
            newTeamPoints: newTeamPoints,
            previousTotalPoints: currentTotalPoints,
            newTotalPoints: newTotalPoints,
            pointsAdded: teamPoints,
            gameweek,
            season
          }
        };
      });

      console.log(`[SUCCESS] Team points updated successfully for user ${userId}`);
      return result;
    } catch (error) {
      console.error('[ERROR] Error updating user team points:', error);
      throw error;
    }
  }

  /**
   * Remove team points when team is deleted
   * @param {String} userId - User ID
   * @param {Number} pointsToRemove - Points to remove
   * @param {String} reason - Reason for removal
   * @returns {Promise<Object>} Removal result
   */
  async removeUserTeamPoints(userId, pointsToRemove, reason = 'Team deleted') {
    try {
      console.log(`[REMOVE] Removing team points for user ${userId}: -${pointsToRemove} points (${reason})`);

      const result = await this.db.runTransaction(async (transaction) => {
        // Get current user data
        const userRef = this.db.collection('users').doc(userId);
        const userDoc = await transaction.get(userRef);
        
        if (!userDoc.exists) {
          throw new Error(`User ${userId} not found`);
        }

        const userData = userDoc.data();
        const currentTeamPoints = userData.teamPoints || 0;
        const currentSeasonTeamPoints = userData.seasonTeamPoints || 0;
        const currentTotalPoints = userData.totalPoints || 0;

        // Calculate new values (ensure we don't go below 0)
        const newTeamPoints = Math.max(0, currentTeamPoints - pointsToRemove);
        const newSeasonTeamPoints = Math.max(0, currentSeasonTeamPoints - pointsToRemove);
        const newTotalPoints = Math.max(0, currentTotalPoints - pointsToRemove);

        // Update user document
        transaction.update(userRef, {
          teamPoints: newTeamPoints,
          seasonTeamPoints: newSeasonTeamPoints,
          totalPoints: newTotalPoints,
          lastTeamPointsUpdate: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

        // Create transaction record
        const transactionId = `team_removal_${userId}_${Date.now()}`;
        const transactionRef = this.db.collection('userTransactions').doc(transactionId);
        
        transaction.set(transactionRef, {
          id: transactionId,
          userId: userId,
          type: 'deduction',
          points: -pointsToRemove,
          description: `Team Points Removal - ${reason}`,
          source: 'team_performance',
          referenceId: 'team_deletion',
          metadata: {
            reason: reason,
            previousTeamPoints: currentTeamPoints,
            previousTotalPoints: currentTotalPoints,
            pointsRemoved: pointsToRemove
          },
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          season: '2025/26',
          gameweek: 0,
          isActive: true
        });

        return {
          success: true,
          data: {
            userId,
            previousTeamPoints: currentTeamPoints,
            newTeamPoints: newTeamPoints,
            previousTotalPoints: currentTotalPoints,
            newTotalPoints: newTotalPoints,
            pointsRemoved: pointsToRemove,
            reason
          }
        };
      });

      console.log(`[SUCCESS] Team points removed successfully for user ${userId}`);
      return result;
    } catch (error) {
      console.error('[ERROR] Error removing user team points:', error);
      throw error;
    }
  }

  /**
   * Get user's transaction history
   * @param {String} userId - User ID
   * @param {Number} limit - Number of transactions to return
   * @param {String} source - Filter by source
   * @returns {Promise<Array>} Transaction history
   */
  async getUserTransactionHistory(userId, limit = 50, source = null) {
    try {
      console.log(`[FETCH] Getting transaction history for user ${userId}`);

      let query = this.db.collection('userTransactions')
        .where('userId', '==', userId)
        .orderBy('createdAt', 'desc')
        .limit(limit);

      if (source) {
        query = query.where('source', '==', source);
      }

      const snapshot = await query.get();
      const transactions = [];

      snapshot.forEach(doc => {
        const data = doc.data();
        transactions.push({
          id: data.id,
          userId: data.userId,
          type: data.type,
          points: data.points,
          description: data.description,
          source: data.source,
          referenceId: data.referenceId,
          metadata: data.metadata,
          createdAt: data.createdAt,
          season: data.season,
          gameweek: data.gameweek,
          isActive: data.isActive
        });
      });

      console.log(`[SUCCESS] Retrieved ${transactions.length} transactions for user ${userId}`);
      return transactions;
    } catch (error) {
      console.error('[ERROR] Error getting user transaction history:', error);
      throw error;
    }
  }

  /**
   * Get user's points summary
   * @param {String} userId - User ID
   * @returns {Promise<Object>} Points summary
   */
  async getUserPointsSummary(userId) {
    try {
      console.log(`[FETCH] Getting points summary for user ${userId}`);

      // Get user data
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error(`User ${userId} not found`);
      }

      const userData = userDoc.data();

      // Get transaction history
      const transactions = await this.getUserTransactionHistory(userId, 100);

      // Calculate summary
      const signupBonus = transactions
        .filter(t => t.type === 'signup_bonus')
        .reduce((sum, t) => sum + t.points, 0);

      const draftBonus = transactions
        .filter(t => t.type === 'draft_bonus')
        .reduce((sum, t) => sum + t.points, 0);

      const teamPoints = transactions
        .filter(t => t.type === 'team_performance')
        .reduce((sum, t) => sum + t.points, 0);

      const referralPoints = transactions
        .filter(t => t.type === 'referral')
        .reduce((sum, t) => sum + t.points, 0);

      // Group by source
      const sources = {};
      transactions.forEach(transaction => {
        const source = transaction.source || 'other';
        if (!sources[source]) {
          sources[source] = {
            totalPoints: 0,
            transactionCount: 0,
            transactions: []
          };
        }
        sources[source].totalPoints += transaction.points;
        sources[source].transactionCount++;
        sources[source].transactions.push(transaction);
      });

      const summary = {
        userId,
        totalPoints: userData.totalPoints || 0,
        signupBonus,
        draftBonus,
        teamPoints,
        seasonTeamPoints: userData.seasonTeamPoints || 0,
        referralPoints,
        sources: Object.keys(sources).map(source => ({
          source,
          totalPoints: sources[source].totalPoints,
          transactionCount: sources[source].transactionCount,
          percentage: userData.totalPoints > 0 ? (sources[source].totalPoints / userData.totalPoints) * 100 : 0
        })),
        recentTransactions: transactions.slice(0, 10),
        lastUpdated: new Date()
      };

      console.log(`[SUCCESS] Points summary generated for user ${userId}`);
      return summary;
    } catch (error) {
      console.error('[ERROR] Error getting user points summary:', error);
      throw error;
    }
  }

  /**
   * Calculate team points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Number>} Team points for the gameweek
   */
  async calculateTeamPointsForGameweek(userId, gameweek, season = '2025/26') {
    try {
      console.log(`[CALCULATE] Calculating team points for user ${userId}, Gameweek ${gameweek}`);

      // Get user's team
      const teamDoc = await this.db.collection('userTeams').doc(userId).get();
      if (!teamDoc.exists) {
        console.log(`[WARNING] No team found for user ${userId}`);
        return 0;
      }

      const teamData = teamDoc.data();
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];

      let totalPoints = 0;
      let processedPlayers = 0;

      // Calculate points for selected players
      for (const player of selectedPlayers) {
        try {
          const playerPoints = await this.getPlayerPointsForGameweek(player.id, gameweek, season);
          totalPoints += playerPoints;
          processedPlayers++;
        } catch (error) {
          console.error(`[ERROR] Error getting points for player ${player.id}:`, error);
        }
      }

      // Calculate points for substitutes (usually lower weight)
      for (const player of substitutes) {
        try {
          const playerPoints = await this.getPlayerPointsForGameweek(player.id, gameweek, season);
          totalPoints += Math.floor(playerPoints * 0.5); // Substitutes get 50% points
          processedPlayers++;
        } catch (error) {
          console.error(`[ERROR] Error getting points for substitute ${player.id}:`, error);
        }
      }

      console.log(`[SUCCESS] Team points calculated: ${totalPoints} points from ${processedPlayers} players`);
      return totalPoints;
    } catch (error) {
      console.error('[ERROR] Error calculating team points:', error);
      throw error;
    }
  }

  /**
   * Get player points for a specific gameweek
   * @param {String} playerId - Player ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Number>} Player points
   */
  async getPlayerPointsForGameweek(playerId, gameweek, season = '2025/26') {
    try {
      const safeSeason = season.replace(/\//g, '-');
      const pointsDocId = `${playerId}_${gameweek}_${safeSeason}`;
      
      const pointsDoc = await this.db.collection('weekly_player_points').doc(pointsDocId).get();
      
      if (pointsDoc.exists) {
        const data = pointsDoc.data();
        return data.totalPoints || 0;
      }

      // Fallback to player_match_points
      const matchPointsSnapshot = await this.db.collection('player_match_points')
        .where('playerId', '==', parseInt(playerId))
        .where('gameweek', '==', gameweek)
        .get();

      let totalPoints = 0;
      matchPointsSnapshot.forEach(doc => {
        const data = doc.data();
        totalPoints += data.pointsTotal || 0;
      });

      return totalPoints;
    } catch (error) {
      console.error(`[ERROR] Error getting player points for ${playerId}, Gameweek ${gameweek}:`, error);
      return 0;
    }
  }

  /**
   * Update team points for all users after gameweek completion
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Object>} Update result
   */
  async updateAllUsersTeamPoints(gameweek, season = '2025/26') {
    try {
      console.log(`[REFRESHING] Updating team points for all users - Gameweek ${gameweek}`);

      const usersSnapshot = await this.db.collection('users').get();
      const results = {
        success: 0,
        errors: 0,
        totalUsers: usersSnapshot.size,
        totalPointsAwarded: 0
      };

      for (const userDoc of usersSnapshot.docs) {
        try {
          const userId = userDoc.id;
          const teamPoints = await this.calculateTeamPointsForGameweek(userId, gameweek, season);
          
          if (teamPoints > 0) {
            await this.updateUserTeamPoints(userId, teamPoints, season, gameweek, {
              gameweek: gameweek,
              season: season,
              autoCalculated: true
            });
            results.success++;
            results.totalPointsAwarded += teamPoints;
          }
        } catch (error) {
          console.error(`[ERROR] Error updating team points for user ${userDoc.id}:`, error);
          results.errors++;
        }
      }

      console.log(`[SUCCESS] Team points update completed: ${results.success} successful, ${results.errors} errors`);
      return results;
    } catch (error) {
      console.error('[ERROR] Error updating all users team points:', error);
      throw error;
    }
  }
}

module.exports = UserPointsService;

