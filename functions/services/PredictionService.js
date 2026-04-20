const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const admin = require("firebase-admin");
const appConfig = require("../config/app_config");
const { SeasonWinnerPrediction, WeeklyMatchPrediction, PredictionStats } = require("../models/Prediction");
const FixtureProcessingService = require("./FixtureProcessingService");

class PredictionService {
  constructor() {
    this.db = admin.firestore();
    this.fixtureService = new FixtureProcessingService();
  }

  // Centralized logic for evaluating if predictions are allowed
  // Now strictly per-match, no global fallback for status
  async evaluatePredictionStatus(matchData = null) {
    try {
      // If no match data provided, we can't determine status in the new per-match model
      if (!matchData) {
        return { isOpen: false, status: "error", message: "Match data is required for status evaluation." };
      }

      const statusMap = {
        "auto": "auto_24h",
        "auto_24h": "auto_24h",
        "open": "forced_open",
        "closed": "forced_closed",
        "scheduled": "scheduled",
        "forced_open": "forced_open",
        "forced_closed": "forced_closed"
      };

      // Get status from match data, defaulting to auto_24h if not set
      const status = statusMap[matchData.predictionStatus] || "auto_24h";

      if (status === "forced_open") {
        return { isOpen: true, status: "forced_open", message: "Predictions are forced open for this match" };
      }

      if (status === "forced_closed") {
        return {
          isOpen: false,
          status: "forced_closed",
          message: "Predictions are currently closed for this match.",
          reason: matchData.predictionClosedReason || "Administrative maintenance"
        };
      }

      const now = new Date();

      // Case: Scheduled Window (Explicit timestamps on match)
      if (status === "scheduled") {
        const openingTime = matchData.predictionOpeningTime ? (matchData.predictionOpeningTime.toDate ? matchData.predictionOpeningTime.toDate() : new Date(matchData.predictionOpeningTime)) : null;
        const closingTime = matchData.predictionClosingTime ? (matchData.predictionClosingTime.toDate ? matchData.predictionClosingTime.toDate() : new Date(matchData.predictionClosingTime)) : null;

        if (!openingTime || !closingTime) {
          return { isOpen: false, status: "scheduled", message: "Scheduled window is not properly configured for this match." };
        }

        if (now < openingTime) {
          return {
            isOpen: false,
            status: "scheduled",
            message: `Predictions will open at ${openingTime.toISOString()}`,
            opensAt: openingTime.toISOString()
          };
        }

        if (now > closingTime) {
          return {
            isOpen: false,
            status: "scheduled",
            message: "Predictions for this match have closed.",
            closedAt: closingTime.toISOString()
          };
        }

        return { isOpen: true, status: "scheduled", message: "Predictions are currently open within the scheduled window." };
      }

      // Case: Auto (24h Window logic) - Default
      const kickoff = new Date(matchData.kickoff);
      const hoursUntilKickoff = (kickoff.getTime() - now.getTime()) / (1000 * 60 * 60);

      //Predictions open 24h before and close AT kickoff
      const isOpen = hoursUntilKickoff <= 24 && hoursUntilKickoff > 0;

      return {
        isOpen,
        status: "auto_24h",
        message: isOpen ? "Prediction window is open" : "Prediction window is closed (Predictions only accepted up to kickoff)",
        hoursRemaining: hoursUntilKickoff > 0 ? hoursUntilKickoff : 0
      };
    } catch (error) {
      console.error("[PREDICTION SERVICE] Error evaluating status:", error);
      return { isOpen: false, status: "error", message: error.message };
    }
  }

  // Season Winner Prediction Methods
  async createSeasonWinnerPrediction(predictionData, userId) {
    try {
      console.log("[PREDICTION] Creating season winner prediction:", { predictionData, userId });

      const prediction = new SeasonWinnerPrediction({
        ...predictionData,
        userId,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });

      // Validate prediction
      const errors = prediction.validate();
      if (errors.length > 0) {
        throw new Error(`Validation failed: ${errors.join(", ")}`);
      }

      // One submission per user (immutable after create); query by userId only (docs may omit leagueId)
      const existingPrediction = await this.getSeasonWinnerPredictionByUser(userId);
      if (existingPrediction) {
        throw new Error(
          "Your season winner prediction is locked. You have already submitted one for this season.",
        );
      }

      // Create the prediction document
      const docRef = await this.db.collection("seasonWinnerPredictions").add(prediction.toFirestore());

      // Get the created prediction
      const createdDoc = await docRef.get();
      const createdPrediction = SeasonWinnerPrediction.fromFirestore(createdDoc);

      console.log("[SUCCESS] Season winner prediction created successfully:", createdPrediction.id);
      return createdPrediction;
    } catch (error) {
      console.error("[ERROR] Error creating season winner prediction:", error);
      throw error;
    }
  }

  async getSeasonWinnerPredictionsByLeague(leagueId) {
    try {
      const snapshot = await this.db
        .collection("seasonWinnerPredictions")
        .where("leagueId", "==", leagueId)
        .orderBy("createdAt", "desc")
        .get();

      return snapshot.docs.map((doc) => SeasonWinnerPrediction.fromFirestore(doc));
    } catch (error) {
      console.error("[ERROR] Error getting season winner predictions by league:", error);
      throw error;
    }
  }

  async updateSeasonWinnerPrediction(predictionId, updates) {
    try {
      const updateData = {
        ...updates,
        updatedAt: FieldValue.serverTimestamp(),
      };

      await this.db
        .collection("seasonWinnerPredictions")
        .doc(predictionId)
        .update(updateData);

      // Get updated prediction
      const doc = await this.db.collection("seasonWinnerPredictions").doc(predictionId).get();
      return SeasonWinnerPrediction.fromFirestore(doc);
    } catch (error) {
      console.error("[ERROR] Error updating season winner prediction:", error);
      throw error;
    }
  }

