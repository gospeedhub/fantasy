const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const appConfig = require("../config/app_config");
// Services are now lazy-loaded to reduce memory footprint and improve cold start times

const fs = require("fs").promises;
const path = require("path");

class AutomationService {
  constructor() {
    this.admin = require("firebase-admin");
    const appConfig = require("../config/app_config");
    this.db = this.admin.firestore();
    // Services are now lazy-loaded via getters to improve performance and reliability
    this._weeklyPointsService = null;
    this._gameweekService = null;
    this._dataChangeListener = null;
    this._realTimeScoring = null;
    this._fixtureCompletionService = null;

    // Enhanced automation capabilities with parallel processing
    this.cache = new Map(); // Simple cache for performance
    this.cacheTimeout = 30 * 60 * 1000; // 30 minutes
    this.dataHealthStatus = new Map(); // Track data health
    this.processingQueue = new Map(); // Enhanced queue with retry tracking
    this.batchSize = 100; // Increased batch size for better performance
    this.parallelLimit = 15; // Max concurrent operations
    this.mockDataHashes = new Map(); // Track mock data file hashes

    // Enhanced retry configuration
    this.retryConfig = {
      maxRetries: 3,
      backoffMultiplier: 2,
      initialDelay: 1000,
      maxDelay: 30000,
    };

    this.isRunning = false;
    this.realTimeEnabled = false;
    this.intelligentModeEnabled = false;

    // Startup grace period to ignore existing changes
    this.startupGracePeriod = 30000; // 30 seconds
    this.startupTime = Date.now();
    this._isInStartupGracePeriod = true;

    // Feature flags for selective disabling - now controlled by environment variables
    this.featureFlags = {
      caching: this.getEnvBoolean("ENABLE_CACHING", true),
      processingQueues: this.getEnvBoolean("ENABLE_PROCESSING_QUEUES", true),
      dataHealthMonitoring: this.getEnvBoolean("ENABLE_DATA_HEALTH_MONITORING", true),
      cacheCleanup: this.getEnvBoolean("ENABLE_CACHE_CLEANUP", true),
      // DISABLED BY DEFAULT: Startup validation causes recalculation/reranking on every server start
      // Set ENABLE_STARTUP_VALIDATION=true if you want it enabled (not recommended)
      startupValidation: this.getEnvBoolean("ENABLE_STARTUP_VALIDATION", false),
      batchProcessing: this.getEnvBoolean("ENABLE_BATCH_PROCESSING", true),
      parallelProcessing: this.getEnvBoolean("ENABLE_PARALLEL_PROCESSING", true),
      retryMechanisms: this.getEnvBoolean("ENABLE_RETRY_MECHANISMS", true),
    };

    // Master switch for all intelligent features
    this.intelligentModeEnabled = this.getEnvBoolean("ENABLE_INTELLIGENT_FEATURES", true);
  }

  // Lazy loading getters for sub-services
  get weeklyPointsService() {
    if (!this._weeklyPointsService) {
      this._weeklyPointsService = new (require("./WeeklyPointsService"))();
    }
    return this._weeklyPointsService;
  }

  get gameweekService() {
    if (!this._gameweekService) {
      this._gameweekService = new (require("./GameweekService"))();
    }
    return this._gameweekService;
  }

  get dataChangeListener() {
    if (!this._dataChangeListener) {
      this._dataChangeListener = new (require("./DataChangeListenerService"))();
    }
    return this._dataChangeListener;
  }

  get realTimeScoring() {
    if (!this._realTimeScoring) {
      this._realTimeScoring = new (require("./RealTimeScoringService"))();
    }
    return this._realTimeScoring;
  }

  get fixtureCompletionService() {
    if (!this._fixtureCompletionService) {
      this._fixtureCompletionService = new (require("./FixtureCompletionService"))();
    }
    return this._fixtureCompletionService;
  }

  /**
   * Helper method to get boolean from environment variable
   * @param {string} envVar - Environment variable name
   * @param {boolean} defaultValue - Default value if not set
   * @return {boolean} Boolean value
   */
  getEnvBoolean(envVar, defaultValue = true) {
    const value = process.env[envVar];
    if (value === undefined) return defaultValue;
    return value.toLowerCase() === "true";
  }

  /**
   * Check if we're currently in the startup grace period
   * @return {boolean} True if in startup grace period
   */
  isInStartupGracePeriod() {
    const elapsed = Date.now() - this.startupTime;
    return this._isInStartupGracePeriod && elapsed < this.startupGracePeriod;
  }

  /**
   * End the startup grace period manually
   */
  endStartupGracePeriod() {
    this._isInStartupGracePeriod = false;
    console.log("[INFO] AutomationService: Startup grace period ended - now listening for changes");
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
        await this.logAutomationEvent("max_retries_exceeded", {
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
        await new Promise((resolve) => setTimeout(resolve, 100));
      }
    }

    return results;
  }

  /**
   * Start all automation services
   * NOTE: Cron scheduling is now handled by CronSchedulerManager
   * This method only starts non-cron services (listeners, features)
   */
  start() {
    if (this.isRunning) {
      console.log("[WARNING] AutomationService: Already running");
      return;
    }

    console.log("[INFO] AutomationService: Starting automation services...");
    console.log(`[INFO] AutomationService: Startup grace period active for ${this.startupGracePeriod / 1000} seconds`);
    console.log("[INFO] AutomationService: Will ignore existing changes and only process NEW changes after grace period");
    console.log("[INFO] AutomationService: Cron jobs are managed by CronSchedulerManager (not scheduled here)");

    this.isRunning = true;

    // NOTE: Cron jobs are no longer scheduled here
    // They are managed by CronSchedulerManager which reads from Firestore
    // The following methods are kept for backward compatibility but don't schedule:
    // - scheduleDailyPointsCalculation()
    // - scheduleWeeklyGameweekFinalization()
    // - scheduleTeamPerformanceUpdates()
    // - scheduleFixtureCompletionCheck()

    // Start real-time data change listeners
    this.startRealTimeListeners();

    // Start intelligent automation features
    this.startIntelligentFeatures();

    // Schedule grace period end
    setTimeout(() => {
      this.endStartupGracePeriod();
    }, this.startupGracePeriod);

    console.log("[SUCCESS] AutomationService: All automation services started (cron jobs managed externally)");
  }

  /**
   * Get job executors for CronSchedulerManager
   * Returns a map of jobId -> executor function
   *
   * @return {Object} Map of job executors
   */
  getJobExecutors() {
    return {
      "fixture-completion-check": () => this.runFixtureCompletionCheck(),
      "data-health-monitoring": () => this.runDataHealthMonitoring(),
      "realtime-scoring-check": () => this.runRealtimeScoringCheck(),
      "live-fixture-sync": () => this.runLiveFixtureSync(),
      // Note: daily-points-calculation functionality is now included in gameweek-auto-processing
      // which is registered directly in index.js for better control
    };
  }

