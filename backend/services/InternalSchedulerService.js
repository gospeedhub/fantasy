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
   * This will automatically schedule all tasks when the backend server starts
   */
  start() {
    if (this.isRunning) {
      this.logger.info('Scheduler is already running');
      return;
    }

    this.logger.info('Starting internal scheduler service...');
    this.isRunning = true;

    // Schedule daily gameweek update at 6:00 AM UTC
    this.scheduleDailyGameweekUpdate();

    // Schedule other potential tasks here in the future
    // this.scheduleWeeklyReports();
    // this.scheduleMonthlyCleanup();

    this.logger.success('Internal scheduler service started successfully!');
    this.logger.info('All tasks are now scheduled and will run automatically');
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
   * Runs every day at 6:00 AM UTC automatically
   */
  scheduleDailyGameweekUpdate() {
    try {
      this.logger.info('Scheduling daily gameweek update...');
      
      // Cron expression: 6:00 AM UTC every day
      // Format: second minute hour day month weekday
      const cronExpression = '0 0 6 * * *'; // 6:00 AM UTC daily
      
      const task = cron.schedule(cronExpression, async () => {
        await this.runDailyGameweekUpdate();
      }, {
        scheduled: true,
        timezone: 'UTC'
      });

      this.scheduledTasks.set('daily-gameweek-update', task);
      
      this.logger.success('Daily gameweek update scheduled successfully!');
      this.logger.info('Next run: Every day at 6:00 AM UTC');
      this.logger.info('Cron expression: 0 0 6 * * *');
      
    } catch (error) {
      this.logger.error(`Failed to schedule daily gameweek update: ${error.message}`);
      throw error;
    }
  }

  /**
   * Execute the daily gameweek update
   * This is the actual function that runs the update
   */
  async runDailyGameweekUpdate() {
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
      } else {
        this.logger.error('=== DAILY UPDATE FAILED ===');
        this.logger.error(`Error: ${result.message}`);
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
