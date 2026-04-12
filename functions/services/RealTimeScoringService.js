const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const appConfig = require("../config/app_config");

class RealTimeScoringService {
  constructor() {
    this.db = admin.firestore();
    this.scoringEngine = null; // Lazy load to avoid circular dependencies
    this.teamScoreService = null; // Lazy load to avoid circular dependencies
    this.weeklyPointsService = null; // Lazy load to avoid circular dependencies
    this.processingQueue = new Map(); // Enhanced queue with retry tracking
    this.batchSize = 100; // Increased batch size for better performance
    this.parallelLimit = 20; // Max concurrent operations
    this.retryConfig = {
      maxRetries: 3,
      backoffMultiplier: 2,
      initialDelay: 1000,
      maxDelay: 30000,
    };
  }

  /**
   * Get scoring engine instance (lazy loading)
   */
  getScoringEngine() {
    if (!this.scoringEngine) {
      const ScoringEngineService = require("./ScoringEngineService");
      this.scoringEngine = new ScoringEngineService();
    }
    return this.scoringEngine;
  }

  /**
   * Enhanced retry mechanism with exponential backoff
   */
  async retryOperation(operation, context, retryCount = 0) {
    try {
      return await operation();
    } catch (error) {
      if (retryCount >= this.retryConfig.maxRetries) {
        console.error(`[ERROR] Max retries exceeded for ${context}:`, error);
        await this.logProcessingEvent("max_retries_exceeded", {
          context,
          error: error.message,
          retryCount,
        });
        throw error;
      }

      const delay = Math.min(
        this.retryConfig.initialDelay * Math.pow(this.retryConfig.backoffMultiplier, retryCount),
        this.retryConfig.maxDelay,
      );

      console.log(`[RETRY] Retrying ${context} in ${delay}ms (attempt ${retryCount + 1}/${this.retryConfig.maxRetries})`);

      await new Promise((resolve) => setTimeout(resolve, delay));
      return this.retryOperation(operation, context, retryCount + 1);
    }
  }

  /**
   * Process operations in parallel with concurrency limit
   */
  async processInParallel(operations, limit = this.parallelLimit) {
    const results = [];
    const executing = [];

    for (const operation of operations) {
      const promise = operation().then((result) => {
        executing.splice(executing.indexOf(promise), 1);
        return result;
      });

      executing.push(promise);
      results.push(promise);

      if (executing.length >= limit) {
        await Promise.race(executing);
      }
    }

    return Promise.allSettled(results);
  }

  /**
   * Process operations in batches for better performance
   */
  async processInBatches(operations, batchSize = this.batchSize) {
    const results = [];

    for (let i = 0; i < operations.length; i += batchSize) {
      const batch = operations.slice(i, i + batchSize);
      const batchResults = await this.processInParallel(batch);
      results.push(...batchResults);

      // Small delay between batches to prevent overwhelming the system
      if (i + batchSize < operations.length) {
        await new Promise((resolve) => setTimeout(resolve, 50));
      }
    }

    return results;
  }

  /**
   * Get Premier League service instance (lazy loading)
   */
  getPremierLeagueService() {
    if (!this.premierLeagueService) {
      const PremierLeagueService = require("./PremierLeagueService");
      this.premierLeagueService = new PremierLeagueService();
    }
    return this.premierLeagueService;
  }

  /**
   * Update user team points for a specific gameweek
   * This method recalculates team points for all users in a gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   */
  async updateUserTeamPoints(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[UPDATE] Updating user team points for Gameweek ${gameweek}`);

      // Use WeeklyPointsService to recalculate team performance for all users
      // This ensures team points are calculated correctly based on current player points
      const WeeklyPointsService = require("./WeeklyPointsService");
      const weeklyPointsService = new WeeklyPointsService();

      // Get all user teams for this gameweek
      const userTeams = await weeklyPointsService.getAllUserTeamsForGameweek(gameweek, season);

      let successCount = 0;
      let errorCount = 0;

      // Process each user team to recalculate their team performance
      for (const userTeam of userTeams) {
        try {
          const userPerformance = await weeklyPointsService.calculateUserTeamPerformance(
            userTeam.userId,
            gameweek,
            season,
          );

          if (userPerformance.success) {
            // Save weekly performance
            await weeklyPointsService.saveWeeklyPerformance(userPerformance.data);

            // Update UserPoints collection
            const UserPointsService = require("./UserPointsService");
            const userPointsService = new UserPointsService();
            await userPointsService.updateUserPoints(userTeam.userId, "teamPerformance", userPerformance.data.totalPoints, {
              gameweek: gameweek,
              season: season,
              source: "realtime_team_points_update",
              teamName: userTeam.teamName || "My Team",
            });

            successCount++;
          } else {
            errorCount++;
          }
        } catch (error) {
          console.error(`[ERROR] Error updating team points for user ${userTeam.userId}:`, error.message);
          errorCount++;
        }
      }

      console.log(`[SUCCESS] User team points updated: ${successCount} successful, ${errorCount} errors`);
      return {
        success: true,
        successCount,
        errorCount,
        totalUsers: userTeams.length,
      };
    } catch (error) {
      console.error("[ERROR] Error updating user team points:", error);
      throw error;
    }
  }

  /**
   * Get team score service instance (lazy loading)
   */
  getTeamScoreService() {
    if (!this.teamScoreService) {
      const TeamScoreService = require("./TeamScoreService");
      this.teamScoreService = new TeamScoreService();
    }
    return this.teamScoreService;
  }

  /**
   * Get weekly points service instance (lazy loading)
   */
  getWeeklyPointsService() {
    if (!this.weeklyPointsService) {
      const WeeklyPointsService = require("./WeeklyPointsService");
      this.weeklyPointsService = new WeeklyPointsService();
    }
    return this.weeklyPointsService;
  }

  /**
   * Process all players for a gameweek using 5-step process (like WeeklyPointsService)
   */
  async processAllPlayersForGameweek(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[STARTUP] Starting 5-step process for Gameweek ${gameweek}`);

      // Step 1: Fetch all players (using PremierLeagueService for real player list)
      const premierLeagueService = this.getPremierLeagueService();
      const allPlayers = await premierLeagueService.getAllPlayers();

      console.log(`[SUCCESS] Step 1: Found ${allPlayers.length} players to process for simulation`);

      let successCount = 0;
      let errorCount = 0;

      // Steps 2-5: Process each player (reuse existing methods)
      for (const player of allPlayers) {
        try {
          // Create mock player stats for this gameweek
          const mockPlayerStats = {
            playerId: player.id,
            matchId: `mock_${gameweek}_${player.id}`,
            gameweek: gameweek,
            position: player.position,
            playerName: player.name,
            // Generate realistic gameweek stats
            minutes: Math.floor(Math.random() * 90) + 1,
            goals: Math.random() < 0.3 ? Math.floor(Math.random() * 3) : 0,
            assists: Math.random() < 0.4 ? Math.floor(Math.random() * 2) : 0,
            shotsOnTarget: Math.floor(Math.random() * 5),
            keyPasses: Math.floor(Math.random() * 8),
            cleanSheet: Math.random() < 0.2,
            tackles: Math.floor(Math.random() * 10),
            blocks: Math.floor(Math.random() * 5),
            interceptions: Math.floor(Math.random() * 8),
            clearances: Math.floor(Math.random() * 12),
            saves: Math.floor(Math.random() * 8),
            penaltySaves: Math.random() < 0.05 ? 1 : 0,
            goalsAgainst: Math.floor(Math.random() * 4),
            yellowCards: Math.random() < 0.15 ? 1 : 0,
            redCards: Math.random() < 0.02 ? 1 : 0,
          };

          // Process using existing real-time method
          await this.processPlayerStatsRealtime(mockPlayerStats);
          successCount++;

          console.log(`[SUCCESS] Processed player ${player.name} (${player.id}): ${mockPlayerStats.goals}G ${mockPlayerStats.assists}A`);
        } catch (error) {
          console.error(`[ERROR] Error processing player ${player.name}:`, error);
          errorCount++;
        }
      }

      console.log(`[COMPLETED] 5-step process completed for Gameweek ${gameweek}: ${successCount} successful, ${errorCount} errors`);

      // Log success
      await this.logProcessingEvent("gameweek_5step_process_completed", {
        gameweek,
        season,
        totalPlayers: allPlayers.length,
        successCount,
        errorCount,
        status: "success",
      });

