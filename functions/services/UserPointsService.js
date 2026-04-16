const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const GameweekService = require("./GameweekService");
const appConfig = require("../config/app_config");

class UserPointsService {
  /**
   * @param {Object} db - Firestore database instance.
   */
  constructor(db) {
    this.admin = require("firebase-admin");
    this.db = db || this.admin.firestore();
    this.gameweekService = new GameweekService(this.db);
    this.batchSize = 500; // Optimized for 1M+ users
    this.cache = new Map(); // Simple in-memory cache
    this.cacheTimeout = 300000; // 5 minutes
  }

  /**
   * Get user's complete points summary from unified collection
   * @param {String} userId - User ID
   * @param {Number} gameweek - Optional gameweek to get gameweek rank
   * @return {Promise<Object>} Complete points summary
   */
  async getUserPoints(userId, gameweek = null) {
    try {
      // Check cache first
      const cacheKey = `user_points:${userId}${gameweek ? `_gw${gameweek}` : ""}`;
      const cached = this.getFromCache(cacheKey);
      if (cached) {
        return cached;
      }

      // Single document read - all points data in one place
      const doc = await this.db.collection("userPoints").doc(userId).get();

      if (!doc.exists) {
        // Initialize user if doesn't exist
        await this.initializeUserPoints(userId);
        return await this.getUserPoints(userId, gameweek);
      }

      const data = doc.data();

      // Get gameweek rank if requested
      let gameweekRank = null;
      if (gameweek && data.gameweekBreakdown && data.gameweekBreakdown[gameweek]) {
        const gameweekData = data.gameweekBreakdown[gameweek];
        gameweekRank = {
          rank: gameweekData.rank || 0,
          points: gameweekData.points || gameweekData.total || 0,
          season: gameweekData.season || appConfig.getCurrentSeasonString(),
        };
      }

      const result = {
        userId: data.userId,
        totalPoints: data.totalPoints || 0,
        rank: data.rank || 0,
        percentile: data.percentile || 0,
        pointsBreakdown: data.pointsBreakdown || {
          teamPerformance: 0,
          signupBonus: 0,
          draftBonus: 0,
          referralPoints: 0,
          predictionPoints: 0,
        },
        lastUpdated: data.lastUpdated,
        season: data.season || appConfig.getCurrentSeasonString(),
        gameweekBreakdown: data.gameweekBreakdown || {},
      };

      // Add gameweek rank if requested
      if (gameweekRank) {
        result.currentGameweekRank = gameweekRank;
      }

      // Cache the result
      this.setCache(cacheKey, result);

      return result;
    } catch (error) {
      console.error("[ERROR] Error getting user points:", error);
      throw error;
    }
  }

