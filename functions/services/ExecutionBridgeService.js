const logger = require("firebase-functions/logger");
const { FieldValue } = require("firebase-admin/firestore");

/**
 * ExecutionBridgeService
 * Central dispatcher for all cron job executions.
 * Handles both scheduled triggers (from Cloud Scheduler) and manual triggers (from Admin UI).
 * 
 * Scalability (1M Users):
 * For light tasks, it executes them locally.
 * For heavy tasks (rankings, processing), it can pivot to Pub/Sub to avoid execution timeouts.
 */
class ExecutionBridgeService {
  constructor() {
    this._admin = null;
    this._db = null;
  }

  get admin() {
    if (!this._admin) {
      this._admin = require("firebase-admin");
    }
    return this._admin;
  }

  get db() {
    if (!this._db) {
      this._db = this.admin.firestore();
    }
    return this._db;
  }

  static getInstance() {
    if (!ExecutionBridgeService.instance) {
      ExecutionBridgeService.instance = new ExecutionBridgeService();
    }
    return ExecutionBridgeService.instance;
  }

  /**
   * Main entry point for a job execution
   * @param {string} jobId - The task identifier (e.g., 'draft-reminders')
   * @param {Object} options - Execution options
   */
  async execute(jobId, options = {}) {
    const startTime = Date.now();
    const { isManual = false } = options;

    logger.info(`[BRIDGE] Starting execution for job: ${jobId} (Manual: ${isManual})`);

    let success = false;
    let errorMessage = null;

    try {
      // 0. Check if the job is active
      const jobDoc = await this.db.collection("cronJobs").doc(jobId).get();
      if (jobDoc.exists && jobDoc.data().isActive === false) {
        logger.info(`[BRIDGE] Skipping job ${jobId} because it is inactive.`);
        return { success: true, message: "Job is inactive" };
      }

      // 1. Get the executor for this specific jobId
      // We lazily require services here to avoid circular dependencies and heavy cold starts
      const executor = await this._getExecutor(jobId);

      if (!executor) {
        throw new Error(`No executor found for job: ${jobId}`);
      }

      // 2. Mark as running in Firestore (for Admin UI visibility)
      await this._updateJobStatus(jobId, {
        isRunning: true,
        lastStatus: "running",
        lastExecutionTime: FieldValue.serverTimestamp()
      });

      // 3. Execute the actual work
      const result = await executor();

      // If the executor returns an object with success=false, mark bridge execution as failed
      if (result && result.success === false) {
        success = false;
        errorMessage = result.error || "Internal service error";
      } else {
        success = true;
        logger.info(`[BRIDGE] Job ${jobId} completed successfully.`);
      }
    } catch (error) {
      success = false;
      errorMessage = error.message;
      logger.error(`[BRIDGE] Job ${jobId} failed: ${errorMessage}`, { stack: error.stack });
    } finally {
      const duration = Date.now() - startTime;

      // 4. Log the result and update metadata
      await this._finalizeExecution(jobId, success, duration, errorMessage);
    }

    return { success, errorMessage };
  }