      return {
        success: true,
        data: {
          gameweek,
          season,
          totalPlayers: allPlayers.length,
          successCount,
          errorCount,
        },
      };
    } catch (error) {
      console.error("[ERROR] Error in 5-step process:", error);

      // Log error
      await this.logProcessingEvent("gameweek_5step_process_error", {
        gameweek,
        season,
        error: error.message,
        status: "error",
      });

      throw error;
    }
  }

  /**
   * Process player statistics change in real-time
   */
  async processPlayerStatsRealtime(playerStats) {
    const { playerId, matchId } = playerStats;
    const processingKey = `player_${playerId}_${matchId}`;

    // Prevent duplicate processing
    if (this.processingQueue.has(processingKey)) {
      console.log(`[SKIP] Skipping duplicate processing for ${processingKey}`);
      return;
    }

    this.processingQueue.set(processingKey, true);

    try {
      console.log(`[REFRESHING] Processing player stats real-time: ${playerId} in match ${matchId}`);

      // Step 1: Get player position from Firestore
      const playerDoc = await this.db.collection("players").doc(String(playerId)).get();
      const playerData = playerDoc.exists ? playerDoc.data() : {};
      const playerPosition = playerData.position || "MID"; // Default to MID if not found

      console.log(`[INFO] Player ${playerId} position: ${playerPosition}`);

      // Step 2: Calculate points using existing scoring engine
      const scoringEngine = this.getScoringEngine();
      const pointsResult = await scoringEngine.computePlayerMatchPoints(
        playerId,
        matchId,
        playerPosition,
        appConfig.getCurrentSeasonString(),
      );

      if (pointsResult.success) {
        // Step 3: Store weekly player points
        await this.storeWeeklyPlayerPoints(playerId, playerStats.gameweek || 1, pointsResult.data, playerStats);

        // Step 4: Update player's total season points
        await this.updatePlayerSeasonTotals(playerId, pointsResult.data);

        // Step 5: Trigger team score updates for all users with this player
        await this.triggerTeamScoreUpdates(playerId, playerStats.gameweek || 1);

        // Step 6: Update user season totals and UserPoints for all users with this player
        const usersWithPlayer = await this.getUsersWithPlayer(playerId);
        for (const userId of usersWithPlayer) {
          try {
            await this.updateUserSeasonTotals(userId, appConfig.getCurrentSeasonString());

            // : Trigger UserPoints recalculation for all users with this player
            const UserPointsService = require("./UserPointsService");
            const userPointsService = new UserPointsService();
            await userPointsService.recalculateUserPoints(userId, appConfig.getCurrentSeasonString());
            console.log(`[UNIFIED] Recalculated UserPoints for user ${userId} due to player ${playerId} stats change`);
          } catch (error) {
            console.log(`[WARNING] Could not update season totals for user ${userId}: ${error.message}`);
          }
        }

        // Step 7: Update standings if this is a completed gameweek
        await this.updateStandingsIfNeeded(playerStats.gameweek || 1);

        // Step 8: Update user team points
        await this.updateUserTeamPoints(playerStats.gameweek || 1);

        console.log(`[SUCCESS] Real-time player stats processed: ${playerId} - ${pointsResult.data.pointsTotal} points`);

        // Log success
        await this.logProcessingEvent("player_stats_processed", {
          playerId,
          matchId,
          gameweek: playerStats.gameweek || 1,
          pointsTotal: pointsResult.data.pointsTotal,
          status: "success",
        });
      } else {
        console.error(`[ERROR] Failed to calculate points for player ${playerId}:`, pointsResult.error);

        // Log error
        await this.logProcessingEvent("player_stats_error", {
          playerId,
          matchId,
          gameweek: playerStats.gameweek || 1,
          error: pointsResult.error,
          status: "error",
        });
      }
    } catch (error) {
      console.error(`[ERROR] Error processing player stats real-time for ${playerId}:`, error);

      // Log error
      await this.logProcessingEvent("player_stats_error", {
        playerId,
        matchId,
        gameweek: playerStats.gameweek || 1,
        error: error.message,
        status: "error",
      });
    } finally {
      this.processingQueue.delete(processingKey);
    }
  }

  /**
   * Process match completion
   */
  async processMatchCompletion(matchData) {
    const { matchId, gameweek, season } = matchData;
    const processingKey = `match_${matchId}`;

    if (this.processingQueue.has(processingKey)) {
      console.log(`[SKIP] Skipping duplicate match processing for ${processingKey}`);
      return;
    }

    this.processingQueue.set(processingKey, true);

    try {
      console.log(`[FINISH] Processing match completion: ${matchId} for gameweek ${gameweek}`);

      // Get all player stats for this match
      const playerStatsSnapshot = await this.db
        .collection("player_match_stats")
        .where("matchId", "==", matchId)
        .get();

      if (playerStatsSnapshot.empty) {
        console.log(`[WARNING] No player stats found for match ${matchId}`);
      } else {
        console.log(`[DATA] Found ${playerStatsSnapshot.size} player stats for match ${matchId}`);

        // Process each player's stats
        const processingPromises = [];
        playerStatsSnapshot.forEach((doc) => {
          const playerStats = doc.data();
          playerStats.gameweek = gameweek; // Ensure gameweek is set
          processingPromises.push(this.processPlayerStatsRealtime(playerStats));
        });

        // Process in batches to avoid overwhelming the system
        await this.processInBatches(processingPromises, this.batchSize);
      }

      // ==================== PREDICTION PROCESSING ====================
      // Process predictions for this match in parallel with player stats
      try {
        console.log(`[PREDICTIONS] Processing predictions for match: ${matchId}`);

        const PredictionService = require("./PredictionService");
        const predictionService = new PredictionService();

        // Extract match result data for prediction processing
        const premierLeagueService = this.getPremierLeagueService();
        const matchRef = await premierLeagueService.getMatchRef(matchId, season);
        const matchDataSnap = await matchRef.get();
        
        if (matchDataSnap.exists) {
          const matchDataFinal = matchDataSnap.data();

          // Process predictions with actual match results
          const predictionResult = await predictionService.processMatchResult(
            matchId,
            matchDataFinal.actualResult || "UNKNOWN",
            matchDataFinal.homeTeamScore !== undefined ? matchDataFinal.homeTeamScore : (matchDataFinal.homeScore || 0),
            matchDataFinal.awayTeamScore !== undefined ? matchDataFinal.awayTeamScore : (matchDataFinal.awayScore || 0),
            {
              gameweek: gameweek,
              homeTeamId: matchDataFinal.homeTeamId,
              awayTeamId: matchDataFinal.awayTeamId,
              homeTeamName: matchDataFinal.homeTeamName,
              awayTeamName: matchDataFinal.awayTeamName,
              kickoff: matchDataFinal.kickoff,
            },
          );

          console.log(`[SUCCESS] Predictions processed: ${predictionResult.processed} predictions, ${predictionResult.accuracy}% accuracy`);

          // Log prediction processing success
          await this.logProcessingEvent("prediction_processing_success", {
            matchId,
            gameweek,
            processedPredictions: predictionResult.processed,
            accuracy: predictionResult.accuracy,
            totalPoints: predictionResult.totalPoints || 0,
          });
        } else {
          console.log(`[WARNING] Match document not found for prediction processing: ${matchId}`);
        }
      } catch (predictionError) {
        console.error(`[ERROR] Error processing predictions for match ${matchId}:`, predictionError);

        // Log prediction processing error (don't fail the entire match processing)
        await this.logProcessingEvent("prediction_processing_error", {
          matchId,
          gameweek,
          error: predictionError.message,
        });
      }
      // ==================== END PREDICTION PROCESSING ====================

      // Update match status to indicate processing is complete
      const premierLeagueServiceFinal = this.getPremierLeagueService();
      const matchDocRef = await premierLeagueServiceFinal.getMatchRef(matchId, season);
      await matchDocRef.update({
        finalizationStatus: "COMPLETED", 
        processingStatus: "completed",   
        processedAt: FieldValue.serverTimestamp(),
      });

      console.log(`[SUCCESS] Match completion processed: ${matchId}`);

      // Log success
      await this.logProcessingEvent("match_completion_processed", {
        matchId,
        gameweek,
        playerCount: playerStatsSnapshot.size,
        status: "success",
      });
    } catch (error) {
      console.error(`[ERROR] Error processing match completion for ${matchId}:`, error);

      // Log error
      await this.logProcessingEvent("match_completion_error", {
        matchId,
        gameweek,
        error: error.message,
        status: "error",
      });
    } finally {
      this.processingQueue.delete(processingKey);
    }
  }

  /**
   * Process user team change
   */
  async processUserTeamChange(teamData) {
    const { userId } = teamData;
    const processingKey = `team_${userId}`;

    if (this.processingQueue.has(processingKey)) {
      console.log(`[SKIP] Skipping duplicate team processing for ${processingKey}`);
      return;
    }

    this.processingQueue.set(processingKey, {
      timestamp: Date.now(),
      retryCount: 0,
    });

    try {
      console.log(`[PROCESSING] Processing user team change: ${userId}`);

      // Get current gameweek and team creation gameweek
      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService();
      const currentGameweek = await gameweekService.getCurrentGameweek();
      const season = appConfig.getCurrentSeasonString();

      // Get the team's creation gameweek - only process from that gameweek onward
      const creationGameweek = teamData.creationGameweek || currentGameweek;
      console.log(`[INFO] Team creation gameweek: ${creationGameweek}, current gameweek: ${currentGameweek}`);

      // Calculate team scores only from creation gameweek to current gameweek
      const teamScoreService = this.getTeamScoreService();

      console.log(`[CALCULATE] Calculating team scores from gameweek ${creationGameweek} to ${currentGameweek} for user: ${userId}`);

      // Calculate scores only for gameweeks from creation onward
      // OPTIMIZATION: Only calculate for current gameweek to prevent history overwrites and unwanted reads
      const startGameweek = Math.max(creationGameweek, currentGameweek);
      const gameweekPromises = [];
      for (let gameweek = startGameweek; gameweek <= currentGameweek; gameweek++) {
        // Check if gameweek is complete before calculating/ranking
        const isComplete = await gameweekService.isGameweekComplete(gameweek, season);

        if (isComplete || gameweek === currentGameweek) {
          // Only calculate scores for completed gameweeks or current gameweek
          gameweekPromises.push(
            teamScoreService.calculateTeamScore(userId, gameweek, season)
              .then(() => {
                console.log(`[SUCCESS] Calculated team score for gameweek ${gameweek}`);
              })
              .catch((error) => {
                console.log(`[WARNING] Could not calculate score for gameweek ${gameweek}: ${error.message}`);
              }),
          );
        } else {
          console.log(`[SKIP] Skipping incomplete gameweek ${gameweek} - will be processed when complete`);
        }
      }

      // Wait for all gameweek calculations to complete
      await Promise.allSettled(gameweekPromises);
      console.log(`[PARALLEL] Completed team score calculations for gameweeks ${startGameweek}-${currentGameweek}`);

      // Store basic team data immediately for UI availability
      console.log("[EARLY] Storing basic team data for immediate UI availability...");
      await this.storeBasicTeamData(userId, teamData, season);

      // Run remaining operations in parallel for maximum speed
      console.log("[PARALLEL] Starting parallel processing of remaining operations...");

      const parallelOperations = [
        // Update user's season totals
        this.updateUserSeasonTotals(userId, season).then(() => {
          console.log("[SUCCESS] Updated user season totals");
        }),

        // Add team to standings - DISABLED TO PREVENT CONTENTION
        // This causes high write contention on ranking docs. Nightly job handles this.
        /*
        this.addTeamToGameweekStandingsFromCreation(userId, teamData, creationGameweek, currentGameweek, season).then(() => {
          console.log('[SUCCESS] Added team to standings from creation gameweek');
        }),
        */

        // Compute and store team statistics (most important for UI)
        (async () => {
          console.log("[STATISTICS] Computing team statistics...");
          const TeamStatisticsService = require("./TeamStatisticsService");
          const teamStatsService = new TeamStatisticsService();
          await teamStatsService.computeTeamStatistics(userId, season);
          console.log("[SUCCESS] Team statistics computed");
        })(),
      ];

      // Wait for all parallel operations to complete
      await Promise.allSettled(parallelOperations);

      // Calculate seasonal rankings after all other operations complete
      // OPTIMIZATION: Disabled global ranking recalculation on individual team update
      // This will be handled by the scheduled cron job at 02:00
      /*
      console.log('[CALCULATE] Calculating seasonal rankings after team creation...');
      await this.calculateSeasonalRankings(season);

      // CRITICAL FIX: Only recalculate rankings for completed gameweeks
      // Recalculate gameweek rankings only for completed gameweeks from creation onward
      console.log('[RANKING] Recalculating gameweek rankings for completed gameweeks...');
      for (let gameweek = creationGameweek; gameweek <= currentGameweek; gameweek++) {
        const isComplete = await gameweekService.isGameweekComplete(gameweek, season);
        if (isComplete) {
          await this.recalculateGameweekRankingsAfterTeamChange(gameweek, season);
        } else {
          console.log(`[SKIP] Skipping ranking recalculation for incomplete gameweek ${gameweek}`);
        }
      }

      console.log('[RANKING] Updating userPoints collection rankings after team creation...');
      await this.updateUserPointsRankingsAfterTeamDeletion(currentGameweek, season);
      */
      console.log("[OPTIMIZATION] Global ranking recalculation skipped for single team update (deferred to nightly job)");

      console.log(`[SUCCESS] User team change processed: ${userId}`);

      // Log success
      await this.logProcessingEvent("user_team_processed", {
        userId,
        gameweek: currentGameweek,
        teamName: teamData.teamName,
        status: "success",
      });
    } catch (error) {
      console.error(`[ERROR] Error processing user team change for ${userId}:`, error);

      // Log error
      await this.logProcessingEvent("user_team_error", {
        userId,
        error: error.message,
        status: "error",
      });
    } finally {
      this.processingQueue.delete(processingKey);
    }
  }

  /**
   * Add team to standings only from creation gameweek onward, and only for completed gameweeks
   */
  async addTeamToGameweekStandingsFromCreation(userId, teamData, creationGameweek, currentGameweek, season) {
    try {
      console.log(`[UPDATE] Adding team to standings from creation gameweek ${creationGameweek} to ${currentGameweek}: ${userId}`);

      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService();

      const standingsBatch = this.db.batch();
      let standingsUpdated = 0;

      // Get team score service for calculating points
      const teamScoreService = this.getTeamScoreService();

      // Process each gameweek from creation gameweek to current
      for (let gameweek = creationGameweek; gameweek <= currentGameweek; gameweek++) {
        try {
          // Only add to standings for completed gameweeks
          const isComplete = await gameweekService.isGameweekComplete(gameweek, season);
          if (!isComplete) {
            console.log(`[SKIP] Skipping incomplete gameweek ${gameweek} for standings`);
            continue;
          }

          // Fetch user's display name from users collection
          let userDisplayName = "Unknown User";
          try {
            const userDoc = await this.db.collection("users").doc(userId).get();
            if (userDoc.exists) {
              const userData = userDoc.data();
              userDisplayName = userData.displayName || userData.email || "Unknown User";
            }
          } catch (userError) {
            console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
          }

          // Get total points for this gameweek from all sources (team + other sources)
          let totalPoints = 0;

          try {
            // Get team performance points
            const teamScore = await teamScoreService.getTeamScore(userId, gameweek, season);
            const teamPerformancePoints = teamScore && teamScore.totalScore ? teamScore.totalScore : 0;

            // Get other point sources from UserPointsService
            const UserPointsService = require("./UserPointsService");
            const userPointsService = new UserPointsService();
            const gameweekPoints = await userPointsService.getUserGameweekPoints(userId, gameweek, season);

            // Calculate total from all sources
            totalPoints = gameweekPoints?.points || 0;

            // If gameweekPoints not calculated yet, use team performance as fallback
            if (totalPoints === 0 && teamPerformancePoints > 0) {
              totalPoints = teamPerformancePoints;
            }

            console.log(`[DATA] Total points for ${userId} in gameweek ${gameweek}: ${totalPoints} (team: ${teamPerformancePoints})`);
          } catch (scoreError) {
            console.log(`[WARNING] Could not get total points for gameweek ${gameweek}: ${scoreError.message}`);
            totalPoints = 0;
          }

          // Create team entry for standings
          const teamEntry = {
            userId: userId,
            userDisplayName: userDisplayName,
            teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
            totalPoints: totalPoints || 0,
            gameweek: gameweek,
            season: season.replace(/\//g, "-"),
            originalSeason: season,
            addedAt: new Date().toISOString(),
          };

          // Add to gameweek standings
          const safeSeason = season.replace(/\//g, "-");
          const gameweekDocId = `${gameweek}_${safeSeason}`;
          const gameweekDocRef = this.db.collection("gameweekRankings").doc(gameweekDocId);

          const gameweekDocSnapshot = await gameweekDocRef.get();

          if (gameweekDocSnapshot.exists) {
            const docData = gameweekDocSnapshot.data();
            const standings = docData.rankings || docData.standings || [];

            // Check if team already exists
            const existingTeamIndex = standings.findIndex((team) => team.userId === userId);

            if (existingTeamIndex >= 0) {
              standings[existingTeamIndex] = teamEntry;
              console.log(`[UPDATE] Updated team in gameweek ${gameweek} standings: ${userId}`);
            } else {
              standings.push(teamEntry);
              console.log(`➕ Added team to gameweek ${gameweek} standings: ${userId}`);
            }

            // Sort and assign ranks
            standings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));
            standings.forEach((standing, index) => {
              standing.rank = index + 1;
            });

            standingsBatch.update(gameweekDocRef, {
              rankings: standings,
              totalParticipants: standings.length,
              averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + (s.totalPoints || 0), 0) / standings.length : 0,
              updatedAt: FieldValue.serverTimestamp(),
            });
            standingsUpdated++;
          } else {
            // Create new document
            const newStandings = [teamEntry];
            newStandings[0].rank = 1;

            standingsBatch.set(gameweekDocRef, {
              gameweek: gameweek,
              season: safeSeason,
              originalSeason: season,
              rankings: newStandings,
              totalParticipants: 1,
              averagePoints: totalPoints,
              createdAt: FieldValue.serverTimestamp(),
              updatedAt: FieldValue.serverTimestamp(),
            });
            standingsUpdated++;
            console.log(`🆕 Created new gameweek ${gameweek} standings document`);
          }
        } catch (error) {
          console.log(`[WARNING] Error updating gameweek ${gameweek} standings: ${error.message}`);
        }
      }

      // Always update seasonal rankings (user can have points from other sources)
      try {
        const UserPointsService = require("./UserPointsService");
        const userPointsService = new UserPointsService();
        const userPointsDoc = await this.db.collection("userPoints").doc(userId).get();

        let totalSeasonPoints = 0;
        if (userPointsDoc.exists) {
          totalSeasonPoints = userPointsDoc.data().totalPoints || 0;
        }

        // Update overall standings collections
        const overallStandingsCollections = ["leaderboards", "overallStandings"];

        for (const collectionName of overallStandingsCollections) {
          let userDisplayName = "Unknown User";
          try {
            const userDoc = await this.db.collection("users").doc(userId).get();
            if (userDoc.exists) {
              const userData = userDoc.data();
              userDisplayName = userData.displayName || userData.email || "Unknown User";
            }
          } catch (userError) {
            console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
          }

          const overallTeamEntry = {
            userId: userId,
            userDisplayName: userDisplayName,
            teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
            totalPoints: totalSeasonPoints || 0,
            gameweek: currentGameweek,
            season: season.replace(/\//g, "-"),
            originalSeason: season,
            addedAt: new Date().toISOString(),
          };

          const safeSeason = season.replace(/\//g, "-");
          const docId = collectionName === "leaderboards" ?
            `overall_${safeSeason}` :
            `${collectionName.replace("Standings", "").toLowerCase()}_${safeSeason}`;

          const docRef = this.db.collection(collectionName).doc(docId);
          const docSnapshot = await docRef.get();

          if (docSnapshot.exists) {
            const docData = docSnapshot.data();
            const standings = docData.standings || docData.leaderboard || [];

            const existingTeamIndex = standings.findIndex((team) => team.userId === userId);

            if (existingTeamIndex >= 0) {
              standings[existingTeamIndex] = overallTeamEntry;
            } else {
              standings.push(overallTeamEntry);
            }

            standings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));
            standings.forEach((standing, index) => {
              standing.rank = index + 1;
            });

            const updateData = {
              totalParticipants: standings.length,
              averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + (s.totalPoints || 0), 0) / standings.length : 0,
              updatedAt: FieldValue.serverTimestamp(),
            };

            if (docData.standings) {
              updateData.standings = standings;
            } else if (docData.leaderboard) {
              updateData.leaderboard = standings;
            }

            standingsBatch.update(docRef, updateData);
            standingsUpdated++;
          } else {
            const newStandings = [overallTeamEntry];
            newStandings[0].rank = 1;

            standingsBatch.set(docRef, {
              season: safeSeason,
              originalSeason: season,
              standings: newStandings,
              totalParticipants: 1,
              averagePoints: totalSeasonPoints,
              createdAt: FieldValue.serverTimestamp(),
              updatedAt: FieldValue.serverTimestamp(),
            });
            standingsUpdated++;
          }
        }
      } catch (error) {
        console.log(`[WARNING] Error updating overall standings: ${error.message}`);
      }

      await standingsBatch.commit();
      console.log(`[SUCCESS] Added team to ${standingsUpdated} standings records from gameweek ${creationGameweek}`);

      return standingsUpdated;
    } catch (error) {
      console.error(`[ERROR] Error adding team to standings for ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Add team to all standings collections for all gameweeks from 1 to current (LEGACY - kept for backward compatibility)
   */
  async addTeamToAllGameweekStandings(userId, teamData, currentGameweek, season, overridePoints = null) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      console.log(`[UPDATE] Adding team to all standings for gameweeks 1-${currentGameweek}: ${userId}`);

      const standingsCollections = [
        "gameweekRankings",
        "leaderboards",
        "overallStandings",
      ];

      const standingsBatch = this.db.batch();
      let standingsUpdated = 0;

      // Get team score service for calculating points
      const teamScoreService = this.getTeamScoreService();

      // Process each gameweek from 1 to current
      for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
        try {
          // Fetch user's display name from users collection (like WeeklyPointsService)
          let userDisplayName = "Unknown User";
          try {
            const userDoc = await this.db.collection("users").doc(userId).get();
            if (userDoc.exists) {
              const userData = userDoc.data();
              userDisplayName = userData.displayName || userData.email || "Unknown User";
              console.log(`👤 User display name: ${userDisplayName}`);
            } else {
              console.log(`[WARNING] User document not found for userId: ${userId}`);
            }
          } catch (userError) {
            console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
          }

          // Get team score for this gameweek - ensure we have valid data
          let teamScore = null;
          let totalPoints = 0;

          try {
            teamScore = await teamScoreService.getTeamScore(userId, gameweek, season);
            totalPoints = overridePoints !== null ? overridePoints : (teamScore && teamScore.totalScore ? teamScore.totalScore : 0);
            console.log(`[DATA] Team score for ${userId} in gameweek ${gameweek}: ${totalPoints} points`);
          } catch (scoreError) {
            console.log(`[WARNING] Could not get team score for gameweek ${gameweek}: ${scoreError.message}`);
            totalPoints = 0;
          }

          // Create team entry for standings - following WeeklyPointsService pattern
          const teamEntry = {
            userId: userId,
            userDisplayName: userDisplayName, // Add user display name
            teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
            totalPoints: totalPoints || 0, // Ensure it's never undefined
            gameweek: gameweek,
            season: season.replace(/\//g, "-"), // Safe season format
            originalSeason: season, // Keep original season for reference
            addedAt: new Date().toISOString(), // Use regular Date instead of FieldValue
          };

          // Add to gameweek standings using the same approach as WeeklyPointsService
          const safeSeason = season.replace(/\//g, "-"); // Replace / with - for Firestore compatibility
          const gameweekDocId = `${gameweek}_${safeSeason}`;
          const gameweekDocRef = this.db.collection("gameweekRankings").doc(gameweekDocId);

          const gameweekDocSnapshot = await gameweekDocRef.get();

          if (gameweekDocSnapshot.exists) {
            // Document exists, add team to standings array
            const docData = gameweekDocSnapshot.data();
            const standings = docData.rankings || docData.standings || [];

            // Check if team already exists
            const existingTeamIndex = standings.findIndex((team) => team.userId === userId);

            if (existingTeamIndex >= 0) {
              // Update existing team
              standings[existingTeamIndex] = teamEntry;
              console.log(`[REFRESHING] Updated existing team in gameweek ${gameweek} standings: ${userId}`);
            } else {
              // Add new team
              standings.push(teamEntry);
              console.log(`➕ Added new team to gameweek ${gameweek} standings: ${userId}`);
            }

            // Sort standings by total points (descending) and assign ranks (like WeeklyPointsService)
            standings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));

            // Assign ranks to all teams
            standings.forEach((standing, index) => {
              standing.rank = index + 1;
            });

            // Step 4: Persist in userWeeklyPerformance for ground-truth consistency
            try {
              const performanceDocId = `${userId}_${gameweek}_${safeSeason}`;
              const performanceDocRef = this.db.collection("userWeeklyPerformance").doc(performanceDocId);
              
              const performanceData = {
                ...teamEntry,
                pointsBreakdown: {
                  teamPerformance: teamEntry.totalPoints
                },
                totalPoints: teamEntry.totalPoints,
                updatedAt: FieldValue.serverTimestamp()
              };
              
              standingsBatch.set(performanceDocRef, performanceData, { merge: true });
              console.log(`💾 Persisted performance ground-truth for ${userId} in GW${gameweek}`);
            } catch (perfError) {
              console.error(`[ERROR] Failed to persist performance ground-truth for ${userId}:`, perfError);
            }

            // Update document with proper metadata
            standingsBatch.update(gameweekDocRef, {
              rankings: standings,
              totalParticipants: standings.length,
              averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + (s.totalPoints || 0), 0) / standings.length : 0,
              updatedAt: FieldValue.serverTimestamp(),
            });
            standingsUpdated++;
          } else {
            // Document doesn't exist, create it with proper ranking
            const newStandings = [teamEntry];
            // Assign rank to the single team
            newStandings[0].rank = 1;

            standingsBatch.set(gameweekDocRef, {
              gameweek: gameweek,
              season: safeSeason, // Store the safe season format
              originalSeason: season, // Keep original season for reference
              rankings: newStandings,
              totalParticipants: 1,
              averagePoints: totalPoints,
              createdAt: FieldValue.serverTimestamp(),
              updatedAt: FieldValue.serverTimestamp(),
            });
            standingsUpdated++;
            console.log(`🆕 Created new gameweek ${gameweek} standings document`);
          }
        } catch (error) {
          console.log(`[WARNING] Error updating gameweek ${gameweek} standings: ${error.message}`);
        }
      }

      // Add to overall standings collections (leaderboards, overall)
      const overallStandingsCollections = ["leaderboards", "overallStandings"];

      for (const collectionName of overallStandingsCollections) {
        try {
          // Fetch user's display name from users collection (reuse the same logic)
          let userDisplayName = "Unknown User";
          try {
            const userDoc = await this.db.collection("users").doc(userId).get();
            if (userDoc.exists) {
              const userData = userDoc.data();
              userDisplayName = userData.displayName || userData.email || "Unknown User";
            }
          } catch (userError) {
            console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
          }

          // Get total season points - ensure we have valid data
          let seasonTotals = null;
          let totalSeasonPoints = 0;

          try {
            seasonTotals = await this.getUserSeasonTotals(userId, season);
            totalSeasonPoints = seasonTotals && seasonTotals.totalPoints ? seasonTotals.totalPoints : 0;
            console.log(`[DATA] Season totals for ${userId}: ${totalSeasonPoints} points`);
          } catch (totalsError) {
            console.log(`[WARNING] Could not get season totals: ${totalsError.message}`);
            totalSeasonPoints = 0;
          }

          // Create team entry for overall standings - following WeeklyPointsService pattern
          const overallTeamEntry = {
            userId: userId,
            userDisplayName: userDisplayName, // Add user display name
            teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
            totalPoints: totalSeasonPoints || 0, // Ensure it's never undefined
            gameweek: currentGameweek,
            season: season.replace(/\//g, "-"), // Safe season format
            originalSeason: season, // Keep original season for reference
            addedAt: new Date().toISOString(), // Use regular Date instead of FieldValue
          };

          const safeSeason = season.replace(/\//g, "-"); // Replace / with - for Firestore compatibility
          const docId = collectionName === "leaderboards" ?
            `overall_${safeSeason}` :
            `${collectionName.replace("Standings", "").toLowerCase()}_${safeSeason}`;

          const docRef = this.db.collection(collectionName).doc(docId);
          const docSnapshot = await docRef.get();

          if (docSnapshot.exists) {
            // Document exists, add team to standings array
            const docData = docSnapshot.data();
            const standings = docData.standings || docData.leaderboard || [];

            // Check if team already exists
            const existingTeamIndex = standings.findIndex((team) => team.userId === userId);

            if (existingTeamIndex >= 0) {
              // Update existing team
              standings[existingTeamIndex] = overallTeamEntry;
              console.log(`[REFRESHING] Updated existing team in ${collectionName}: ${userId}`);
            } else {
              // Add new team
              standings.push(overallTeamEntry);
              console.log(`➕ Added new team to ${collectionName}: ${userId}`);
            }

            // Sort standings by total points (descending) and assign ranks
            standings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));

            // Assign ranks to all teams
            standings.forEach((standing, index) => {
              standing.rank = index + 1;
            });

            // Update document with proper metadata
            const updateData = {
              totalParticipants: standings.length,
              averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + (s.totalPoints || 0), 0) / standings.length : 0,
              updatedAt: FieldValue.serverTimestamp(),
            };

            if (docData.standings) {
              updateData.standings = standings;
            } else if (docData.leaderboard) {
              updateData.leaderboard = standings;
            }

            standingsBatch.update(docRef, updateData);
            standingsUpdated++;
          } else {
            // Document doesn't exist, create it with proper ranking
            const newStandings = [overallTeamEntry];
            // Assign rank to the single team
            newStandings[0].rank = 1;

            standingsBatch.set(docRef, {
              season: safeSeason, // Store the safe season format
              originalSeason: season, // Keep original season for reference
              standings: newStandings,
              totalParticipants: 1,
              averagePoints: totalSeasonPoints,
              createdAt: FieldValue.serverTimestamp(),
              updatedAt: FieldValue.serverTimestamp(),
            });
            standingsUpdated++;
            console.log(`🆕 Created new ${collectionName} document: ${docId}`);
          }
        } catch (error) {
          console.log(`[WARNING] Error updating ${collectionName}: ${error.message}`);
        }
      }

      await standingsBatch.commit();
      console.log(`[SUCCESS] Added team to ${standingsUpdated} standings records across all gameweeks`);

      await this.logProcessingEvent("team_added_to_all_standings", {
        userId,
        teamName: teamData.teamName,
        currentGameweek,
        season,
        standingsUpdated,
        status: "success",
      });

      return standingsUpdated;
    } catch (error) {
      console.error(`[ERROR] Error adding team to all standings for ${userId}:`, error);
      await this.logProcessingEvent("team_added_to_all_standings_error", {
        userId,
        teamName: teamData.teamName,
        error: error.message,
        status: "error",
      });
      throw error;
    }
  }

  /**
   * Add team to all standings collections (single gameweek)
   */
  async addTeamToStandings(userId, teamData, gameweek, season, overridePoints = null) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      console.log(`[UPDATE] Adding team to all standings: ${userId}`);

      const standingsCollections = [
        "gameweekRankings",
        "leaderboards",
        "overallStandings",
      ];

      const standingsBatch = this.db.batch();
      let standingsUpdated = 0;

      // Get team score for standings
      const teamScoreService = this.getTeamScoreService();
      const teamScore = await teamScoreService.getTeamScore(userId, gameweek, season);
      const totalPoints = overridePoints !== null ? overridePoints : (teamScore ? teamScore.totalPoints : 0);

      // Create team entry for standings
      const teamEntry = {
        userId: userId,
        teamName: teamData.teamName || "Unknown Team",
        totalPoints: totalPoints,
        gameweek: gameweek,
        season: season,
        addedAt: new Date().toISOString(), // Use regular Date instead of FieldValue
      };

      for (const collectionName of standingsCollections) {
        try {
          // Check if standings document exists for this gameweek/season
          let docId = "";
          let docRef = null;

          if (collectionName === "gameweekRankings") {
            docId = `${gameweek}_${season.replace("/", "-")}`;
            docRef = this.db.collection(collectionName).doc(docId);
          } else if (collectionName === "leaderboards") {
            docId = `overall_${season.replace("/", "-")}`;
            docRef = this.db.collection(collectionName).doc(docId);
          } else if (collectionName === "overallStandings") {
            docId = `overall_${season.replace("/", "-")}`;
            docRef = this.db.collection(collectionName).doc(docId);
          }

          if (docRef) {
            const docSnapshot = await docRef.get();

            if (docSnapshot.exists) {
              // Document exists, add team to standings array
              const docData = docSnapshot.data();
              const standings = docData.standings || docData.leaderboard || [];

              // Check if team already exists
              const existingTeamIndex = standings.findIndex((team) => team.userId === userId);

              if (existingTeamIndex >= 0) {
                // Update existing team
                standings[existingTeamIndex] = teamEntry;
                console.log(`[REFRESHING] Updated existing team in ${collectionName}: ${userId}`);
              } else {
                // Add new team
                standings.push(teamEntry);
                console.log(`➕ Added new team to ${collectionName}: ${userId}`);
              }

              // Sort standings by total points (descending)
              standings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));

              // Update document
              const updateData = {
                updatedAt: FieldValue.serverTimestamp(),
              };

              if (docData.standings) {
                updateData.standings = standings;
              } else if (docData.leaderboard) {
                updateData.leaderboard = standings;
              }

              standingsBatch.update(docRef, updateData);
              standingsUpdated++;

              // Step 4: Persist in userWeeklyPerformance for ground-truth consistency
              // Only do this if it's a gameweek ranking collection
              if (collectionName === "gameweekRankings") {
                try {
                  const safeSeason = season.replace(/\//g, "-");
                  const performanceDocId = `${userId}_${gameweek}_${safeSeason}`;
                  const performanceDocRef = this.db.collection("userWeeklyPerformance").doc(performanceDocId);
                  
                  const performanceData = {
                    ...teamEntry,
                    pointsBreakdown: {
                      teamPerformance: teamEntry.totalPoints
                    },
                    totalPoints: teamEntry.totalPoints,
                    updatedAt: FieldValue.serverTimestamp()
                  };
                  
                  standingsBatch.set(performanceDocRef, performanceData, { merge: true });
                  console.log(`💾 Persisted performance ground-truth for ${userId} in GW${gameweek}`);
                } catch (perfError) {
                  console.error(`[ERROR] Failed to persist performance ground-truth:`, perfError);
                }
              }
            } else {
              // Document doesn't exist, create it
              const newStandings = [teamEntry];
              standingsBatch.set(docRef, {
                gameweek: gameweek,
                season: season,
                standings: newStandings,
                createdAt: FieldValue.serverTimestamp(),
                updatedAt: FieldValue.serverTimestamp(),
              });
              standingsUpdated++;
              console.log(`🆕 Created new ${collectionName} document: ${docId}`);
            }
          }
        } catch (error) {
          console.log(`[WARNING] Error updating ${collectionName}: ${error.message}`);
        }
      }

      await standingsBatch.commit();
      console.log(`[SUCCESS] Added team to ${standingsUpdated} standings collections`);

      await this.logProcessingEvent("team_added_to_standings", {
        userId,
        teamName: teamData.teamName,
        gameweek,
        season,
        standingsUpdated,
        status: "success",
      });

      return standingsUpdated;
    } catch (error) {
      console.error(`[ERROR] Error adding team to standings for ${userId}:`, error);
      await this.logProcessingEvent("team_added_to_standings_error", {
        userId,
        teamName: teamData.teamName,
        error: error.message,
        status: "error",
      });
      throw error;
    }
  }

  /**
   * Process user team deletion - comprehensive cleanup
   */
  async processUserTeamDeletion(teamData) {
    const { userId } = teamData;
    const processingKey = `team_deletion_${userId}`;

    if (this.processingQueue.has(processingKey)) {
      console.log(`[SKIP] Skipping duplicate team deletion processing for ${processingKey}`);
      return;
    }

    this.processingQueue.set(processingKey, true);

    try {
      console.log(`[DELETE] Processing user team deletion: ${userId}`);

      // Get current gameweek BEFORE cleanup
      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService();
      const currentGameweek = await gameweekService.getCurrentGameweek();
      const season = appConfig.getCurrentSeasonString();

      // Perform cleanup and re-ranking operations in parallel for maximum speed
      console.log("[PARALLEL] Starting parallel cleanup and re-ranking operations...");

      const parallelOperations = [
        // Perform cleanup first to remove the deleted team's data
        (async () => {
          console.log("[INFO] Performing cleanup to remove deleted team data...");
          await this.cleanupDeletedTeamData(userId, teamData);
          console.log("[SUCCESS] Cleanup completed");
        })(),

        // Re-rank standings for all gameweeks with remaining teams
        (async () => {
          console.log("[REFRESHING] Re-ranking standings for remaining teams...");
          await this.rerankAllGameweekStandings(currentGameweek, season);
          console.log("[SUCCESS] Standings re-ranking completed");
        })(),
      ];

      // Wait for cleanup and re-ranking to complete
      await Promise.allSettled(parallelOperations);

      // Calculate seasonal rankings after cleanup and re-ranking complete
      console.log("[CALCULATE] Calculating seasonal rankings after team deletion...");
      await this.calculateSeasonalRankings(season);

      // CRITICAL FIX: Recalculate gameweek rankings and update userPoints collection rankings after team deletion
      // OPTIMIZATION: Only recalculate from creationGameweek onwards
      const creationGameweek = teamData.creationGameweek || 1;
      console.log(`[RANKING] Recalculating gameweek rankings from GW${creationGameweek} to GW${currentGameweek}...`);

      await this.recalculateGameweekRankingsAfterTeamChange(currentGameweek, season, creationGameweek);

      console.log("[RANKING] Updating userPoints collection rankings after team deletion...");
      await this.updateUserPointsRankingsAfterTeamDeletion(currentGameweek, season, creationGameweek);

      console.log(`[SUCCESS] User team deletion processed: ${userId}`);

      // Log success
      await this.logProcessingEvent("user_team_deletion_processed", {
        userId,
        teamName: teamData.teamName,
        status: "success",
      });
    } catch (error) {
      console.error(`[ERROR] Error processing user team deletion for ${userId}:`, error);

      // Log error
      await this.logProcessingEvent("user_team_deletion_error", {
        userId,
        error: error.message,
        status: "error",
      });
    } finally {
      this.processingQueue.delete(processingKey);
    }
  }

  /**
   * Store weekly player points
   */
  async storeWeeklyPlayerPoints(playerId, gameweek, pointsData, playerStats) {
    try {
      const safeSeason = appConfig.getCurrentSeasonString().replace(/\//g, "-");
      const weeklyPlayerPoints = {
        playerId,
        gameweek,
        season: safeSeason,
        originalSeason: appConfig.getCurrentSeasonString(),
        playerName: playerStats.playerName || `Player ${playerId}`,
        position: playerStats.position || "Unknown",
        pointsTotal: pointsData.pointsTotal,
        breakdown: pointsData.breakdown,
        stats: playerStats,
        rulesetId: pointsData.rulesetId,
        assignedAt: FieldValue.serverTimestamp(),
        status: "assigned",
        source: "realtime_automation",
      };

      await this.db
        .collection("weekly_player_points")
        .doc(`${playerId}_${gameweek}_${safeSeason}`)
        .set(weeklyPlayerPoints);

      console.log(`💾 Stored weekly points for player ${playerId} in Gameweek ${gameweek}: ${pointsData.pointsTotal} points`);
    } catch (error) {
      console.error(`[ERROR] Error storing weekly player points for ${playerId}:`, error);
      throw error;
    }
  }

  /**
   * Update player's total season points
   */
  async updatePlayerSeasonTotals(playerId, pointsData) {
    try {
      const season = appConfig.getCurrentSeasonString();
      const safeSeason = season.replace(/\//g, "-");
      const playerSeasonDoc = await this.db
        .collection("player_season_totals")
        .doc(`${playerId}_${safeSeason}`)
        .get();

      const currentTotals = playerSeasonDoc.exists ? playerSeasonDoc.data() : {
        playerId,
        season: season,
        totalPoints: 0,
        totalGameweeks: 0,
        averagePoints: 0,
        lastUpdated: FieldValue.serverTimestamp(),
      };

      const updatedTotals = {
        ...currentTotals,
        totalPoints: (currentTotals.totalPoints || 0) + pointsData.pointsTotal,
        totalGameweeks: (currentTotals.totalGameweeks || 0) + 1,
        averagePoints: ((currentTotals.totalPoints || 0) + pointsData.pointsTotal) / ((currentTotals.totalGameweeks || 0) + 1),
        lastUpdated: FieldValue.serverTimestamp(),
      };

      await this.db
        .collection("player_season_totals")
        .doc(`${playerId}_${safeSeason}`)
        .set(updatedTotals);

      console.log(`[UPDATE] Updated season totals for player ${playerId}: ${updatedTotals.totalPoints} total points`);
    } catch (error) {
      console.error(`[ERROR] Error updating player season totals for ${playerId}:`, error);
    }
  }

  /**
   * Trigger team score updates for all users with a specific player (Optimized with parallel processing)
   */
  async triggerTeamScoreUpdates(playerId, gameweek) {
    try {
      console.log(`[REFRESHING] Triggering parallel team score updates for player ${playerId} in gameweek ${gameweek}`);

      const teamScoreService = this.getTeamScoreService();

      // Get all users who have this player in their team
      const usersWithPlayer = await this.getUsersWithPlayer(playerId, appConfig.getCurrentSeasonString());

      if (usersWithPlayer.length === 0) {
        console.log(`[WARNING] No users found with player ${playerId}`);
        return;
      }

      console.log(`[PARALLEL] Found ${usersWithPlayer.length} users with player ${playerId}, processing in parallel`);

      // Create parallel operations with retry mechanism
      const updateOperations = usersWithPlayer.map((userId) =>
        () => this.retryOperation(
          () => teamScoreService.calculateTeamScore(userId, gameweek, appConfig.getCurrentSeasonString()),
          `team_score_update_${userId}_${gameweek}`,
        ),
      );

      // Process in parallel batches
      const results = await this.processInBatches(updateOperations, this.batchSize);

      // Log results
      const successCount = results.filter((r) => r.status === "fulfilled").length;
      const errorCount = results.filter((r) => r.status === "rejected").length;

      console.log(`[SUCCESS] Parallel team score updates completed: ${successCount} successful, ${errorCount} errors`);

      await this.logProcessingEvent("parallel_team_score_updates", {
        playerId,
        gameweek,
        totalUsers: usersWithPlayer.length,
        successCount,
        errorCount,
      });
    } catch (error) {
      console.error(`[ERROR] Error triggering parallel team score updates for player ${playerId}:`, error);
      await this.logProcessingEvent("parallel_team_score_updates_error", {
        playerId,
        gameweek,
        error: error.message,
      });
    }
  }

  /**
   * Process user for seasonal ranking using unified points system
   */
  async processUserForUnifiedSeasonalRanking(doc, season, currentGameweek) {
    try {
      const userPointsData = doc.data();
      const userId = doc.id;

      // Get user display name and team info
      let userDisplayName = "Unknown User";
      let teamName = "Unknown Team";

      try {
        const userDoc = await this.db.collection("users").doc(userId).get();
        if (userDoc.exists) {
          const userData = userDoc.data();
          userDisplayName = userData.displayName || userData.email || "Unknown User";
        }

        const teamDoc = await this.db.collection("userTeams").doc(userId).get();
        if (teamDoc.exists) {
          const teamData = teamDoc.data();
          teamName = teamData.teamName || "Unknown Team";
        }
      } catch (userError) {
        console.error(`[ERROR] Error fetching user/team data for ${userId}:`, userError);
      }

      // Get gameweeks played from gameweek standings
      let gameweeksPlayed = 0;
      try {
        const safeSeason = season.replace(/\//g, "-");

        // Count how many gameweeks this user has played
        for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
          const standingsDoc = await this.db.collection("gameweekRankings")
            .doc(`${gameweek}_${safeSeason}`)
            .get();

          if (standingsDoc.exists) {
            const standings = standingsDoc.data().rankings || standingsDoc.data().standings || [];
            const userStanding = standings.find((s) => s.userId === userId);

            if (userStanding && userStanding.totalPoints !== undefined) {
              gameweeksPlayed += 1;
            }
          }
        }
      } catch (error) {
        console.error(`[ERROR] Error calculating gameweeks played for ${userId}:`, error);
      }

      const totalSeasonPoints = userPointsData.totalPoints || 0;
      const averagePoints = gameweeksPlayed > 0 ? totalSeasonPoints / gameweeksPlayed : 0;

      return {
        userId,
        userDisplayName,
        teamName,
        totalSeasonPoints,
        gameweeksPlayed,
        averagePoints,
        currentGameweek,
        season,
        originalSeason: season,
        pointsBreakdown: userPointsData.pointsBreakdown || {
          teamPerformance: 0,
          signupBonus: 0,
          draftBonus: 0,
          referralPoints: 0,
          predictionPoints: 0,
        },
        rank: 0, // Will be assigned later
        recalculatedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Error processing user for unified seasonal ranking:", error);
      throw error;
    }
  }

  /**
   * Process individual user for seasonal ranking (helper method for parallel processing) - LEGACY
   */
  async processUserForSeasonalRanking(doc, season, currentGameweek) {
    try {
      const teamData = doc.data();
      const userId = doc.id;

      // Get user display name
      let userDisplayName = "Unknown User";
      try {
        const userDoc = await this.db.collection("users").doc(userId).get();
        if (userDoc.exists) {
          const userData = userDoc.data();
          userDisplayName = userData.displayName || userData.email || "Unknown User";
        }
      } catch (userError) {
        console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
      }

      // Calculate total season points directly from gameweekRankings
      let totalSeasonPoints = 0;
      let gameweeksPlayed = 0;
      let averagePoints = 0;

      try {
        const safeSeason = season.replace(/\//g, "-");

        // Parallel fetch of all gameweek standings for this user
        const standingsPromises = [];
        for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
          standingsPromises.push(
            this.db.collection("gameweekRankings")
              .doc(`${gameweek}_${safeSeason}`)
              .get(),
          );
        }

        const standingsDocs = await Promise.allSettled(standingsPromises);

        standingsDocs.forEach((result, index) => {
          if (result.status === "fulfilled" && result.value.exists) {
            const standings = result.value.data().rankings || result.value.data().standings || [];
            const userStanding = standings.find((s) => s.userId === userId);

            if (userStanding && userStanding.totalPoints) {
              totalSeasonPoints += userStanding.totalPoints;
              gameweeksPlayed += 1;
            }
          }
        });

        averagePoints = gameweeksPlayed > 0 ? totalSeasonPoints / gameweeksPlayed : 0;
      } catch (totalsError) {
        console.log(`[WARNING] Could not calculate season totals from standings for ${userId}: ${totalsError.message}`);
      }

      return {
        userId,
        userDisplayName,
        teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
        totalSeasonPoints,
        gameweeksPlayed,
        averagePoints: Math.round(averagePoints * 10) / 10,
        currentGameweek,
        season: season.replace(/\//g, "-"),
        originalSeason: season,
      };
    } catch (error) {
      console.error(`[ERROR] Error processing user ${doc.id}:`, error);
      throw error;
    }
  }

  /**
   * Get users with a specific player
   */
  async getUsersWithPlayer(playerId, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[QUERY] Fetching users with player ${playerId} for season ${season}`);

      // Query 1: Users having the player in selectedPlayers (Starting XI)
      const selectedSnapshot = await this.db
        .collection("userTeams")
        .where("season", "==", season)
        .where("selectedPlayers", "array-contains", playerId)
        .get();

      // Query 2: Users having the player in substitutes (Bench)
      const substitutesSnapshot = await this.db
        .collection("userTeams")
        .where("season", "==", season)
        .where("substitutes", "array-contains", playerId)
        .get();

      const userIds = new Set();
      selectedSnapshot.forEach((doc) => userIds.add(doc.id));
      substitutesSnapshot.forEach((doc) => userIds.add(doc.id));

      console.log(`[SUCCESS] Found ${userIds.size} users with player ${playerId} via targeted queries`);
      return Array.from(userIds);
    } catch (error) {
      console.error(`[ERROR] Error getting users with player ${playerId}:`, error);
      return [];
    }
  }

  /**
   * Efficient ranking update using batch processing (OPTIMIZED FOR 1M+ USERS)
   * @param {String} userId - User ID
   */
  async updateUserRankingAsync(userId) {
    try {
      // Get user's current points
      const userDoc = await this.db.collection("userPointsSummary").doc(userId).get();
      if (!userDoc.exists) return;

      const userPoints = userDoc.data().totalPoints;

      // Count users with higher points (for ranking)
      const higherPointsQuery = await this.db.collection("userPointsSummary")
        .where("totalPoints", ">", userPoints)
        .count()
        .get();

      const rank = higherPointsQuery.data().count + 1;

      // Get total users for percentile
      const totalUsersQuery = await this.db.collection("userPointsSummary").count().get();
      const totalUsers = totalUsersQuery.data().count;
      const percentile = totalUsers > 0 ? ((totalUsers - rank + 1) / totalUsers) * 100 : 0;

      // Update user's rank
      await this.db.collection("userPointsSummary").doc(userId).update({
        rank,
        percentile: Math.round(percentile * 100) / 100,
      });

      console.log(`[RANKING] Updated rank for user ${userId}: ${rank}/${totalUsers} (${percentile.toFixed(1)}%)`);
    } catch (error) {
      console.error("[ERROR] Error updating user ranking:", error);
    }
  }

  /**
   * Batch update rankings for all users (OPTIMIZED FOR 1M+ USERS)
   */
  async batchUpdateAllRankings() {
    try {
      console.log("[RANKING] Starting batch ranking update for all users...");

      // Get all users sorted by points
      const snapshot = await this.db.collection("userPointsSummary")
        .orderBy("totalPoints", "desc")
        .get();

      const users = snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
      const totalUsers = users.length;

      console.log(`[RANKING] Processing ${totalUsers} users`);

      // Process in batches
      const batches = [];
      for (let i = 0; i < users.length; i += this.batchSize) {
        batches.push(users.slice(i, i + this.batchSize));
      }

      for (let batchIndex = 0; batchIndex < batches.length; batchIndex++) {
        const batch = batches[batchIndex];
        const batchWrite = this.db.batch();

        batch.forEach((user, index) => {
          const rank = (batchIndex * this.batchSize) + index + 1;
          const percentile = totalUsers > 0 ? ((totalUsers - rank + 1) / totalUsers) * 100 : 0;

          batchWrite.update(this.db.collection("userPointsSummary").doc(user.id), {
            rank,
            percentile: Math.round(percentile * 100) / 100,
          });
        });

        await batchWrite.commit();
        console.log(`[RANKING] Processed batch ${batchIndex + 1}/${batches.length}`);
      }

      console.log(`[SUCCESS] Ranking update completed for ${totalUsers} users`);

      return {
        success: true,
        totalUsers,
        batchesProcessed: batches.length,
      };
    } catch (error) {
      console.error("[ERROR] Error in batch ranking update:", error);
      throw error;
    }
  }

  /**
   * Calculate seasonal rankings using unified points system (OPTIMIZED FOR 1M+ USERS)
   */
  async calculateSeasonalRankings(season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[CALCULATE] Calculating seasonal rankings for ${season} using unified points system`);

      // Get current gameweek first
      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService();
      const currentGameweek = await gameweekService.getCurrentGameweek();

      console.log(`[INFO] Current gameweek: ${currentGameweek}`);

      // Get all users from unified userPoints collection
      const userPointsSnapshot = await this.db.collection("userPoints")
        .orderBy("totalPoints", "desc")
        .get();

      if (userPointsSnapshot.empty) {
        console.log("[WARNING] No users found in unified points system");
        return {
          success: false,
          error: "No users found in unified points system",
          data: null,
        };
      }

      console.log(`[DATA] Found ${userPointsSnapshot.docs.length} users in unified points system`);

      const rankings = [];
      let processedCount = 0;
      let errorCount = 0;

      // Process users in parallel batches for better performance
      const userDocs = userPointsSnapshot.docs;
      const userBatches = [];

      for (let i = 0; i < userDocs.length; i += this.batchSize) {
        userBatches.push(userDocs.slice(i, i + this.batchSize));
      }

      console.log(`[PARALLEL] Processing ${userDocs.length} users in ${userBatches.length} parallel batches`);

      for (const batch of userBatches) {
        const batchOperations = batch.map((doc) =>
          () => this.processUserForUnifiedSeasonalRanking(doc, season, currentGameweek),
        );

        const batchResults = await this.processInParallel(batchOperations);

        // Collect results from batch
        batchResults.forEach((result, index) => {
          if (result.status === "fulfilled" && result.value) {
            rankings.push(result.value);
            processedCount++;
          } else {
            console.error(`[ERROR] Error processing user ${batch[index].id}:`, result.reason);
            errorCount++;
          }
        });
      }

      // Sort by total points (descending)
      rankings.sort((a, b) => b.totalSeasonPoints - a.totalSeasonPoints);

      // Assign ranks
      rankings.forEach((ranking, index) => {
        ranking.rank = index + 1;
      });

      // Store seasonal rankings
      const safeSeason = season.replace(/\//g, "-");
      await this.db.collection("seasonalRankings").doc(safeSeason).set({
        season: safeSeason,
        originalSeason: season,
        rankings,
        totalParticipants: rankings.length,
        averagePoints: rankings.length > 0 ? rankings.reduce((sum, r) => sum + r.totalSeasonPoints, 0) / rankings.length : 0,
        lastUpdated: FieldValue.serverTimestamp(),
        processedCount,
        errorCount,
      });

      console.log(`[SUCCESS] Seasonal rankings calculated: ${rankings.length} users ranked`);
      console.log(`[STATS] Average points: ${rankings.reduce((sum, r) => sum + r.totalSeasonPoints, 0) / rankings.length}`);

      // Log success
      await this.logProcessingEvent("seasonal_rankings_calculated", {
        season,
        totalParticipants: rankings.length,
        averagePoints: rankings.reduce((sum, r) => sum + r.totalSeasonPoints, 0) / rankings.length,
        processedCount,
        errorCount,
        status: "success",
      });

      return {
        success: true,
        data: {
          season,
          rankings,
          totalParticipants: rankings.length,
          averagePoints: rankings.reduce((sum, r) => sum + r.totalSeasonPoints, 0) / rankings.length,
          processedCount,
          errorCount,
        },
      };
    } catch (error) {
      console.error("[ERROR] Error calculating seasonal rankings:", error);

      // Log error
      await this.logProcessingEvent("seasonal_rankings_error", {
        season,
        error: error.message,
        status: "error",
      });

      throw error;
    }
  }

  /**
   * Update standings if needed
   */
  async updateStandingsIfNeeded(gameweek) {
    try {
      // Check if gameweek is complete
      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService();
      const isComplete = await gameweekService.isGameweekComplete(gameweek, appConfig.getCurrentSeasonString());

      if (isComplete) {
        console.log(`[INFO] Gameweek ${gameweek} is complete, updating standings...`);

        const weeklyPointsService = this.getWeeklyPointsService();
        await weeklyPointsService.updateGameweekStandings(gameweek, appConfig.getCurrentSeasonString());

        console.log(`[SUCCESS] Standings updated for gameweek ${gameweek}`);
      } else {
        console.log(`⏳ Gameweek ${gameweek} is not complete yet, skipping standings update`);
      }
    } catch (error) {
      console.error(`[ERROR] Error updating standings for gameweek ${gameweek}:`, error);
    }
  }

  /**
   * Clean up a specific collection for a user
   * @param {String} collectionName - Collection name
   * @param {String} userId - User ID
   * @param {String} fieldName - Field name to match (default: 'userId')
   * @return {Promise<Number>} Number of records cleaned up
   */
  async cleanupCollection(collectionName, userId, fieldName = "userId") {
    try {
      console.log(`[CLEANUP] Cleaning up ${collectionName} for user: ${userId}`);

      const snapshot = await this.db
        .collection(collectionName)
        .where(fieldName, "==", userId)
        .get();

      if (snapshot.empty) {
        console.log(`[INFO] No ${collectionName} records found for user ${userId}`);
        return 0;
      }

      const batch = this.db.batch();
      snapshot.docs.forEach((doc) => {
        batch.delete(doc.ref);
      });

      await batch.commit();
      console.log(`[SUCCESS] Cleaned up ${snapshot.docs.length} ${collectionName} records`);

      return snapshot.docs.length;
    } catch (error) {
      console.error(`[ERROR] Error cleaning up ${collectionName} for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Comprehensive cleanup for deleted team data
   */
  async cleanupDeletedTeamData(userId, teamData) {
    try {
      console.log(`[INFO] Starting comprehensive cleanup for deleted team: ${userId}`);

      const cleanupResults = {
        teamScores: 0,
        userSeasonTotals: 0,
        userWeeklyPerformance: 0,
        gameweekRankings: 0,
        seasonalRankings: 0,
        teamPerformanceHistory: 0,
        automationLogs: 0,
        teamManagementStats: 0,
      };

      // PARALLEL CLEANUP: Execute all collection cleanups simultaneously
      console.log(`[PARALLEL_CLEANUP] Starting parallel cleanup for user: ${userId}`);

      const cleanupPromises = [
        // 1. Clean up team scores
        this.cleanupCollection("teamScores", userId, "userId"),
        // 2. Clean up user season totals
        this.cleanupCollection("user_season_totals", userId, "userId"),
        // 3. Clean up user weekly performance
        this.cleanupCollection("userWeeklyPerformance", userId, "userId"),
        // 4. Clean up team performance history
        this.cleanupCollection("teamPerformanceHistory", userId, "userId"),
      ];

      // Wait for all collection cleanups to complete
      const cleanupResultsArray = await Promise.allSettled(cleanupPromises);

      // Process results
      cleanupResultsArray.forEach((result, index) => {
        const collectionNames = ["teamScores", "user_season_totals", "userWeeklyPerformance", "teamPerformanceHistory"];
        const collectionName = collectionNames[index];

        if (result.status === "fulfilled") {
          const count = result.value;
          cleanupResults[collectionName] = count;
          console.log(`[SUCCESS] Cleaned up ${count} ${collectionName} records`);
        } else {
          console.error(`[ERROR] Failed to cleanup ${collectionName}:`, result.reason);
          cleanupResults[collectionName] = 0;
        }
      });

      // 4. Clean up ALL standings collections (remove user from standings)
      console.log(`[CLEANUP] Cleaning up all standings for user: ${userId}`);

      const standingsCollections = [
        // 'gameweekRankings', // REMOVED: Handled separately for optimization
        "leaderboards",
        "overallStandings",
        "seasonalRankings",
      ];

      const standingsBatch = this.db.batch();
      let standingsUpdated = 0;

      // Handle standard collections
      for (const collectionName of standingsCollections) {
        try {
          const standingsSnapshot = await this.db
            .collection(collectionName)
            .get();

          for (const doc of standingsSnapshot.docs) {
            const standingsData = doc.data();
            const standings = standingsData.rankings || standingsData.standings || standingsData.leaderboard || [];

            // Remove user from standings array
            const updatedStandings = standings.filter((standing) => standing.userId !== userId);

            if (updatedStandings.length !== standings.length) {
              const updateData = {
                updatedAt: FieldValue.serverTimestamp(),
              };

              // Update the correct field based on collection structure
              if (standingsData.rankings) {
                updateData.rankings = updatedStandings;
              } else if (standingsData.standings) {
                updateData.standings = updatedStandings;
              } else if (standingsData.leaderboard) {
                updateData.leaderboard = updatedStandings;
              }

              standingsBatch.update(doc.ref, updateData);
              standingsUpdated++;
              console.log(`[CLEANUP] Removed user from ${collectionName} document: ${doc.id}`);
            }
          }
        } catch (error) {
          console.log(`[WARNING] Collection ${collectionName} may not exist or be accessible: ${error.message}`);
        }
      }

      // OPTIMIZATION: Handle gameweekRankings efficiently (only fetch relevant gameweeks)
      try {
        const creationGameweek = teamData.creationGameweek || 1;
        const season = "2025-26"; // Default season format for IDs
        const currentGameweekBound = 38; // Max possible gameweeks

        console.log(`[CLEANUP] Cleaning up gameweekRankings starting from GW${creationGameweek}...`);

        for (let gw = creationGameweek; gw <= currentGameweekBound; gw++) {
          const docId = `${gw}_${season}`;
          const docRef = this.db.collection("gameweekRankings").doc(docId);
          const docSnapshot = await docRef.get();

          if (docSnapshot.exists) {
            const data = docSnapshot.data();
            const originalRankings = data.rankings || [];
            const updatedRankings = originalRankings.filter((r) => r.userId !== userId);

            if (updatedRankings.length !== originalRankings.length) {
              standingsBatch.update(docRef, {
                rankings: updatedRankings,
                updatedAt: FieldValue.serverTimestamp(),
              });
              standingsUpdated++;
              console.log(`[CLEANUP] Removed user from gameweekRankings GW${gw}`);
            }
          } else {
            // Optimization: If a gameweek doc doesn't exist and we are far in future, stop?
            // No, because gaps might technically exist (unlikely), but let's just checking
            // consecutive misses could be an optimization but iterating to 38 lookups is cheap.
            // Actually, if we hit a non-existent doc, and it's > current real time gameweek, we could stop.
            // But simpler to just check.
          }
        }
      } catch (gwError) {
        console.error("[ERROR] Error cleaning up gameweekRankings:", gwError);
      }

      await standingsBatch.commit();
      cleanupResults.gameweekRankings = standingsUpdated;
      cleanupResults.seasonalRankings = standingsUpdated; // Same count since we process all collections
      console.log(`[SUCCESS] Updated ${cleanupResults.gameweekRankings} standings records across all collections`);

      // 5. Clean up team performance history
      console.log(`[CLEANUP] Cleaning up team performance history for user: ${userId}`);
      const performanceHistorySnapshot = await this.db
        .collection("teamPerformanceHistory")
        .where("userId", "==", userId)
        .get();

      const performanceHistoryBatch = this.db.batch();
      performanceHistorySnapshot.docs.forEach((doc) => {
        performanceHistoryBatch.delete(doc.ref);
        cleanupResults.teamPerformanceHistory++;
      });
      await performanceHistoryBatch.commit();
      console.log(`[SUCCESS] Cleaned up ${cleanupResults.teamPerformanceHistory} performance history records`);

      // 6. Clean up automation logs related to this user
      console.log(`[CLEANUP] Cleaning up automation logs for user: ${userId}`);
      const automationLogsSnapshot = await this.db
        .collection("automationLogs")
        .where("data.userId", "==", userId)
        .get();

      const automationLogsBatch = this.db.batch();
      automationLogsSnapshot.docs.forEach((doc) => {
        automationLogsBatch.delete(doc.ref);
        cleanupResults.automationLogs++;
      });
      await automationLogsBatch.commit();
      console.log(`[SUCCESS] Cleaned up ${cleanupResults.automationLogs} automation log records`);

      // 7. Clean up team management statistics
      console.log(`[CLEANUP] Cleaning up team management statistics for user: ${userId}`);
      const teamManagementStatsDoc = await this.db
        .collection("teamManagementStats")
        .doc(userId)
        .get();

      if (teamManagementStatsDoc.exists) {
        await this.db.collection("teamManagementStats").doc(userId).delete();
        cleanupResults.teamManagementStats = 1;
        console.log(`[SUCCESS] Cleaned up team management statistics for user: ${userId}`);
      } else {
        console.log(`[INFO] No team management statistics found for user: ${userId}`);
      }

      // 8.  Clean up UserPoints collection - remove teamPerformance data and gameweek breakdowns
      console.log(`[CLEANUP] Cleaning up UserPoints collection for user: ${userId}`);
      try {
        await this.cleanupUserPointsData(userId);
        console.log("[SUCCESS] Cleaned up UserPoints collection");
      } catch (error) {
        console.error(`[ERROR] Error cleaning up UserPoints collection for user ${userId}:`, error);
      }

      // Log comprehensive cleanup results
      await this.logProcessingEvent("team_deletion_cleanup_completed", {
        userId,
        teamName: teamData.teamName,
        cleanupResults,
        status: "success",
      });

      console.log(`[SUCCESS] Comprehensive cleanup completed for user: ${userId}`);
      console.log("[SUMMARY] Cleanup Summary:", cleanupResults);

      return cleanupResults;
    } catch (error) {
      console.error(`[ERROR] Error during comprehensive cleanup for user ${userId}:`, error);

      // Log cleanup error
      await this.logProcessingEvent("team_deletion_cleanup_error", {
        userId,
        teamName: teamData.teamName,
        error: error.message,
        status: "error",
      });

      throw error;
    }
  }

  /**
   * : Clean up UserPoints collection - remove teamPerformance data and gameweek breakdowns
   * @param {String} userId - User ID
   */
  async cleanupUserPointsData(userId) {
    try {
      console.log(`[USERPOINTS] Starting UserPoints cleanup for user: ${userId}`);

      const userPointsRef = this.db.collection("userPoints").doc(userId);
      const userPointsDoc = await userPointsRef.get();

      if (!userPointsDoc.exists) {
        console.log(`[INFO] No UserPoints document found for user: ${userId}`);
        return;
      }

      const userPointsData = userPointsDoc.data();

      // Calculate teamPerformance points to remove
      const teamPerformancePoints = userPointsData.pointsBreakdown?.teamPerformance || 0;
      const totalPointsToRemove = teamPerformancePoints;

      console.log(`[USERPOINTS] Removing ${teamPerformancePoints} teamPerformance points from UserPoints`);

      // Prepare update data to remove teamPerformance points and gameweek breakdowns
      const updateData = {
        // Remove teamPerformance points from total and breakdown
        ["pointsBreakdown.teamPerformance"]: FieldValue.increment(-teamPerformancePoints),
        totalPoints: FieldValue.increment(-totalPointsToRemove),

        // Update team name to indicate no team
        teamName: "No Team",

        // Update timestamps
        lastUpdated: FieldValue.serverTimestamp(),
        _version: FieldValue.increment(1),
      };

      // Remove all gameweek breakdowns that contain teamPerformance data
      const gameweekBreakdown = userPointsData.gameweekBreakdown || {};
      const gameweeksToClean = [];

      for (const [gameweek, breakdown] of Object.entries(gameweekBreakdown)) {
        if (breakdown.teamPerformance && breakdown.teamPerformance > 0) {
          gameweeksToClean.push(gameweek);

          // Set gameweek breakdown to 0 for teamPerformance
          updateData[`gameweekBreakdown.${gameweek}.teamPerformance`] = FieldValue.increment(-breakdown.teamPerformance);

          // Recalculate gameweek total points from all remaining sources
          const remainingSources = {
            teamPerformance: 0, // Will be 0 after cleanup
            signupBonus: breakdown.signupBonus || 0,
            draftBonus: breakdown.draftBonus || 0,
            referralPoints: breakdown.referralPoints || 0,
            predictionPoints: breakdown.predictionPoints || 0,
          };
          const newGameweekTotal = Object.values(remainingSources).reduce((sum, points) => sum + points, 0);
          updateData[`gameweekBreakdown.${gameweek}.points`] = newGameweekTotal;

          // Update gameweek timestamp
          updateData[`gameweekBreakdown.${gameweek}.updatedAt`] = FieldValue.serverTimestamp();

          console.log(`[USERPOINTS] Cleaning gameweek ${gameweek}: removing ${breakdown.teamPerformance} teamPerformance points`);
        }
      }

      // Update the UserPoints document
      await userPointsRef.update(updateData);

      console.log(`[SUCCESS] UserPoints cleanup completed for user: ${userId}`);
      console.log(`[SUMMARY] Removed ${teamPerformancePoints} teamPerformance points from ${gameweeksToClean.length} gameweeks`);

      return {
        teamPerformancePointsRemoved: teamPerformancePoints,
        gameweeksCleaned: gameweeksToClean.length,
        gameweeksList: gameweeksToClean,
      };
    } catch (error) {
      console.error(`[ERROR] Error cleaning up UserPoints data for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Recalculate gameweek rankings after team creation/deletion
   * @param {Number} currentGameweek - Current gameweek
   * @param {String} season - Season identifier
   * @param {Number} startGameweek - Gameweek to start recalculation from
   */
  async recalculateGameweekRankingsAfterTeamChange(currentGameweek, season = appConfig.getCurrentSeasonString(), startGameweek = 1) {
    try {
      console.log(`[GAMEWEEK_RANK_RECALC] Recalculating gameweek rankings after team change for season ${season} (Start: GW${startGameweek})`);

      const UserPointsService = require("./UserPointsService");
      const userPointsService = new UserPointsService();

      // Recalculate gameweek rankings for all affected gameweeks
      for (let gameweek = startGameweek; gameweek <= currentGameweek; gameweek++) {
        try {
          console.log(`[GAMEWEEK_RANK_RECALC] Recalculating gameweek ${gameweek} rankings...`);

          // Get all users with points for this gameweek
          const rankings = await userPointsService.getGameweekRankings(gameweek, season);

          // Store updated rankings
          await userPointsService.storeGameweekRankings(gameweek, season, rankings);

          console.log(`[SUCCESS] Recalculated gameweek ${gameweek} rankings: ${rankings.length} users`);
        } catch (error) {
          console.error(`[ERROR] Error recalculating gameweek ${gameweek} rankings:`, error);
        }
      }

      console.log("[SUCCESS] Completed gameweek rankings recalculation after team change");
    } catch (error) {
      console.error("[ERROR] Error recalculating gameweek rankings after team change:", error);
      throw error;
    }
  }

  /**
   * : Update userPoints collection rankings after team deletion
   * This ensures both seasonal and gameweek rankings are properly updated in userPoints
   * @param {Number} currentGameweek - Current gameweek
   * @param {String} season - Season identifier
   * @param {Number} startGameweek - Gameweek to start update from
   */
  async updateUserPointsRankingsAfterTeamDeletion(currentGameweek, season = appConfig.getCurrentSeasonString(), startGameweek = 1) {
    try {
      console.log(`[USERPOINTS_RANKING] Starting userPoints ranking update after team deletion for season ${season} (Start: GW${startGameweek})`);

      const UserPointsService = require("./UserPointsService");
      const userPointsService = new UserPointsService();

      // 1. Update seasonal rankings in userPoints collection
      console.log("[USERPOINTS_RANKING] Updating seasonal rankings in userPoints collection...");
      await this.updateSeasonalRankingsInUserPoints(season);

      // 2. Update gameweek rankings in userPoints collection for affected gameweeks
      console.log("[USERPOINTS_RANKING] Updating gameweek rankings in userPoints collection...");
      for (let gameweek = startGameweek; gameweek <= currentGameweek; gameweek++) {
        try {
          await userPointsService.updateAllUsersGameweekRanks(gameweek, season);
          console.log(`[SUCCESS] Updated gameweek ${gameweek} rankings in userPoints collection`);
        } catch (error) {
          console.error(`[ERROR] Error updating gameweek ${gameweek} rankings in userPoints:`, error);
        }
      }

      console.log("[SUCCESS] Completed userPoints ranking update after team deletion");
    } catch (error) {
      console.error("[ERROR] Error updating userPoints rankings after team deletion:", error);
      throw error;
    }
  }

  /**
   * Update seasonal rankings in userPoints collection
   * @param {String} season - Season identifier
   */
  async updateSeasonalRankingsInUserPoints(season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[SEASONAL_RANKING] Updating seasonal rankings in userPoints collection for ${season}`);

      const safeSeason = season.replace(/\//g, "-");

      // Get seasonal rankings
      const seasonalDoc = await this.db.collection("seasonalRankings").doc(safeSeason).get();

      if (!seasonalDoc.exists) {
        console.log(`[WARNING] No seasonal rankings found for ${season}`);
        return;
      }

      const seasonalData = seasonalDoc.data();
      const rankings = seasonalData.rankings || [];

      console.log(`[INFO] Found ${rankings.length} users in seasonal rankings`);

      // Update userPoints collection with seasonal ranks
      const batch = this.db.batch();
      let batchCount = 0;

      for (const ranking of rankings) {
        const userId = ranking.userId;
        const seasonalRank = ranking.rank || 0;

        const userPointsRef = this.db.collection("userPoints").doc(userId);
        batch.update(userPointsRef, {
          rank: seasonalRank,
          lastUpdated: FieldValue.serverTimestamp(),
        });

        batchCount++;

        // Commit batch when it reaches the limit
        if (batchCount >= this.batchSize) {
          await batch.commit();
          console.log(`[BATCH] Committed ${batchCount} seasonal rank updates to userPoints`);
          batchCount = 0;
        }
      }

      // Commit remaining updates
      if (batchCount > 0) {
        await batch.commit();
        console.log(`[BATCH] Committed final ${batchCount} seasonal rank updates to userPoints`);
      }

      console.log(`[SUCCESS] Updated seasonal rankings in userPoints collection for ${rankings.length} users`);
    } catch (error) {
      console.error("[ERROR] Error updating seasonal rankings in userPoints:", error);
      throw error;
    }
  }

  /**
   * Update user's season totals
   */
  async updateUserSeasonTotals(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      const teamScoreService = this.getTeamScoreService();
      const seasonalStats = await teamScoreService.calculateSeasonalStats(userId, season.replace("/", "-"));

      // Store in user_season_totals collection
      await this.db
        .collection("user_season_totals")
        .doc(`${userId}_${season.replace("/", "-")}`)
        .set({
          userId,
          season: season.replace("/", "-"),
          ...seasonalStats,
          lastUpdated: FieldValue.serverTimestamp(),
        });

      console.log(`[UPDATE] Updated season totals for user ${userId}: ${seasonalStats.totalPoints} total points`);
    } catch (error) {
      console.error(`[ERROR] Error updating user season totals for ${userId}:`, error);
    }
  }

  /**
   * Update specific user's display name in gameweek standings (without recalculating standings)
   */
  async updateUserDisplayNameInGameweekStandings(userId, newDisplayName, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[UPDATE] Updating display name for user ${userId} in gameweek ${gameweek} standings for ${season}`);

      const safeSeason = season.replace(/\//g, "-");
      const standingsDocId = `${gameweek}_${safeSeason}`;
      const standingsDocRef = this.db.collection("gameweekRankings").doc(standingsDocId);

      const standingsDoc = await standingsDocRef.get();

      if (!standingsDoc.exists) {
        console.log(`[WARNING] No standings document found for Gameweek ${gameweek}`);
        return;
      }

      const standingsData = standingsDoc.data();
      const standings = standingsData.rankings || standingsData.standings || [];

      if (standings.length === 0) {
        console.log(`[WARNING] No standings found in Gameweek ${gameweek} document`);
        return;
      }

      // Find and update only the specific user's display name
      let userFound = false;
      for (const standing of standings) {
        if (standing.userId === userId) {
          standing.userDisplayName = newDisplayName;
          userFound = true;
          console.log(`[INFO] Updated display name for user ${userId} in gameweek ${gameweek}: ${newDisplayName}`);
          break;
        }
      }

      if (!userFound) {
        console.log(`[WARNING] User ${userId} not found in gameweek ${gameweek} standings`);
        return;
      }

      // Save updated standings back to Firestore
      await standingsDocRef.update({
        rankings: standings,
        lastUpdated: FieldValue.serverTimestamp(),
      });

      console.log(`[SUCCESS] Updated display name for user ${userId} in Gameweek ${gameweek} standings`);
    } catch (error) {
      console.error(`[ERROR] Error updating display name for user ${userId} in gameweek ${gameweek} standings:`, error);
      throw error;
    }
  }

  /**
   * Update specific user's display name in seasonal rankings (without recalculating standings)
   */
  async updateUserDisplayNameInSeasonalRankings(userId, newDisplayName, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[UPDATE] Updating display name for user ${userId} in seasonal rankings for ${season}`);

      const safeSeason = season.replace(/\//g, "-");
      const seasonalDocRef = this.db.collection("seasonalRankings").doc(safeSeason);

      const seasonalDoc = await seasonalDocRef.get();

      if (!seasonalDoc.exists) {
        console.log(`[WARNING] No seasonal rankings document found for ${season}`);
        return;
      }

      const seasonalData = seasonalDoc.data();
      const rankings = seasonalData.rankings || [];

      if (rankings.length === 0) {
        console.log(`[WARNING] No rankings found in seasonal document for ${season}`);
        return;
      }

      // Find and update only the specific user's display name
      let userFound = false;
      for (const ranking of rankings) {
        if (ranking.userId === userId) {
          ranking.userDisplayName = newDisplayName;
          userFound = true;
          console.log(`[INFO] Updated display name for user ${userId} in seasonal rankings: ${newDisplayName}`);
          break;
        }
      }

      if (!userFound) {
        console.log(`[WARNING] User ${userId} not found in seasonal rankings`);
        return;
      }

      // Save updated rankings back to Firestore
      await seasonalDocRef.update({
        rankings: rankings,
        lastUpdated: FieldValue.serverTimestamp(),
      });

      console.log(`[SUCCESS] Updated display name for user ${userId} in seasonal rankings`);
    } catch (error) {
      console.error(`[ERROR] Error updating display name for user ${userId} in seasonal rankings:`, error);
      throw error;
    }
  }


  /**
   * Update overall standings collection with fresh display names
   */
  async updateOverallStandingsCollection(collectionName, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[UPDATE] Updating ${collectionName} with fresh display names for ${season}`);

      // Get all user teams
      const userTeamsSnapshot = await this.db.collection("userTeams").get();

      if (userTeamsSnapshot.empty) {
        console.log(`[WARNING] No user teams found for ${collectionName}`);
        return;
      }

      const standings = [];
      let processedCount = 0;
      let errorCount = 0;

      for (const doc of userTeamsSnapshot.docs) {
        try {
          const teamData = doc.data();
          const userId = doc.id;

          // Get user display name from users collection
          let userDisplayName = "Unknown User";
          try {
            const userDoc = await this.db.collection("users").doc(userId).get();
            if (userDoc.exists) {
              const userData = userDoc.data();
              userDisplayName = userData.displayName || userData.email || "Unknown User";
            }
          } catch (userError) {
            console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
          }

          // Calculate total season points from user_season_totals
          let totalSeasonPoints = 0;
          try {
            const seasonTotals = await this.getUserSeasonTotals(userId, season);
            if (seasonTotals) {
              totalSeasonPoints = seasonTotals.totalPoints || 0;
            }
          } catch (totalsError) {
            console.log(`[WARNING] Could not get season totals for ${userId}: ${totalsError.message}`);
          }

          standings.push({
            userId,
            userDisplayName,
            teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
            totalPoints: totalSeasonPoints,
            season: season.replace(/\//g, "-"),
            originalSeason: season,
          });

          processedCount++;
        } catch (error) {
          console.error(`[ERROR] Error processing user ${doc.id}:`, error);
          errorCount++;
        }
      }

      // Sort by total points (descending)
      standings.sort((a, b) => b.totalPoints - a.totalPoints);

      // Assign ranks
      standings.forEach((standing, index) => {
        standing.rank = index + 1;
      });

      // Store updated standings
      const safeSeason = season.replace(/\//g, "-");
      const docId = collectionName === "leaderboards" ?
        `overall_${safeSeason}` :
        `overall_${safeSeason}`;

      await this.db.collection(collectionName).doc(docId).set({
        season: safeSeason,
        originalSeason: season,
        standings,
        totalParticipants: standings.length,
        averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + s.totalPoints, 0) / standings.length : 0,
        lastUpdated: FieldValue.serverTimestamp(),
        processedCount,
        errorCount,
      });

      console.log(`[SUCCESS] Updated ${collectionName}: ${standings.length} users ranked`);
    } catch (error) {
      console.error(`[ERROR] Error updating ${collectionName}:`, error);
      throw error;
    }
  }

  /**
   * Get user's season totals
   */
  async getUserSeasonTotals(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      const docSnapshot = await this.db
        .collection("user_season_totals")
        .doc(`${userId}_${season.replace("/", "-")}`)
        .get();

      if (docSnapshot.exists) {
        return docSnapshot.data();
      }

      return null;
    } catch (error) {
      console.error(`[ERROR] Error getting user season totals for ${userId}:`, error);
      return null;
    }
  }

  /**
   * Process promises in batches
   */
  async processInBatches(promises, batchSize) {
    for (let i = 0; i < promises.length; i += batchSize) {
      const batch = promises.slice(i, i + batchSize);
      await Promise.allSettled(batch);

      // Small delay between batches to prevent overwhelming the system
      if (i + batchSize < promises.length) {
        await new Promise((resolve) => setTimeout(resolve, 100));
      }
    }
  }

  /**
   * Log processing events
   */
  async logProcessingEvent(eventType, data) {
    // Automation logging disabled to reduce Firestore writes
    // Only log to console, never store in Firebase
    console.log(`[LOG] RealTimeScoringService: Event ${eventType}`, data);
  }

  /**
   * Get processing queue status
   */
  getProcessingQueueStatus() {
    return {
      queueSize: this.processingQueue.size,
      items: Array.from(this.processingQueue.keys()),
    };
  }

  /**
   * Clear processing queue (for debugging)
   */
  clearProcessingQueue() {
    this.processingQueue.clear();
    console.log("[INFO] Real-time processing queue cleared");
  }

  /**
   * Recalculate team scores for all remaining teams after team deletion
   * Follows the same pattern as team creation for consistency
   */
  async recalculateTeamScoresForAllTeams(currentGameweek, season) {
    try {
      console.log(`[REFRESHING] Recalculating team scores for all remaining teams (gameweeks 1-${currentGameweek})`);

      // Get all remaining user teams
      const userTeamsSnapshot = await this.db.collection("userTeams").get();

      if (userTeamsSnapshot.empty) {
        console.log("[WARNING] No user teams found for team score recalculation");
        return;
      }

      console.log(`[DATA] Found ${userTeamsSnapshot.docs.length} user teams to recalculate`);

      const teamScoreService = this.getTeamScoreService();

      // Process each remaining team
      for (const teamDoc of userTeamsSnapshot.docs) {
        try {
          const teamData = teamDoc.data();
          const userId = teamDoc.id;

          console.log(`[CALCULATE] Calculating team scores for user: ${userId}`);

          // Calculate scores for all gameweeks from 1 to current (same as team creation)
          for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
            try {
              await teamScoreService.calculateTeamScore(userId, gameweek, season);
              console.log(`[SUCCESS] Calculated team score for ${userId} in gameweek ${gameweek}`);
            } catch (error) {
              console.log(`[WARNING] Could not calculate score for ${userId} in gameweek ${gameweek}: ${error.message}`);
            }
          }

          // Update user's season totals (same as team creation)
          await this.updateUserSeasonTotals(userId, season);

          console.log(`[SUCCESS] Completed team score recalculation for user: ${userId}`);
        } catch (error) {
          console.error(`[ERROR] Error recalculating team scores for ${teamDoc.id}:`, error);
        }
      }

      console.log("[SUCCESS] Completed team score recalculation for all remaining teams");
    } catch (error) {
      console.error("[ERROR] Error recalculating team scores for all teams:", error);
    }
  }

  /**
   * Re-rank all gameweek standings after team deletion
   * Only re-ranks existing teams without recalculating scores
   */
  async rerankAllGameweekStandings(currentGameweek, season) {
    try {
      console.log(`[REFRESHING] Re-ranking standings for gameweeks 1-${currentGameweek} after team deletion`);

      const standingsCollections = [
        "gameweekRankings",
        "leaderboards",
        "overallStandings",
      ];

      // Process all gameweeks in parallel for maximum speed
      console.log("[PARALLEL] Processing all gameweeks in parallel...");
      const gameweekPromises = [];

      for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
        gameweekPromises.push(
          this.rerankSingleGameweekStandings(gameweek, season, currentGameweek)
            .then(() => {
              console.log(`[SUCCESS] Re-ranked gameweek ${gameweek} standings`);
            })
            .catch((error) => {
              console.error(`[ERROR] Error re-ranking gameweek ${gameweek}:`, error);
            }),
        );
      }

      // Wait for all gameweek re-ranking to complete
      await Promise.allSettled(gameweekPromises);

      console.log("[SUCCESS] Completed re-ranking of all gameweek standings");
    } catch (error) {
      console.error("[ERROR] Error re-ranking all gameweek standings:", error);
      throw error;
    }
  }

  /**
   * Re-rank standings for a single gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @param {Number} currentGameweek - Current gameweek for overall standings
   */
  async rerankSingleGameweekStandings(gameweek, season, currentGameweek) {
    try {
      console.log(`[RANK] Re-ranking standings for gameweek ${gameweek}`);

      const safeSeason = season.replace(/\//g, "-");

      // Get existing standings for this gameweek
      const standingsDoc = await this.db
        .collection("gameweekRankings")
        .doc(`${gameweek}_${safeSeason}`)
        .get();

      if (!standingsDoc.exists) {
        console.log(`[WARNING] No standings found for gameweek ${gameweek}`);
        return;
      }

      const standingsData = standingsDoc.data();
      const existingStandings = standingsData.rankings || standingsData.standings || [];

      if (existingStandings.length === 0) {
        console.log(`[WARNING] No teams in standings for gameweek ${gameweek}`);
        return;
      }

      // Sort existing standings by totalPoints (descending) and assign new ranks
      const rerankedStandings = existingStandings
        .sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0))
        .map((standing, index) => ({
          ...standing,
          rank: index + 1,
        }));

      // Update the standings document
      await this.db
        .collection("gameweekRankings")
        .doc(`${gameweek}_${safeSeason}`)
        .update({
          rankings: rerankedStandings,
          updatedAt: FieldValue.serverTimestamp(),
        });

      console.log(`[SUCCESS] Re-ranked gameweek ${gameweek} standings: ${rerankedStandings.length} teams`);

      // Update leaderboards and overallStandings
      await this.updateOverallStandingsCollections(rerankedStandings, gameweek, currentGameweek, season);
    } catch (error) {
      console.error(`[ERROR] Error re-ranking gameweek ${gameweek}:`, error);
      throw error;
    }
  }

  /**
   * Recalculate all gameweek standings after team deletion
   * Follows the same pattern as team creation for consistency
   */
  async recalculateAllGameweekStandings(currentGameweek, season) {
    try {
      console.log(`[REFRESHING] Recalculating standings for gameweeks 1-${currentGameweek} after team deletion`);

      const standingsCollections = [
        "gameweekRankings",
        "leaderboards",
        "overallStandings",
      ];

      // Process each gameweek from 1 to current
      for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
        try {
          console.log(`[RECALCULATE] Recalculating standings for gameweek ${gameweek}`);

          // Get all remaining user teams
          const userTeamsSnapshot = await this.db.collection("userTeams").get();

          if (userTeamsSnapshot.empty) {
            console.log(`[WARNING] No user teams found for gameweek ${gameweek} standings`);
            continue;
          }

          const standings = [];
          const safeSeason = season.replace(/\//g, "-");

          // Process each remaining team
          for (const teamDoc of userTeamsSnapshot.docs) {
            try {
              const teamData = teamDoc.data();
              const userId = teamDoc.id;

              // Get user display name
              let userDisplayName = "Unknown User";
              try {
                const userDoc = await this.db.collection("users").doc(userId).get();
                if (userDoc.exists) {
                  const userData = userDoc.data();
                  userDisplayName = userData.displayName || userData.email || "Unknown User";
                }
              } catch (userError) {
                console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
              }

              // Calculate team score for this gameweek from player points
              let totalPoints = 0;
              try {
                const teamScoreService = this.getTeamScoreService();
                const result = await teamScoreService.calculateTeamScore(userId, gameweek, season);
                totalPoints = result && result.data && result.data.teamScore ? result.data.teamScore.totalScore : 0;
                console.log(`[DATA] Calculated team score for ${userId} in gameweek ${gameweek}: ${totalPoints} points`);
              } catch (scoreError) {
                console.log(`[WARNING] Could not calculate team score for ${userId} in gameweek ${gameweek}: ${scoreError.message}`);
                totalPoints = 0;
              }

              // Create team entry
              const teamEntry = {
                userId: userId,
                userDisplayName: userDisplayName,
                teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
                totalPoints: totalPoints || 0,
                gameweek: gameweek,
                season: safeSeason,
                originalSeason: season,
                recalculatedAt: new Date().toISOString(),
              };

              standings.push(teamEntry);
            } catch (error) {
              console.error(`[ERROR] Error processing team ${teamDoc.id} for gameweek ${gameweek}:`, error);
            }
          }

          // Sort standings by total points (descending) and assign ranks
          standings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));
          standings.forEach((standing, index) => {
            standing.rank = index + 1;
          });

          // Update gameweek rankings
          const gameweekDocId = `${gameweek}_${safeSeason}`;
          await this.db.collection("gameweekRankings").doc(gameweekDocId).set({
            gameweek: gameweek,
            season: safeSeason,
            originalSeason: season,
            rankings: standings,
            totalParticipants: standings.length,
            averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + (s.totalPoints || 0), 0) / standings.length : 0,
            updatedAt: FieldValue.serverTimestamp(),
          });

          console.log(`[SUCCESS] Recalculated gameweek ${gameweek} standings: ${standings.length} teams`);
        } catch (error) {
          console.error(`[ERROR] Error recalculating standings for gameweek ${gameweek}:`, error);
        }
      }

      // Update overall standings collections once at the end
      await this.updateOverallStandingsCollections([], 0, currentGameweek, season);

      console.log("[SUCCESS] Completed recalculation of all gameweek standings");
    } catch (error) {
      console.error("[ERROR] Error recalculating all gameweek standings:", error);
    }
  }

  /**
   * Update overall standings collections (leaderboards, overallStandings)
   */
  async updateOverallStandingsCollections(gameweekRankings, gameweek, currentGameweek, season) {
    try {
      const standingsCollections = ["leaderboards", "overallStandings"];
      const safeSeason = season.replace(/\//g, "-");

      for (const collectionName of standingsCollections) {
        try {
          // Get all remaining user teams for season totals
          const userTeamsSnapshot = await this.db.collection("userTeams").get();
          const overallStandings = [];

          for (const teamDoc of userTeamsSnapshot.docs) {
            try {
              const teamData = teamDoc.data();
              const userId = teamDoc.id;

              // Get user display name
              let userDisplayName = "Unknown User";
              try {
                const userDoc = await this.db.collection("users").doc(userId).get();
                if (userDoc.exists) {
                  const userData = userDoc.data();
                  userDisplayName = userData.displayName || userData.email || "Unknown User";
                }
              } catch (userError) {
                console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
              }

              // Get total season points
              let totalSeasonPoints = 0;
              try {
                const seasonTotals = await this.getUserSeasonTotals(userId, season);
                totalSeasonPoints = seasonTotals && seasonTotals.totalPoints ? seasonTotals.totalPoints : 0;
              } catch (totalsError) {
                console.log(`[WARNING] Could not get season totals for ${userId}: ${totalsError.message}`);
                totalSeasonPoints = 0;
              }

              // Create overall team entry
              const overallTeamEntry = {
                userId: userId,
                userDisplayName: userDisplayName,
                teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
                totalPoints: totalSeasonPoints || 0,
                gameweek: currentGameweek,
                season: safeSeason,
                originalSeason: season,
                recalculatedAt: new Date().toISOString(),
              };

              overallStandings.push(overallTeamEntry);
            } catch (error) {
              console.error(`[ERROR] Error processing team ${teamDoc.id} for overall standings:`, error);
            }
          }

          // Sort overall standings by total points (descending) and assign ranks
          overallStandings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));
          overallStandings.forEach((standing, index) => {
            standing.rank = index + 1;
          });

          // Update collection
          const docId = collectionName === "leaderboards" ?
            `overall_${safeSeason}` :
            `${collectionName.replace("Standings", "").toLowerCase()}_${safeSeason}`;

          await this.db.collection(collectionName).doc(docId).set({
            season: safeSeason,
            originalSeason: season,
            standings: overallStandings,
            totalParticipants: overallStandings.length,
            averagePoints: overallStandings.length > 0 ? overallStandings.reduce((sum, s) => sum + (s.totalPoints || 0), 0) / overallStandings.length : 0,
            updatedAt: FieldValue.serverTimestamp(),
          });

          console.log(`[SUCCESS] Updated ${collectionName}: ${overallStandings.length} teams`);
        } catch (error) {
          console.error(`[ERROR] Error updating ${collectionName}:`, error);
        }
      }
    } catch (error) {
      console.error("[ERROR] Error updating overall standings collections:", error);
    }
  }

  /**
   * Recalculate standings for a specific gameweek
   */
  async recalculateGameweekStandings(gameweek, season) {
    try {
      console.log(`[REFRESHING] Recalculating standings for gameweek ${gameweek}`);

      // Get all remaining user teams
      const userTeamsSnapshot = await this.db.collection("userTeams").get();

      if (userTeamsSnapshot.empty) {
        console.log(`[WARNING] No user teams found for gameweek ${gameweek} standings`);
        return;
      }

      const standings = [];
      const safeSeason = season.replace(/\//g, "-");

      // Process each remaining team
      for (const teamDoc of userTeamsSnapshot.docs) {
        try {
          const teamData = teamDoc.data();
          const userId = teamDoc.id;

          // Get user display name
          let userDisplayName = "Unknown User";
          try {
            const userDoc = await this.db.collection("users").doc(userId).get();
            if (userDoc.exists) {
              const userData = userDoc.data();
              userDisplayName = userData.displayName || userData.email || "Unknown User";
            }
          } catch (userError) {
            console.error(`[ERROR] Error fetching user data for ${userId}:`, userError);
          }

          // Get team score for this gameweek
          let totalPoints = 0;
          try {
            const teamScoreService = this.getTeamScoreService();
            const teamScore = await teamScoreService.getTeamScore(userId, gameweek, season);
            totalPoints = teamScore && teamScore.totalScore ? teamScore.totalScore : 0;
          } catch (scoreError) {
            console.log(`[WARNING] Could not get team score for ${userId} in gameweek ${gameweek}: ${scoreError.message}`);
            totalPoints = 0;
          }

          // Create team entry
          const teamEntry = {
            userId: userId,
            userDisplayName: userDisplayName,
            teamName: teamData.teamName || `Team ${userId.substring(0, 8)}`,
            totalPoints: totalPoints || 0,
            gameweek: gameweek,
            season: safeSeason,
            originalSeason: season,
            recalculatedAt: new Date().toISOString(),
          };

          standings.push(teamEntry);
        } catch (error) {
          console.error(`[ERROR] Error processing team ${teamDoc.id} for gameweek ${gameweek}:`, error);
        }
      }

      // Sort standings by total points (descending) and assign ranks
      standings.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));
      standings.forEach((standing, index) => {
        standing.rank = index + 1;
      });

      // Update gameweek rankings
      const gameweekDocId = `${gameweek}_${safeSeason}`;
      await this.db.collection("gameweekRankings").doc(gameweekDocId).set({
        gameweek: gameweek,
        season: safeSeason,
        originalSeason: season,
        rankings: standings,
        totalParticipants: standings.length,
        averagePoints: standings.length > 0 ? standings.reduce((sum, s) => sum + (s.totalPoints || 0), 0) / standings.length : 0,
        updatedAt: FieldValue.serverTimestamp(),
      });

      console.log(`[SUCCESS] Recalculated gameweek ${gameweek} standings: ${standings.length} teams`);
    } catch (error) {
      console.error(`[ERROR] Error recalculating standings for gameweek ${gameweek}:`, error);
    }
  }

  /**
   * Update standings for all completed gameweeks and seasonal rankings
   */
  async updateStandingsForAllCompletedGameweeks() {
    try {
      console.log("[REFRESHING] Updating standings for all completed gameweeks...");

      const GameweekService = require("./GameweekService");
      const gameweekService = new GameweekService();
      const currentGameweek = await gameweekService.getCurrentGameweek();

      console.log(`[INFO] Current gameweek: ${currentGameweek}, updating standings for gameweeks 1-${currentGameweek}`);

      // Update weekly standings
      for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
        try {
          await this.updateStandingsIfNeeded(gameweek);
          console.log(`[SUCCESS] Completed standings update for gameweek ${gameweek}`);
        } catch (error) {
          console.log(`[WARNING] Error updating standings for gameweek ${gameweek}: ${error.message}`);
        }
      }

      // Update seasonal rankings
      console.log("[RANKING] Updating seasonal rankings...");
      await this.calculateSeasonalRankings(appConfig.getCurrentSeasonString());

      console.log("[SUCCESS] Completed standings and seasonal rankings updates for all gameweeks");
    } catch (error) {
      console.error("[ERROR] Error updating standings and rankings for all gameweeks:", error);
    }
  }

  /**
   * Store basic team data immediately for UI availability
   * @param {String} userId - User ID
   * @param {Object} teamData - Team data
   * @param {String} season - Season identifier
   */
  async storeBasicTeamData(userId, teamData, season) {
    try {
      console.log(`[EARLY] Storing basic team data for user: ${userId}`);

      const basicTeamData = {
        userId: userId,
        teamName: teamData.teamName || "My Team",
        formation: teamData.formation || "4-4-2",
        managerName: teamData.managerName || "", // Add managerName to team management stats
        selectedPlayers: teamData.selectedPlayers || [],
        substitutes: teamData.substitutes || [],
        captain: teamData.captain || null,
        viceCaptain: teamData.viceCaptain || null,
        totalTeamValue: teamData.totalTeamValue || 0,
        remainingBudget: teamData.remainingBudget || 0,
        season: season,
        status: "processing", // Indicates data is being computed
        createdAt: FieldValue.serverTimestamp(),
        lastUpdatedAt: FieldValue.serverTimestamp(),

        // Basic team info for immediate display
        teamInfo: {
          playerCount: (teamData.selectedPlayers || []).length,
          substituteCount: (teamData.substitutes || []).length,
          hasFormation: !!(teamData.formation),
          hasCaptain: !!(teamData.captain),
          hasViceCaptain: !!(teamData.viceCaptain),
          isComplete: (teamData.selectedPlayers || []).length === 11 &&
            !!(teamData.formation) &&
            !!(teamData.captain) &&
            !!(teamData.viceCaptain),
        },

        // Placeholder statistics (will be updated by TeamStatisticsService)
        teamStatistics: {
          totalFantasyPoints: 0,
          totalScore: 0,
          averageScore: 0,
          totalPlayers: (teamData.selectedPlayers || []).length,
          positionCount: {},
          topPerformers: [],
          budgetEfficiency: 0,
          formationBalance: 0,
          teamStrength: 0,
          teamPotential: 0,
        },

        // Empty players data (will be populated by TeamStatisticsService)
        playersData: [],

        // Processing status
        processingStatus: {
          teamScoresCalculated: false,
          standingsUpdated: false,
          statisticsComputed: false,
          seasonalRankingsUpdated: false,
        },
      };

      await this.db.collection("teamManagementStats").doc(userId).set(basicTeamData);
      console.log(`[SUCCESS] Basic team data stored for immediate UI availability: ${userId}`);
    } catch (error) {
      console.error(`[ERROR] Error storing basic team data for ${userId}:`, error);
    }
  }

  /**
   * Process queued team deletions (Nightly Cleanup)
   */
  async processDeletedTeamsQueue() {
    try {
      console.log("[CLEANUP] Starting processing of soft-deleted teams queue...");

      const queueSnapshot = await this.db.collection("deletedTeamsQueue")
        .where("status", "==", "pending")
        .limit(50) // Process in batches
        .get();

      if (queueSnapshot.empty) {
        console.log("[CLEANUP] No queued team deletions found");
        return 0;
      }

      console.log(`[CLEANUP] Found ${queueSnapshot.size} teams to delete`);

      let processedCount = 0;
      let errorCount = 0;

      for (const doc of queueSnapshot.docs) {
        const deletionRecord = doc.data();
        const userId = doc.id;

        try {
          console.log(`[CLEANUP] Processing queued deletion for user: ${userId}`);

          // Mark as processing
          await doc.ref.update({
            status: "processing",
            processedAt: FieldValue.serverTimestamp(),
          });

          // Call existing cleanup process
          await this.processUserTeamDeletion({
            userId,
            teamName: deletionRecord.teamName,
            creationGameweek: deletionRecord.creationGameweek,
          });

          // Delete from queue upon success
          await doc.ref.delete();
          processedCount++;
          console.log(`[CLEANUP] Successfully deleted team and removed from queue: ${userId}`);
        } catch (error) {
          console.error(`[ERROR] Failed to process queued deletion for ${userId}:`, error);
          errorCount++;

          // Mark as failed
          await doc.ref.update({
            status: "failed",
            error: error.message,
            failedAt: FieldValue.serverTimestamp(),
          });
        }
      }

      console.log(`[CLEANUP] Completed queue processing: ${processedCount} success, ${errorCount} errors`);

      await this.logProcessingEvent("nightly_team_cleanup_completed", {
        processedCount,
        errorCount,
        status: "success",
      });

      return processedCount;
    } catch (error) {
      console.error("[ERROR] Error processing deleted teams queue:", error);
      throw error;
    }
  }
}

module.exports = RealTimeScoringService;
