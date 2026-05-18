const parser = require("cron-parser"); // ✅ Fixed import
const { Timestamp, FieldValue } = require("firebase-admin/firestore");

/**
 * CronJobRegistrationService
 * Registers all cron jobs in Firestore so they can be monitored in the admin panel
 * Supports manual next-run overrides for admin scheduling
 */
class CronJobRegistrationService {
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

  /**
   * Register all predefined cron jobs in Firestore
   */
  async registerAllCronJobs() {
    try {
      console.log("[CRON REGISTRATION] Registering all cron jobs in Firestore...");

      const cronJobs = [
        {
          jobId: "draft-reminders",
          jobName: "Draft Reminders",
          description: "Sends push notifications to users with incomplete drafts",
          schedule: "0 10 * * *",
          scheduleDescription: "Daily at 10:00 AM",
          category: "notifications",
          service: "DraftReminderService",
          isActive: true,
        },
        {
          jobId: "draft-cleanup",
          jobName: "Draft Cleanup",
          description: "Cleans up old draft data",
          schedule: "0 2 * * *",
          scheduleDescription: "Daily at 2:00 AM",
          category: "maintenance",
          service: "DraftReminderService",
          isActive: true,
        },
        {
          jobId: "inactivity-reminders",
          jobName: "Inactivity Reminders",
          description: "Sends reminders to inactive users",
          schedule: "0 12 * * *",
          scheduleDescription: "Daily at 12:00 PM (noon)",
          category: "notifications",
          service: "InactivityReminderService",
          isActive: true,
        },
        {
          jobId: "inactivity-cleanup",
          jobName: "Inactivity Data Cleanup",
          description: "Cleans up inactivity tracking data",
          schedule: "0 15 * * *",
          scheduleDescription: "Daily at 3:00 PM",
          category: "maintenance",
          service: "InactivityReminderService",
          isActive: true,
        },
        {
          jobId: "prediction-open-notifications",
          jobName: "Prediction Open Notifications",
          description: "Sends push notifications to ALL users when predictions window opens",
          schedule: "0 9 * * *",
          scheduleDescription: "Daily at 9:00 AM",
          category: "notifications",
          service: "PredictionNotificationService",
          isActive: true,
        },
        {
          jobId: "daily-gameweek-update",
          jobName: "Daily Gameweek Update",
          description: "Updates gameweek data from FPL API",
          schedule: "0 6 * * *",
          scheduleDescription: "Daily at 6:00 AM",
          category: "data-sync",
          service: "InternalSchedulerService",
          isActive: true,
        },
        {
          jobId: "data-health-monitoring",
          jobName: "Data Health Monitoring",
          description: "Monitors data health and auto-fixes issues",
          schedule: "0 1 * * *",
          scheduleDescription: "Daily at 1:00 AM",
          category: "monitoring",
          service: "AutomationService",
          isActive: true,
        },
        {
          jobId: "realtime-scoring-check",
          jobName: "Real-time Scoring Check",
          description: "Checks real-time scoring updates",
          schedule: "0 14 * * *",
          scheduleDescription: "Daily at 2:00 PM",
          category: "scoring",
          service: "AutomationService",
          isActive: true,
        },
        {
          jobId: "fixture-completion-check",
          jobName: "Fixture Completion Check",
          description: "Checks and completes finished fixtures",
          schedule: "0 16 * * *",
          scheduleDescription: "Daily at 4:00 PM",
          category: "data-sync",
          service: "AutomationService",
          isActive: true,
        },
        {
          jobId: "gameweek-auto-processing",
          jobName: "Weekly Gameweek Scoring & Rankings",
          description: "Processes completed gameweeks and calculates points",
          schedule: "0 2 * * *",
          scheduleDescription: "Daily at 2:00 AM",
          category: "scoring",
          service: "AutomationService",
          isActive: true,
        },
        {
          jobId: "gameweek-finalization",
          jobName: "Weekly Gameweek Finalization",
          description: "Locks the previous gameweek and calculates final standings",
          schedule: "0 6 * * 2",
          scheduleDescription: "Tuesdays at 6:00 AM",
          category: "scoring",
          service: "AutomationService",
          isActive: true,
        },
        {
          jobId: "send-weekly-summary",
          jobName: "Weekly Summary Emails",
          description: "Sends weekly overview emails to all subscribers",
          schedule: "0 9 * * 2",
          scheduleDescription: "Every Tuesday at 9:00 AM",
          category: "notifications",
          service: "WeeklyEmailDataService",
          isActive: true,
        },
        {
          jobId: "aggregate-api-usage",
          jobName: "API Usage Aggregation",
          description: "Aggregates API logs into daily summaries and cleans up old logs",
          schedule: "0 5 * * *",
          scheduleDescription: "Daily at 5:00 AM",
          category: "maintenance",
          service: "ApiUsageAggregationService",
          isActive: true,
        },
        {
          jobId: "live-fixture-sync",
          jobName: "Live Fixture Synchronization",
          description: "Synchronizes live scores and events during active matches",
          schedule: "* * * * *",
          scheduleDescription: "Every minute",
          category: "data-sync",
          service: "AutomationService",
          isActive: true,
        },
        {
          jobId: "dynamic-scheduler-watchdog",
          jobName: "Admin Manual Schedule Watcher",
          description: "Monitors Firestore for manual schedules set by Admin",
          schedule: "* * * * *",
          scheduleDescription: "Every minute",
          category: "monitoring",
          service: "ExecutionBridgeService",
          isActive: true,
        },
        {
          jobId: "system-observability-aggregator",
          jobName: "Platform Health Aggregator",
          description: "Synthesizes system telemetry and infrastructure metrics into professional health indices",
          schedule: "*/5 * * * *",
          scheduleDescription: "Every 5 minutes",
          category: "monitoring",
          service: "SystemHealthAggregator",
          isActive: true,
        },
        {
          jobId: "daily-player-roster-sync",
          jobName: "Daily Players Info Update",
          description: "Refreshes and updates the players information",
          schedule: "0 4 * * *",
          scheduleDescription: "Daily at 4:00 AM",
          category: "data-sync",
          service: "PlayersDailyUpdateService",
          isActive: true,
        },
      ];

      const batch = this.db.batch();
      const now = Timestamp.now();

      for (const job of cronJobs) {
        const jobRef = this.db.collection("cronJobs").doc(job.jobId);
        const existingJob = await jobRef.get();

        const jobData = {
          ...job,
          createdAt: (existingJob.exists && existingJob.data().createdAt) ? existingJob.data().createdAt : now,
          updatedAt: now,
          lastExecutionTime: existingJob.exists ? existingJob.data().lastExecutionTime || null : null,
          nextExecutionTime: existingJob.exists ?
            existingJob.data().nextExecutionTime || this.calculateNextRunTime(job.schedule) :
            this.calculateNextRunTime(job.schedule),
          manualNextExecutionTime: existingJob.exists ? existingJob.data().manualNextExecutionTime || null : null,
          lastStatus: existingJob.exists ? existingJob.data().lastStatus || "pending" : "pending",
          lastDuration: existingJob.exists ? existingJob.data().lastDuration || 0 : 0,
          successCount: existingJob.exists ? existingJob.data().successCount || 0 : 0,
          failureCount: existingJob.exists ? existingJob.data().failureCount || 0 : 0,
          lastErrorMessage: existingJob.exists ? existingJob.data().lastErrorMessage || null : null,
        };

        batch.set(jobRef, jobData, { merge: true });
      }

      await batch.commit();
      console.log(`[CRON REGISTRATION] Successfully registered ${cronJobs.length} cron jobs`);
      return cronJobs.length;
    } catch (error) {
      console.error("[CRON REGISTRATION]  Error registering cron jobs:", error);
      throw error;
    }
  }

