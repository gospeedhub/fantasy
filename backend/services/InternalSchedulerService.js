const cron = require('node-cron');

/**
 * Internal Scheduler Service
 * Automatically schedules and runs daily gameweek updates within the backend server
 * No external cron job setup required - runs automatically when server starts
 */
class InternalSchedulerService {
  constructor() {
    this.isRunning = false;
    this.scheduledTasks = new Map();
    this.logger = {
      info: (msg) => console.log(`[SCHEDULER] ${msg}`),
      error: (msg) => console.error(`[SCHEDULER ERROR] ${msg}`),
      success: (msg) => console.log(`[SCHEDULER SUCCESS] ${msg}`)
    };
  }

  /**
   * Start the internal scheduler
   * NOTE: Cron scheduling is now handled by CronSchedulerManager
   * This method is kept for backward compatibility but does not schedule cron jobs
   */
  start() {
    if (this.isRunning) {
      this.logger.info('Scheduler is already running');
      return;
    }

    this.logger.info('Starting internal scheduler service...');
    this.logger.info('NOTE: Cron jobs are managed by CronSchedulerManager (not scheduled here)');
    this.isRunning = true;

    // NOTE: Cron scheduling is now handled by CronSchedulerManager
    // The scheduleDailyGameweekUpdate() method is kept for backward compatibility
    // but does not actually schedule anything

    this.logger.success('Internal scheduler service started successfully!');
    this.logger.info('Cron jobs are managed externally by CronSchedulerManager');
  }

  /**
   * Get job executors for CronSchedulerManager
   * Returns a map of jobId -> executor function
   * 
   * @returns {Object} Map of job executors
   */
  getJobExecutors() {
    return {
      'daily-gameweek-update': () => this.runDailyGameweekUpdate(),
    };
  }

  /**
   * Stop the internal scheduler
   */
  stop() {
    if (!this.isRunning) {
      this.logger.info('Scheduler is not running');
      return;
    }

    this.logger.info('Stopping internal scheduler service...');
    
    // Stop all scheduled tasks
    for (const [taskName, task] of this.scheduledTasks) {
      task.destroy();
      this.logger.info(`Stopped task: ${taskName}`);
    }
    
    this.scheduledTasks.clear();
    this.isRunning = false;
    this.logger.success('Internal scheduler service stopped');
  }

  /**
   * Schedule daily gameweek update
   * DEPRECATED: Cron scheduling is now handled by CronSchedulerManager
   * This method is kept for backward compatibility but does nothing
   * The actual scheduling happens via CronSchedulerManager reading from Firestore
   */
  scheduleDailyGameweekUpdate() {
    this.logger.info('scheduleDailyGameweekUpdate() called but scheduling is handled by CronSchedulerManager');
    // No-op: scheduling is handled by CronSchedulerManager
    return null;
  }

  /**
   * Execute the daily gameweek update
   * This is the actual function that runs the update
   */
  async runDailyGameweekUpdate() {
    const startTime = Date.now();
    let success = false;
    let errorMessage = null;
    
    try {
      this.logger.info('=== DAILY GAMEWEEK UPDATE STARTING ===');
      this.logger.info(`Timestamp: ${new Date().toISOString()}`);
      
      // Import and run the gameweek update
      const GameweekFirestoreService = require('./GameweekFirestoreService');
      const gameweekService = new GameweekFirestoreService();
      
      // Perform the update
      const result = await gameweekService.updateFromFPLAPI();
      
      if (result.success) {
        this.logger.success('=== DAILY UPDATE SUCCESSFUL ===');
        this.logger.success(`Updated to gameweek ${result.gameweek} (${result.season})`);
        this.logger.success(`Message: ${result.message}`);
        success = true;
      } else {
        this.logger.error('=== DAILY UPDATE FAILED ===');
        this.logger.error(`Error: ${result.message}`);
        errorMessage = result.message;
      }
      
      // Log the result
      const logEntry = {
        timestamp: new Date().toISOString(),
        success: result.success,
        gameweek: result.gameweek,
        season: result.season,
        message: result.message
      };
      
      this.logger.info(`[LOG] ${JSON.stringify(logEntry)}`);
      this.logger.info('=== DAILY GAMEWEEK UPDATE COMPLETED ===');
      
    } catch (error) {
      this.logger.error('=== DAILY UPDATE CRASHED ===');
      this.logger.error(`Fatal error: ${error.message}`);
      this.logger.error(`Stack trace: ${error.stack}`);
      errorMessage = error.message;
    } finally {
      // Log to Firestore if CronJobRegistrationService is available
      try {
        const CronJobRegistrationService = require('./CronJobRegistrationService');
        const cronJobRegistration = new CronJobRegistrationService();
        const duration = Math.round((Date.now() - startTime) / 1000); // Duration in seconds
        await cronJobRegistration.logJobExecution('daily-gameweek-update', success, duration, errorMessage);
      } catch (logError) {
        // Silently fail if logging service is not available
        this.logger.info('Could not log to Firestore (service may not be initialized)');
      }
    }
  }

  /**
   * Get scheduler status
   */
  getStatus() {
    return {
      isRunning: this.isRunning,
      scheduledTasks: Array.from(this.scheduledTasks.keys()),
      taskCount: this.scheduledTasks.size,
      uptime: this.isRunning ? 'Running since server start' : 'Not running'
    };
  }

  /**
   * Manually trigger a task (for testing)
   */
  async triggerTask(taskName) {
    if (!this.scheduledTasks.has(taskName)) {
      throw new Error(`Task '${taskName}' not found`);
    }

    this.logger.info(`Manually triggering task: ${taskName}`);
    
    switch (taskName) {
      case 'daily-gameweek-update':
        await this.runDailyGameweekUpdate();
        break;
      default:
        throw new Error(`Unknown task: ${taskName}`);
    }
  }

  /**
   * Get next run times for all tasks
   */
  getNextRunTimes() {
    const nextRuns = {};
    
    for (const [taskName, task] of this.scheduledTasks) {
      if (task.getStatus() === 'scheduled') {
        // Calculate next run time (approximate)
        const now = new Date();
        const nextRun = new Date(now);
        
        if (taskName === 'daily-gameweek-update') {
          // Next 6:00 AM UTC
          nextRun.setUTCHours(6, 0, 0, 0);
          if (nextRun <= now) {
            nextRun.setUTCDate(nextRun.getUTCDate() + 1);
          }
        }
        
        nextRuns[taskName] = nextRun.toISOString();
      }
    }
    
    return nextRuns;
  }
}

module.exports = InternalSchedulerService;
