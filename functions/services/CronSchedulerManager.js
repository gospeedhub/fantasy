const admin = require("firebase-admin");
const ExecutionBridgeService = require("./ExecutionBridgeService");

// Global instance management (singleton pattern)
let cronSchedulerManagerInstance = null;

/**
 * CronSchedulerManager
 * - Metadata-only manager in the new Native Cron architecture.
 * - Handles manual triggers by bridging to ExecutionBridgeService.
 * - Manages Firestore status updates for the Admin UI.
 */
class CronSchedulerManager {
  constructor() {
    this.db = admin.firestore();
    this.isInitialized = false;
    this.activeTasks = new Map(); // jobId -> metadata

    this.logger = {
      info: (msg) => console.log(`[CRON MANAGER] ${msg}`),
      error: (msg) => console.error(`[CRON MANAGER ERROR] ${msg}`),
      success: (msg) => console.log(`[CRON MANAGER SUCCESS] ${msg}`),
      warn: (msg) => console.warn(`[CRON MANAGER WARN] ${msg}`),
    };
  }

  static getInstance() {
    if (!cronSchedulerManagerInstance) {
      cronSchedulerManagerInstance = new CronSchedulerManager();
    }
    return cronSchedulerManagerInstance;
  }

  /**
   * Initialize the scheduler manager (Metadata Mode)
   */
  async initialize() {
    if (this.isInitialized) return;
    this.logger.info("Initializing CronSchedulerManager (Metadata Mode)...");
    this.isInitialized = true;
    cronSchedulerManagerInstance = this;
  }

  /**
   * Manually trigger a job execution via the Bridge
   */
  async triggerJob(jobId) {
    this.logger.info(`Manually triggering job via bridge: ${jobId}`);
    const bridge = ExecutionBridgeService.getInstance();
    
    // We trigger it asynchronously to avoid blocking the Admin UI / Request
    // Note: bridge.execute handles its own logging and state cleanup
    bridge.execute(jobId, { isManual: true }).catch(err => {
      this.logger.error(`Background execution for ${jobId} failed: ${err.message}`);
    });
    
    return {
      success: true,
      message: "Task started in background",
      queued: false
    };
  }

  // Keep these methods for compatibility with existing admin routes
  async handleJobUpdate(jobData) {
    // No-op: schedules are now handled by Cloud Scheduler
  }

  async unscheduleJob(jobId) {
    // No-op
  }

  getStatus() {
    return {
      initialized: this.isInitialized,
      mode: "Native Cloud Scheduler",
      activeTasks: Array.from(this.activeTasks.keys())
    };
  }

  // Stop is a no-op in serverless
  stop() {}
}

module.exports = CronSchedulerManager;
