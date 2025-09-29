const admin = require('firebase-admin');

class UserPointsService {
  constructor() {
    this.db = admin.firestore();
    this.batchSize = 500; // Optimized for 1M+ users
    this.cache = new Map(); // Simple in-memory cache
    this.cacheTimeout = 300000; // 5 minutes
  }

  /**
   * Get user's complete points summary from unified collection
   * @param {String} userId - User ID
   * @returns {Promise<Object>} Complete points summary
   */
  async getUserPoints(userId) {
    try {
      // Check cache first
      const cacheKey = `user_points:${userId}`;
      const cached = this.getFromCache(cacheKey);
      if (cached) {
        return cached;
      }

      // Single document read - all points data in one place
      const doc = await this.db.collection('userPoints').doc(userId).get();
      
      if (!doc.exists) {
        // Initialize user if doesn't exist
        await this.initializeUserPoints(userId);
        return await this.getUserPoints(userId);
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
      console.error('[ERROR] Error getting user points:', error);
      throw error;
    }
  }

  /**
   * Initialize user points in unified collection
   * @param {String} userId - User ID
   * @returns {Promise<void>}
   */
  async initializeUserPoints(userId) {
    try {
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error(`User ${userId} not found`);
      }

      const userData = userDoc.data();
      
      // Get team name if user has a team
      const teamSnapshot = await this.db.collection('userTeams')
        .where('userId', '==', userId)
        .limit(1)
        .get();
      
      let teamName = 'No Team';
      if (!teamSnapshot.empty) {
        const teamData = teamSnapshot.docs[0].data();
        teamName = teamData.teamName || `Team ${userId.substring(0, 8)}`;
      }
      
      // Calculate initial points from all sources
      const initialPoints = await this.calculateAllPointsSources(userId);
      
      const userPointsData = {
        userId,
        totalPoints: initialPoints.totalPoints,
        rank: 0,
        percentile: 0,
        pointsBreakdown: initialPoints.breakdown,
        displayName: userData.displayName || userData.name || `User ${userId.substring(0, 8)}`,
        teamName: teamName,
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
        season: '2025/26',
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        _version: 1
      };

      await this.db.collection('userPoints').doc(userId).set(userPointsData);
      
      console.log(`[INIT] Initialized unified points for user ${userId}: ${initialPoints.totalPoints} total points`);
      
      // Invalidate cache
      this.invalidateUserCache(userId);
    } catch (error) {
      console.error('[ERROR] Error initializing user points:', error);
      throw error;
    }
  }