  /**
   * Log execution for a job
   * Uses manualNextExecutionTime if set, then clears it
   */
  async logJobExecution(jobId, success, duration, errorMessage = null) {
    try {
      const jobRef = this.db.collection("cronJobs").doc(jobId);
      const jobDoc = await jobRef.get();
      if (!jobDoc.exists) return;

      const jobData = jobDoc.data();
      const now = Timestamp.now();

      // Determine nextExecutionTime: manual override has priority
      const nextExecutionTime = jobData.manualNextExecutionTime || this.calculateNextRunTime(jobData.schedule);

      // Clear manualNextExecutionTime after it is used once
      await jobRef.update({
        lastExecutionTime: now,
        lastStatus: success ? "success" : "failed",
        lastDuration: duration,
        updatedAt: now,
        successCount: (jobData.successCount || 0) + (success ? 1 : 0),
        failureCount: (jobData.failureCount || 0) + (success ? 0 : 1),
        nextExecutionTime,
        manualNextExecutionTime: null,
        lastErrorMessage: errorMessage,

      });

      await this.db.collection("cronJobLogs").add({
        jobId,
        jobName: jobData.jobName,
        executionTime: now,
        status: success ? "success" : "failed",
        duration,
        errorMessage,
      });
    } catch (error) {
      console.error(`[CRON REGISTRATION] Error logging execution for ${jobId}:`, error);
    }
  }

  /**
   * Calculate next run time from cron expression
   * Cron expressions are interpreted in the server's local timezone by default
   * This ensures times displayed match the schedule descriptions
   */
  calculateNextRunTime(cronExpression, fromDate = null, timezone = null) {
    try {
      let expression = cronExpression.trim();
      const parts = expression.split(/\s+/);
      // Remove seconds field if present (6 parts)
      if (parts.length === 6) expression = parts.slice(1).join(" ");

      const startDate = new Date((fromDate || new Date()).getTime() + 1000);

      // If no timezone provided, use server's local timezone
      // This ensures cron expressions like '0 0 6 * * *' mean "6:00 AM local", not "6:00 AM UTC"
      // Get server timezone (e.g., 'Africa/Dar_es_Salaam' for UTC+3)
      const serverTimezone = timezone || Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";

      const interval = parser.parseExpression(expression, {
        currentDate: startDate,
        tz: serverTimezone,
      });

      // Convert to UTC for storage (Firestore Timestamps are always UTC)
      // The Date object returned by interval.next() is already in UTC internally
      const nextDate = interval.next().toDate();
      return Timestamp.fromDate(nextDate);
    } catch (error) {
      console.error(`[CRON REGISTRATION] Error calculating next run for "${cronExpression}"`, error);
      // fallback to +1 hour in server local time, then convert to UTC
      const fallback = new Date();
      const localHours = fallback.getHours();
      fallback.setHours(localHours + 1, 0, 0, 0);
      return Timestamp.fromDate(fallback);
    }
  }

  /**
   * Produce a short human-readable schedule description for display
   * Falls back to returning the raw cron expression when parsing fails
   */
  getScheduleDescription(cronExpression) {
    try {
      let expression = cronExpression.trim();
      const parts = expression.split(/\s+/);
      if (parts.length === 6) expression = parts.slice(1).join(" ");

      // Use parser to compute next run and return a short description
      const interval = parser.parseExpression(expression, { tz: "UTC" });
      const next = interval.next().toDate();
      return `Next run: ${next.toUTCString()}`;
    } catch (error) {
      console.warn(`[CRON REGISTRATION] Could not create schedule description for "${cronExpression}": ${error.message}`);
      return cronExpression;
    }
  }
}

module.exports = CronJobRegistrationService;