  /**
   * Internal mapping of jobId to service methods
   */
  async _getExecutor(jobId) {
    // Map of jobId -> Async Function
    switch (jobId) {
      case "draft-reminders": {
        const DraftReminderService = require("./DraftReminderService");
        const service = new DraftReminderService();
        return () => service.checkIncompleteDrafts();
      }
      case "draft-cleanup": {
        const service = new (require("./DraftReminderService"))();
        return () => service.cleanupOldDrafts();
      }
      case "inactivity-reminders": {
        const service = new (require("./InactivityReminderService"))();
        return () => service.checkInactiveUsers();
      }
      case "inactivity-cleanup": {
        const service = new (require("./InactivityReminderService"))();
        return () => service.cleanupInactivityData();
      }
      case "prediction-open-notifications": {
        const service = new (require("./PredictionNotificationService"))();
        return () => service.checkAndNotifyPredictionsOpen();
      }
      case "daily-gameweek-update": {
        const service = new (require("./InternalSchedulerService"))();
        return () => service.runDailyGameweekUpdate();
      }
      case "data-health-monitoring": {
        const service = new (require("./AutomationService"))();
        return () => service.runDataHealthMonitoring();
      }
      case "realtime-scoring-check": {
        const service = new (require("./AutomationService"))();
        return () => service.runRealtimeScoringCheck();
      }
      case "fixture-completion-check": {
        const service = new (require("./AutomationService"))();
        return () => service.runFixtureCompletionCheck();
      }
      case "gameweek-auto-processing": {
        const service = new (require("./AutomationService"))();
        return () => service.runGameweekAutoProcessing();
      }
      case "gameweek-finalization": {
        const service = new (require("./AutomationService"))();
        return () => service.runWeeklyGameweekFinalization();
      }
      case "send-weekly-summary": {
        const WeeklyEmailDataService = require("./WeeklyEmailDataService");
        const service = new WeeklyEmailDataService();
        return () => service.sendWeeklySummaries();
      }
      case "aggregate-api-usage": {
        const ApiUsageAggregationService = require("./ApiUsageAggregationService");
        const service = new ApiUsageAggregationService();
        return () => service.aggregateDailyUsage();
      }
      case "live-fixture-sync": {
        const service = new (require("./AutomationService"))();
        return () => service.runLiveFixtureSync();
      }
      case "system-observability-aggregator": {
        const SystemHealthAggregator = require("./SystemHealthAggregator");
        return () => SystemHealthAggregator.runAggregation();
      }
      case "team-performance-updates": {
        const service = new (require("./AutomationService"))();
        return () => service.runTeamPerformanceUpdates();
      }
      case "daily-player-roster-sync": {
        const PlayersDailyUpdateService = require("./PlayersDailyUpdateService");
        const service = new PlayersDailyUpdateService();
        return () => service.syncAllPlayersRosters();
      }
      case "dynamic-scheduler-watchdog": {
        return () => this.processDynamicSchedules();
      }
      case "bracket-winner-selection": {
        const BracketSelectionService = require("./BracketSelectionService");
        const service = new BracketSelectionService();
        return (opts) => service.runSelection(opts);
      }
      default:
        return null;
    }
  }


  async _updateJobStatus(jobId, data) {
    try {
      await this.db.collection("cronJobs").doc(jobId).set({
        ...data,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
    } catch (err) {
      logger.warn(`[BRIDGE] Failed to update status for ${jobId}: ${err.message}`);
    }
  }

  async _finalizeExecution(jobId, success, duration, errorMessage) {
    try {
      const CronJobRegistrationService = require("./CronJobRegistrationService");
      const registrationService = new CronJobRegistrationService();

      // Update isRunning to false and log to history
      await this._updateJobStatus(jobId, { isRunning: false });

      // Use existing registration service for detailed logging
      await registrationService.logJobExecution(jobId, success, duration, errorMessage);
    } catch (err) {
      logger.error(`[BRIDGE] Failed to finalize execution for ${jobId}: ${err.message}`);
    }
  }

  /**
   * Scans Firestore for jobs with a manualNextExecutionTime that has passed.
   * This is what makes your Admin Panel scheduling work "lively".
   */
  async processDynamicSchedules() {
    try {
      const now = Timestamp.now();
      logger.info(`[DYNAMIC BRIDGE] Checking for pending manual schedules at ${now.toDate().toISOString()}...`);

      // Query jobs where manualNextExecutionTime <= now
      const pendingJobsQuery = await this.db.collection("cronJobs")
        .where("manualNextExecutionTime", "<=", now)
        .get();

      if (pendingJobsQuery.empty) {
        return { success: true, count: 0 };
      }

      logger.info(`[DYNAMIC BRIDGE] Found ${pendingJobsQuery.size} pending dynamic tasks.`);

      const jobs = pendingJobsQuery.docs;
      for (const doc of jobs) {
        const jobId = doc.id;

        // 1. CLEAR the manual trigger IMMEDIATELY to prevent duplicate triggers by the next watchdog run
        // We do this BEFORE the async execution call.
        await this._updateJobStatus(jobId, {
          manualNextExecutionTime: null,
          lastManualTriggerTime: now,
          lastTriggerSource: "watchdog_manual"
        });

        // 2. Trigger execution
        this.execute(jobId, { isManual: true }).catch(err => {
          logger.error(`[DYNAMIC BRIDGE] Task ${jobId} failed:`, err);
        });
      }

      return { success: true, count: pendingJobsQuery.size };
    } catch (error) {
      logger.error("[DYNAMIC BRIDGE] Error processing dynamic schedules:", error);
      return { success: false, error: error.message };
    }
  }
}

ExecutionBridgeService.instance = null;

const { Timestamp } = require("firebase-admin/firestore");

module.exports = ExecutionBridgeService;