  /**
   * Calculate points from all sources for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @returns {Promise<Object>} Points breakdown and total
   */
  async calculateAllPointsSources(userId, season = '2025/26') {
    try {
      const breakdown = {
        teamPerformance: 0,
        signupBonus: 0,
        draftBonus: 0,
        referralPoints: 0,
        predictionPoints: 0
      };

      // Get team performance points
      breakdown.teamPerformance = await this.getTeamPerformancePoints(userId, season);

      // Get user bonuses from users collection
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        breakdown.signupBonus = userData.signupBonus || 0;
        breakdown.draftBonus = userData.draftBonus || 0;
      }

      // Get referral points
      breakdown.referralPoints = await this.getReferralPoints(userId);

      // Get prediction points
      breakdown.predictionPoints = await this.getPredictionPoints(userId);

      const totalPoints = Object.values(breakdown).reduce((sum, points) => sum + points, 0);

      return { totalPoints, breakdown };
    } catch (error) {
      console.error('[ERROR] Error calculating all points sources:', error);
      throw error;
    }
  }

  /**
   * Get team performance points for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @returns {Promise<Number>} Team performance points
   */
  async getTeamPerformancePoints(userId, season = '2025/26') {
    try {
      const safeSeason = season.replace(/\//g, '-');
      
      // Get team scores for the season
      const teamScoresSnapshot = await this.db
        .collection('teamScores')
        .where('userId', '==', userId)
        .where('season', '==', safeSeason)
        .get();

      let totalTeamPoints = 0;
      teamScoresSnapshot.forEach(doc => {
        const data = doc.data();
        totalTeamPoints += data.totalScore || data.points || data.score || data.teamScore || 0;
      });

      return totalTeamPoints;
    } catch (error) {
      console.error(`[ERROR] Error getting team performance points for ${userId}:`, error);
      return 0;
    }
  }

  /**
   * Get referral points for a user
   * @param {String} userId - User ID
   * @returns {Promise<Number>} Total referral points
   */
  async getReferralPoints(userId) {
    try {
      const referralsSnapshot = await this.db
        .collection('referrals')
        .where('referrerId', '==', userId)
        .where('status', '==', 'completed')
        .get();

      let totalReferralPoints = 0;
      referralsSnapshot.forEach(doc => {
        const data = doc.data();
        totalReferralPoints += data.pointsAwarded || 0;
      });

      return totalReferralPoints;
    } catch (error) {
      console.error(`[ERROR] Error getting referral points for ${userId}:`, error);
      return 0;
    }
  }

  /**
   * Get prediction points for a user
   * @param {String} userId - User ID
   * @returns {Promise<Number>} Total prediction points
   */
  async getPredictionPoints(userId) {
    try {
      const predictionsSnapshot = await this.db
        .collection('weeklyMatchPredictions')
        .where('userId', '==', userId)
        .where('isCorrect', '==', true)
        .get();

      let totalPredictionPoints = 0;
      predictionsSnapshot.forEach(doc => {
        const data = doc.data();
        totalPredictionPoints += data.pointsAwarded || 0;
      });

      return totalPredictionPoints;
    } catch (error) {
      console.error(`[ERROR] Error getting prediction points for ${userId}:`, error);
      return 0;
    }
  }

  /**
   * Update user points from any source with optimized batch processing
   * @param {String} userId - User ID
   * @param {String} source - Point source ('team_performance', 'referral_points', 'prediction_points', 'signup_bonus', 'draft_bonus')
   * @param {Number} points - Points to add/subtract
   * @param {Object} metadata - Additional data
   * @returns {Promise<Object>} Update result
   */
  async updateUserPoints(userId, source, points, metadata = {}) {
    try {
      const batch = this.db.batch();
      
      // Ensure user points document exists
      const userPointsRef = this.db.collection('userPoints').doc(userId);
      const userPointsDoc = await userPointsRef.get();
      
      if (!userPointsDoc.exists) {
        await this.initializeUserPoints(userId);
      }

      // Get user display name and team name for storage in userPoints
      const [userDoc, teamSnapshot] = await Promise.all([
        this.db.collection('users').doc(userId).get(),
        this.db.collection('userTeams').where('userId', '==', userId).limit(1).get()
      ]);
      
      const userData = userDoc.exists ? userDoc.data() : {};
      const displayName = userData.displayName || userData.name || `User ${userId.substring(0, 8)}`;
      
      let teamName = 'No Team';
      if (!teamSnapshot.empty) {
        const teamData = teamSnapshot.docs[0].data();
        teamName = teamData.teamName || `Team ${userId.substring(0, 8)}`;
      }
      
      // Update unified userPoints collection
      const updateData = {
        [`pointsBreakdown.${source}`]: admin.firestore.FieldValue.increment(points),
        totalPoints: admin.firestore.FieldValue.increment(points),
        displayName: displayName,
        teamName: teamName,
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
        _version: admin.firestore.FieldValue.increment(1)
      };

      // If this is team performance points, also store gameweek breakdown
      if (source === 'teamPerformance' && metadata.gameweek) {
        updateData[`gameweekBreakdown.${metadata.gameweek}.${source}`] = admin.firestore.FieldValue.increment(points);
        updateData[`gameweekBreakdown.${metadata.gameweek}.total`] = admin.firestore.FieldValue.increment(points);
        updateData[`gameweekBreakdown.${metadata.gameweek}.updatedAt`] = admin.firestore.FieldValue.serverTimestamp();
      }

      batch.update(userPointsRef, updateData);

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
      
      // Automatically update ranking after points change
      if (points !== 0) {
        console.log(`[RANKING] Triggering ranking update for user ${userId}`);
        try {
          await this.updateUserRanking(userId);
          console.log(`[SUCCESS] Ranking updated for user ${userId}`);
        } catch (rankingError) {
          console.error(`[ERROR] Failed to update ranking for user ${userId}:`, rankingError);
          // Don't throw error - points update was successful
        }
      }
      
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
   * Get user's total points quickly
   * @param {String} userId - User ID
   * @returns {Promise<Number>} Total points
   */
  async getUserTotalPoints(userId) {
    try {
      const doc = await this.db.collection('userPoints').doc(userId).get();
      return doc.exists ? doc.data().totalPoints : 0;
    } catch (error) {
      console.error('[ERROR] Error getting user total points:', error);
      return 0;
    }
  }

  /**
   * Recalculate and update user's points from all sources
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @returns {Promise<Object>} Recalculation result
   */
  async recalculateUserPoints(userId, season = '2025/26') {
    try {
      console.log(`[RECALCULATE] Recalculating all points for user ${userId}`);
      
      const newPoints = await this.calculateAllPointsSources(userId, season);
      
      // Update unified collection with recalculated points
      await this.db.collection('userPoints').doc(userId).update({
        totalPoints: newPoints.totalPoints,
        pointsBreakdown: newPoints.breakdown,
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
        _version: admin.firestore.FieldValue.increment(1)
      });
      
      // Invalidate cache
      this.invalidateUserCache(userId);
      
      console.log(`[SUCCESS] Recalculated points for user ${userId}: ${newPoints.totalPoints} total points`);
      
      return {
        success: true,
        userId,
        totalPoints: newPoints.totalPoints,
        breakdown: newPoints.breakdown
      };
    } catch (error) {
      console.error('[ERROR] Error recalculating user points:', error);
      throw error;
    }
  }

  /**
   * Batch recalculate points for multiple users
   * @param {Array} userIds - Array of user IDs
   * @param {String} season - Season identifier
   * @returns {Promise<Object>} Batch recalculation result
   */
  async batchRecalculateUserPoints(userIds, season = '2025/26') {
    try {
      console.log(`[BATCH_RECALCULATE] Recalculating points for ${userIds.length} users`);
      
      const results = {
        success: 0,
        errors: 0,
        totalProcessed: userIds.length,
        results: []
      };

      // Process users in batches for performance
      for (let i = 0; i < userIds.length; i += this.batchSize) {
        const batch = userIds.slice(i, i + this.batchSize);
        const batchPromises = batch.map(userId => 
          this.recalculateUserPoints(userId, season)
            .then(result => ({ userId, success: true, result }))
            .catch(error => ({ userId, success: false, error: error.message }))
        );
        
        const batchResults = await Promise.allSettled(batchPromises);
        
        batchResults.forEach(result => {
          if (result.status === 'fulfilled') {
            if (result.value.success) {
              results.success++;
            } else {
              results.errors++;
            }
            results.results.push(result.value);
          } else {
            results.errors++;
            results.results.push({
              userId: 'unknown',
              success: false,
              error: result.reason?.message || 'Unknown error'
            });
          }
        });
      }

      console.log(`[SUCCESS] Batch recalculation completed: ${results.success} successful, ${results.errors} errors`);
      return results;
    } catch (error) {
      console.error('[ERROR] Error in batch recalculation:', error);
      throw error;
    }
  }

  /**
   * Update user ranking based on total points
   * @param {String} userId - User ID
   * @returns {Promise<void>}
   */
  async updateUserRanking(userId) {
    try {
      const userPoints = await this.getUserTotalPoints(userId);
      
      // Count users with higher points (for ranking)
      const higherPointsQuery = await this.db.collection('userPoints')
        .where('totalPoints', '>', userPoints)
        .count()
        .get();
      
      const rank = higherPointsQuery.data().count + 1;
      
      // Get total users for percentile
      const totalUsersQuery = await this.db.collection('userPoints').count().get();
      const totalUsers = totalUsersQuery.data().count;
      const percentile = totalUsers > 0 ? ((totalUsers - rank + 1) / totalUsers) * 100 : 0;
      
      // Update user's rank
      await this.db.collection('userPoints').doc(userId).update({
        rank,
        percentile: Math.round(percentile * 100) / 100
      });
      
      console.log(`[RANKING] Updated rank for user ${userId}: ${rank}/${totalUsers} (${percentile.toFixed(1)}%)`);
    } catch (error) {
      console.error('[ERROR] Error updating user ranking:', error);
    }
  }

  /**
   * Get all users sorted by total points for rankings
   * @param {String} season - Season identifier
   * @param {Number} limit - Maximum number of users to return
   * @returns {Promise<Array>} Sorted user rankings
   */
  async getAllUsersRankings(season = '2025/26', limit = 1000) {
    try {
      const snapshot = await this.db.collection('userPoints')
        .orderBy('totalPoints', 'desc')
        .limit(limit)
        .get();

      const rankings = [];
      for (let i = 0; i < snapshot.docs.length; i++) {
        const doc = snapshot.docs[i];
        const data = doc.data();
        
        rankings.push({
          rank: i + 1,
          userId: data.userId,
          displayName: data.displayName || `User ${data.userId.substring(0, 8)}`,
          teamName: data.teamName || 'No Team',
          totalPoints: data.totalPoints || 0,
          pointsBreakdown: data.pointsBreakdown || {},
          percentile: data.percentile || 0,
          lastUpdated: data.lastUpdated || new Date().toISOString()
        });
      }

      return rankings;
    } catch (error) {
      console.error('[ERROR] Error getting all users rankings:', error);
      throw error;
    }
  }

  /**
   * Get gameweek-specific rankings for a particular gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @param {Number} limit - Maximum number of users to return
   * @returns {Promise<Array>} Gameweek rankings
   */
  async getGameweekRankings(gameweek, season = '2025/26', limit = 1000) {
    try {
      console.log(`[GAMEWEEK] Getting rankings for Gameweek ${gameweek}`);
      
      // Get all users
      const userPointsSnapshot = await this.db.collection('userPoints')
        .orderBy('totalPoints', 'desc')
        .limit(limit)
        .get();

      const gameweekRankings = [];
      
      for (const doc of userPointsSnapshot.docs) {
        const userData = doc.data();
        const userId = doc.id;
        
        // Get gameweek-specific points for this user
        const gameweekPoints = await this.getUserGameweekPoints(userId, gameweek, season);
        
        if (gameweekPoints.totalPoints > 0) {
          gameweekRankings.push({
            userId,
            displayName: userData.displayName || `User ${userId.substring(0, 8)}`,
            teamName: userData.teamName || 'No Team',
            gameweekPoints: gameweekPoints.totalPoints,
            gameweekBreakdown: gameweekPoints.breakdown,
            gameweek,
            season,
            rank: 0 // Will be assigned after sorting
          });
        }
      }
      
      // Sort by gameweek points (descending)
      gameweekRankings.sort((a, b) => b.gameweekPoints - a.gameweekPoints);
      
      // Assign ranks
      gameweekRankings.forEach((ranking, index) => {
        ranking.rank = index + 1;
        ranking.percentile = gameweekRankings.length > 0 ? 
          ((gameweekRankings.length - ranking.rank + 1) / gameweekRankings.length) * 100 : 0;
      });
      
      console.log(`[SUCCESS] Generated gameweek rankings for ${gameweekRankings.length} users`);
      return gameweekRankings;
    } catch (error) {
      console.error('[ERROR] Error getting gameweek rankings:', error);
      throw error;
    }
  }

  /**
   * Get user's points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Object>} Gameweek points breakdown
   */
  async getUserGameweekPoints(userId, gameweek, season = '2025/26') {
    try {
      // First, try to get stored gameweek data from userPoints collection
      const userPointsDoc = await this.db.collection('userPoints').doc(userId).get();
      
      if (userPointsDoc.exists) {
        const userData = userPointsDoc.data();
        const gameweekData = userData.gameweekBreakdown?.[gameweek];
        
        if (gameweekData) {
          // Return stored gameweek data
          return {
            totalPoints: gameweekData.total || 0,
            breakdown: {
              teamPerformance: gameweekData.teamPerformance || 0,
              signupBonus: gameweekData.signupBonus || 0,
              draftBonus: gameweekData.draftBonus || 0,
              referralPoints: gameweekData.referralPoints || 0,
              predictionPoints: gameweekData.predictionPoints || 0
            }
          };
        }
      }

      // If no stored data, calculate from scratch (fallback)
      console.log(`[WARNING] No stored gameweek data for user ${userId}, gameweek ${gameweek}. Calculating from scratch.`);
      
      const breakdown = {
        teamPerformance: 0,
        signupBonus: 0,
        draftBonus: 0,
        referralPoints: 0,
        predictionPoints: 0
      };

      // Get team performance points for this gameweek
      breakdown.teamPerformance = await this.getTeamPerformancePointsForGameweek(userId, gameweek, season);

      // Get prediction points for this gameweek
      breakdown.predictionPoints = await this.getPredictionPointsForGameweek(userId, gameweek, season);

      // Signup and draft bonuses are one-time, so check if this is the user's first gameweek
      const userCreatedAt = await this.getUserCreatedAt(userId);
      if (userCreatedAt && this.isGameweekForSignupBonus(userCreatedAt, gameweek)) {
        breakdown.signupBonus = await this.getSignupBonusForUser(userId);
        breakdown.draftBonus = await this.getDraftBonusForUser(userId);
      }

      // Referral points are ongoing, get any referrals completed in this gameweek
      breakdown.referralPoints = await this.getReferralPointsForGameweek(userId, gameweek, season);

      const totalPoints = Object.values(breakdown).reduce((sum, points) => sum + points, 0);

      return { totalPoints, breakdown };
    } catch (error) {
      console.error(`[ERROR] Error getting gameweek points for ${userId}:`, error);
      return { totalPoints: 0, breakdown: {} };
    }
  }

  /**
   * Get team performance points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Number>} Team performance points
   */
  async getTeamPerformancePointsForGameweek(userId, gameweek, season = '2025/26') {
    try {
      const safeSeason = season.replace(/\//g, '-');
      
      // Check weekly_player_points collection first
      const teamDoc = await this.db.collection('userTeams').doc(userId).get();
      if (!teamDoc.exists) return 0;
      
      const teamData = teamDoc.data();
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];
      const captain = teamData.captain;
      const viceCaptain = teamData.viceCaptain;
      
      let totalPoints = 0;
      
      // Calculate points for selected players
      for (const player of selectedPlayers) {
        const playerPoints = await this.getPlayerPointsForGameweek(player.id, gameweek, season);
        
        // Apply captain/vice-captain multipliers
        if (captain && captain.id === player.id) {
          totalPoints += playerPoints * 2; // Captain gets double points
        } else if (viceCaptain && viceCaptain.id === player.id) {
          totalPoints += playerPoints * 1.5; // Vice-captain gets 1.5x points
        } else {
          totalPoints += playerPoints;
        }
      }
      
      // Calculate points for substitutes (usually lower weight)
      for (const player of substitutes) {
        const playerPoints = await this.getPlayerPointsForGameweek(player.id, gameweek, season);
        totalPoints += Math.floor(playerPoints * 0.5); // Substitutes get 50% points
      }
      
      return totalPoints;
    } catch (error) {
      console.error(`[ERROR] Error getting team performance points for gameweek:`, error);
      return 0;
    }
  }

  /**
   * Get prediction points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Number>} Prediction points
   */
  async getPredictionPointsForGameweek(userId, gameweek, season = '2025/26') {
    try {
      const predictionsSnapshot = await this.db
        .collection('weeklyMatchPredictions')
        .where('userId', '==', userId)
        .where('gameweek', '==', gameweek)
        .where('isCorrect', '==', true)
        .get();

      let totalPredictionPoints = 0;
      predictionsSnapshot.forEach(doc => {
        const data = doc.data();
        totalPredictionPoints += data.pointsAwarded || 0;
      });

      return totalPredictionPoints;
    } catch (error) {
      console.error(`[ERROR] Error getting prediction points for gameweek:`, error);
      return 0;
    }
  }

  /**
   * Get referral points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Number>} Referral points
   */
  async getReferralPointsForGameweek(userId, gameweek, season = '2025/26') {
    try {
      // Get referrals completed in this gameweek
      const gameweekStart = this.getGameweekStartDate(gameweek, season);
      const gameweekEnd = this.getGameweekEndDate(gameweek, season);
      
      const referralsSnapshot = await this.db
        .collection('referrals')
        .where('referrerId', '==', userId)
        .where('status', '==', 'completed')
        .where('completedAt', '>=', gameweekStart)
        .where('completedAt', '<=', gameweekEnd)
        .get();

      let totalReferralPoints = 0;
      referralsSnapshot.forEach(doc => {
        const data = doc.data();
        totalReferralPoints += data.pointsAwarded || 0;
      });

      return totalReferralPoints;
    } catch (error) {
      console.error(`[ERROR] Error getting referral points for gameweek:`, error);
      return 0;
    }
  }

  /**
   * Store gameweek rankings in database
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @param {Array} rankings - Gameweek rankings
   * @returns {Promise<void>}
   */
  async storeGameweekRankings(gameweek, season, rankings) {
    try {
      console.log(`[STORE] Storing gameweek rankings for Gameweek ${gameweek}`);
      
      const safeSeason = season.replace(/\//g, '-');
      const rankingsData = {
        gameweek,
        season: safeSeason,
        originalSeason: season,
        rankings,
        totalParticipants: rankings.length,
        averagePoints: rankings.length > 0 ? 
          rankings.reduce((sum, r) => sum + r.gameweekPoints, 0) / rankings.length : 0,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        lastUpdated: admin.firestore.FieldValue.serverTimestamp()
      };

      await this.db.collection('gameweekRankings').doc(`${gameweek}_${safeSeason}`).set(rankingsData);
      
      console.log(`[SUCCESS] Stored gameweek rankings for Gameweek ${gameweek}: ${rankings.length} users`);
    } catch (error) {
      console.error(`[ERROR] Error storing gameweek rankings:`, error);
      throw error;
    }
  }

  // Helper methods
  async getUserDisplayName(userId) {
    try {
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        return userData.displayName || userData.email || 'Unknown User';
      }
      return 'Unknown User';
    } catch (error) {
      return 'Unknown User';
    }
  }

  async getUserTeamName(userId) {
    try {
      const teamDoc = await this.db.collection('userTeams').doc(userId).get();
      if (teamDoc.exists) {
        const teamData = teamDoc.data();
        return teamData.teamName || 'Unknown Team';
      }
      return 'Unknown Team';
    } catch (error) {
      return 'Unknown Team';
    }
  }

  async getUserCreatedAt(userId) {
    try {
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        return userData.createdAt;
      }
      return null;
    } catch (error) {
      return null;
    }
  }

  async getSignupBonusForUser(userId) {
    try {
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        return userData.signupBonus || 0;
      }
      return 0;
    } catch (error) {
      return 0;
    }
  }

  async getDraftBonusForUser(userId) {
    try {
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        return userData.draftBonus || 0;
      }
      return 0;
    } catch (error) {
      return 0;
    }
  }

  isGameweekForSignupBonus(userCreatedAt, gameweek) {
    // Logic to determine if this gameweek should include signup/draft bonuses
    // This depends on when the user signed up relative to the gameweek
    // For now, we'll include bonuses for the first few gameweeks
    return gameweek <= 3;
  }

  getGameweekStartDate(gameweek, season) {
    // Implementation depends on your gameweek date structure
    // Return Firestore timestamp for gameweek start
    return admin.firestore.Timestamp.fromDate(new Date());
  }

  getGameweekEndDate(gameweek, season) {
    // Implementation depends on your gameweek date structure
    // Return Firestore timestamp for gameweek end
    return admin.firestore.Timestamp.fromDate(new Date());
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

  // Legacy methods for backward compatibility
  async getUserPointsSummary(userId) {
    return await this.getUserPoints(userId);
  }

  async getUserTransactionHistory(userId, limit = 50, source = null) {
    try {
      let query = this.db.collection('userPointsTransactions')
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
          source: data.source,
          points: data.points,
          metadata: data.metadata,
          createdAt: data.createdAt
        });
      });

      return transactions;
    } catch (error) {
      console.error('[ERROR] Error getting user transaction history:', error);
      return [];
    }
  }
}

module.exports = UserPointsService;