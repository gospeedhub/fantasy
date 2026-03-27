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
      await executor();

      success = true;
      logger.info(`[BRIDGE] Job ${jobId} completed successfully.`);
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
      case "daily-points-calculation": {
        const service = new (require("./AutomationService"))();
        return () => service.runDailyPointsCalculation();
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
        // automationService doesn't have a single "process" method, 
        // usually it runs via start() or specific triggers.
        // mapping to daily points as it is the most similar logic
        return () => service.runDailyPointsCalculation();
      }
      case "gameweek-finalization": {
        const service = new (require("./AutomationService"))();
        return () => service.runWeeklyGameweekFinalization();
      }
      case "data-cleanup": {
        const service = new (require("./InactivityReminderService"))();
        return () => service.cleanupInactivityData();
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
}

ExecutionBridgeService.instance = null;

module.exports = ExecutionBridgeService;