  // Weekly Match Prediction Methods
  async createWeeklyMatchPrediction(predictionData, userId) {
    try {
      console.log("[PREDICTION] Creating weekly match prediction (Transactional):", { predictionData, userId });

      const prediction = new WeeklyMatchPrediction({
        ...predictionData,
        userId,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });

      // Validate prediction
      const errors = prediction.validate();
      if (errors.length > 0) {
        throw new Error(`Validation failed: ${errors.join(", ")}`);
      }

      let createdPrediction;

      // Use Transaction to prevent race conditions
      await this.db.runTransaction(async (transaction) => {
        // 1. Fetch match document first to get granular authority
        const numericId = predictionData.matchId.replace("match_", "");
        const appConfig = require("../config/app_config");
        const seasonId = appConfig.getCurrentSeasonString().replace(/\//g, "_");
        const matchRef = this.db.collection("fixtures").doc(seasonId).collection("matches").doc(numericId);
        const matchSnapshot = await transaction.get(matchRef);

        if (!matchSnapshot.exists) {
          throw new Error("Match information not found.");
        }

        const matchData = matchSnapshot.data();

        // 2. Evaluate status using granular match data (respects forced_open, scheduled, etc.)
        const statusEval = await this.evaluatePredictionStatus(matchData);
        if (!statusEval.isOpen) {
          throw new Error(statusEval.message || "Match predictions are currently closed.");
        }

        // Authoritative Security: Trust the matchData kickoff from Firestore, NOT the user payload
        if (!prediction.canPredict(matchData.kickoff)) {
          throw new Error("Cannot make prediction after match has started or within 5 minutes of kickoff");
        }

        // 3. Check for duplicate within transaction
        const existingRef = this.db.collection("weeklyMatchPredictions")
          .where("userId", "==", userId)
          .where("matchId", "==", predictionData.matchId)
          .limit(1);

        const existingSnapshot = await transaction.get(existingRef);
        if (!existingSnapshot.empty) {
          throw new Error("User already has a prediction for this match");
        }

        // 4. Perform Write
        const newDocRef = this.db.collection("weeklyMatchPredictions").doc();
        transaction.set(newDocRef, prediction.toFirestore());

        // Prepare return value with resolved timestamps for the frontend
        createdPrediction = {
          id: newDocRef.id,
          ...prediction.toFirestore(),
          createdAt: new Date().toISOString(),
          updatedAt: new Date().toISOString()
        };
      });

      console.log("[SUCCESS] Weekly match prediction created successfully (Transactional):", createdPrediction.id);
      return createdPrediction;
    } catch (error) {
      console.error("[ERROR] Error creating weekly match prediction:", error);
      throw error;
    }
  }

  /**
   * Create multiple weekly match predictions in a single transaction
   * @param {Array} predictionsArray Array of prediction data objects
   * @param {string} userId User ID
   * @returns {Promise<Object>} Summary of processing
   */
  async createBulkPredictions(predictionsArray, userId) {
    try {
      console.log(`[PREDICTION] Creating bulk predictions (${predictionsArray.length} items) for user: ${userId}`);

      const results = {
        success: [],
        failed: []
      };

      if (!predictionsArray || predictionsArray.length === 0) {
        return { successCount: 0, failedCount: 0, results };
      }

      const appConfig = require("../config/app_config");
      const seasonId = appConfig.getCurrentSeasonString().replace(/\//g, "_");

      for (const predictionData of predictionsArray) {
        try {
          const transactionResult = await this.db.runTransaction(async (transaction) => {
            // Determine if this is an advanced prediction based on moreOptions
            const hasAdvancedOptions = predictionData.moreOptions &&
              Object.keys(predictionData.moreOptions).length > 0;

            const prediction = new WeeklyMatchPrediction({
              ...predictionData,
              predictionType: hasAdvancedOptions ? "ADVANCED_PREDICTION" : "MATCH_RESULT",
              userId,
              createdAt: FieldValue.serverTimestamp(),
              updatedAt: FieldValue.serverTimestamp(),
            });

            // 1. Internal Model Validation (Base fields)
            const errors = prediction.validate();
            if (errors.length > 0) {
              throw new Error(`Validation: ${errors.join(", ")}`);
            }

            // 2. Advanced Validation (If applicable)
            if (hasAdvancedOptions) {
              const advancedErrors = this.validateAdvancedPredictions(prediction);
              if (advancedErrors.length > 0) {
                throw new Error(`Advanced Validation: ${advancedErrors.join(", ")}`);
              }
            }

            // 2. Fetch Match Authority
            const numericId = predictionData.matchId.replace("match_", "");
            const matchRef = this.db.collection("fixtures").doc(seasonId).collection("matches").doc(numericId);
            const matchSnapshot = await transaction.get(matchRef);

            if (!matchSnapshot.exists) {
              throw new Error("Match information not found");
            }

            const matchData = matchSnapshot.data();

            // 3. Security: Check if match is hidden
            if (matchData.isHidden === true) {
              throw new Error("Match is currently unavailable for predictions");
            }

            // 4. Status Authority
            const statusEval = await this.evaluatePredictionStatus(matchData);
            if (!statusEval.isOpen) {
              throw new Error(statusEval.message || "Predictions are closed");
            }

            // 5. Kickoff Security
            if (!prediction.canPredict(matchData.kickoff)) {
              throw new Error("Match already started");
            }

            // 6. Duplicate Check
            const existingQuery = this.db.collection("weeklyMatchPredictions")
              .where("userId", "==", userId)
              .where("matchId", "==", predictionData.matchId)
              .limit(1);

            const existingSnapshot = await transaction.get(existingQuery);
            if (!existingSnapshot.empty) {
              throw new Error("Duplicate prediction");
            }

            // 7. Perform Write
            const newDocRef = this.db.collection("weeklyMatchPredictions").doc();
            transaction.set(newDocRef, prediction.toFirestore());

            // Prepare the success result but don't push yet (in case of retries)
            return { matchId: predictionData.matchId, id: newDocRef.id };
          });

          if (transactionResult) {
            results.success.push(transactionResult);
          }
        } catch (itemError) {
          console.error(`[BULK ITEM ERROR] matchId: ${predictionData.matchId}:`, itemError);
          results.failed.push({
            matchId: predictionData.matchId,
            error: itemError.message || "Failed to process item"
          });
        }
      }

      return {
        successCount: results.success.length,
        failedCount: results.failed.length,
        results
      };
    } catch (error) {
      console.error("[ERROR] Bulk prediction transaction failed:", error);
      throw error;
    }
  }

  async getWeeklyMatchPredictionByUser(userId, matchId) {
    try {
      const snapshot = await this.db
        .collection("weeklyMatchPredictions")
        .where("userId", "==", userId)
        .where("matchId", "==", matchId)
        .limit(1)
        .get();

      if (snapshot.empty) return null;

      const doc = snapshot.docs[0];
      return WeeklyMatchPrediction.fromFirestore(doc);
    } catch (error) {
      console.error("[ERROR] Error getting weekly match prediction:", error);
      throw error;
    }
  }

  async getWeeklyMatchPredictionsByLeague(leagueId, gameweek = null) {
    try {
      let query = this.db
        .collection("weeklyMatchPredictions")
        .where("leagueId", "==", leagueId);

      if (gameweek !== null) {
        // If gameweek is provided, we need to join with matches collection
        // This is a simplified version - in production you might want to denormalize gameweek
        query = query.orderBy("matchKickoff", "desc");
      } else {
        query = query.orderBy("createdAt", "desc");
      }

      const snapshot = await query.get();
      return snapshot.docs.map((doc) => WeeklyMatchPrediction.fromFirestore(doc));
    } catch (error) {
      console.error("[ERROR] Error getting weekly match predictions by league:", error);
      throw error;
    }
  }

  async getUpcomingMatchesForPrediction(limit = 10, filterWithin24Hours = true, isAdmin = false) {
    try {
      return await this.fixtureService.getUpcomingMatchesForPrediction(limit, filterWithin24Hours, isAdmin);
    } catch (error) {
      console.error("[ERROR] Error getting upcoming matches:", error);
      throw error;
    }
  }

  // Get user's season winner prediction
  async getSeasonWinnerPredictionByUser(userId) {
    try {
      const snapshot = await this.db
        .collection("seasonWinnerPredictions")
        .where("userId", "==", userId)
        .limit(1)
        .get();

      if (snapshot.empty) {
        return null;
      }

      const doc = snapshot.docs[0];
      return { id: doc.id, ...doc.data() };
    } catch (error) {
      console.error("[ERROR] Error getting season winner prediction:", error);
      throw error;
    }
  }

  // Get user's weekly match predictions
  async getWeeklyMatchPredictionsByUser(userId, gameweek = null) {
    try {
      let query = this.db
        .collection("weeklyMatchPredictions")
        .where("userId", "==", userId);

      if (gameweek !== null) {
        query = query.orderBy("matchKickoff", "desc");
      } else {
        query = query.orderBy("createdAt", "desc");
      }

      const snapshot = await query.get();
      return snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
    } catch (error) {
      console.error("[ERROR] Error getting weekly match predictions:", error);
      throw error;
    }
  }

  // Get prediction stats for user (Internal counts - kept for compatibility if needed elsewhere)
  async getPredictionCounts(userId) {
    try {
      const [seasonPrediction, weeklyPredictions] = await Promise.all([
        this.getSeasonWinnerPredictionByUser(userId),
        this.getWeeklyMatchPredictionsByUser(userId),
      ]);

      return {
        seasonPrediction: seasonPrediction ? 1 : 0,
        weeklyPredictions: weeklyPredictions.length,
        totalPredictions: (seasonPrediction ? 1 : 0) + weeklyPredictions.length,
      };
    } catch (error) {
      console.error("[ERROR] Error getting prediction counts:", error);
      throw error;
    }
  }

  // Get prediction leaderboard
  async getPredictionLeaderboard() {
    try {
      const snapshot = await this.db
        .collection("seasonWinnerPredictions")
        .get();

      return snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
    } catch (error) {
      console.error("[ERROR] Error getting prediction leaderboard:", error);
      throw error;
    }
  }

  // Get fixtures with prediction status for a user
  async getFixturesWithPredictionStatus(userId, leagueId, gameweek = null) {
    try {
      console.log("🔮 Getting fixtures with prediction status...", { userId, leagueId, gameweek });

      const fixtures = await this.fixtureService.getFixturesWithPredictionStatus(userId, leagueId, gameweek);

      console.log(`[SUCCESS] Retrieved ${fixtures.length} fixtures with prediction status`);
      return fixtures;
    } catch (error) {
      console.error("[ERROR] Error getting fixtures with prediction status:", error);
      throw error;
    }
  }

  // Get live match updates
  async getLiveMatchUpdates() {
    try {
      console.log("🔮 Getting live match updates...");

      const liveMatches = await this.fixtureService.getLiveMatchUpdates();

      console.log(`[SUCCESS] Retrieved ${liveMatches.length} live matches`);
      return liveMatches;
    } catch (error) {
      console.error("[ERROR] Error getting live match updates:", error);
      throw error;
    }
  }

  // Get fixtures by gameweek
  async getFixturesByGameweek(gameweek) {
    try {
      return await this.fixtureService.getFixturesByGameweek(gameweek);
    } catch (error) {
      console.error("[ERROR] Error getting fixtures by gameweek:", error);
      throw error;
    }
  }

  // Get current gameweek from Firestore (updated daily by cron job)
  async getCurrentGameweek() {
    try {
      const GameweekFirestoreService = require("./GameweekFirestoreService");
      const gameweekFirestoreService = new GameweekFirestoreService();

      const gameweek = await gameweekFirestoreService.getCurrentGameweek();
      console.log(`[SUCCESS] PredictionService: Current gameweek from Firestore: ${gameweek}`);
      return gameweek;
    } catch (error) {
      console.log("[WARNING] PredictionService: Firestore failed, using safe fallback:", error.message);

      // Fallback to safe default
      console.log("[INFO] PredictionService: Using ultimate fallback gameweek: 1");
      return 1;
    }
  }

  // Get next gameweek
  async getNextGameweek() {
    try {
      const current = await this.getCurrentGameweek();
      return Math.min(38, current + 1);
    } catch (error) {
      return 1;
    }
  }

  /**
   * Get list of gameweeks that can be scored (completed)
   * @return {Promise<Array<number>>} Array of completed gameweek numbers
   */
  async getScorableGameweeks() {
    try {
      const GameweekFirestoreService = require("./GameweekFirestoreService");
      const gameweekFirestoreService = new GameweekFirestoreService();

      const maxCompleted = await gameweekFirestoreService.getHighestCompletedGameweek();

      if (maxCompleted === 0) return [1];

      // Return range from 1 to maxCompleted
      return Array.from({ length: maxCompleted }, (_, i) => i + 1);
    } catch (error) {
      console.error("[ERROR] PredictionService: Error getting scorable gameweeks:", error);
      return [1];
    }
  }

  async updateWeeklyMatchPrediction(predictionId, updates) {
    try {
      const updateData = {
        ...updates,
        updatedAt: FieldValue.serverTimestamp(),
      };

      await this.db
        .collection("weeklyMatchPredictions")
        .doc(predictionId)
        .update(updateData);

      // Get updated prediction
      const doc = await this.db.collection("weeklyMatchPredictions").doc(predictionId).get();
      return WeeklyMatchPrediction.fromFirestore(doc);
    } catch (error) {
      console.error("[ERROR] Error updating weekly match prediction:", error);
      throw error;
    }
  }

  // Prediction Stats Methods
  async getPredictionStats(userId, leagueId = "premier_league") {
    try {
      // Normalize leagueId
      const targetLeagueId = leagueId || "premier_league";

      const doc = await this.db
        .collection("predictionStats")
        .doc(`${userId}_${targetLeagueId}`)
        .get();

      if (doc.exists) {
        return PredictionStats.fromFirestore(doc);
      }

      // Create default stats if none exist
      const defaultStats = new PredictionStats({
        userId,
        leagueId: targetLeagueId,
      });

      await this.db
        .collection("predictionStats")
        .doc(`${userId}_${targetLeagueId}`)
        .set(defaultStats.toFirestore());

      return defaultStats;
    } catch (error) {
      console.error("[ERROR] Error getting prediction stats:", error);
      throw error;
    }
  }

  async updatePredictionStats(userId, leagueId, isCorrect, pointsEarned, isSeasonPrediction = false, gameweek = null, season = appConfig.getCurrentSeasonString()) {
    try {
      const targetLeagueId = leagueId || "premier_league";
      const statsRef = this.db.collection("predictionStats").doc(`${userId}_${targetLeagueId}`);

      await this.db.runTransaction(async (transaction) => {
        const statsDoc = await transaction.get(statsRef);

        let stats;
        if (statsDoc.exists) {
          stats = PredictionStats.fromFirestore(statsDoc);
        } else {
          stats = new PredictionStats({ userId, leagueId: targetLeagueId });
        }

        stats.updateWithPrediction(isCorrect, pointsEarned, isSeasonPrediction);
        transaction.set(statsRef, stats.toFirestore());
      });

      // Update unified points system if points were earned
      if (pointsEarned > 0) {
        try {
          const UserPointsService = require("./UserPointsService");
          const userPointsService = new UserPointsService();

          // For match predictions, use the gameweek from the match
          // For season predictions, award in the current gameweek (or first gameweek if season hasn't started)
          const metadata = {
            source: isSeasonPrediction ? "season_prediction" : "match_prediction",
            leagueId: targetLeagueId,
            isCorrect,
            description: `${isSeasonPrediction ? "Season" : "Match"} prediction points`,
            season: season,
          };

          // If gameweek is provided (for match predictions), include it
          if (gameweek) {
            metadata.gameweek = gameweek;
          } else if (!isSeasonPrediction) {
            // For match predictions without gameweek, try to get current gameweek
            try {
              const GameweekService = require("./GameweekService");
              const gameweekService = new GameweekService();
              const currentGameweek = await gameweekService.getCurrentGameweek();
              metadata.gameweek = currentGameweek;
            } catch (gwError) {
              console.warn(`[WARNING] Could not get current gameweek for prediction points: ${gwError.message}`);
            }
          }

          await userPointsService.updateUserPoints(userId, "prediction_points", pointsEarned, metadata);

          console.log(`[UNIFIED] Updated unified points for prediction: ${userId} earned ${pointsEarned} points in gameweek ${metadata.gameweek || "N/A"}`);
        } catch (unifiedError) {
          console.error("[ERROR] Failed to update unified points for prediction:", unifiedError);
          // Don't fail prediction stats update if unified points update fails
        }
      }

      return await this.getPredictionStats(userId, targetLeagueId);
    } catch (error) {
      console.error("[ERROR] Error updating prediction stats:", error);
      throw error;
    }
  }

  /**
   * Calculate and store prediction rankings for a league
   */
  async calculatePredictionRankings(leagueId = "premier_league") {
    try {
      console.log(`[RANKING] Calculating prediction rankings for league: ${leagueId}`);

      const statsSnapshot = await this.db.collection("predictionStats")
        .where("leagueId", "==", leagueId)
        .orderBy("totalPointsEarned", "desc")
        .orderBy("accuracyPercentage", "desc")
        .get();

      if (statsSnapshot.empty) {
        console.log(`[INFO] No prediction stats found for league ${leagueId}`);
        return { success: true, count: 0 };
      }

      console.log(`[INFO] Ranking ${statsSnapshot.docs.length} users...`);

      const batch = this.db.batch();
      let rank = 1;

      statsSnapshot.forEach((doc) => {
        batch.update(doc.ref, {
          rank: rank++,
          updatedAt: FieldValue.serverTimestamp(),
        });
      });

      await batch.commit();
      console.log(`[SUCCESS] Prediction rankings updated for ${statsSnapshot.docs.length} users`);

      return { success: true, count: statsSnapshot.docs.length };
    } catch (error) {
      console.error("[ERROR] Error calculating prediction rankings:", error);
      throw error;
    }
  }

  async getLeaguePredictionLeaderboard(leagueId) {
    try {
      const snapshot = await this.db
        .collection("predictionStats")
        .where("leagueId", "==", leagueId)
        .orderBy("totalPointsEarned", "desc")
        .orderBy("accuracyPercentage", "desc")
        .limit(50)
        .get();

      return snapshot.docs.map((doc) => PredictionStats.fromFirestore(doc));
    } catch (error) {
      console.error("[ERROR] Error getting league prediction leaderboard:", error);
      throw error;
    }
  }

  // Enhanced match result processing with sophisticated scoring
  async processMatchResult(matchId, actualResult, actualHomeScore, actualAwayScore, matchData = {}) {
    try {
      console.log("🔮 Processing match result with enhanced scoring:", { matchId, actualResult, actualHomeScore, actualAwayScore });

      // Get match data including matchStats
      const appConfig = require("../config/app_config");
      const seasonId = appConfig.getCurrentSeasonString().replace(/\//g, "_");
      const numericId = matchId.replace("match_", "");
      const matchDoc = await this.db
        .collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .doc(numericId)
        .get();
      const matchDataWithStats = matchDoc.exists ? matchDoc.data() : {};

      // Priority: use document data if scores exist, otherwise fallback to arguments
      // Unified: Prioritize homeTeamScore/awayTeamScore as the single source of truth
      const homeScore = matchDataWithStats.homeTeamScore !== undefined ? matchDataWithStats.homeTeamScore : 
                        (matchDataWithStats.homeScore !== undefined ? matchDataWithStats.homeScore : actualHomeScore);
      const awayScore = matchDataWithStats.awayTeamScore !== undefined ? matchDataWithStats.awayTeamScore : 
                        (matchDataWithStats.awayScore !== undefined ? matchDataWithStats.awayScore : actualAwayScore);
      let finalResult = matchDataWithStats.actualResult || actualResult;

      // Normalization: Deriving result from confirmed scores
      if (homeScore > awayScore) finalResult = "HOME_WIN";
      else if (awayScore > homeScore) finalResult = "AWAY_WIN";
      else finalResult = "DRAW";

      // Get all predictions for this match
      // Support both raw numeric IDs, "match_" prefixed IDs, and both String/Number types
      const possibleIds = [matchId.toString()];

      // Add numeric version if applicable (Firestore is type-sensitive)
      const matchNumericId = parseInt(matchId.toString().replace("match_", ""));
      if (!isNaN(matchNumericId)) {
        possibleIds.push(matchNumericId);
      }

      // Add prefixed version
      if (!matchId.toString().startsWith("match_")) {
        possibleIds.push(`match_${matchId}`);
      } else {
        const rawId = matchId.toString().replace("match_", "");
        if (rawId && !possibleIds.includes(rawId)) {
          possibleIds.push(rawId);
        }
      }

      console.log(`[INFO] Querying predictions for matchId in: [${possibleIds.join(", ")}]`);

      const snapshot = await this.db
        .collection("weeklyMatchPredictions")
        .where("matchId", "in", possibleIds)
        .get();

      const predictions = snapshot.docs.map((doc) => WeeklyMatchPrediction.fromFirestore(doc));

      if (predictions.length === 0) {
        console.log(`[INFO] No predictions found for match ${matchId} (Tried: ${possibleIds.join(", ")})`);
        return { processed: 0, totalPoints: 0, accuracy: 0 };
      }

      let totalPointsAwarded = 0;
      let correctPredictions = 0;

      // Update each prediction with enhanced scoring
      const updatePromises = predictions.map(async (prediction) => {
        try {
         
          // Idempotency: Skip already processed predictions
          if (prediction.processedAt) {
            console.log(`[INFO] Prediction ${prediction.id} already processed. Skipping.`);
            return;
          }

          const scoringResult = await this.calculateEnhancedPoints(prediction, {
            actualResult: finalResult,
            actualHomeScore: homeScore,
            actualAwayScore: awayScore,
            matchStats: matchDataWithStats.matchStats || {},
            ...matchData,
          });

          // Update prediction with detailed scoring breakdown
          await this.updateWeeklyMatchPrediction(prediction.id, {
            isCorrect: scoringResult.isCorrect,
            pointsAwarded: scoringResult.totalPoints,
            actualResult: finalResult,
            actualHomeScore: homeScore,
            actualAwayScore: awayScore,
            matchStats: matchDataWithStats.matchStats || {}, // Store match stats for More Options
            scoringBreakdown: scoringResult.breakdown,
            calculationDetails: scoringResult.details,
            processedAt: FieldValue.serverTimestamp(),
          });

          // Update user stats with gameweek tracking
          await this.updatePredictionStats(
            prediction.userId,
            prediction.leagueId,
            scoringResult.isCorrect,
            scoringResult.totalPoints,
            false, // isSeasonPrediction = false
            matchData.gameweek || null, // Pass gameweek for proper tracking
            matchData.season || appConfig.getCurrentSeasonString(), // Pass season
          );

          totalPointsAwarded += scoringResult.totalPoints;
          if (scoringResult.isCorrect) correctPredictions++;
        } catch (error) {
          console.error(`[ERROR] Failed to process prediction ${prediction.id}:`, error);
        }
      });

      await Promise.all(updatePromises);

      const accuracy = predictions.length > 0 ? (correctPredictions / predictions.length) * 100 : 0;
      console.log(`[SUCCESS] Processed ${predictions.length} predictions for match ${matchId}. Accuracy: ${accuracy.toFixed(2)}%`);

      return {
        processed: predictions.length,
        correct: correctPredictions,
        accuracy: Math.round(accuracy * 100) / 100,
        totalPoints: totalPointsAwarded,
      };
    } catch (error) {
      console.error("[ERROR] Error processing match result:", error);
      throw error;
    }
  }

  // Process season end and update season winner predictions
  async processSeasonEnd(leagueId, actualWinnerTeamId) {
    try {
      console.log("🔮 Processing season end:", { leagueId, actualWinnerTeamId });

      // Get all season winner predictions for this league
      const predictions = await this.getSeasonWinnerPredictionsByLeague(leagueId);

      // Update each prediction
      const updatePromises = predictions.map(async (prediction) => {
        const isCorrect = prediction.predictedTeamId === actualWinnerTeamId;
        const pointsEarned = isCorrect ? 50 : 0; // 50 points for correct season winner prediction

        // Update prediction
        await this.updateSeasonWinnerPrediction(prediction.id, {
          isCorrect,
          pointsAwarded: pointsEarned,
        });

        // Update user stats
        await this.updatePredictionStats(
          prediction.userId,
          prediction.leagueId,
          isCorrect,
          pointsEarned,
          true, // isSeasonPrediction = true
        );
      });

      await Promise.all(updatePromises);
      console.log(`[SUCCESS] Processed ${predictions.length} season winner predictions for league ${leagueId}`);
    } catch (error) {
      console.error("[ERROR] Error processing season end:", error);
      throw error;
    }
  }

  // Enhanced points calculation with FPL-inspired scoring
  async calculateEnhancedPoints(prediction, matchData) {
    try {
      const {
        actualResult,
        actualHomeScore,
        actualAwayScore,
        playerStats = [],
        events = [],
        matchStats = {},
      } = matchData;

      let basePoints = 0;
      const bonusPoints = 0;
      let multiplier = 1.0;
      let breakdown = {};
      const details = {
        predictionType: prediction.predictionType || "MATCH_RESULT",
        confidence: prediction.confidence || 5,
      };

      // Normalize actualResult and ensure scores are numbers
      let normalizedActualResult = actualResult;

      // 1. Try to derive result from scores first (Source of Truth)
      if (actualHomeScore !== undefined && actualHomeScore !== null &&
        actualAwayScore !== undefined && actualAwayScore !== null) {
        const h = Number(actualHomeScore);
        const a = Number(actualAwayScore);
        if (h > a) normalizedActualResult = "HOME_WIN";
        else if (a > h) normalizedActualResult = "AWAY_WIN";
        else normalizedActualResult = "DRAW";
      }
      // 2. Fallback to string normalization if scores missing
      else if (actualResult) {
        const upper = actualResult.toUpperCase();
        if (upper === "HOME" || upper.includes("HOME")) normalizedActualResult = "HOME_WIN";
        else if (upper === "AWAY" || upper.includes("AWAY")) normalizedActualResult = "AWAY_WIN";
        else if (upper === "DRAW" || upper.includes("DRAW")) normalizedActualResult = "DRAW";
      }

      // Calculate base points for match result prediction (always calculate this)
      const resultCorrect = prediction.predictedResult === normalizedActualResult;
      const scoreCorrect = (prediction.predictedHomeScore !== null && prediction.predictedHomeScore !== undefined) &&
        (prediction.predictedAwayScore !== null && prediction.predictedAwayScore !== undefined) &&
        Number(prediction.predictedHomeScore) === Number(actualHomeScore) &&
        Number(prediction.predictedAwayScore) === Number(actualAwayScore);

      if (scoreCorrect) {
        basePoints = 5; // Exact score prediction
        breakdown.exactScore = 5;
        details.pointsType = "EXACT_SCORE";
      } else if (resultCorrect) {
        basePoints = 3; // Correct result but wrong score
        breakdown.correctResult = 3;
        details.pointsType = "CORRECT_RESULT";
      } else {
        basePoints = 0; // Incorrect prediction
        breakdown.incorrect = 0;
        details.pointsType = "INCORRECT";
      }

      // Calculate More Options points (if any More Options were predicted)
      if (prediction.moreOptions && Object.keys(prediction.moreOptions).some((key) =>
        prediction.moreOptions[key] !== null && prediction.moreOptions[key] !== undefined && prediction.moreOptions[key] !== "")) {
        const advancedResult = prediction.calculateAdvancedPoints({
          actualHomeScore,
          actualAwayScore,
          matchStats,
        });

        // Add More Options points to base points
        basePoints += advancedResult.totalPoints;
        breakdown = { ...breakdown, ...advancedResult.breakdown };

        if (details.pointsType === "EXACT_SCORE") {
          details.pointsType = "EXACT_SCORE_WITH_MORE_OPTIONS";
        } else if (details.pointsType === "CORRECT_RESULT") {
          details.pointsType = "CORRECT_RESULT_WITH_MORE_OPTIONS";
        } else {
          details.pointsType = "MORE_OPTIONS_ONLY";
        }
      }

      // Apply confidence multiplier (if confidence >= 8)
      if (prediction.confidence >= 8 && basePoints > 0) {
        multiplier *= 1.5;
        breakdown.confidenceBonus = 1.5;
        details.modifiers = { ...details.modifiers, highConfidence: true };
      }

      // Apply early prediction bonus (if prediction made 24+ hours before match)
      if (prediction.createdAt && this.isEarlyPrediction(prediction.createdAt)) {
        multiplier *= 1.1;
        breakdown.earlyPredictionBonus = 1.1;
        details.modifiers = { ...details.modifiers, earlyPrediction: true };
      }

      // Apply streak bonus (if user has 3+ correct predictions in a row)
      const streakBonus = await this.calculateStreakBonus(prediction.userId, prediction.leagueId);
      if (streakBonus > 1.0) {
        multiplier *= streakBonus;
        breakdown.streakBonus = streakBonus;
        details.modifiers = { ...details.modifiers, streakBonus: true };
      }

      // Apply perfect week bonus (if user has 100% accuracy in current gameweek)
      const perfectWeekBonus = await this.calculatePerfectWeekBonus(prediction.userId, prediction.leagueId);
      if (perfectWeekBonus > 1.0) {
        multiplier *= perfectWeekBonus;
        breakdown.perfectWeekBonus = perfectWeekBonus;
        details.modifiers = { ...details.modifiers, perfectWeek: true };
      }

      const totalPoints = Math.round(basePoints * multiplier + bonusPoints);

      return {
        isCorrect: basePoints > 0,
        basePoints,
        bonusPoints,
        multiplier: Math.round(multiplier * 100) / 100,
        totalPoints,
        breakdown,
        details,
      };
    } catch (error) {
      console.error("[ERROR] Error calculating enhanced points:", error);
      // Fallback to basic calculation
      return {
        isCorrect: prediction.calculateCorrectness(),
        basePoints: prediction.calculatePoints(),
        bonusPoints: 0,
        multiplier: 1.0,
        totalPoints: prediction.calculatePoints(),
        breakdown: { basic: prediction.calculatePoints() },
        details: { predictionType: "BASIC", error: error.message },
      };
    }
  }

  // Check if prediction was made early (24+ hours before match)
  isEarlyPrediction(predictionTime) {
    if (!predictionTime) return false;

    const predictionDate = predictionTime.toDate ? predictionTime.toDate() : new Date(predictionTime);
    const hoursUntilMatch = (new Date() - predictionDate) / (1000 * 60 * 60);
    return hoursUntilMatch >= 24;
  }

  // Calculate streak bonus for user
  async calculateStreakBonus(userId, leagueId) {
    try {
      const stats = await this.getPredictionStats(userId, leagueId);
      if (stats && stats.currentStreak >= 3) {
        return 1.2; // 20% bonus for 3+ correct predictions in a row
      }
      return 1.0;
    } catch (error) {
      console.error("[ERROR] Error calculating streak bonus:", error);
      return 1.0;
    }
  }

  // Calculate perfect week bonus for user
  async calculatePerfectWeekBonus(userId, leagueId) {
    try {
      // This would need to be implemented based on current gameweek
      // For now, return 1.0 (no bonus)
      return 1.0;
    } catch (error) {
      console.error("[ERROR] Error calculating perfect week bonus:", error);
      return 1.0;
    }
  }

  // Process player statistics for player-specific predictions
  async processPlayerStatistics(playerId, matchId, stats) {
    try {
      console.log(`[PROCESSING] Processing player statistics for player ${playerId} in match ${matchId}`);

      // Support both raw numeric IDs, "match_" prefixed IDs, and both String/Number types
      const possibleIds = [matchId.toString()];
      const matchNumericId = parseInt(matchId.toString().replace("match_", ""));
      if (!isNaN(matchNumericId)) {
        possibleIds.push(matchNumericId);
      }
      if (!matchId.toString().startsWith("match_")) {
        possibleIds.push(`match_${matchId}`);
      } else {
        const rawId = matchId.toString().replace("match_", "");
        if (rawId && !possibleIds.includes(rawId)) {
          possibleIds.push(rawId);
        }
      }

      console.log(`[PROCESSING] Querying player predictions for matchId in: [${possibleIds.join(", ")}]`);

      // Get all player performance predictions for this player and match
      const snapshot = await this.db
        .collection("weeklyMatchPredictions")
        .where("matchId", "in", possibleIds)
        .where("playerId", "==", playerId)
        .where("predictionType", "==", "PLAYER_PERFORMANCE")
        .get();

      if (snapshot.empty) {
        console.log(`[INFO] No player performance predictions found for player ${playerId}`);
        return { processed: 0 };
      }

      const predictions = snapshot.docs.map((doc) =>
        WeeklyMatchPrediction.fromFirestore(doc),
      );

      const processingResults = [];
      let totalPointsAwarded = 0;

      for (const prediction of predictions) {
        try {
          const playerResult = this.validatePlayerPerformance(prediction, stats);

          // Apply modifiers
          const modifiers = await this.calculateModifiers(prediction, playerResult.isCorrect);
          const finalCalculation = this.applyScoringModifiers(
            playerResult.points,
            modifiers,
          );

          const pointsAwarded = finalCalculation.totalPoints;

          // Update prediction
          await this.updateWeeklyMatchPrediction(prediction.id, {
            isCorrect: playerResult.isCorrect,
            pointsAwarded,
            calculationDetails: {
              ...playerResult.validationDetails,
              modifiers: finalCalculation.appliedModifiers,
            },
            processedAt: FieldValue.serverTimestamp(),
          });

          // Update user stats
          await this.updatePredictionStats(
            prediction.userId,
            prediction.leagueId,
            playerResult.isCorrect,
            pointsAwarded,
            false,
          );

          processingResults.push({
            predictionId: prediction.id,
            userId: prediction.userId,
            isCorrect: playerResult.isCorrect,
            pointsAwarded,
            success: true,
          });

          totalPointsAwarded += pointsAwarded;
        } catch (error) {
          console.error(`[ERROR] Failed to process player prediction ${prediction.id}:`, error);
          processingResults.push({
            predictionId: prediction.id,
            userId: prediction.userId,
            success: false,
            error: error.message,
          });
        }
      }

      console.log(`[SUCCESS] Processed ${predictions.length} player predictions`);

      return {
        processed: predictions.length,
        totalPoints: totalPointsAwarded,
        results: processingResults,
      };
    } catch (error) {
      console.error("[ERROR] Error processing player statistics:", error);
      throw error;
    }
  }

  // Validate player performance prediction
  validatePlayerPerformance(prediction, playerStats) {
    const { playerPredictionType, playerId } = prediction;
    const { position } = playerStats;

    let isCorrect = false;
    let points = 0;
    const validationDetails = {
      predictionType: "PLAYER_PERFORMANCE",
      playerPredictionType,
      playerId,
      position,
    };

    // Calculate points based on prediction type
    switch (playerPredictionType) {
      case "GOAL_SCORER":
        isCorrect = playerStats.goals > 0;
        if (isCorrect) {
          // Position-based scoring for goals
          const goalPoints = this.getGoalScorerPoints(position);
          points = goalPoints * playerStats.goals;
          validationDetails.goalsScored = playerStats.goals;
          validationDetails.pointsPerGoal = goalPoints;
        }
        break;

      case "ASSIST_PROVIDER":
        isCorrect = playerStats.assists > 0;
        if (isCorrect) {
          points = 3 * playerStats.assists;
          validationDetails.assistsProvided = playerStats.assists;
        }
        break;

      case "CLEAN_SHEET":
        isCorrect = playerStats.cleanSheet && playerStats.minutes >= 60;
        if (isCorrect) {
          points = this.getCleanSheetPoints(position);
          validationDetails.minutesPlayed = playerStats.minutes;
        }
        break;

      case "FIRST_GOAL_SCORER":
        isCorrect = playerStats.firstGoalScorer || false;
        if (isCorrect) {
          points = 8;
          validationDetails.firstGoalScorer = true;
        }
        break;

      default:
        validationDetails.error = "Unknown prediction type";
    }

    return {
      isCorrect,
      points,
      validationDetails,
    };
  }

  // Get goal scorer points based on position
  getGoalScorerPoints(position) {
    const goalPoints = {
      "GK": 6,
      "DEF": 6,
      "MID": 5,
      "FWD": 4,
    };
    return goalPoints[position] || 4;
  }

  // Get clean sheet points based on position
  getCleanSheetPoints(position) {
    const cleanSheetPoints = {
      "GK": 4,
      "DEF": 4,
      "MID": 1,
      "FWD": 0,
    };
    return cleanSheetPoints[position] || 0;
  }

  // Calculate modifiers for prediction scoring
  async calculateModifiers(prediction, isCorrect) {
    const modifiers = {};

    // Check for streak bonus
    if (isCorrect) {
      const userStats = await this.getPredictionStats(prediction.userId, prediction.leagueId);
      if (userStats && userStats.currentStreak >= 3) {
        modifiers.streakBonus = true;
      }
    }

    return modifiers;
  }

  // Apply scoring modifiers to base points
  applyScoringModifiers(basePoints, modifiers) {
    let multiplier = 1.0;
    const bonusPoints = 0;
    const appliedModifiers = {};

    // Apply each modifier
    Object.entries(modifiers).forEach(([modifierType, value]) => {
      if (modifierType === "streakBonus") {
        multiplier *= 1.2;
        appliedModifiers[modifierType] = value;
      }
    });

    const totalPoints = Math.round(basePoints * multiplier + bonusPoints);

    return {
      basePoints,
      bonusPoints,
      multiplier: Math.round(multiplier * 100) / 100,
      totalPoints,
      appliedModifiers,
    };
  }

  // Generate prediction analytics for user
  async generatePredictionAnalytics(userId, leagueId) {
    try {
      console.log(`[ANALYTICS] Generating prediction analytics for user ${userId}`);

      // Get user's prediction history
      const predictionsSnapshot = await this.db
        .collection("weeklyMatchPredictions")
        .where("userId", "==", userId)
        .where("leagueId", "==", leagueId)
        .orderBy("createdAt", "desc")
        .get();

      const predictions = predictionsSnapshot.docs.map((doc) =>
        WeeklyMatchPrediction.fromFirestore(doc),
      );

      // Calculate analytics
      const analytics = {
        totalPredictions: predictions.length,
        correctPredictions: predictions.filter((p) => p.isCorrect).length,
        totalPointsEarned: predictions.reduce((sum, p) => sum + (p.pointsAwarded || 0), 0),
        accuracyPercentage: 0,
        averagePoints: 0,
        predictionTypes: {},
        recentPerformance: [],
      };

      if (analytics.totalPredictions > 0) {
        analytics.accuracyPercentage = (analytics.correctPredictions / analytics.totalPredictions) * 100;
        analytics.averagePoints = analytics.totalPointsEarned / analytics.totalPredictions;
      }

      // Recent performance (last 10 predictions)
      analytics.recentPerformance = predictions.slice(0, 10).map((p) => ({
        matchId: p.matchId,
        isCorrect: p.isCorrect,
        pointsAwarded: p.pointsAwarded || 0,
        predictionType: p.predictionType || "MATCH_RESULT",
        createdAt: p.createdAt,
      }));

      console.log(`[SUCCESS] Generated analytics for user ${userId}`);

      return analytics;
    } catch (error) {
      console.error("[ERROR] Error generating prediction analytics:", error);
      throw error;
    }
  }

  // Advanced prediction methods
  async createAdvancedPrediction(predictionData, userId) {
    try {
      console.log("[PREDICTION] Creating advanced prediction (Transactional):", { predictionData, userId });

      const prediction = new WeeklyMatchPrediction({
        ...predictionData,
        predictionType: "ADVANCED_PREDICTION",
        userId,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });

      // Validate prediction
      const errors = prediction.validate();
      if (errors.length > 0) {
        throw new Error(`Validation failed: ${errors.join(", ")}`);
      }

      // Validate advanced predictions
      const advancedErrors = this.validateAdvancedPredictions(prediction);
      if (advancedErrors.length > 0) {
        throw new Error(`Advanced prediction validation failed: ${advancedErrors.join(", ")}`);
      }

      let createdPrediction;

      // Use Transaction to prevent race conditions
      await this.db.runTransaction(async (transaction) => {
        // 1. Fetch individual match document for authoritative status (granular control)
        const numericId = predictionData.matchId.replace("match_", "");
        const appConfig = require("../config/app_config");
        const seasonId = appConfig.getCurrentSeasonString().replace(/\//g, "_");
        const matchRef = this.db.collection("fixtures").doc(seasonId).collection("matches").doc(numericId);
        const matchSnapshot = await transaction.get(matchRef);

        if (!matchSnapshot.exists) {
          throw new Error("Match information not found.");
        }

        const matchData = matchSnapshot.data();

        // 2. Evaluate Authority Status using fetched match data
        const statusEval = await this.evaluatePredictionStatus(matchData);
        if (!statusEval.isOpen) {
          throw new Error(statusEval.message || "Predictions for this match are currently closed.");
        }

        if (matchData.isHidden === true) {
          throw new Error("This match is currently unavailable for predictions.");
        }


        if (!prediction.canPredict(matchData.kickoff)) {
          throw new Error("Cannot make prediction after match has started or within 5 minutes of kickoff");
        }

        // 3. Check for duplicate within transaction
        const existingRef = this.db.collection("weeklyMatchPredictions")
          .where("userId", "==", userId)
          .where("matchId", "==", predictionData.matchId)
          .limit(1);

        const existingSnapshot = await transaction.get(existingRef);
        if (!existingSnapshot.empty) {
          throw new Error("User already has a prediction for this match");
        }

        // 4. Perform Write
        const newDocRef = this.db.collection("weeklyMatchPredictions").doc();
        transaction.set(newDocRef, prediction.toFirestore());

        // Prepare return value with resolved timestamps for the frontend
        createdPrediction = {
          id: newDocRef.id,
          ...prediction.toFirestore(),
          createdAt: new Date().toISOString(),
          updatedAt: new Date().toISOString()
        };
      });

      console.log("[SUCCESS] Advanced prediction created successfully (Transactional):", createdPrediction.id);
      return createdPrediction;
    } catch (error) {
      console.error("[ERROR] Error creating advanced prediction:", error);
      throw error;
    }
  }

  // Get prediction options/odds for a match
  async getPredictionOptions(matchId) {
    try {
      console.log(`[PREDICTION] Getting prediction options for match ${matchId}`);

      // Generate realistic odds for different prediction types
      const options = {
        totalGoals: [
          { option: "Over 1.5", odds: 1.25, points: 2 },
          { option: "Over 2.5", odds: 1.85, points: 3 },
          { option: "Over 3.5", odds: 3.20, points: 4 },
          { option: "Under 2.5", odds: 1.95, points: 3 },
          { option: "Under 3.5", odds: 1.35, points: 2 },
        ],
        bothTeamsToScore: [
          { option: "Yes", odds: 1.75, points: 4 },
          { option: "No", odds: 2.05, points: 4 },
        ],
        corners: [
          { option: "Over 8.5", odds: 1.45, points: 2 },
          { option: "Over 10.5", odds: 2.10, points: 3 },
          { option: "Over 12.5", odds: 3.50, points: 4 },
          { option: "Under 8.5", odds: 2.75, points: 3 },
          { option: "Under 10.5", odds: 1.65, points: 2 },
        ],
        firstHalfGoals: [
          { option: "Over 1.5", odds: 2.20, points: 3 },
          { option: "Under 1.5", odds: 1.65, points: 2 },
        ],
        cards: [
          { option: "Over 3.5", odds: 1.80, points: 3 },
          { option: "Under 3.5", odds: 1.95, points: 3 },
        ],
      };

      console.log(`[SUCCESS] Generated prediction options for match ${matchId}`);
      return options;
    } catch (error) {
      console.error("[ERROR] Error getting prediction options:", error);
      throw error;
    }
  }

  // Validate advanced predictions
  validateAdvancedPredictions(prediction) {
    const errors = [];
    const { moreOptions } = prediction;

    if (!moreOptions) {
      errors.push("More options are required");
      return errors;
    }

    // Validate total goals prediction
    if (moreOptions.totalGoals) {
      const validOptions = ["Over 1.5", "Over 2.5", "Over 3.5", "Under 2.5", "Under 3.5"];
      if (!validOptions.includes(moreOptions.totalGoals)) {
        errors.push("Invalid total goals prediction option");
      }
    }

    // Validate both teams to score prediction
    if (moreOptions.bothTeamsToScore !== null && moreOptions.bothTeamsToScore !== undefined) {
      const validValues = ["Yes", "No", true, false];
      if (!validValues.includes(moreOptions.bothTeamsToScore)) {
        errors.push("Both teams to score prediction must be Yes/No or true/false");
      }
    }

    // Validate corners prediction
    if (moreOptions.corners) {
      const validOptions = ["Over 8.5", "Over 10.5", "Over 12.5", "Under 8.5", "Under 10.5"];
      if (!validOptions.includes(moreOptions.corners)) {
        errors.push("Invalid corners prediction option");
      }
    }

    return errors;
  }
}

module.exports = PredictionService;