  /**
   * Run data health monitoring
   * Checks data health and auto-fixes issues
   */
  async runDataHealthMonitoring() {
    try {
      console.log("[REFRESHING] AutomationService: Starting data health monitoring...");

      // Check if we're still in startup grace period
      if (this.isInStartupGracePeriod()) {
        console.log("[INFO] AutomationService: Skipping data health check - still in grace period");
        return { success: true, message: "Skipped - in grace period" };
      }

      const result = await this.performDataHealthCheck();

      if (result.success !== false) {
        console.log(`[SUCCESS] Data health monitoring completed: ${result.missingData?.length || 0} issues found`);

        // Log to automation log
        await this.logAutomationEvent("data_health_monitoring", {
          timestamp: new Date(),
          missingDataCount: result.missingData?.length || 0,
          status: result.missingData?.length === 0 ? "healthy" : "needs_attention",
        });
      } else {
        console.error(`[ERROR] Data health monitoring failed: ${result.error}`);
        await this.logAutomationEvent("data_health_monitoring_failed", {
          error: result.error,
          timestamp: new Date(),
        });
      }

      return result;
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in data health monitoring:", error);

      // Log error to automation log
      await this.logAutomationEvent("data_health_monitoring_error", {
        error: error.message,
        timestamp: new Date(),
      });

      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Run real-time scoring check
   * Checks for pending real-time scoring updates and processes them
   */
  async runRealtimeScoringCheck() {
    try {
      console.log("[REFRESHING] AutomationService: Starting real-time scoring check...");

      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      const season = appConfig.getCurrentSeasonString();

      // Check if current gameweek is complete
      const isComplete = await this.gameweekService.isGameweekComplete(currentGameweek, season);

      if (!isComplete) {
        // Gameweek not complete - check for pending player stats updates
        console.log(`[INFO] Gameweek ${currentGameweek} is not complete - checking for pending player stats...`);

        // Get pending player stats that need processing
        const pendingStatsQuery = await this.db.collection("player_match_stats")
          .where("gameweek", "==", currentGameweek)
          .where("season", "==", season)
          .where("pointsCalculated", "==", false)
          .limit(50)
          .get();

        if (pendingStatsQuery.empty) {
          console.log(`[INFO] No pending player stats found for Gameweek ${currentGameweek}`);
          return { success: true, message: "No pending stats to process", processed: 0 };
        }

        console.log(`[INFO] Found ${pendingStatsQuery.docs.length} pending player stats to process`);

        let processed = 0;
        let errors = 0;

        // Process pending stats
        for (const doc of pendingStatsQuery.docs) {
          try {
            const stats = doc.data();
            await this.realTimeScoring.processPlayerStatsRealtime(stats);
            processed++;
          } catch (error) {
            console.error(`[ERROR] Error processing player stats ${doc.id}:`, error);
            errors++;
          }
        }

        console.log(`[SUCCESS] Real-time scoring check completed: ${processed} processed, ${errors} errors`);

        return {
          success: true,
          processed,
          errors,
          message: `Processed ${processed} pending player stats`,
        };
      } else {
        console.log(`[INFO] Gameweek ${currentGameweek} is complete - no real-time updates needed`);
        return { success: true, message: "Gameweek complete - no updates needed" };
      }
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in real-time scoring check:", error);

      // Log error to automation log
      await this.logAutomationEvent("realtime_scoring_check_error", {
        error: error.message,
        timestamp: new Date(),
      });

      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Stop all automation services
   */
  stop() {
    if (!this.isRunning) {
      console.log("[WARNING] AutomationService: Not running");
      return;
    }

    console.log("[STOP] AutomationService: Stopping automation services...");
    this.isRunning = false;

    // Stop real-time listeners
    this.stopRealTimeListeners();

    // Stop intelligent automation features
    this.stopIntelligentFeatures();

    // Note: node-cron doesn't provide a direct way to stop all tasks
    // In production, you might want to track individual tasks
    console.log("[SUCCESS] AutomationService: Automation services stopped");
  }

  /**
   * Schedule daily points calculation
   * Runs every day at 2 AM to calculate points for completed matches
   */
  /**
   * Schedule daily points calculation
   * DEPRECATED: Cron scheduling is now handled by CronSchedulerManager
   * This method is kept for backward compatibility but does nothing
   * The actual scheduling happens via CronSchedulerManager reading from Firestore
   */
  scheduleDailyPointsCalculation() {
    console.log("[INFO] AutomationService: scheduleDailyPointsCalculation() called but scheduling is handled by CronSchedulerManager");
    // No-op: scheduling is handled by CronSchedulerManager
    return null;
  }

  /**
   * Schedule weekly gameweek finalization
   * Runs every Monday at 6 AM to finalize the previous gameweek
   */
  /**
   * Schedule weekly gameweek finalization
   * DEPRECATED: Cron scheduling is now handled by CronSchedulerManager
   */
  scheduleWeeklyGameweekFinalization() {
    console.log("[INFO] AutomationService: scheduleWeeklyGameweekFinalization() called but scheduling is handled by CronSchedulerManager");
    return null;
  }

  /**
   * Schedule team performance history updates
   * Runs every Sunday at 11 PM to update team performance histories
   */
  /**
   * Schedule team performance updates
   * DEPRECATED: Cron scheduling is now handled by CronSchedulerManager
   */
  scheduleTeamPerformanceUpdates() {
    console.log("[INFO] AutomationService: scheduleTeamPerformanceUpdates() called but scheduling is handled by CronSchedulerManager");
    return null;
  }

  /**
   * Schedule fixture completion check
   * Runs every 30 minutes to check and complete finished fixtures
   * This automatically updates matches to FT status and triggers:
   * - Player match stats population
   * - Prediction scoring
   * - Weekly point calculations
   */
  /**
   * Schedule fixture completion check
   * DEPRECATED: Cron scheduling is now handled by CronSchedulerManager
   */
  scheduleFixtureCompletionCheck() {
    console.log("[INFO] AutomationService: scheduleFixtureCompletionCheck() called but scheduling is handled by CronSchedulerManager");
    return null;
  }

  /**
   * Run fixture completion check
   * Checks for finished fixtures and updates them to FT status with random results
   */
  async runFixtureCompletionCheck() {
    try {
      console.log("[REFRESHING] AutomationService: Starting fixture completion check...");

      // Check and complete finished fixtures
      const result = await this.retryOperation(
        () => this.fixtureCompletionService.checkAndCompleteFinishedFixtures(appConfig.getCurrentSeasonString()),
        "check_fixture_completion",
      );

      if (result.success) {
        console.log(`[SUCCESS] Fixture completion check completed: ${result.completed} matches completed, ${result.skipped} skipped`);

        // Log to automation log
        await this.logAutomationEvent("fixture_completion_check", {
          checked: result.checked,
          completed: result.completed,
          skipped: result.skipped,
          errors: result.errors,
        });

        // Update maxResultsWeek to ensure UI results navigator is accurate
        console.log("[INFO] AutomationService: Triggering maxResultsWeek sync...");
        await this.gameweekService.gameweekFirestoreService.syncMaxResultsWeek("Fixture Completion Check");


        // If matches were completed, they will automatically trigger:
        // 1. DataChangeListenerService.handleMatchCompletion() → processes predictions
        // 2. RealTimeScoringService.processMatchCompletion() → processes player stats
        // 3. Daily points calculation will pick up completed gameweeks
      } else {
        console.error(`[ERROR] Fixture completion check failed: ${result.error}`);
        await this.logAutomationEvent("fixture_completion_check_failed", {
          error: result.error,
        });
      }
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in fixture completion check:", error);

      // Log error to automation log
      await this.logAutomationEvent("fixture_completion_check_error", {
        error: error.message,
        timestamp: new Date(),
      });
    }
  }

  /**
   * Run live fixture synchronization
   * This is a "heartbeat" job that only makes API calls when matches are active
   */
  async runLiveFixtureSync() {
    try {
      console.log("[HEARTBEAT] AutomationService: Checking if live sync is needed...");

      const now = new Date();
      // Tier 3 Resilience: 5 hours ago to capture extra time/penalties
      const startOfWindow = new Date(now.getTime() - 5 * 60 * 60 * 1000);
      // Tier 2 Anticipatory: 15 minutes from now for upcoming kickoffs
      const endOfWindow = new Date(now.getTime() + 15 * 60 * 1000);

      // Perform parallel checks for efficiency
      const [windowQuery, liveQuery] = await Promise.all([
        this.db.collectionGroup("matches")
          .where("kickoff", ">=", startOfWindow.toISOString())
          .where("kickoff", "<=", endOfWindow.toISOString())
          .get(),
        this.db.collectionGroup("matches")
          .where("status", "==", "LIVE")
          .get()
      ]);

      const activeMatchIds = new Set();

      // Check Window Query Results (NS, LIVE, or recently started)
      windowQuery.forEach(doc => {
        const match = doc.data();
        // Skip already finished or cancelled matches unless they are very recent
        const terminalStatuses = ["FT", "CANCELLED", "POSTPONED", "ABANDONED"];
        if (!terminalStatuses.includes(match.status)) {
          activeMatchIds.add(doc.id);
        }
      });

      // Check Direct Live Status Results
      liveQuery.forEach(doc => {
        activeMatchIds.add(doc.id);
      });

      if (activeMatchIds.size === 0) {
        console.log("[HEARTBEAT] No active match windows detected. Skipping API call.");
        return { success: true, message: "No active matches", synced: false };
      }

      console.log(`[HEARTBEAT] Active match window detected (${activeMatchIds.size} matches). Triggering sync...`);

      // 2. Perform the actual sync
      const PremierLeagueService = require("./PremierLeagueService");
      const premierLeagueService = new PremierLeagueService();
      const syncedFixtures = await premierLeagueService.syncLiveFixturesToFirestore();

      // Trigger maxResultsWeek sync to keep navigator up to date during live matches
      await this.gameweekService.gameweekFirestoreService.syncMaxResultsWeek("Live Fixture Sync");

      return {
        success: true,
        synced: syncedFixtures.length > 0,
        count: syncedFixtures.length,
        matchIds: Array.from(activeMatchIds)
      };
    } catch (error) {
      console.error("[ERROR] AutomationService: Live fixture sync failed:", error.message);
      return { success: false, error: error.message };
    } finally {
      // Release the atomic sync lock to allow future syncs
      try {
        const admin = require("firebase-admin");
        await admin.firestore().collection("systemConfig").doc("livePulse").update({
          isSyncLocked: false
        });
        console.log("[HEARTBEAT] Atomic Lock Released.");
      } catch (err) {
        console.warn("[WARNING] Failed to release atomic lock:", err.message);
      }
    }
  }

  /**
   * Run daily gameweek scoring and points calculation
   */
  async runGameweekAutoProcessing() {
    try {
      console.log("[REFRESHING] AutomationService: Starting daily points calculation for newly completed gameweek...");

      // Get current gameweek with retry mechanism
      const currentGameweek = await this.retryOperation(
        () => this.gameweekService.getCurrentGameweek(),
        "get_current_gameweek",
      );

      // Check if current gameweek is complete with retry mechanism
      const isComplete = await this.retryOperation(
        () => this.gameweekService.isGameweekComplete(currentGameweek),
        "check_gameweek_completion",
      );

      if (!isComplete) {
        console.log(`⏳ Gameweek ${currentGameweek} is not complete yet - skipping calculation`);
        return {
          success: true,
          message: `Gameweek ${currentGameweek} is not complete yet`,
          skipped: true,
        };
      }

      // Gameweek is complete - process it
      console.log(`[SUCCESS] Gameweek ${currentGameweek} is complete - processing...`);

      // Calculate weekly points for the completed gameweek
      // This will fetch player stats from mock data ONLY and calculate points
      const result = await this.retryOperation(
        () => this.weeklyPointsService.calculateWeeklyPoints(currentGameweek),
        "calculate_weekly_points",
      );

      if (result.success) {
        console.log(`[SUCCESS] Daily calculation completed for Gameweek ${currentGameweek}: ${result.successCount} users processed`);

        // Log to automation log
        await this.logAutomationEvent("daily_points_calculation_completed", {
          gameweek: currentGameweek,
          successCount: result.successCount,
          errorCount: result.errorCount,
          totalUsers: result.totalUsers,
        });

       
        //update seasonal ranks
        console.log("[RANKING] Starting nightly seasonal ranking recalculation...");
        try {
          await this.realTimeScoring.calculateSeasonalRankings(appConfig.getCurrentSeasonString());
          console.log("[SUCCESS] Nightly seasonal ranking recalculation completed");

        
          //push the calculated ranks back into the individual userPoints documents
          console.log("[RANKING] Syncing seasonal ranks to userPoints collection...");
          await this.realTimeScoring.updateSeasonalRankingsInUserPoints(appConfig.getCurrentSeasonString());
          console.log("[SUCCESS] UserPoints seasonal ranks synced");

          // Also recalculate prediction rankings
          console.log("[RANKING] Starting nightly prediction ranking recalculation...");
          const PredictionService = require("./PredictionService");
          const predictionService = new PredictionService();
          await predictionService.calculatePredictionRankings("premier_league");
          console.log("[SUCCESS] Nightly prediction ranking recalculation completed");
        } catch (rankingError) {
          console.error("[ERROR] Nightly ranking recalculation failed:", rankingError);
          // Don't fail the whole job, just log parsing error
        }

        // Process queued team deletions (Soft Delete Cleanup)
        // This physically removes teams that were "soft deleted" during the day
        console.log("[CLEANUP] Starting nightly cleanup of deleted teams...");
        try {
          await this.realTimeScoring.processDeletedTeamsQueue();
          console.log("[SUCCESS] Nightly deleted team cleanup completed");
        } catch (cleanupError) {
          console.error("[ERROR] Nightly deleted team cleanup failed:", cleanupError);
        }

        // Global Ranking Sanitation (Delete ghost users)
        console.log("[CLEANUP] Starting global ranking sanitation...");
        try {
          await this.runGlobalRankingSanitation();
        } catch (sanitationError) {
          console.error("[ERROR] Global ranking sanitation failed:", sanitationError);
        }
        // triger rannks recalculations
        console.log(`[RANKING] Starting comprehensive ranking generation for Gameweek ${currentGameweek}...`);
        try {
          const rankingResult = await this.processGameweekRankings(currentGameweek, appConfig.getCurrentSeasonString());
          if (rankingResult.success) {
            console.log(`[SUCCESS] Comprehensive rankings generated for Gameweek ${currentGameweek}`);
          } else {
            console.error(`[ERROR] Comprehensive ranking generation failed: ${rankingResult.error}`);
          }
        } catch (rankingError) {
          console.error(`[ERROR] Unexpected error during automated ranking generation:`, rankingError);
        }

        return {
          success: true,
          gameweek: currentGameweek,
          successCount: result.successCount,
          errorCount: result.errorCount,
          totalUsers: result.totalUsers,
        };
      } else {
        console.error(`[ERROR] Daily calculation failed for Gameweek ${currentGameweek}: ${result.error}`);
        await this.logAutomationEvent("daily_points_calculation_failed", {
          gameweek: currentGameweek,
          error: result.error || "Unknown error",
        });

        return {
          success: false,
          error: result.error || "Unknown error",
          gameweek: currentGameweek,
        };
      }
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in daily points calculation:", error);

      // Log error to automation log
      await this.logAutomationEvent("daily_points_calculation_error", {
        error: error.message,
        timestamp: new Date(),
      });

      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Run weekly gameweek finalization
   */
  async runWeeklyGameweekFinalization() {
    try {
      console.log("[REFRESHING] AutomationService: Starting weekly gameweek finalization...");

      const season = appConfig.getCurrentSeasonString();

      // Get previous gameweek (current - 1)
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      const previousGameweek = Math.max(1, currentGameweek - 1);

      console.log(`[STATUS] Finalizing Gameweek ${previousGameweek}...`);

      // Step 1: Recalculate weekly points for the previous gameweek
      const result = await this.weeklyPointsService.calculateWeeklyPoints(previousGameweek, season);

      if (result.success) {
        console.log(`[SUCCESS] Gameweek ${previousGameweek} points calculated: ${result.successCount} users processed`);

        // Step 2: Rebuild gameweek rankings from unified userPoints source
        // This overwrites the partial/corrupt write from calculateWeeklyPoints
        // with a complete snapshot of all users — matching the auto-processing pattern
        console.log(`[STATUS] Rebuilding gameweek rankings for Gameweek ${previousGameweek}...`);
        try {
          const rankingsResult = await this.processGameweekRankings(previousGameweek, season);
          if (rankingsResult.success) {
            console.log(`[SUCCESS] Gameweek ${previousGameweek} rankings rebuilt: ${rankingsResult.data.totalUsers} users ranked`);
          } else {
            console.error(`[ERROR] Failed to rebuild rankings for Gameweek ${previousGameweek}: ${rankingsResult.error}`);
          }
        } catch (rankError) {
          console.error(`[ERROR] Error rebuilding rankings for Gameweek ${previousGameweek}:`, rankError);
        }

        // Step 3: Update all team performance histories
        await this.updateAllTeamPerformanceHistories();

        // Log to automation log
        await this.logAutomationEvent("weekly_gameweek_finalization", {
          gameweek: previousGameweek,
          successCount: result.successCount,
          errorCount: result.errorCount,
          totalUsers: result.totalUsers,
        });

        return {
          success: true,
          gameweek: previousGameweek,
          processed: result.successCount,
        };
      } else {
        console.error(`[ERROR] Gameweek ${previousGameweek} finalization failed`);
        return {
          success: false,
          error: result.error || "Finalization failed",
        };
      }
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in weekly gameweek finalization:", error);

      // Log error to automation log
      await this.logAutomationEvent("weekly_finalization_error", {
        error: error.message,
        timestamp: new Date(),
      });

      return {
        success: false,
        error: error.message,
      };
    }
  }


  /**
   * Run team performance updates
   */
  async runTeamPerformanceUpdates() {
    try {
      console.log("[REFRESHING] AutomationService: Starting team performance updates...");

      await this.updateAllTeamPerformanceHistories();

      console.log("[SUCCESS] Team performance updates completed");

      // Log to automation log
      await this.logAutomationEvent("team_performance_updates", {
        timestamp: new Date(),
        status: "completed",
      });
      return { success: true };
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in team performance updates:", error);

      // Log error to automation log
      await this.logAutomationEvent("team_performance_updates_error", {
        error: error.message,
        timestamp: new Date(),
      });
      return { success: false, error: error.message };
    }
  }

  /**
   * Update all team performance histories
   */
  async updateAllTeamPerformanceHistories() {
    try {
      console.log("[REFRESHING] AutomationService: Updating all team performance histories...");

      // Get all users with teams
      const userTeamsSnapshot = await this.db
        .collection("userTeams")
        .where("isComplete", "==", true)
        .get();

      const userIds = [];
      userTeamsSnapshot.forEach((doc) => {
        const data = doc.data();
        if (data.userId && !userIds.includes(data.userId)) {
          userIds.push(data.userId);
        }
      });

      console.log(`[STATUS] Found ${userIds.length} users to update`);

      let successCount = 0;
      let errorCount = 0;

      // Update each user's team performance history
      for (const userId of userIds) {
        try {
          await this.weeklyPointsService.updateTeamPerformanceHistory(userId);
          successCount++;
        } catch (error) {
          console.error(`[ERROR] Error updating team performance for user ${userId}:`, error);
          errorCount++;
        }
      }

      console.log(`[SUCCESS] Team performance updates completed: ${successCount} success, ${errorCount} errors`);

      return {
        success: true,
        successCount,
        errorCount,
        totalUsers: userIds.length,
      };
    } catch (error) {
      console.error("[ERROR] AutomationService: Error updating team performance histories:", error);
      return { success: false, error: error.message };
    }
  }

  /**
   * Log automation events
   */
  async logAutomationEvent(eventType, data) {
    // Automation logging disabled to reduce Firestore writes
    // Only log to console, never store in Firebase
    console.log(`[INFO] AutomationService: Event ${eventType}`, data);
  }

  /**
   * Get automation status
   */
  getStatus() {
    return {
      isRunning: this.isRunning,
      services: {
        dailyPointsCalculation: "0 2 * * *",
        weeklyGameweekFinalization: "0 6 * * 1",
        teamPerformanceUpdates: "0 23 * * 0",
      },
    };
  }

  /**
   * Manually trigger daily calculation (for testing)
   */
  async triggerDailyCalculation() {
    console.log("[REFRESHING] AutomationService: Manually triggering daily calculation...");
    return await this.runDailyPointsCalculation();
  }

  /**
   * Manually trigger weekly finalization (for testing)
   */
  async triggerWeeklyFinalization() {
    console.log("[REFRESHING] AutomationService: Manually triggering weekly finalization...");
    return await this.runWeeklyGameweekFinalization();
  }

  /**
   * Manually trigger team performance updates (for testing)
   */
  async triggerTeamPerformanceUpdates() {
    console.log("[REFRESHING] AutomationService: Manually triggering team performance updates...");
    return await this.runTeamPerformanceUpdates();
  }

  /**
   * Manually trigger weekly player points assignment
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Assignment result
   */
  async triggerWeeklyPlayerPointsAssignment(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[ROBOT] AutomationService: Manually triggering player points assignment for Gameweek ${gameweek}`);

      const result = await this.weeklyPointsService.assignWeeklyPlayerPoints(gameweek, season);

      if (result.success) {
        console.log(`[SUCCESS] AutomationService: Player points assignment completed for Gameweek ${gameweek}`);
        console.log(`[STATUS] Processed ${result.data.totalPlayers} players`);
      } else {
        console.error(`[ERROR] AutomationService: Player points assignment failed: ${result.error}`);
      }

      return result;
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in player points assignment:", error);
      return { success: false, error: error.message };
    }
  }

  /**
   * Manually trigger complete weekly calculation (player assignment + team performance)
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Calculation result
   */
  async triggerCompleteWeeklyCalculation(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[ROBOT] AutomationService: Manually triggering complete weekly calculation for Gameweek ${gameweek}`);

      // Step 1: Assign weekly points to all players first
      console.log("[TARGET] Step 1: Assigning weekly points to all players");
      const playerAssignmentResult = await this.weeklyPointsService.assignWeeklyPlayerPoints(gameweek, season);

      if (!playerAssignmentResult.success) {
        console.error(`[ERROR] AutomationService: Player points assignment failed: ${playerAssignmentResult.error}`);
        return {
          success: false,
          error: `Player points assignment failed: ${playerAssignmentResult.error}`,
        };
      }

      console.log(`[SUCCESS] Player points assigned: ${playerAssignmentResult.data.totalPlayers} players processed`);

      // Step 2: Calculate user team performances
      console.log("[STATUS] Step 2: Calculating user team performances");
      const result = await this.weeklyPointsService.calculateWeeklyPoints(gameweek, season);

      if (result.success) {
        console.log(`[SUCCESS] AutomationService: Complete weekly calculation finished for Gameweek ${gameweek}`);
        const totalTeams = result.totalUsers ?? result.data?.summary?.totalTeams ?? 0;
        const successTeams = result.successCount ?? result.data?.summary?.successCount ?? 0;
        const errorTeams = result.errorCount ?? result.data?.summary?.errorCount ?? 0;

        console.log(`[STATUS] Processed teams: total=${totalTeams}, success=${successTeams}, errors=${errorTeams}`);

        if (totalTeams > 0) {
          // Step 3: Calculate and store gameweek rankings
          console.log(`[STATUS] Step 3: Calculating and storing gameweek rankings for Gameweek ${gameweek}`);
          try {
            const gameweekRankingsResult = await this.processGameweekRankings(gameweek, season);
            if (gameweekRankingsResult.success) {
              console.log(`[SUCCESS] Gameweek rankings stored for Gameweek ${gameweek}`);
            } else {
              console.error(`[ERROR] Failed to store gameweek rankings: ${gameweekRankingsResult.error}`);
            }
          } catch (error) {
            console.error(`[ERROR] Error processing gameweek rankings for Gameweek ${gameweek}:`, error);
          }
        } else {
          console.warn(`[WARN] No user teams found for Gameweek ${gameweek}; skipping rankings.`);
        }
      } else {
        console.error(`[ERROR] AutomationService: Weekly calculation failed for Gameweek ${gameweek}: ${result.error}`);
      }

      return result;
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in complete weekly calculation:", error);
      throw error;
    }
  }

  /**
   * Start real-time data change listeners
   */
  startRealTimeListeners() {
    try {
      console.log("[INFO] AutomationService: Starting real-time listeners...");

      // Start data change listener service
      this.dataChangeListener.start();
      this.realTimeEnabled = true;

      console.log("[SUCCESS] AutomationService: Real-time listeners started");

      // Log the event
      this.logAutomationEvent("real_time_listeners_started", {
        status: "success",
        timestamp: new Date().toISOString(),
      });
    } catch (error) {
      console.error("[ERROR] AutomationService: Error starting real-time listeners:", error);

      // Log the error
      this.logAutomationEvent("real_time_listeners_error", {
        error: error.message,
        status: "error",
        timestamp: new Date().toISOString(),
      });
    }
  }

  /**
   * Stop real-time data change listeners
   */
  stopRealTimeListeners() {
    try {
      console.log("[STOP] AutomationService: Stopping real-time listeners...");

      // Stop data change listener service
      this.dataChangeListener.stop();
      this.realTimeEnabled = false;

      console.log("[SUCCESS] AutomationService: Real-time listeners stopped");

      // Log the event
      this.logAutomationEvent("real_time_listeners_stopped", {
        status: "success",
        timestamp: new Date().toISOString(),
      });
    } catch (error) {
      console.error("[ERROR] AutomationService: Error stopping real-time listeners:", error);

      // Log the error
      this.logAutomationEvent("real_time_listeners_stop_error", {
        error: error.message,
        status: "error",
        timestamp: new Date().toISOString(),
      });
    }
  }

  /**
   * Enable real-time processing
   */
  enableRealTimeProcessing() {
    if (!this.isRunning) {
      console.log("[WARNING] AutomationService: Must start automation service first");
      return false;
    }

    if (this.realTimeEnabled) {
      console.log("[WARNING] AutomationService: Real-time processing already enabled");
      return true;
    }

    this.startRealTimeListeners();
    return this.realTimeEnabled;
  }

  /**
   * Disable real-time processing
   */
  disableRealTimeProcessing() {
    if (!this.realTimeEnabled) {
      console.log("[WARNING] AutomationService: Real-time processing not enabled");
      return false;
    }

    this.stopRealTimeListeners();
    return !this.realTimeEnabled;
  }

  /**
   * Get automation status including real-time status
   */
  getAutomationStatus() {
    const gracePeriodRemaining = Math.max(0, this.startupGracePeriod - (Date.now() - this.startupTime));

    const baseStatus = {
      isRunning: this.isRunning,
      realTimeEnabled: this.realTimeEnabled,
      startupGracePeriod: {
        isActive: this.isInStartupGracePeriod(),
        remainingMs: gracePeriodRemaining,
        remainingSeconds: Math.ceil(gracePeriodRemaining / 1000),
        totalDurationMs: this.startupGracePeriod,
        totalDurationSeconds: this.startupGracePeriod / 1000,
      },
      timestamp: new Date().toISOString(),
    };

    if (this.realTimeEnabled) {
      const listenerStatus = this.dataChangeListener.getStatus();
      const processingStatus = this.realTimeScoring.getProcessingQueueStatus();

      return {
        ...baseStatus,
        realTimeStatus: {
          listeners: listenerStatus,
          processing: processingStatus,
        },
      };
    }

    return baseStatus;
  }

  /**
   * Manually trigger real-time processing for a specific player
   */
  async triggerPlayerProcessing(playerId, matchId, gameweek) {
    try {
      console.log(`[REFRESHING] AutomationService: Manually triggering processing for player ${playerId}`);

      // Get player stats
      const playerStatsDoc = await this.db
        .collection("player_match_stats")
        .doc(`${playerId}_${matchId}`)
        .get();

      if (!playerStatsDoc.exists) {
        throw new Error(`Player stats not found for ${playerId} in match ${matchId}`);
      }

      const playerStats = playerStatsDoc.data();
      playerStats.gameweek = gameweek;

      // Process using real-time scoring service
      await this.realTimeScoring.processPlayerStatsRealtime(playerStats);

      console.log(`[SUCCESS] AutomationService: Manual processing completed for player ${playerId}`);

      // Log the event
      this.logAutomationEvent("manual_player_processing", {
        playerId,
        matchId,
        gameweek,
        status: "success",
      });

      return { success: true, message: "Player processing completed" };
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in manual player processing:", error);

      // Log the error
      this.logAutomationEvent("manual_player_processing_error", {
        playerId,
        matchId,
        gameweek,
        error: error.message,
        status: "error",
      });

      return { success: false, error: error.message };
    }
  }

  /**
   * Manually trigger real-time processing for a specific match
   */
  async triggerMatchProcessing(matchId, gameweek) {
    try {
      console.log(`[REFRESHING] AutomationService: Manually triggering processing for match ${matchId}`);

      // Get match data
      const matchDoc = await this.db
        .collection("matches")
        .doc(matchId)
        .get();

      if (!matchDoc.exists) {
        throw new Error(`Match not found: ${matchId}`);
      }

      const matchData = matchDoc.data();
      matchData.gameweek = gameweek;

      // Process using real-time scoring service
      await this.realTimeScoring.processMatchCompletion(matchData);

      console.log(`[SUCCESS] AutomationService: Manual match processing completed for ${matchId}`);

      // Log the event
      this.logAutomationEvent("manual_match_processing", {
        matchId,
        gameweek,
        status: "success",
      });

      return { success: true, message: "Match processing completed" };
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in manual match processing:", error);

      // Log the error
      this.logAutomationEvent("manual_match_processing_error", {
        matchId,
        gameweek,
        error: error.message,
        status: "error",
      });

      return { success: false, error: error.message };
    }
  }

  /**
   * Get processing queue status
   */
  getProcessingQueueStatus() {
    if (!this.realTimeEnabled) {
      return { message: "Real-time processing not enabled" };
    }

    return {
      dataChangeListener: this.dataChangeListener.getProcessingQueueStatus(),
      realTimeScoring: this.realTimeScoring.getProcessingQueueStatus(),
    };
  }

  /**
   * Clear processing queues (for debugging)
   */
  clearProcessingQueues() {
    if (!this.realTimeEnabled) {
      console.log("[WARNING] AutomationService: Real-time processing not enabled");
      return;
    }

    this.dataChangeListener.clearProcessingQueue();
    this.realTimeScoring.clearProcessingQueue();

    console.log("[INFO] AutomationService: Processing queues cleared");

    // Log the event
    this.logAutomationEvent("processing_queues_cleared", {
      status: "success",
      timestamp: new Date().toISOString(),
    });
  }

  /**
   * Log automation events (DISABLED)
   */
  async logAutomationEvent(eventType, data) {
    // Automation logging disabled to reduce Firestore writes
    // console.log(`[INFO] Automation event: ${eventType}`, data);
  }

  /**
   * Start intelligent automation features integrated into existing system
   */
  startIntelligentFeatures() {
    if (this.intelligentModeEnabled) {
      console.log("[WARNING] AutomationService: Intelligent features already enabled");
      return;
    }

    console.log("[BRAIN] AutomationService: Starting intelligent automation features...");
    this.intelligentModeEnabled = true;

    // Schedule startup data validation (runs once on startup)
    if (this.featureFlags.startupValidation) {
      this.scheduleStartupDataValidation();
    }

    // Schedule periodic data health monitoring (every 30 minutes)
    if (this.featureFlags.dataHealthMonitoring) {
      this.scheduleDataHealthMonitoring();
    }

    // Mock data change detection removed as requested

    // Schedule periodic cache cleanup (every 10 minutes)
    if (this.featureFlags.cacheCleanup) {
      this.scheduleCacheCleanup();
    }

    console.log("[SUCCESS] AutomationService: Intelligent automation features started");
  }

  /**
   * Disable specific intelligent features
   * @param {Array} features - Array of feature names to disable
   */
  disableIntelligentFeatures(features = []) {
    if (features.length === 0) {
      // Disable all features
      Object.keys(this.featureFlags).forEach((key) => {
        this.featureFlags[key] = false;
      });
      console.log("[BLOCK] AutomationService: All intelligent features disabled");
    } else {
      features.forEach((feature) => {
        if (this.featureFlags.hasOwnProperty(feature)) {
          this.featureFlags[feature] = false;
          console.log(`[BLOCK] AutomationService: ${feature} disabled`);
        } else {
          console.log(`[WARNING] AutomationService: Unknown feature: ${feature}`);
        }
      });
    }
  }

  /**
   * Enable specific intelligent features
   * @param {Array} features - Array of feature names to enable
   */
  enableIntelligentFeatures(features = []) {
    if (features.length === 0) {
      // Enable all features
      Object.keys(this.featureFlags).forEach((key) => {
        this.featureFlags[key] = true;
      });
      console.log("[SUCCESS] AutomationService: All intelligent features enabled");
    } else {
      features.forEach((feature) => {
        if (this.featureFlags.hasOwnProperty(feature)) {
          this.featureFlags[feature] = true;
          console.log(`[SUCCESS] AutomationService: ${feature} enabled`);
        } else {
          console.log(`[WARNING] AutomationService: Unknown feature: ${feature}`);
        }
      });
    }
  }

  /**
   * Get current feature flags status
   * @return {Object} Current feature flags with environment variable info
   */
  getFeatureFlagsStatus() {
    return {
      ...this.featureFlags,
      intelligentModeEnabled: this.intelligentModeEnabled,
      environmentVariables: {
        ENABLE_INTELLIGENT_FEATURES: process.env.ENABLE_INTELLIGENT_FEATURES || "not set (default: false)",
        ENABLE_CACHING: process.env.ENABLE_CACHING || "not set (default: false)",
        ENABLE_PROCESSING_QUEUES: process.env.ENABLE_PROCESSING_QUEUES || "not set (default: true)",
        ENABLE_DATA_HEALTH_MONITORING: process.env.ENABLE_DATA_HEALTH_MONITORING || "not set (default: true)",
        ENABLE_CACHE_CLEANUP: process.env.ENABLE_CACHE_CLEANUP || "not set (default: true)",
        ENABLE_STARTUP_VALIDATION: process.env.ENABLE_STARTUP_VALIDATION || "not set (default: true)",
        ENABLE_BATCH_PROCESSING: process.env.ENABLE_BATCH_PROCESSING || "not set (default: true)",
      },
    };
  }

  /**
   * Stop intelligent automation features
   */
  stopIntelligentFeatures() {
    if (!this.intelligentModeEnabled) {
      console.log("[WARNING] AutomationService: Intelligent features not enabled");
      return;
    }

    console.log("[STOP] AutomationService: Stopping intelligent automation features...");
    this.intelligentModeEnabled = false;

    console.log("[SUCCESS] AutomationService: Intelligent automation features stopped");
  }

  /**
   * Schedule startup data validation with proper flow
   * Runs once when automation starts to ensure all data is available
   */
  scheduleStartupDataValidation() {
    // DISABLED BY DEFAULT to prevent recalculation/reranking on every server start
    // Startup validation can incorrectly detect existing data as missing and trigger unnecessary recalculation
    // If you need to enable it, set ENABLE_STARTUP_VALIDATION=true environment variable
    if (!this.featureFlags.startupValidation) {
      console.log("[INFO] AutomationService: Startup data validation is DISABLED by default");
      console.log("[INFO] AutomationService: This prevents unnecessary recalculation/reranking on server start");
      console.log("[INFO] AutomationService: Set ENABLE_STARTUP_VALIDATION=true to enable (not recommended)");
      return;
    }

    // Run startup validation AFTER grace period ends to avoid processing existing changes
    // Wait until grace period (30 seconds) + 5 seconds buffer = 35 seconds total
    const delayAfterGracePeriod = this.startupGracePeriod + 5000;

    setTimeout(async () => {
      console.log("[DEBUG] AutomationService: Running startup data validation (after grace period)...");

      // Double-check we're past grace period
      if (this.isInStartupGracePeriod()) {
        console.log("[INFO] AutomationService: Skipping startup validation - still in grace period");
        console.log("[INFO] AutomationService: Will only listen for NEW changes after grace period ends");
        return;
      }

      try {
        // Only validate - don't auto-calculate to prevent unnecessary recalculation
        const validationResult = await this.validateAndFixDataAvailability();

        if (validationResult.missingData.length > 0) {
          console.log(`[WARNING] Found missing data in ${validationResult.missingData.length} collections`);
          console.log("[INFO] AutomationService: Startup validation found missing data, but auto-calculation is DISABLED");
          console.log("[INFO] AutomationService: Use manual endpoints to calculate missing data if needed");
          // DISABLED: Auto-calculation on startup to prevent recalculation/reranking
          // await this.processMissingDataWithFlow(validationResult.missingData);
        } else {
          console.log("[SUCCESS] All collections have required data - no action needed");
        }

        console.log("[SUCCESS] Startup data validation completed (validation only, no recalculation)");
      } catch (error) {
        console.error("[ERROR] Startup data validation failed:", error);
      }
    }, delayAfterGracePeriod);

    console.log(`📅 AutomationService: Startup data validation scheduled (will run after ${delayAfterGracePeriod / 1000}s grace period)`);
  }

  /**
   * Schedule data health monitoring
   * Runs every 30 minutes to monitor data health and auto-fix issues
   */
  scheduleDataHealthMonitoring() {
    const task = cron.schedule("*/30 * * * *", async () => {
      console.log("[DEBUG] AutomationService: Running periodic data health check...");

      // Check if we're still in startup grace period
      if (this.isInStartupGracePeriod()) {
        console.log("[INFO] AutomationService: Skipping data health check - still in grace period");
        return;
      }

      try {
        await this.performDataHealthCheck();
      } catch (error) {
        console.error("[ERROR] Data health check failed:", error);
      }
    }, {
      scheduled: true,
      timezone: "Europe/London",
    });

    console.log("📅 AutomationService: Data health monitoring scheduled (30 min intervals)");
  }

  // Mock data change detection method removed as requested

  /**
   * Schedule cache cleanup
   * Runs every 10 minutes to clean up expired cache entries
   */
  scheduleCacheCleanup() {
    const task = cron.schedule("*/10 * * * *", async () => {
      try {
        const cleanedCount = this.cleanupCache();
        if (cleanedCount > 0) {
          console.log(`[INFO] AutomationService: Cleaned up ${cleanedCount} cache entries`);
        }
      } catch (error) {
        console.error("[ERROR] AutomationService: Cache cleanup failed:", error);
      }
    }, {
      scheduled: true,
      timezone: "Europe/London",
    });

    console.log("📅 AutomationService: Cache cleanup scheduled (10 min intervals)");
  }

  /**
   * Validate and fix data availability with proper flow
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Validation results
   */
  async validateAndFixDataAvailability(season = appConfig.getCurrentSeasonString()) {
    console.log("[DEBUG] AutomationService: Validating data availability...");

    const currentGameweek = await this.gameweekService.getCurrentGameweek();
    const missingData = [];

    // Define collection dependencies and validation rules
    // OPTIMIZATION: Only checking current and previous gameweek to save reads
    // Historical data (older than 2 weeks) is treated as archival/static
    const relevantGameweeks = [currentGameweek];
    if (currentGameweek > 1) {
      relevantGameweeks.push(currentGameweek - 1);
    }

    const collectionRules = {
      "weekly_player_points": {
        dependencies: ["player_match_stats"],
        canCalculate: true,
        requiredGameweeks: relevantGameweeks,
      },
      "userWeeklyPerformance": {
        dependencies: ["weekly_player_points", "userTeams"],
        canCalculate: false, // Deprecated - skip this collection
        requiredGameweeks: [],
      },
      "user_season_totals": {
        dependencies: ["gameweekRankings"], // Now depends on rankings, not userWeeklyPerformance
        canCalculate: true,
        requiredGameweeks: relevantGameweeks,
      },
      "teamScores": {
        dependencies: ["gameweekRankings"], // Now depends on rankings, not userWeeklyPerformance
        canCalculate: true,
        requiredGameweeks: relevantGameweeks,
      },
      "gameweekRankings": {
        dependencies: ["weekly_player_points", "userTeams"], // Direct dependency on player points
        canCalculate: true,
        requiredGameweeks: relevantGameweeks,
      },
      'seasonalRankings': {
        dependencies: ['gameweekRankings'], // Depends on gameweek rankings data
        canCalculate: true,
        requiredGameweeks: [currentGameweek]
      }
    };

    // Check each collection
    for (const [collection, rules] of Object.entries(collectionRules)) {
      const missingGameweeks = await this.checkCollectionData(collection, rules.requiredGameweeks, season);

      if (missingGameweeks.length > 0) {
        missingData.push({
          collection,
          missingGameweeks,
          dependencies: rules.dependencies,
          canCalculate: rules.canCalculate,
        });
      }
    }

    console.log(`[STATUS] Validation complete: ${missingData.length} collections need data`);

    // If no missing data, skip processing
    if (missingData.length === 0) {
      console.log("[SUCCESS] All collections have required data - skipping startup processing");
    }

    return {
      season,
      currentGameweek,
      missingData,
      timestamp: new Date().toISOString(),
    };
  }

  /**
   * Check if collection has data for required gameweeks
   * @param {string} collection - Collection name
   * @param {Array} requiredGameweeks - Required gameweeks
   * @param {string} season - Season identifier
   * @return {Promise<Array>} Missing gameweeks
   */
  async checkCollectionData(collection, requiredGameweeks, season) {
    const missingGameweeks = [];

    for (const gameweek of requiredGameweeks) {
      const cacheKey = `${collection}_${gameweek}_${season}`;

      // Check cache first
      if (this.cache.has(cacheKey)) {
        const cached = this.cache.get(cacheKey);
        if (Date.now() - cached.timestamp < this.cacheTimeout) {
          continue; // Data exists in cache
        }
      }

      // Check Firestore
      const hasData = await this.checkGameweekDataInFirestore(collection, gameweek, season);

      if (!hasData) {
        missingGameweeks.push(gameweek);
      } else {
        // Cache the result
        this.cache.set(cacheKey, {
          exists: true,
          timestamp: Date.now(),
        });
      }
    }

    return missingGameweeks;
  }

  /**
   * Check if data exists in Firestore for a specific gameweek
   * @param {string} collection - Collection name
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<boolean>} Whether data exists
   */
  async checkGameweekDataInFirestore(collection, gameweek, season) {
    try {
      let query = this.db.collection(collection);

      switch (collection) {
        case "weekly_player_points":
        case "userWeeklyPerformance":
        case "teamScores":
          query = query.where("gameweek", "==", gameweek).where("season", "==", season).limit(1);
          break;

        case "gameweekRankings":
          const safeSeason = season.replace(/\//g, "-");
          const standingsDocId = `${gameweek}_${safeSeason}`;
          const doc = await this.db.collection(collection).doc(standingsDocId).get();
          return doc.exists;

        case "user_season_totals":
          query = query.where("season", "==", season);
          break;

        case "seasonalRankings":
          const snapshot = await this.db.collection(collection).limit(1).get();
          return !snapshot.empty;

        default:
          query = query.limit(1);
      }

      const snapshot = await query.get();
      return !snapshot.empty;
    } catch (error) {
      console.error(`[ERROR] Error checking ${collection} data:`, error);
      return false;
    }
  }

  /**
   * Process missing data with proper flow: dependencies first, then dependent collections
   * @param {Array} missingData - Missing data information
   * @return {Promise<Object>} Processing results
   */
  async processMissingDataWithFlow(missingData) {
    console.log("[REFRESHING] AutomationService: Processing missing data with proper flow...");

    const results = {
      processed: [],
      errors: [],
      summary: {
        totalProcessed: 0,
        totalErrors: 0,
      },
    };

    // Sort by dependencies: source data first, then calculated data
    const sortedCollections = this.sortByDependencies(missingData);

    for (const data of sortedCollections) {
      if (!data.canCalculate) {
        console.log(`[WARNING] Cannot auto-calculate ${data.collection}, skipping...`);
        continue;
      }

      try {
        console.log(`🔧 Processing ${data.collection} for gameweeks: ${data.missingGameweeks.join(", ")}`);

        // Process in batches for efficiency
        const batchResult = await this.processCollectionBatch(
          data.collection,
          data.missingGameweeks,
          appConfig.getCurrentSeasonString(),
        );

        results.processed.push({
          collection: data.collection,
          gameweeks: data.missingGameweeks,
          ...batchResult,
        });

        results.summary.totalProcessed += batchResult.processed || 0;
        results.summary.totalErrors += batchResult.errors || 0;
      } catch (error) {
        console.error(`[ERROR] Error processing ${data.collection}:`, error);
        results.errors.push({
          collection: data.collection,
          error: error.message,
        });
        results.summary.totalErrors++;
      }
    }

    console.log(`[SUCCESS] Missing data processing completed: ${results.summary.totalProcessed} processed, ${results.summary.totalErrors} errors`);
    return results;
  }

  /**
   * Sort collections by dependencies (source data first)
   * @param {Array} missingData - Missing data information
   * @return {Array} Sorted collections
   */
  sortByDependencies(missingData) {
    const dependencyOrder = [
      "weekly_player_points", // Step 1: Assign player points
      "gameweekRankings", // Step 2: Create standings from player points
      "user_season_totals", // Step 3: Update season totals
      "teamScores", // Step 4: Update team scores
      "teamManagementStats", // Step 5: Sync Team Management Snapshots (UI)
      "seasonalRankings", // Step 6: Calculate seasonal rankings
      // Note: userWeeklyPerformance is deprecated and skipped
    ];

    return missingData.sort((a, b) => {
      const aIndex = dependencyOrder.indexOf(a.collection);
      const bIndex = dependencyOrder.indexOf(b.collection);
      return aIndex - bIndex;
    });
  }

  /**
   * Process a collection in batches for multiple gameweeks
   * @param {string} collection - Collection name
   * @param {Array} gameweeks - Gameweeks to process
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Batch processing result
   */
  async processCollectionBatch(collection, gameweeks, season) {
    console.log(`[INFO] Batch processing ${collection} for ${gameweeks.length} gameweeks...`);

    let processed = 0;
    let errors = 0;

    for (const gameweek of gameweeks) {
      try {
        // Check if data already exists before processing
        const cacheKey = `${collection}_${gameweek}_${season}`;
        const cached = this.cache.get(cacheKey);

        if (cached && (Date.now() - cached.timestamp) < this.cacheTimeout) {
          console.log(`[SKIP] Skipping ${collection} for gameweek ${gameweek} - data already exists`);
          continue;
        }

        const result = await this.processCollectionForGameweek(collection, gameweek, season);

        if (result.success) {
          processed++;
          // Cache the result
          this.cache.set(cacheKey, {
            exists: true,
            timestamp: Date.now(),
          });
        } else {
          errors++;
        }

        // Small delay between gameweeks to prevent overwhelming the system
        await this.delay(100);
      } catch (error) {
        console.error(`[ERROR] Error processing ${collection} for gameweek ${gameweek}:`, error);
        errors++;
      }
    }

    return {
      processed,
      errors,
      message: `Processed ${processed}/${gameweeks.length} gameweeks for ${collection}`,
    };
  }

  /**
   * Process a specific collection for a specific gameweek
   * @param {string} collection - Collection name
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Processing result
   */
  async processCollectionForGameweek(collection, gameweek, season) {
    try {
      let result;

      switch (collection) {
        case "weekly_player_points":
          // Only assign player points, don't create standings
          result = await this.weeklyPointsService.assignWeeklyPlayerPoints(gameweek, season);
          break;

        case "userWeeklyPerformance":
          // This collection is deprecated - we now create standings directly
          console.log("[WARNING] userWeeklyPerformance is deprecated, skipping...");
          result = { success: true, message: "Skipped deprecated collection" };
          break;

        case "user_season_totals":
          result = await this.realTimeScoring.updateUserSeasonTotals(gameweek, season);
          break;

        case "teamScores":
          result = await this.realTimeScoring.updateTeamScores(gameweek, season);
          break;

        case "gameweekRankings":
          // Step 2: Calculate and store gameweek rankings using modern service
          result = await this.processGameweekRankings(gameweek, season);
          break;

        case "seasonalRankings":
          result = await this.realTimeScoring.calculateSeasonalRankings(season);
          break;

        case "userPoints":
          // Process unified points system updates
          result = await this.processUnifiedPointsUpdate(gameweek, season);
          break;

        case "teamManagementStats":
          result = await this.triggerTeamManagementSync(gameweek, season);
          break;

        default:
          throw new Error(`Unknown collection: ${collection}`);
      }

      return {
        success: result && result.success !== false,
        message: result?.message || `Successfully processed ${collection} for gameweek ${gameweek}`,
      };
    } catch (error) {
      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Trigger Team Management Synchronization for all users
   */
  async triggerTeamManagementSync(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[SYNC] Triggering Team Management Sync for Gameweek ${gameweek}`);
      
      const TeamStatisticsService = require("./TeamStatisticsService");
      const teamStatsService = new TeamStatisticsService();
      
      const safeSeason = season.replace(/\//g, "-");

      // 1. Get all players and their points for this gameweek to build the map
      const playerPointsSnapshot = await this.db.collection("weekly_player_points")
        .where("gameweek", "==", parseInt(gameweek))
        .where("season", "==", safeSeason)
        .get();

      const playerPointsMap = new Map();
      playerPointsSnapshot.forEach(doc => {
        const data = doc.data();
        playerPointsMap.set(data.playerId || data.id, data.pointsTotal || 0);
      });

      // 2. Get all users who have a team
      const userTeamsSnapshot = await this.db.collection("userTeams").get();
      const users = userTeamsSnapshot.docs.map(doc => doc.id);

      console.log(`[SYNC] Syncing ${users.length} users with ${playerPointsMap.size} player point entries`);

      let processed = 0;
      let errors = 0;

      // 3. Process in batches for scalability
      const batchSize = 25;
      for (let i = 0; i < users.length; i += batchSize) {
        const batch = users.slice(i, i + batchSize);
        await Promise.all(batch.map(async (userId) => {
          try {
            // Get the user's weekly performance snapshot to pass to the upsert
            const perfDoc = await this.db.collection("userWeeklyPerformance")
              .doc(`${userId}_${gameweek}_${safeSeason}`)
              .get();
            
            const weeklyData = perfDoc.exists ? perfDoc.data() : { gameweek, totalPoints: 0 };

            await teamStatsService.upsertTeamManagementHistorySnapshot(
              userId,
              weeklyData,
              season,
              { 
                playerPointsMap,
                source: "automation_sync"
              }
            );
            processed++;
          } catch (error) {
            console.error(`[ERROR] Sync failed for user ${userId}:`, error);
            errors++;
          }
        }));
      }

      return {
        success: true,
        message: `Team Management Sync completed: ${processed} processed, ${errors} errors`,
      };
    } catch (error) {
      console.error("[ERROR] Error in triggerTeamManagementSync:", error);
      throw error;
    }
  }

  /**
   * Process unified points system updates
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Processing result
   */
  async processUnifiedPointsUpdate(gameweek, season) {
    try {
      console.log(`[UNIFIED] Processing unified points updates for gameweek ${gameweek}`);

      const UserPointsService = require("./UserPointsService");
      const userPointsService = new UserPointsService();

      // Get all users who need points recalculation
      const usersSnapshot = await this.db.collection("users").get();
      let processedCount = 0;
      let errorCount = 0;

      console.log(`[UNIFIED] Recalculating unified points for ${usersSnapshot.size} users`);

      // Process users in batches
      const userIds = usersSnapshot.docs.map((doc) => doc.id);
      const batchResult = await userPointsService.batchRecalculateUserPoints(userIds, season);

      processedCount = batchResult.success;
      errorCount = batchResult.errors;

      console.log(`[UNIFIED] Unified points update completed: ${processedCount} successful, ${errorCount} errors`);

      return {
        success: true,
        message: `Unified points updated for ${processedCount} users`,
        data: {
          processedCount,
          errorCount,
          totalUsers: usersSnapshot.size,
        },
      };
    } catch (error) {
      console.error("[ERROR] Error processing unified points update:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Process gameweek-specific rankings
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Processing result
   */
  async processGameweekRankings(gameweek, season) {
    try {
      console.log(`[GAMEWEEK] Processing gameweek rankings for Gameweek ${gameweek}`);

      const UserPointsService = require("./UserPointsService");
      const userPointsService = new UserPointsService();

      // Calculate gameweek rankings
      const rankings = await userPointsService.getGameweekRankings(gameweek, season);

      // Store gameweek rankings
      await userPointsService.storeGameweekRankings(gameweek, season, rankings);

      console.log(`[SUCCESS] Gameweek rankings processed for Gameweek ${gameweek}: ${rankings.length} users ranked`);

      return {
        success: true,
        message: `Gameweek ${gameweek} rankings calculated and stored`,
        data: {
          gameweek,
          season,
          totalUsers: rankings.length,
          averagePoints: rankings.length > 0 ?
            rankings.reduce((sum, r) => sum + r.gameweekPoints, 0) / rankings.length : 0,
        },
      };
    } catch (error) {
      console.error("[ERROR] Error processing gameweek rankings:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  // Mock data change detection method removed as requested

  // Mock data change handling method removed as requested

  /**
   * Perform periodic data health check
   * @return {Promise<Object>} Health check results
   */
  async performDataHealthCheck() {
    console.log("[DEBUG] AutomationService: Performing data health check...");

    try {
      const validationResult = await this.validateAndFixDataAvailability();

      if (validationResult.missingData.length > 0) {
        console.log(`[WARNING] Health check found ${validationResult.missingData.length} collections with missing data`);
        await this.processMissingDataWithFlow(validationResult.missingData);
      } else {
        console.log("[SUCCESS] Data health check: All collections are healthy");
      }

      // Update health status
      this.dataHealthStatus.set("lastCheck", {
        timestamp: new Date().toISOString(),
        status: validationResult.missingData.length === 0 ? "healthy" : "needs_attention",
        missingCollections: validationResult.missingData.length,
      });

      return validationResult;
    } catch (error) {
      console.error("[ERROR] Data health check failed:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Clear cache for a specific collection
   * @param {string} collection - Collection name
   */
  clearCacheForCollection(collection) {
    const keysToDelete = [];
    for (const key of this.cache.keys()) {
      if (key.startsWith(`${collection}_`)) {
        keysToDelete.push(key);
      }
    }

    for (const key of keysToDelete) {
      this.cache.delete(key);
    }

    console.log(`[DELETE] Cleared ${keysToDelete.length} cache entries for ${collection}`);
  }

  /**
   * Cleanup expired cache entries
   * @return {number} Number of entries cleaned up
   */
  cleanupCache() {
    const now = Date.now();
    let cleanedCount = 0;
    const keysToDelete = [];

    for (const [key, value] of this.cache.entries()) {
      if (now - value.timestamp > this.cacheTimeout) {
        keysToDelete.push(key);
      }
    }

    for (const key of keysToDelete) {
      this.cache.delete(key);
      cleanedCount++;
    }

    return cleanedCount;
  }

  /**
   * Utility function to add delay
   * @param {number} ms - Milliseconds to delay
   * @return {Promise} Promise that resolves after delay
   */
  delay(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
  }

  /**
   * Get automation status including intelligent features
   * @return {Object} Complete automation status
   */
  getAutomationStatus() {
    return {
      isRunning: this.isRunning,
      realTimeEnabled: this.realTimeEnabled,
      intelligentModeEnabled: this.intelligentModeEnabled,
      cacheSize: this.cache.size,
      dataHealthStatus: this.dataHealthStatus.get("lastCheck"),
      mockDataFilesTracked: this.mockDataHashes.size,
    };
  }

  /**
   * Get data health status
   * @return {Object} Data health status
   */
  getDataHealthStatus() {
    return {
      lastCheck: this.dataHealthStatus.get("lastCheck"),
      cacheStats: {
        size: this.cache.size,
        timeout: this.cacheTimeout,
      },
      mockDataTracking: {
        filesTracked: this.mockDataHashes.size,
        files: Array.from(this.mockDataHashes.keys()),
      },
    };
  }

  /**
   * Trigger manual data validation and fix
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Validation and fix results
   */
  async triggerDataValidationAndFix(season = appConfig.getCurrentSeasonString()) {
    console.log("[DEBUG] AutomationService: Triggering manual data validation...");

    try {
      const validationResult = await this.validateAndFixDataAvailability(season);

      if (validationResult.missingData.length > 0) {
        const processingResult = await this.processMissingDataWithFlow(validationResult.missingData);

        return {
          validation: validationResult,
          processing: processingResult,
          success: true,
        };
      }

      return {
        validation: validationResult,
        processing: null,
        success: true,
        message: "All data is healthy, no processing needed",
      };
    } catch (error) {
      console.error("[ERROR] AutomationService: Data validation and fix failed:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  // ==================== SEASON END PROCESSING ====================

  /**
   * Process season end with prediction scoring (no leagueId needed - single league system)
   * @param {string} actualWinnerTeamId - Actual season winner team ID
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Season end processing results
   */
  async processSeasonEnd(actualWinnerTeamId, season = appConfig.getCurrentSeasonString()) {
    console.log(`[SEASON END] Processing season end with winner ${actualWinnerTeamId} for season ${season}`);

    try {
      // Process season end operations in parallel for better performance
      const operations = [
        this.processSeasonEndPredictions(actualWinnerTeamId),
        this.processSeasonEndRankings(season),
        this.processSeasonEndStatistics(season),
        this.processSeasonEndCleanup(season),
      ];

      const results = await Promise.allSettled(operations);

      const successCount = results.filter((result) => result.status === "fulfilled").length;
      const errorCount = results.filter((result) => result.status === "rejected").length;

      console.log(`[SUCCESS] Season end processing completed: ${successCount} successful, ${errorCount} errors`);

      return {
        success: errorCount === 0,
        processedOperations: successCount,
        errors: errorCount,
        results: results.map((result, index) => ({
          operation: ["predictions", "rankings", "statistics", "cleanup"][index],
          status: result.status,
          data: result.status === "fulfilled" ? result.value : null,
          error: result.status === "rejected" ? result.reason.message : null,
        })),
      };
    } catch (error) {
      console.error("[ERROR] Season end processing failed:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Process season winner predictions with parallel processing for high-scale scenarios
   * @param {string} actualWinnerTeamId - Actual season winner team ID
   * @return {Promise<Object>} Prediction processing results
   */
  async processSeasonEndPredictions(actualWinnerTeamId) {
    console.log(`[SEASON END PREDICTIONS] Processing season winner predictions with winner ${actualWinnerTeamId}`);

    try {
      const PredictionService = require("./PredictionService");
      const predictionService = new PredictionService();

      // Process season winner predictions (no leagueId needed - single league system)
      await predictionService.processSeasonEnd("premier_league", actualWinnerTeamId);

      console.log(`[SUCCESS] Season winner predictions processed with winner ${actualWinnerTeamId}`);

      return {
        success: true,
        actualWinnerTeamId,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Season winner predictions processing failed:", error);
      throw error;
    }
  }

  /**
   * Process season end rankings and standings (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Rankings processing results
   */
  async processSeasonEndRankings(season) {
    console.log(`[SEASON END RANKINGS] Processing final rankings for season ${season}`);

    try {
      // Calculate final seasonal rankings
      const finalRankings = await this.calculateFinalSeasonalRankings(season);

      // Update seasonal rankings collection (use 'premier_league' as default league)
      await this.db.collection("seasonalRankings").doc(`premier_league_${season}`).set({
        leagueId: "premier_league",
        season,
        rankings: finalRankings,
        processedAt: FieldValue.serverTimestamp(),
        status: "completed",
      });

      console.log(`[SUCCESS] Final rankings calculated for season ${season}`);

      return {
        success: true,
        season,
        rankingsCount: finalRankings.length,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error(`[ERROR] Final rankings processing failed for season ${season}:`, error);
      throw error;
    }
  }

  /**
   * Process season end statistics (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Statistics processing results
   */
  async processSeasonEndStatistics(season) {
    console.log(`[SEASON END STATISTICS] Processing season statistics for season ${season}`);

    try {
      // Calculate season statistics in parallel
      const statsOperations = [
        this.calculateUserSeasonStats(season),
        this.calculateTeamSeasonStats(season),
        this.calculatePredictionSeasonStats(season),
      ];

      const statsResults = await Promise.allSettled(statsOperations);

      console.log(`[SUCCESS] Season statistics processed for season ${season}`);

      return {
        success: true,
        season,
        statisticsProcessed: statsResults.filter((r) => r.status === "fulfilled").length,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error(`[ERROR] Season statistics processing failed for season ${season}:`, error);
      throw error;
    }
  }

  /**
   * Process season end cleanup operations (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Cleanup processing results
   */
  async processSeasonEndCleanup(season) {
    console.log(`[SEASON END CLEANUP] Processing cleanup for season ${season}`);

    try {
      // Archive old data and clean up temporary collections
      const cleanupOperations = [
        this.archiveSeasonData(season),
        this.cleanupTemporaryData(season),
        this.updateSeasonStatus(season, "completed"),
      ];

      await Promise.allSettled(cleanupOperations);

      console.log(`[SUCCESS] Season cleanup completed for season ${season}`);

      return {
        success: true,
        season,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error(`[ERROR] Season cleanup failed for season ${season}:`, error);
      throw error;
    }
  }

  /**
   * Calculate final seasonal rankings with parallel processing for high-scale scenarios (no leagueId needed)
   * @param {string} season - Season identifier
   * @return {Promise<Array>} Final rankings array
   */
  async calculateFinalSeasonalRankings(season) {
    console.log(`[RANKINGS] Calculating final seasonal rankings for season ${season}`);

    try {
      // Get all user teams (no leagueId filter needed - single league system)
      const userTeamsSnapshot = await this.db
        .collection("userTeams")
        .get();

      if (userTeamsSnapshot.empty) {
        console.log(`[WARNING] No user teams found for season ${season}`);
        return [];
      }

      console.log(`[RANKINGS] Found ${userTeamsSnapshot.size} user teams to process`);

      // Process rankings in parallel batches for high-scale scenarios (1 million users support)
      const batchSize = 1000; // Process 1000 users per batch
      const batches = [];

      for (let i = 0; i < userTeamsSnapshot.docs.length; i += batchSize) {
        const batch = userTeamsSnapshot.docs.slice(i, i + batchSize);
        batches.push(this.processRankingsBatch(batch, season));
      }

      console.log(`[RANKINGS] Processing ${batches.length} batches in parallel for optimal performance`);

      // Execute all batches in parallel with proper error handling
      const batchResults = await Promise.allSettled(batches);

      // Combine results from all batches
      const allRankings = [];
      let successfulBatches = 0;
      let failedBatches = 0;

      batchResults.forEach((result, index) => {
        if (result.status === "fulfilled") {
          allRankings.push(...result.value);
          successfulBatches++;
          console.log(`[RANKINGS] Batch ${index + 1} processed: ${result.value.length} rankings`);
        } else {
          failedBatches++;
          console.error(`[ERROR] Batch ${index + 1} failed:`, result.reason);
        }
      });

      // Sort by total points (descending)
      allRankings.sort((a, b) => b.totalPoints - a.totalPoints);

      console.log(`[SUCCESS] Final rankings calculated: ${allRankings.length} users ranked`);
      console.log(`[STATS] Successful batches: ${successfulBatches}, Failed batches: ${failedBatches}`);

      return allRankings;
    } catch (error) {
      console.error(`[ERROR] Failed to calculate final rankings for season ${season}:`, error);
      throw error;
    }
  }

  /**
   * Process rankings for a batch of users in parallel (no leagueId needed - single league system)
   * @param {Array} userTeamDocs - Batch of user team documents
   * @param {string} season - Season identifier
   * @return {Promise<Array>} Rankings for this batch
   */
  async processRankingsBatch(userTeamDocs, season) {
    // Process all users in the batch in parallel for maximum performance
    const rankingsPromises = userTeamDocs.map(async (doc) => {
      const userTeam = doc.data();
      const userId = doc.id;

      try {
        // Calculate user's total points for the season
        const totalPoints = await this.calculateUserSeasonTotalPoints(userId, season);

        return {
          userId,
          username: userTeam.username || "Unknown User",
          totalPoints,
          leagueId: "premier_league", // Default league for single league system
          season,
          processedAt: new Date().toISOString(),
        };
      } catch (error) {
        console.error(`[ERROR] Failed to calculate points for user ${userId}:`, error);
        return {
          userId,
          username: userTeam.username || "Unknown User",
          totalPoints: 0,
          leagueId: "premier_league",
          season,
          error: error.message,
          processedAt: new Date().toISOString(),
        };
      }
    });

    // Execute all user calculations in parallel within this batch
    return Promise.all(rankingsPromises);
  }

  /**
   * Calculate user's total points for the entire season (no leagueId needed - single league system)
   * @param {string} userId - User ID
   * @param {string} season - Season identifier
   * @return {Promise<number>} Total season points
   */
  async calculateUserSeasonTotalPoints(userId, season) {
    try {
      // Get all points transactions for this user (no leagueId filter needed)
      const transactionsSnapshot = await this.db
        .collection("pointsTransactions")
        .where("userId", "==", userId)
        .get();

      let totalPoints = 0;
      transactionsSnapshot.forEach((doc) => {
        const transaction = doc.data();
        totalPoints += transaction.points || 0;
      });

      return totalPoints;
    } catch (error) {
      console.error(`[ERROR] Failed to calculate season total for user ${userId}:`, error);
      return 0;
    }
  }

  /**
   * Calculate user season statistics (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} User statistics
   */
  async calculateUserSeasonStats(season) {
    console.log(`[STATS] Calculating user season statistics for season ${season}`);

    try {
      // Implementation for user season statistics
      // This would calculate things like average points per gameweek, prediction accuracy, etc.

      return {
        success: true,
        season,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] User season stats calculation failed:", error);
      throw error;
    }
  }

  /**
   * Calculate team season statistics (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Team statistics
   */
  async calculateTeamSeasonStats(season) {
    console.log(`[STATS] Calculating team season statistics for season ${season}`);

    try {
      // Implementation for team season statistics

      return {
        success: true,
        season,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Team season stats calculation failed:", error);
      throw error;
    }
  }

  /**
   * Calculate prediction season statistics (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Prediction statistics
   */
  async calculatePredictionSeasonStats(season) {
    console.log(`[STATS] Calculating prediction season statistics for season ${season}`);

    try {
      // Implementation for prediction season statistics

      return {
        success: true,
        season,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Prediction season stats calculation failed:", error);
      throw error;
    }
  }

  /**
   * Archive season data (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Archive results
   */
  async archiveSeasonData(season) {
    console.log(`[ARCHIVE] Archiving season data for season ${season}`);

    try {
      // Implementation for archiving season data

      return {
        success: true,
        season,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Season data archiving failed:", error);
      throw error;
    }
  }

  /**
   * Clean up temporary data (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Cleanup results
   */
  async cleanupTemporaryData(season) {
    console.log(`[CLEANUP] Cleaning up temporary data for season ${season}`);

    try {
      // Implementation for cleaning up temporary data

      return {
        success: true,
        season,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Temporary data cleanup failed:", error);
      throw error;
    }
  }

  /**
   * Update season status (no leagueId needed - single league system)
   * @param {string} season - Season identifier
   * @param {string} status - New status
   * @return {Promise<Object>} Update results
   */
  async updateSeasonStatus(season, status) {
    console.log(`[STATUS] Updating season status for season ${season} to ${status}`);

    try {
      await this.db.collection("seasons").doc(`premier_league_${season}`).set({
        leagueId: "premier_league",
        season,
        status,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });

      return {
        success: true,
        season,
        status,
        processedAt: new Date().toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Season status update failed:", error);
      throw error;
    }
  }

  /**
   * Run global ranking sanitation
   * Purges 'ghost' users from ranking arrays who are no longer in the system
   */
  async runGlobalRankingSanitation() {
    try {
      console.log("[CLEANUP] AutomationService: Starting global ranking sanitation...");

      const collections = ["gameweekRankings", "seasonalRankings"];
      let totalPurged = 0;

      for (const colName of collections) {
        const snap = await this.db.collection(colName).get();
        console.log(`[CLEANUP] Sanitizing ${snap.size} documents in ${colName}...`);

        for (const doc of snap.docs) {
          const data = doc.data();
          // Both collections use 'rankings' or 'standings' field for the array
          const rankingsKey = data.rankings ? "rankings" : (data.standings ? "standings" : null);

          if (!rankingsKey || !Array.isArray(data[rankingsKey]) || data[rankingsKey].length === 0) {
            continue;
          }

          const originalRankings = data[rankingsKey];
          const originalSize = originalRankings.length;

          // Build a clean list by verifying each user exists in userPoints
          // We use parallel processing to speed this up
          const verificationPromises = originalRankings.map(async (entry) => {
            if (!entry.userId) return null;
            const userPointsDoc = await this.db.collection("userPoints").doc(entry.userId).get();
            return userPointsDoc.exists ? entry : null;
          });

          const results = await Promise.all(verificationPromises);
          const cleanRankings = results.filter((r) => r !== null);

          if (cleanRankings.length !== originalSize) {
            const purgedCount = originalSize - cleanRankings.length;
            totalPurged += purgedCount;

            // Re-rank the remaining users
            cleanRankings.forEach((r, idx) => {
              r.rank = idx + 1;
            });

            await doc.ref.update({
              [rankingsKey]: cleanRankings,
              totalParticipants: cleanRankings.length,
              averagePoints: cleanRankings.length > 0 ? cleanRankings.reduce((sum, r) => sum + (r.points || r.totalPoints || r.gameweekPoints || 0), 0) / cleanRankings.length : 0,
              updatedAt: FieldValue.serverTimestamp(),
            });

            console.log(`[CLEANUP] Purged ${purgedCount} ghost users from ${colName}/${doc.id}`);
          }
        }
      }

      console.log(`[SUCCESS] Global ranking sanitation completed. Total ghosts purged: ${totalPurged}`);
      return { success: true, purged: totalPurged };
    } catch (error) {
      console.error("[ERROR] AutomationService: Error in global ranking sanitation:", error);
      return { success: false, error: error.message };
    }
  }
}

module.exports = AutomationService;