  /**
   * Initialize user points in unified collection
   * @param {String} userId - User ID
   * @return {Promise<void>}
   */
  async initializeUserPoints(userId) {
    try {
      const userDoc = await this.db.collection("users").doc(userId).get();
      if (!userDoc.exists) {
        throw new Error(`User ${userId} not found`);
      }

      const userData = userDoc.data();

      // Get team name if user has a team
      const teamSnapshot = await this.db.collection("userTeams")
        .where("userId", "==", userId)
        .limit(1)
        .get();

      let teamName = "No Team";
      if (!teamSnapshot.empty) {
        const teamData = teamSnapshot.docs[0].data();
        teamName = teamData.teamName || `Team ${userId.substring(0, 8)}`;
      }

      // Calculate initial points from all sources
      const initialPoints = await this.calculateAllPointsSources(userId);

      // Get current gameweek to populate initial breakdown
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      const season = appConfig.getCurrentSeasonString();

      const userPointsData = {
        userId,
        totalPoints: initialPoints.totalPoints,
        rank: 0,
        percentile: 0,
        pointsBreakdown: initialPoints.breakdown,
        gameweekBreakdown: {
          [currentGameweek]: {
            points: initialPoints.totalPoints,
            total: initialPoints.totalPoints,
            teamPerformance: initialPoints.breakdown.teamPerformance,
            signupBonus: initialPoints.breakdown.signupBonus,
            draftBonus: initialPoints.breakdown.draftBonus,
            referralPoints: initialPoints.breakdown.referralPoints,
            predictionPoints: initialPoints.breakdown.predictionPoints,
            updatedAt: FieldValue.serverTimestamp(),
            season: season.replace(/\//g, "-"),
          },
        },
        displayName: userData.displayName || userData.name || `User ${userId.substring(0, 8)}`,
        teamName: teamName,
        lastUpdated: FieldValue.serverTimestamp(),
        season: season,
        createdAt: FieldValue.serverTimestamp(),
        _version: 1,
      };

      await this.db.collection("userPoints").doc(userId).set(userPointsData);

      console.log(`[INIT] Initialized unified points for user ${userId}: ${initialPoints.totalPoints} total points`);

      // Invalidate cache
      this.invalidateUserCache(userId);
    } catch (error) {
      console.error("[ERROR] Error initializing user points:", error);
      throw error;
    }
  }

  /**
   * Calculate points from all sources for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Promise<Object>} Points breakdown and total
   */
  async calculateAllPointsSources(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[PARALLEL] Calculating all points sources for user ${userId} in parallel`);

      // Execute all points source calculations in parallel
      const [
        teamPerformanceResult,
        userDocResult,
        referralPointsResult,
        predictionPointsResult,
      ] = await Promise.allSettled([
        this.getTeamPerformancePoints(userId, season),
        this.db.collection("users").doc(userId).get(),
        this.getReferralPoints(userId),
        this.getPredictionPoints(userId),
      ]);

      const breakdown = {
        teamPerformance: teamPerformanceResult.status === "fulfilled" ? teamPerformanceResult.value : 0,
        signupBonus: 0,
        draftBonus: 0,
        referralPoints: referralPointsResult.status === "fulfilled" ? referralPointsResult.value : 0,
        predictionPoints: predictionPointsResult.status === "fulfilled" ? predictionPointsResult.value : 0,
      };

      // Handle user bonuses from users collection
      if (userDocResult.status === "fulfilled" && userDocResult.value.exists) {
        const userData = userDocResult.value.data();
        
        // Handle numerical or legacy boolean values for signup bonus (30 pts)
        if (userData.signupBonus === true || userData.hasReceivedSignupBonus === true) {
          breakdown.signupBonus = 30;
        } else {
          breakdown.signupBonus = typeof userData.signupBonus === "number" ? userData.signupBonus : (userData.signupBonus ? 30 : 0);
        }

        // Handle numerical or legacy boolean values for draft bonus (20 pts)
        if (userData.draftBonus === true || userData.hasReceivedDraftBonus === true) {
          breakdown.draftBonus = 20;
        } else {
          breakdown.draftBonus = typeof userData.draftBonus === "number" ? userData.draftBonus : (userData.draftBonus ? 20 : 0);
        }

        // Handle legacy referralBonus in users document (Fallback if no transaction records)
        const documentReferralBonus = typeof userData.referralBonus === "number" ? userData.referralBonus : 0;
        breakdown.referralPoints = Math.max(breakdown.referralPoints, documentReferralBonus);
      }

      // Log any errors
      if (teamPerformanceResult.status === "rejected") {
        console.error(`[ERROR] Failed to get team performance points for ${userId}:`, teamPerformanceResult.reason);
      }
      if (referralPointsResult.status === "rejected") {
        console.error(`[ERROR] Failed to get referral points for ${userId}:`, referralPointsResult.reason);
      }
      if (predictionPointsResult.status === "rejected") {
        console.error(`[ERROR] Failed to get prediction points for ${userId}:`, predictionPointsResult.reason);
      }

      const totalPoints = Object.values(breakdown).reduce((sum, points) => sum + points, 0);

      console.log(`[SUCCESS] Calculated points for user ${userId}: ${totalPoints} total points`);
      return { totalPoints, breakdown };
    } catch (error) {
      console.error("[ERROR] Error calculating all points sources:", error);
      throw error;
    }
  }

  /**
   * Get team performance points for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Promise<Number>} Team performance points
   */
  async getTeamPerformancePoints(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      // Calculate team performance points from weekly scores
      const performanceSnapshot = await this.db.collection("userWeeklyPerformance")
        .where("userId", "==", userId)
        .where("season", "==", season)
        .get();

      let teamPerformance = 0;
      performanceSnapshot.forEach(doc => {
        const data = doc.data();
        teamPerformance += data.totalPoints || 0;
      });

      console.log(`[SUCCESS] Got team performance points for ${userId}: ${teamPerformance} (summed from userWeeklyPerformance)`);
      return teamPerformance;
    } catch (error) {
      console.error(`[ERROR] Error getting team performance points for ${userId}:`, error);
      return 0;
    }
  }

  /**
   * Get referral points for a user
   * @param {String} userId - User ID
   * @return {Promise<Number>} Total referral points
   */
  async getReferralPoints(userId) {
    try {
      let totalReferralPoints = 0;

      // 1. Get points from referrals as a referrer (Level 1)
      const referralsSnapshot = await this.db
        .collection("referrals")
        .where("referrerId", "==", userId)
        .where("status", "==", "completed")
        .get();

      referralsSnapshot.forEach((doc) => {
        const data = doc.data();
        totalReferralPoints += data.pointsAwarded || 0;
      });

      // 2. Get points from multi-level referral transactions (Level 2 & 3)
      // Level 1 is skipped here because it's already captured by the referrals query above
      const transactionsSnapshot = await this.db
        .collection("pointsTransactions")
        .where("userId", "==", userId)
        .where("type", "in", ["level2_bonus", "level3_bonus"])
        .get();

      transactionsSnapshot.forEach((doc) => {
        const data = doc.data();
        totalReferralPoints += data.points || 0;
      });

      // 3. Add points for being referred (Signup reward)
      const referredSnapshot = await this.db
        .collection("referrals")
        .where("referredUserId", "==", userId)
        .limit(1)
        .get();

      if (!referredSnapshot.empty) {
        totalReferralPoints += 5;
      }

      return totalReferralPoints;
    } catch (error) {
      console.error(` [ERROR] Error getting referral points for ${userId}:`, error);
      return 0;
    }
  }

  /**
   * Get prediction points for a user
   * @param {String} userId - User ID
   * @return {Promise<Number>} Total prediction points
   */
  async getPredictionPoints(userId) {
    try {
      // 1. Weekly Match Predictions
      const predictionsSnapshot = await this.db
        .collection("weeklyMatchPredictions")
        .where("userId", "==", userId)
        .where("isCorrect", "==", true) // Only count correct predictions
        .get();

      let totalPredictionPoints = 0;
      predictionsSnapshot.forEach((doc) => {
        const data = doc.data();
        totalPredictionPoints += data.pointsAwarded || 0;
      });

      // 2. Season Winner Predictions
      const seasonSnapshot = await this.db
        .collection("seasonWinnerPredictions")
        .where("userId", "==", userId)
        .where("isCorrect", "==", true) // Only count correct predictions
        .get();

      seasonSnapshot.forEach((doc) => {
        const data = doc.data();
        totalPredictionPoints += data.pointsAwarded || 0;
      });

      console.log(`[INFO] Calculated total prediction points for ${userId}: ${totalPredictionPoints}`);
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
   * @return {Promise<Object>} Update result
   */
  async updateUserPoints(userId, source, points, metadata = {}) {
    try {
      const batch = this.db.batch();

      // Ensure user points document exists
      const userPointsRef = this.db.collection("userPoints").doc(userId);
      let userPointsDoc = await userPointsRef.get();
      let justInitialized = false;

      if (!userPointsDoc.exists) {
        await this.initializeUserPoints(userId);
        userPointsDoc = await userPointsRef.get(); // Refresh
        justInitialized = true;
      }

      // Get user display name and team name for storage in userPoints
      const [userDoc, teamSnapshot] = await Promise.all([
        this.db.collection("users").doc(userId).get(),
        this.db.collection("userTeams").where("userId", "==", userId).limit(1).get(),
      ]);

      const userData = userDoc.exists ? userDoc.data() : {};
      const displayName = userData.displayName || userData.name || `User ${userId.substring(0, 8)}`;

      let teamName = "No Team";
      if (!teamSnapshot.empty) {
        const teamData = teamSnapshot.docs[0].data();
        teamName = teamData.teamName || `Team ${userId.substring(0, 8)}`;
      }

      // Calculate delta

      let delta = points; // Default to full points if no history exists
      let previousPoints = 0;

      // Map source names to gameweek breakdown field names
      const sourceFieldMap = {
        "teamPerformance": "teamPerformance",
        "team_performance": "teamPerformance",
        "predictionPoints": "predictionPoints",
        "prediction_points": "predictionPoints",
        "referralPoints": "referralPoints",
        "referral_points": "referralPoints",
        "referral_bonus": "referralPoints",
        "referral_signup": "referralPoints",
        "signupBonus": "signupBonus",
        "signup_bonus": "signupBonus",
        "draftBonus": "draftBonus",
        "draft_bonus": "draftBonus",
      };

      const gameweekFieldName = sourceFieldMap[source] || source;

      const additiveSources = ["referral_bonus", "predictionPoints", "prediction_points", "referral_points"];
      const isAdditive = additiveSources.includes(source) || additiveSources.includes(gameweekFieldName) || metadata.isAdditive;

      if (metadata.gameweek && userPointsDoc.exists) {
        const data = userPointsDoc.data();
        const gameweek = metadata.gameweek;

        // Check if we already have points for this source in this gameweek
        if (data.gameweekBreakdown &&
          data.gameweekBreakdown[gameweek] &&
          data.gameweekBreakdown[gameweek][gameweekFieldName] !== undefined) {
          
          if (isAdditive) {
            delta = points;
            previousPoints = data.gameweekBreakdown[gameweek][gameweekFieldName] || 0;
            console.log(`[ADDITIVE] Adding ${points} points to existing ${previousPoints} for ${source} in GW${gameweek}`);
          } else {
            previousPoints = data.gameweekBreakdown[gameweek][gameweekFieldName] || 0;
            delta = points - previousPoints;
            console.log(`[IDEMPOTENT] Found existing points for ${source} in GW${gameweek}: ${previousPoints}. New: ${points}. Delta: ${delta}`);
          }
        }
      }

      // Reset deltas
      let mainDelta = delta;
      if (justInitialized) {
        mainDelta = 0;
        delta = 0;
        console.log(`[IDEMPOTENT] Document just initialized. Setting all deltas to 0 to prevent double counting.`);
      }

      if (metadata.skipMainTotals) {
        mainDelta = 0;
        console.log(`[IDEMPOTENT] skipMainTotals is true. Setting main totals delta to 0 to prevent double counting.`);
      }

      // If delta is 0, we still update the timestamp/metadata but don't change totals

      // Update unified userPoints collection
      const updateData = {
        [`pointsBreakdown.${gameweekFieldName}`]: FieldValue.increment(mainDelta),
        totalPoints: FieldValue.increment(mainDelta),
        displayName: displayName,
        teamName: teamName,
        lastUpdated: FieldValue.serverTimestamp(),
        _version: FieldValue.increment(1),
      };

      // Store ALL point sources per gameweek if gameweek is provided
      if (metadata.gameweek) {
        const gameweek = metadata.gameweek;
        const season = metadata.season || appConfig.getCurrentSeasonString();

        // Update the specific source field for this gameweek
        if (isAdditive) {
          updateData[`gameweekBreakdown.${gameweek}.${gameweekFieldName}`] = FieldValue.increment(points);
        } else {
          updateData[`gameweekBreakdown.${gameweek}.${gameweekFieldName}`] = points;
        }

        // Update total points for this gameweek - Increment by delta
        updateData[`gameweekBreakdown.${gameweek}.points`] = FieldValue.increment(delta);
        updateData[`gameweekBreakdown.${gameweek}.total`] = FieldValue.increment(delta);
        updateData[`gameweekBreakdown.${gameweek}.updatedAt`] = FieldValue.serverTimestamp();
        updateData[`gameweekBreakdown.${gameweek}.season`] = season.replace(/\//g, "-");

        // Initialize other fields if they don't exist
        const otherFields = ["teamPerformance", "signupBonus", "draftBonus", "referralPoints", "predictionPoints"];
        for (const field of otherFields) {
          if (field !== gameweekFieldName) {
            updateData[`gameweekBreakdown.${gameweek}.${field}`] = FieldValue.increment(0);
          }
        }

        console.log(`[GAMEWEEK] Storing ${points} points (delta: ${delta}) for source ${source} in gameweek ${gameweek}`);
      }

      // Check if document exists (handled above, but safe to keep check logic for initialization if needed)
      // Since we read it earlier, we know if it exists. But initializeUserPoints is called if !exists.

      batch.update(userPointsRef, updateData);

      // Create transaction record
      const transactionRef = this.db.collection("userPointsTransactions").doc();
      batch.set(transactionRef, {
        id: transactionRef.id,
        userId,
        source,
        points, // The absolute value passed
        delta, // The actual change applied
        previousPoints,
        metadata,
        createdAt: FieldValue.serverTimestamp(),
      });

      await batch.commit();

      // Invalidate cache
      this.invalidateUserCache(userId);

      console.log(`[SUCCESS] Updated points for user ${userId}: ${source} = ${points} (Delta: ${delta})`);

      // Automatically update ranking after points change
      if (delta !== 0) {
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
        pointsAdded: delta,
        newScore: points,
        source,
        newTotal: await this.getUserTotalPoints(userId),
      };
    } catch (error) {
      console.error("[ERROR] Error updating user points:", error);
      throw error;
    }
  }

  /**
   * Get user's total points quickly
   * @param {String} userId - User ID
   * @return {Promise<Number>} Total points
   */
  async getUserTotalPoints(userId) {
    try {
      const doc = await this.db.collection("userPoints").doc(userId).get();
      return doc.exists ? doc.data().totalPoints : 0;
    } catch (error) {
      console.error("[ERROR] Error getting user total points:", error);
      return 0;
    }
  }

  /**
   * Remove user team points (legacy method for backward compatibility)
   * @param {String} userId - User ID
   * @param {Number} pointsToRemove - Points to remove
   * @param {String} reason - Reason for removal
   * @return {Promise<Object>} Removal result
   */
  async removeUserTeamPoints(userId, pointsToRemove, reason = "Team points removed") {
    try {
      console.log(`[REMOVE] Removing ${pointsToRemove} team points for user ${userId}: ${reason}`);

      // This method is now handled by the comprehensive cleanup in RealTimeScoringService
      // But we'll keep it for backward compatibility
      const userPointsRef = this.db.collection("userPoints").doc(userId);
      const userPointsDoc = await userPointsRef.get();

      if (!userPointsDoc.exists) {
        console.log(`[INFO] No UserPoints document found for user: ${userId}`);
        return { success: true, message: "No UserPoints document found" };
      }

      // Remove team performance points
      await userPointsRef.update({
        ["pointsBreakdown.teamPerformance"]: FieldValue.increment(-pointsToRemove),
        totalPoints: FieldValue.increment(-pointsToRemove),
        teamName: "No Team",
        lastUpdated: FieldValue.serverTimestamp(),
        _version: FieldValue.increment(1),
      });

      console.log(`[SUCCESS] Removed ${pointsToRemove} team points for user ${userId}`);

      return {
        success: true,
        userId,
        pointsRemoved: pointsToRemove,
        reason,
      };
    } catch (error) {
      console.error("[ERROR] Error removing user team points:", error);
      throw error;
    }
  }

  /**
   * Recalculate and update user's points from all sources
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Promise<Object>} Recalculation result
   */
  async recalculateUserPoints(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[RECALCULATE] Recalculating all points for user ${userId}`);

      const newPoints = await this.calculateAllPointsSources(userId, season);

      // Check if document exists, if not initialize it first
      const userPointsRef = this.db.collection("userPoints").doc(userId);
      const userPointsDocRecalc = await userPointsRef.get();

      if (!userPointsDocRecalc.exists) {
        console.log(`[INIT] UserPoints document not found for user ${userId} during recalculation, initializing...`);
        await this.initializeUserPoints(userId);
      }

      // Update unified collection with recalculated points
      await userPointsRef.update({
        totalPoints: newPoints.totalPoints,
        pointsBreakdown: newPoints.breakdown,
        lastUpdated: FieldValue.serverTimestamp(),
        _version: FieldValue.increment(1),
      });

      // Update gameweek points totals
      console.log(`[FIX] Recalculating gameweek points totals for user ${userId}...`);
      await this.recalculateAllGameweekPointsTotals(userId, season);

      // Update gameweek ranks
      // await this.recalculateUserGameweekRanks(userId, season);

      // Invalidate cache
      this.invalidateUserCache(userId);

      console.log(`[SUCCESS] Recalculated points and ranks for user ${userId}: ${newPoints.totalPoints} total points`);

      return {
        success: true,
        userId,
        totalPoints: newPoints.totalPoints,
        breakdown: newPoints.breakdown,
      };
    } catch (error) {
      console.error("[ERROR] Error recalculating user points:", error);
      throw error;
    }
  }

  /**
   * Batch recalculate points for multiple users
   * @param {Array} userIds - Array of user IDs
   * @param {String} season - Season identifier
   * @return {Promise<Object>} Batch recalculation result
   */
  async batchRecalculateUserPoints(userIds, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[BATCH_RECALCULATE] Recalculating points for ${userIds.length} users`);

      const results = {
        success: 0,
        errors: 0,
        totalProcessed: userIds.length,
        results: [],
      };

      // Process users in batches for performance
      for (let i = 0; i < userIds.length; i += this.batchSize) {
        const batch = userIds.slice(i, i + this.batchSize);
        const batchPromises = batch.map((userId) =>
          this.recalculateUserPoints(userId, season)
            .then((result) => ({ userId, success: true, result }))
            .catch((error) => ({ userId, success: false, error: error.message })),
        );

        const batchResults = await Promise.allSettled(batchPromises);

        batchResults.forEach((result) => {
          if (result.status === "fulfilled") {
            if (result.value.success) {
              results.success++;
            } else {
              results.errors++;
            }
            results.results.push(result.value);
          } else {
            results.errors++;
            results.results.push({
              userId: "unknown",
              success: false,
              error: result.reason?.message || "Unknown error",
            });
          }
        });
      }

      console.log(`[SUCCESS] Batch recalculation completed: ${results.success} successful, ${results.errors} errors`);
      return results;
    } catch (error) {
      console.error("[ERROR] Error in batch recalculation:", error);
      throw error;
    }
  }

  /**
   * Update user ranking based on total points
   * @param {String} userId - User ID
   * @return {Promise<void>}
   */
  async updateUserRanking(userId) {
    try {
      const userPoints = await this.getUserTotalPoints(userId);

      // Count users with higher points (for ranking)
      const higherPointsQuery = await this.db.collection("userPoints")
        .where("totalPoints", ">", userPoints)
        .count()
        .get();

      const rank = higherPointsQuery.data().count + 1;

      // Get total users for percentile
      const totalUsersQuery = await this.db.collection("userPoints").count().get();
      const totalUsers = totalUsersQuery.data().count;
      const percentile = totalUsers > 0 ? ((totalUsers - rank + 1) / totalUsers) * 100 : 0;

      // Update user's rank
      await this.db.collection("userPoints").doc(userId).update({
        rank,
        percentile: Math.round(percentile * 100) / 100,
      });

      console.log(`[RANKING] Updated rank for user ${userId}: ${rank}/${totalUsers} (${percentile.toFixed(1)}%)`);
    } catch (error) {
      console.error("[ERROR] Error updating user ranking:", error);
    }
  }

  /**
   * Update user's gameweek rank from gameweekRankings collection
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Promise<void>}
   */
  async updateUserGameweekRank(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[GAMEWEEK_RANK] Updating gameweek rank for user ${userId} in gameweek ${gameweek}`);

      const safeSeason = season.replace(/\//g, "-");
      const gameweekDocId = `${gameweek}_${safeSeason}`;

      // Get gameweek rankings document
      const gameweekDoc = await this.db.collection("gameweekRankings").doc(gameweekDocId).get();

      if (!gameweekDoc.exists) {
        console.log(`[WARNING] No gameweek rankings found for gameweek ${gameweek}, season ${season}`);
        return;
      }

      const gameweekData = gameweekDoc.data();
      const rankings = gameweekData.rankings || [];

      // Find user's rank in this gameweek
      const userRanking = rankings.find((ranking) => ranking.userId === userId);

      if (userRanking) {
        const gameweekRank = userRanking.rank || 0;
        const gameweekPoints = userRanking.gameweekPoints || 0;

        // Update userPoints document with gameweek rank in gameweekBreakdown
        await this.db.collection("userPoints").doc(userId).update({
          [`gameweekBreakdown.${gameweek}.rank`]: gameweekRank,
          [`gameweekBreakdown.${gameweek}.points`]: gameweekPoints,
          [`gameweekBreakdown.${gameweek}.season`]: safeSeason,
          [`gameweekBreakdown.${gameweek}.updatedAt`]: FieldValue.serverTimestamp(),
          lastUpdated: FieldValue.serverTimestamp(),
        });

        console.log(`[SUCCESS] Updated gameweek rank for user ${userId}: ${gameweekRank} in gameweek ${gameweek}`);
      } else {
        console.log(`[WARNING] User ${userId} not found in gameweek ${gameweek} rankings`);
      }
    } catch (error) {
      console.error(`[ERROR] Error updating gameweek rank for user ${userId}:`, error);
    }
  }

  /**
   * Update all users' gameweek ranks for a specific gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Promise<void>}
   */
  async updateAllUsersGameweekRanks(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[BATCH_GAMEWEEK_RANK] Updating gameweek ranks for all users in gameweek ${gameweek}`);

      const safeSeason = season.replace(/\//g, "-");
      const gameweekDocId = `${gameweek}_${safeSeason}`;

      // Get gameweek rankings document
      const gameweekDoc = await this.db.collection("gameweekRankings").doc(gameweekDocId).get();

      if (!gameweekDoc.exists) {
        console.log(`[WARNING] No gameweek rankings found for gameweek ${gameweek}, season ${season}`);
        return;
      }

      const gameweekData = gameweekDoc.data();
      const rankings = gameweekData.rankings || [];

      console.log(`[INFO] Found ${rankings.length} users in gameweek ${gameweek} rankings`);

      // Process users in batches
      const batch = this.db.batch();
      let batchCount = 0;

      for (const ranking of rankings) {
        const userId = ranking.userId;
        const gameweekRank = ranking.rank || 0;
        const gameweekPoints = ranking.gameweekPoints || 0;

        const userPointsRef = this.db.collection("userPoints").doc(userId);
        batch.update(userPointsRef, {
          [`gameweekBreakdown.${gameweek}.rank`]: gameweekRank,
          [`gameweekBreakdown.${gameweek}.points`]: gameweekPoints,
          [`gameweekBreakdown.${gameweek}.season`]: safeSeason,
          [`gameweekBreakdown.${gameweek}.updatedAt`]: FieldValue.serverTimestamp(),
          lastUpdated: FieldValue.serverTimestamp(),
        });

        batchCount++;

        // Commit batch when it reaches the limit
        if (batchCount >= this.batchSize) {
          await batch.commit();
          console.log(`[BATCH] Committed ${batchCount} gameweek rank updates`);
          batchCount = 0;
        }
      }

      // Commit remaining updates
      if (batchCount > 0) {
        await batch.commit();
        console.log(`[BATCH] Committed final ${batchCount} gameweek rank updates`);
      }

      console.log(`[SUCCESS] Updated gameweek ranks for ${rankings.length} users in gameweek ${gameweek}`);
    } catch (error) {
      console.error("[ERROR] Error updating all users' gameweek ranks:", error);
      throw error;
    }
  }

  /**
   * Get all users sorted by total points for rankings
   * @param {String} season - Season identifier
   * @param {Number} limit - Maximum number of users to return
   * @return {Promise<Array>} Sorted user rankings
   */
  async getAllUsersRankings(season = appConfig.getCurrentSeasonString(), limit = 1000) {
    try {
      const snapshot = await this.db.collection("userPoints")
        .orderBy("totalPoints", "desc")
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
          teamName: data.teamName || "No Team",
          totalPoints: data.totalPoints || 0,
          pointsBreakdown: data.pointsBreakdown || {},
          percentile: data.percentile || 0,
          lastUpdated: data.lastUpdated || new Date().toISOString(),
        });
      }

      return rankings;
    } catch (error) {
      console.error("[ERROR] Error getting all users rankings:", error);
      throw error;
    }
  }

  /**
   * Get gameweek-specific rankings for a particular gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @param {Number} limit - Maximum number of users to return
   * @return {Promise<Array>} Gameweek rankings
   */
  async getGameweekRankings(gameweek, season = appConfig.getCurrentSeasonString(), limit = 1000) {
    try {
      console.log(`[GAMEWEEK] Getting comprehensive rankings for Gameweek ${gameweek} with parallel processing`);

      // Get all users from userPoints collection (includes users with and without teams)
      const userPointsSnapshot = await this.db.collection("userPoints")
        .limit(limit)
        .get();

      console.log(`[INFO] Processing ${userPointsSnapshot.docs.length} users for gameweek ${gameweek} rankings`);

      // Process users in parallel batches for better performance
      const batchSize = 50; // Process 50 users at a time
      const gameweekRankings = [];

      for (let i = 0; i < userPointsSnapshot.docs.length; i += batchSize) {
        const batch = userPointsSnapshot.docs.slice(i, i + batchSize);

        // Process batch in parallel
        const batchPromises = batch.map(async (doc) => {
          const userData = doc.data();
          const userId = doc.id;

          try {
            // Get comprehensive gameweek points including all sources
            const gameweekPoints = await this.getUserGameweekPoints(userId, gameweek, season);

            // Include ALL users, even those with 0 points (they might have signup/draft bonuses, referrals, predictions)
            return {
              userId,
              displayName: userData.displayName || `User ${userId.substring(0, 8)}`,
              userDisplayName: userData.displayName || `User ${userId.substring(0, 8)}`,
              teamName: userData.teamName || "No Team",
              gameweekPoints: gameweekPoints.totalPoints,
              gameweekBreakdown: gameweekPoints.breakdown,
              gameweek,
              season,
              rank: 0, // Will be assigned after sorting
            };
          } catch (error) {
            console.error(`[ERROR] Error processing user ${userId} for gameweek ${gameweek}:`, error);
            // Return user with 0 points if there's an error
            return {
              userId,
              displayName: userData.displayName || `User ${userId.substring(0, 8)}`,
              userDisplayName: userData.displayName || `User ${userId.substring(0, 8)}`,
              teamName: userData.teamName || "No Team",
              gameweekPoints: 0,
              gameweekBreakdown: {
                teamPerformance: 0,
                signupBonus: 0,
                draftBonus: 0,
                referralPoints: 0,
                predictionPoints: 0,
              },
              gameweek,
              season,
              rank: 0,
            };
          }
        });

        // Wait for batch to complete
        const batchResults = await Promise.allSettled(batchPromises);

        // Add successful results to rankings
        batchResults.forEach((result) => {
          if (result.status === "fulfilled") {
            gameweekRankings.push(result.value);
          } else {
            console.error("[ERROR] Batch processing error:", result.reason);
          }
        });

        console.log(`[PROGRESS] Processed batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(userPointsSnapshot.docs.length / batchSize)} for gameweek ${gameweek}`);
      }

      // Sort by gameweek points (descending) - users with 0 points will be at the bottom
      gameweekRankings.sort((a, b) => b.gameweekPoints - a.gameweekPoints);

      // Assign ranks to ALL users
      gameweekRankings.forEach((ranking, index) => {
        ranking.rank = index + 1;
        ranking.percentile = gameweekRankings.length > 0 ?
          ((gameweekRankings.length - ranking.rank + 1) / gameweekRankings.length) * 100 : 0;
      });

      console.log(`[SUCCESS] Generated comprehensive gameweek rankings for ${gameweekRankings.length} users (including users with 0 points)`);
      console.log(`[STATS] Users with points: ${gameweekRankings.filter((r) => r.gameweekPoints > 0).length}, Users with 0 points: ${gameweekRankings.filter((r) => r.gameweekPoints === 0).length}`);

      return gameweekRankings;
    } catch (error) {
      console.error("[ERROR] Error getting gameweek rankings:", error);
      throw error;
    }
  }

  /**
   * Get user's points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Promise<Object>} Gameweek points breakdown
   */
  async getUserGameweekPoints(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      // First, try to get stored gameweek data from userPoints collection
      const userPointsDoc = await this.db.collection("userPoints").doc(userId).get();

      if (userPointsDoc.exists) {
        const userData = userPointsDoc.data();
        const gameweekData = userData.gameweekBreakdown?.[gameweek];

        if (gameweekData) {
          // CRITICAL FIX: Recalculate total points from all sources to ensure consistency
          const breakdown = {
            teamPerformance: gameweekData.teamPerformance || 0,
            signupBonus: gameweekData.signupBonus || 0,
            draftBonus: gameweekData.draftBonus || 0,
            referralPoints: gameweekData.referralPoints || 0,
            predictionPoints: gameweekData.predictionPoints || 0,
          };

          const totalPoints = Object.values(breakdown).reduce((sum, points) => sum + points, 0);

          // Check if stored total is different from calculated total
          const storedTotal = gameweekData.total || gameweekData.points || 0;
          if (storedTotal !== totalPoints) {
            console.log(`[FIX] Recalculating gameweek ${gameweek} points for user ${userId}: stored=${storedTotal}, calculated=${totalPoints}`);

            // Update the stored total to match calculated total
            await this.updateGameweekPointsTotal(userId, gameweek, totalPoints, season);
          }

          return {
            totalPoints: totalPoints,
            breakdown: breakdown,
          };
        }
      }

      // If no stored data, calculate from scratch (fallback) - PARALLEL PROCESSING
      console.log(`[WARNING] No stored gameweek data for user ${userId}, gameweek ${gameweek}. Calculating from scratch in parallel.`);

      // Execute all gameweek-specific calculations in parallel
      const [
        teamPerformanceResult,
        predictionPointsResult,
        userCreatedAtResult,
        referralPointsResult,
      ] = await Promise.allSettled([
        this.getTeamPerformancePointsForGameweek(userId, gameweek, season),
        this.getPredictionPointsForGameweek(userId, gameweek, season),
        this.getUserCreatedAt(userId),
        this.getReferralPointsForGameweek(userId, gameweek, season),
      ]);

      const breakdown = {
        teamPerformance: teamPerformanceResult.status === "fulfilled" ? teamPerformanceResult.value : 0,
        signupBonus: 0,
        draftBonus: 0,
        referralPoints: referralPointsResult.status === "fulfilled" ? referralPointsResult.value : 0,
        predictionPoints: predictionPointsResult.status === "fulfilled" ? predictionPointsResult.value : 0,
      };

      // Handle signup and draft bonuses if this is the user's first gameweek
      if (userCreatedAtResult.status === "fulfilled" && userCreatedAtResult.value && this.isGameweekForSignupBonus(userCreatedAtResult.value, gameweek)) {
        const [signupBonusResult, draftBonusResult] = await Promise.allSettled([
          this.getSignupBonusForUser(userId),
          this.getDraftBonusForUser(userId),
        ]);

        breakdown.signupBonus = signupBonusResult.status === "fulfilled" ? signupBonusResult.value : 0;
        breakdown.draftBonus = draftBonusResult.status === "fulfilled" ? draftBonusResult.value : 0;
      }

      // Log any errors
      if (teamPerformanceResult.status === "rejected") {
        console.error(`[ERROR] Failed to get team performance points for gameweek ${gameweek}:`, teamPerformanceResult.reason);
      }
      if (predictionPointsResult.status === "rejected") {
        console.error(`[ERROR] Failed to get prediction points for gameweek ${gameweek}:`, predictionPointsResult.reason);
      }
      if (referralPointsResult.status === "rejected") {
        console.error(`[ERROR] Failed to get referral points for gameweek ${gameweek}:`, referralPointsResult.reason);
      }

      const totalPoints = Object.values(breakdown).reduce((sum, points) => sum + points, 0);

      return { totalPoints, breakdown };
    } catch (error) {
      console.error(`[ERROR] Error getting gameweek points for ${userId}:`, error);
      return { totalPoints: 0, breakdown: {} };
    }
  }

  /**
   * Update gameweek points total in userPoints collection
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {Number} totalPoints - Total points to store
   * @param {String} season - Season identifier
   * @return {Promise<void>}
   */
  async updateGameweekPointsTotal(userId, gameweek, totalPoints, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");

      await this.db.collection("userPoints").doc(userId).update({
        [`gameweekBreakdown.${gameweek}.points`]: totalPoints,
        [`gameweekBreakdown.${gameweek}.total`]: totalPoints, // Support both field names
        [`gameweekBreakdown.${gameweek}.updatedAt`]: FieldValue.serverTimestamp(),
        lastUpdated: FieldValue.serverTimestamp(),
      });

      console.log(`[SUCCESS] Updated gameweek ${gameweek} points total for user ${userId}: ${totalPoints}`);
    } catch (error) {
      console.error(`[ERROR] Error updating gameweek points total for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Recalculate and fix all gameweek points totals for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Promise<Object>} Recalculation result
   */
  async recalculateAllGameweekPointsTotals(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[RECALCULATE] Recalculating all gameweek points totals for user ${userId}`);

      const userPointsDoc = await this.db.collection("userPoints").doc(userId).get();
      if (!userPointsDoc.exists) {
        console.log(`[WARNING] No userPoints document found for user ${userId}`);
        return { success: true, message: "No userPoints document found" };
      }

      const userData = userPointsDoc.data();
      const gameweekBreakdown = userData.gameweekBreakdown || {};

      let fixedCount = 0;
      let totalFixed = 0;

      // Process all gameweeks in parallel
      const gameweekEntries = Object.entries(gameweekBreakdown).filter(([_, gameweekData]) =>
        typeof gameweekData === "object" && gameweekData !== null,
      );

      const gameweekPromises = gameweekEntries.map(async ([gameweek, gameweekData]) => {
        const breakdown = {
          teamPerformance: gameweekData.teamPerformance || 0,
          signupBonus: gameweekData.signupBonus || 0,
          draftBonus: gameweekData.draftBonus || 0,
          referralPoints: gameweekData.referralPoints || 0,
          predictionPoints: gameweekData.predictionPoints || 0,
        };

        const calculatedTotal = Object.values(breakdown).reduce((sum, points) => sum + points, 0);
        const storedTotal = gameweekData.total || gameweekData.points || 0;

        if (storedTotal !== calculatedTotal) {
          console.log(`[FIX] Gameweek ${gameweek}: stored=${storedTotal}, calculated=${calculatedTotal}`);

          try {
            await this.updateGameweekPointsTotal(userId, parseInt(gameweek), calculatedTotal, season);
            return { gameweek, fixed: true, difference: Math.abs(calculatedTotal - storedTotal) };
          } catch (error) {
            console.error(`[ERROR] Failed to fix gameweek ${gameweek} for user ${userId}:`, error);
            return { gameweek, fixed: false, error: error.message };
          }
        }

        return { gameweek, fixed: false, difference: 0 };
      });

      // Wait for all gameweek fixes to complete
      const results = await Promise.allSettled(gameweekPromises);

      // Process results
      results.forEach((result) => {
        if (result.status === "fulfilled" && result.value.fixed) {
          fixedCount++;
          totalFixed += result.value.difference;
        } else if (result.status === "rejected") {
          console.error("[ERROR] Gameweek processing failed:", result.reason);
        }
      });

      console.log(`[SUCCESS] Fixed ${fixedCount} gameweeks for user ${userId}, total points difference: ${totalFixed}`);

      return {
        success: true,
        userId,
        fixedGameweeks: fixedCount,
        totalPointsDifference: totalFixed,
      };
    } catch (error) {
      console.error(`[ERROR] Error recalculating gameweek points totals for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Get team performance points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Promise<Number>} Team performance points
   */
  async getPlayerPointsForGameweek(playerId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      const doc = await this.db.collection("weekly_player_points")
        .doc(`${playerId}_${gameweek}_${safeSeason}`)
        .get();

      if (doc.exists) {
        return doc.data().pointsTotal || 0;
      }

      // Fallback to player_match_points
      const snapshot = await this.db.collection("player_match_points")
        .where("playerId", "==", playerId)
        .where("gameweek", "==", gameweek)
        .where("season", "==", season)
        .get();

      let total = 0;
      snapshot.forEach(d => {
        total += d.data().pointsTotal || 0;
      });
      return total;
    } catch (error) {
      console.error(`[ERROR] Error getting points for player ${playerId}:`, error);
      return 0;
    }
  }

  /**
   * Get team performance points for a specific gameweek
   */
  async getTeamPerformancePointsForGameweek(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");

      // Check weekly_player_points collection first
      const teamDoc = await this.db.collection("userTeams").doc(userId).get();
      if (!teamDoc.exists) return 0;

      const teamData = teamDoc.data();
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];
      const captain = teamData.captain;
      const viceCaptain = teamData.viceCaptain;

      let totalPoints = 0;

      // Calculate points for selected players
      for (const player of selectedPlayers) {
        const playerId = typeof player === "string" ? player : (player.id || player.playerId);
        if (!playerId) continue;

        const playerPoints = await this.getPlayerPointsForGameweek(playerId, gameweek, season);

        // Apply captain/vice-captain multipliers
        const captainId = typeof captain === "string" ? captain : captain?.id;
        const viceCaptainId = typeof viceCaptain === "string" ? viceCaptain : viceCaptain?.id;

        if (captainId === playerId) {
          totalPoints += playerPoints * 2; // Captain gets double points
        } else if (viceCaptainId === playerId) {
          totalPoints += playerPoints * 1.5; // Vice-captain gets 1.5x points
        } else {
          totalPoints += playerPoints;
        }
      }

      // Calculate points for substitutes (usually lower weight)
      for (const player of substitutes) {
        const playerId = typeof player === "string" ? player : (player.id || player.playerId);
        if (!playerId) continue;
        
        const playerPoints = await this.getPlayerPointsForGameweek(playerId, gameweek, season);
        totalPoints += Math.floor(playerPoints * 0.5); // Substitutes get 50% points
      }

      return totalPoints;
    } catch (error) {
      console.error("[ERROR] Error getting team performance points for gameweek:", error);
      return 0;
    }
  }

  /**
   * Get prediction points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Promise<Number>} Prediction points
   */
  async getPredictionPointsForGameweek(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const predictionsSnapshot = await this.db
        .collection("weeklyMatchPredictions")
        .where("userId", "==", userId)
        .where("gameweek", "==", gameweek)
        .where("isCorrect", "==", true)
        .get();

      let totalPredictionPoints = 0;
      predictionsSnapshot.forEach((doc) => {
        const data = doc.data();
        totalPredictionPoints += data.pointsAwarded || 0;
      });

      return totalPredictionPoints;
    } catch (error) {
      console.error("[ERROR] Error getting prediction points for gameweek:", error);
      return 0;
    }
  }

  /**
   * Get referral points for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Promise<Number>} Referral points
   */
  async getReferralPointsForGameweek(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      // Get referrals completed in this gameweek
      const gameweekStart = this.getGameweekStartDate(gameweek, season);
      const gameweekEnd = this.getGameweekEndDate(gameweek, season);

      const referralsSnapshot = await this.db
        .collection("referrals")
        .where("referrerId", "==", userId)
        .where("status", "==", "completed")
        .where("completedAt", ">=", gameweekStart)
        .where("completedAt", "<=", gameweekEnd)
        .get();

      let totalReferralPoints = 0;
      referralsSnapshot.forEach((doc) => {
        const data = doc.data();
        totalReferralPoints += data.pointsAwarded || 0;
      });

      return totalReferralPoints;
    } catch (error) {
      console.error("[ERROR] Error getting referral points for gameweek:", error);
      return 0;
    }
  }

  /**
   * Store gameweek rankings in database
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @param {Array} rankings - Gameweek rankings
   * @return {Promise<void>}
   */
  async storeGameweekRankings(gameweek, season, rankings) {
    try {
      console.log(`[STORE] Storing gameweek rankings for Gameweek ${gameweek}`);

      const safeSeason = season.replace(/\//g, "-");
      const rankingsData = {
        gameweek,
        season: safeSeason,
        originalSeason: season,
        rankings,
        standings: rankings, // Alias for backward compatibility with WeeklyPointsService callers
        totalParticipants: rankings.length,
        averagePoints: rankings.length > 0 ?
          rankings.reduce((sum, r) => sum + r.gameweekPoints, 0) / rankings.length : 0,
        createdAt: FieldValue.serverTimestamp(),
        lastUpdated: FieldValue.serverTimestamp(),
      };

      await this.db.collection("gameweekRankings").doc(`${gameweek}_${safeSeason}`).set(rankingsData);

      console.log(`[SUCCESS] Stored gameweek rankings for Gameweek ${gameweek}: ${rankings.length} users`);

      // CRITICAL: Update all users' gameweek ranks in userPoints collection
      console.log("[GAMEWEEK_RANK_UPDATE] Updating gameweek ranks for all users in userPoints collection");
      await this.updateAllUsersGameweekRanks(gameweek, season);
    } catch (error) {
      console.error("[ERROR] Error storing gameweek rankings:", error);
      throw error;
    }
  }

  /**
   * Recalculate a single gameweek rank for a user
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Promise<void>}
   */
  async recalculateSingleGameweekRank(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      const gameweekDocId = `${gameweek}_${safeSeason}`;

      // Get gameweek rankings document
      const gameweekDoc = await this.db.collection("gameweekRankings").doc(gameweekDocId).get();

      if (!gameweekDoc.exists) {
        console.log(`[WARNING] No gameweek rankings found for gameweek ${gameweek}, skipping rank recalculation`);
        return;
      }

      const gameweekData = gameweekDoc.data();
      const rankings = gameweekData.rankings || [];

      // Find user's current rank in this gameweek
      const userRanking = rankings.find((r) => r.userId === userId);
      if (!userRanking) {
        console.log(`[WARNING] User ${userId} not found in gameweek ${gameweek} rankings, skipping`);
        return;
      }

      // Get user's current points for this gameweek (this will automatically fix points total if inconsistent)
      const userGameweekPoints = await this.getUserGameweekPoints(userId, gameweek, season);
      const currentPoints = userGameweekPoints.totalPoints;

      // Update user's points in the rankings
      userRanking.gameweekPoints = currentPoints;
      userRanking.totalPoints = currentPoints; // For backward compatibility

      // Sort rankings by points (descending) and reassign ranks
      rankings.sort((a, b) => (b.gameweekPoints || b.totalPoints || 0) - (a.gameweekPoints || a.totalPoints || 0));
      rankings.forEach((ranking, index) => {
        ranking.rank = index + 1;
      });

      // Update gameweek rankings document
      await this.db.collection("gameweekRankings").doc(gameweekDocId).update({
        rankings: rankings,
        updatedAt: FieldValue.serverTimestamp(),
      });

      // Update user's rank in userPoints collection
      const newUserRank = rankings.find((r) => r.userId === userId)?.rank || 0;
      await this.db.collection("userPoints").doc(userId).update({
        [`gameweekBreakdown.${gameweek}.rank`]: newUserRank,
        [`gameweekBreakdown.${gameweek}.points`]: currentPoints,
        [`gameweekBreakdown.${gameweek}.total`]: currentPoints, // Ensure both field names are updated
        [`gameweekBreakdown.${gameweek}.updatedAt`]: FieldValue.serverTimestamp(),
        lastUpdated: FieldValue.serverTimestamp(),
      });

      console.log(`[SUCCESS] Updated gameweek ${gameweek} rank for user ${userId}: rank ${newUserRank}, points ${currentPoints}`);
    } catch (error) {
      console.error(`[ERROR] Error recalculating gameweek ${gameweek} rank for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Fast path to safely insert a user directly into a gameweek ranking doc without heavy recalculation
   */
  async insertUserIntoGameweekRanking(userId, points, displayName, teamName, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      const docRef = this.db.collection("gameweekRankings").doc(`${gameweek}_${safeSeason}`);

      const doc = await docRef.get();
      if (!doc.exists) return;

      const data = doc.data();
      let rankings = data.rankings || [];
      const existingIdx = rankings.findIndex((r) => r.userId === userId);

      if (existingIdx !== -1) {
        rankings[existingIdx].gameweekPoints = points;
        rankings[existingIdx].displayName = displayName;
        rankings[existingIdx].teamName = teamName;
      } else {
        rankings.push({
          userId,
          displayName,
          teamName,
          gameweekPoints: points,
          rank: 0,
          percentile: 0,
        });
      }

      rankings.sort((a, b) => b.gameweekPoints - a.gameweekPoints);
      rankings.forEach((ranking, index) => {
        ranking.rank = index + 1;
        ranking.percentile = rankings.length > 0 ? ((rankings.length - ranking.rank + 1) / rankings.length) * 100 : 0;
      });

      await docRef.update({
        rankings,
        totalParticipants: rankings.length,
        averagePoints: rankings.length > 0 ? rankings.reduce((sum, r) => sum + r.gameweekPoints, 0) / rankings.length : 0,
        lastUpdated: FieldValue.serverTimestamp(),
      });
      console.log(`[GAMEWEEK_RANKING] Fast-Inserted user ${userId} in Gameweek ${gameweek} ranking with ${points} points.`);
    } catch (error) {
      console.error("[ERROR] inserting user into gameweek ranking: ", error);
    }
  }

  /**
   * Fast path to safely insert a user directly into seasonal ranking doc without heavy recalculation
   */
  async insertUserIntoSeasonalRanking(userId, points, displayName, teamName, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      const docRef = this.db.collection("seasonalRankings").doc(`season_${safeSeason}`);

      const doc = await docRef.get();
      if (!doc.exists) return;

      const data = doc.data();
      let rankings = data.rankings || [];
      const existingIdx = rankings.findIndex((r) => r.userId === userId);

      if (existingIdx !== -1) {
        rankings[existingIdx].totalSeasonPoints = points;
        rankings[existingIdx].displayName = displayName;
        rankings[existingIdx].teamName = teamName;
      } else {
        rankings.push({
          userId,
          displayName,
          teamName,
          totalSeasonPoints: points,
          gameweeksPlayed: 1,
          averagePoints: points,
          rank: 0,
          percentile: 0,
        });
      }

      rankings.sort((a, b) => b.totalSeasonPoints - a.totalSeasonPoints);
      rankings.forEach((ranking, index) => {
        ranking.rank = index + 1;
        ranking.percentile = rankings.length > 0 ? ((rankings.length - ranking.rank + 1) / rankings.length) * 100 : 0;
      });

      await docRef.update({
        rankings,
        totalParticipants: rankings.length,
        averagePoints: rankings.length > 0 ? rankings.reduce((sum, r) => sum + r.totalSeasonPoints, 0) / rankings.length : 0,
        lastUpdated: FieldValue.serverTimestamp(),
      });
      console.log(`[SEASONAL_RANKING] Fast-Inserted user ${userId} in seasonal ranking with ${points} points.`);
    } catch (error) {
      console.error("[ERROR] inserting user into seasonal ranking: ", error);
    }
  }

  /**
   * Recalculate gameweek ranks for a specific user after their points change
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Promise<void>}
   */
  async recalculateUserGameweekRanks(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[RANK_RECALC] Recalculating gameweek ranks for user ${userId}`);

      const safeSeason = season.replace(/\//g, "-");

      // Get current gameweek
      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService();
      const currentGameweek = await gameweekService.getCurrentGameweek();

      // Recalculate ranks for all gameweeks from 1 to current - PARALLEL PROCESSING
      const gameweekPromises = [];
      for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
        gameweekPromises.push(this.recalculateSingleGameweekRank(userId, gameweek, season));
      }

      // Wait for all gameweek rank recalculations to complete
      const results = await Promise.allSettled(gameweekPromises);

      // Process results
      let successCount = 0;
      let errorCount = 0;

      results.forEach((result, index) => {
        const gameweek = index + 1;
        if (result.status === "fulfilled") {
          successCount++;
          console.log(`[SUCCESS] Gameweek ${gameweek} rank recalculation completed for user ${userId}`);
        } else {
          errorCount++;
          console.error(`[ERROR] Gameweek ${gameweek} rank recalculation failed for user ${userId}:`, result.reason);
        }
      });

      console.log(`[SUMMARY] Rank recalculation completed: ${successCount} successful, ${errorCount} errors`);

      console.log(`[SUCCESS] Completed gameweek rank recalculation for user ${userId}`);
    } catch (error) {
      console.error(`[ERROR] Error recalculating gameweek ranks for user ${userId}:`, error);
      throw error;
    }
  }

  // Helper methods
  async getUserDisplayName(userId) {
    try {
      const userDoc = await this.db.collection("users").doc(userId).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        return userData.displayName || userData.email || "Unknown User";
      }
      return "Unknown User";
    } catch (error) {
      return "Unknown User";
    }
  }

  async getUserTeamName(userId) {
    try {
      const teamDoc = await this.db.collection("userTeams").doc(userId).get();
      if (teamDoc.exists) {
        const teamData = teamDoc.data();
        return teamData.teamName || "Unknown Team";
      }
      return "Unknown Team";
    } catch (error) {
      return "Unknown Team";
    }
  }

  async getUserCreatedAt(userId) {
    try {
      const userDoc = await this.db.collection("users").doc(userId).get();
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
      const userDoc = await this.db.collection("users").doc(userId).get();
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
      const userDoc = await this.db.collection("users").doc(userId).get();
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

  getGameweekStartDate(gameweek, season = appConfig.getCurrentSeasonString()) {
    // This is a placeholder - in a real app, this would come from a database or config
    return Timestamp.fromDate(new Date());
  }

  getGameweekEndDate(gameweek, season = appConfig.getCurrentSeasonString()) {
    // This is a placeholder - in a real app, this would come from a database or config
    return Timestamp.fromDate(new Date());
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
      timestamp: Date.now(),
    });
  }

  invalidateUserCache(userId) {
    const keys = [
      `user_points:${userId}`,
      `user_rank:${userId}`,
    ];
    keys.forEach((key) => this.cache.delete(key));
  }

  // Legacy methods for backward compatibility
  async getUserPointsSummary(userId) {
    return await this.getUserPoints(userId);
  }

  async getUserTransactionHistory(userId, limit = 50, source = null) {
    try {
      let query = this.db.collection("userPointsTransactions")
        .where("userId", "==", userId)
        .orderBy("createdAt", "desc")
        .limit(limit);

      if (source) {
        query = query.where("source", "==", source);
      }

      const snapshot = await query.get();
      const transactions = [];

      snapshot.forEach((doc) => {
        const data = doc.data();
        transactions.push({
          id: data.id,
          userId: data.userId,
          source: data.source,
          points: data.points,
          metadata: data.metadata,
          createdAt: data.createdAt,
        });
      });

      return transactions;
    } catch (error) {
      console.error("[ERROR] Error getting user transaction history:", error);
      return [];
    }
  }
}

module.exports = UserPointsService;
