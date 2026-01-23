const express = require('express');
const router = express.Router();
const admin = require('firebase-admin');
const cronParser = require('cron-parser');


const { authenticateUser, requireAdmin } = require('../middleware/auth');

router.use(authenticateUser, requireAdmin);

/**
 * @route GET /api/admin/cron-jobs
 * @desc Get all cron jobs
 */
router.get('/', async (req, res) => {
  try {
    const db = admin.firestore();
    const snapshot = await db.collection('cronJobs').get();
    const CronJobRegistrationService = require('../services/CronJobRegistrationService');
    const cronJobRegistration = new CronJobRegistrationService();
    const now = new Date();
    
    const jobs = [];
    const batch = db.batch();
    let needsUpdate = false;
    
    for (const doc of snapshot.docs) {
      const jobData = doc.data();
      let nextExecutionTime = jobData.nextExecutionTime;
      
      // Helper function to convert Firestore Timestamp to Date
      const toDate = (timestamp) => {
        if (!timestamp) return null;
        if (timestamp.toDate && typeof timestamp.toDate === 'function') {
          return timestamp.toDate();
        }
        if (timestamp instanceof Date) {
          return timestamp;
        }
        if (typeof timestamp === 'string') {
          return new Date(timestamp);
        }
        return null;
      };
      
      // Check if nextExecutionTime is in the past or missing
      const nextTime = toDate(nextExecutionTime);
      const nowDate = new Date();
      
      // Compare in UTC to avoid timezone issues
      if (!nextTime || nextTime.getTime() <= nowDate.getTime()) {
        // Recalculate next execution time from current time
        // Use job's timezone if available, otherwise use server's local timezone
        // This ensures cron expressions are interpreted correctly
        const jobTimezone = jobData.timezone || null; // null means use server timezone
        nextExecutionTime = cronJobRegistration.calculateNextRunTime(jobData.schedule, null, jobTimezone);
        
        // Update in Firestore (but don't wait for it)
        const jobRef = db.collection('cronJobs').doc(doc.id);
        batch.update(jobRef, {
          nextExecutionTime: nextExecutionTime,
          scheduleDescription: jobData.scheduleDescription || '', 
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        needsUpdate = true;
      }
      
      // Convert Firestore Timestamps to ISO strings for API response
      // Firestore Timestamps are stored in UTC, and toISOString() outputs UTC with 'Z' suffix
      // Frontend will parse these as UTC and convert to local time for display
      const lastExecutionTimeDate = toDate(jobData.lastExecutionTime);
      const nextExecutionTimeDate = toDate(nextExecutionTime);
      
      jobs.push({
        jobId: doc.id,
        ...jobData,
        lastExecutionTime: lastExecutionTimeDate ? lastExecutionTimeDate.toISOString() : null,
        nextExecutionTime: nextExecutionTimeDate ? nextExecutionTimeDate.toISOString() : null,
        // Ensure isRunning is included (may be undefined if not set)
        isRunning: jobData.isRunning === true,
      });
    }
    
    // Commit batch update if needed (fire and forget)
    if (needsUpdate) {
      batch.commit().catch(err => {
        console.error('[ADMIN CRON JOBS] Error updating next execution times:', err);
      });
    }
    
    // If no jobs in database, return empty array
    res.json({
      success: true,
      data: jobs,
      count: jobs.length,
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error fetching cron jobs:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch cron jobs',
    });
  }
});

/**
 * @route GET /api/admin/cron-jobs/:jobId/logs
 * @desc Get logs for a specific cron job
 * Note: This route must be defined before /:jobId to avoid route conflicts
 */
router.get('/:jobId/logs', async (req, res) => {
  try {
    const { jobId } = req.params;
    const { limit = 50 } = req.query;
    const db = admin.firestore();
    
    // Query logs with composite index support
    // If index doesn't exist, catch the error and provide helpful message
    let snapshot;
    try {
      snapshot = await db.collection('cronJobLogs')
        .where('jobId', '==', jobId)
        .orderBy('executionTime', 'desc')
        .limit(parseInt(limit, 10))
        .get();
    } catch (queryError) {
      // Check if it's an index error
      if (queryError.code === 9 || queryError.message?.includes('index')) {
        console.error('[ADMIN CRON JOBS] Firestore index required for cronJobLogs query');
        // Fallback: get all logs and sort in memory (less efficient but works)
        const allSnapshot = await db.collection('cronJobLogs')
          .where('jobId', '==', jobId)
          .get();
        
        const allLogs = allSnapshot.docs.map(doc => ({
          logId: doc.id,
          ...doc.data(),
          executionTime: doc.data().executionTime?.toDate?.()?.toISOString() || doc.data().executionTime,
        }));
        
        // Sort by executionTime descending and limit
        allLogs.sort((a, b) => {
          const timeA = a.executionTime ? new Date(a.executionTime).getTime() : 0;
          const timeB = b.executionTime ? new Date(b.executionTime).getTime() : 0;
          return timeB - timeA;
        });
        
        const logs = allLogs.slice(0, parseInt(limit, 10));
        
        return res.json({
          success: true,
          data: logs,
          count: logs.length,
          warning: 'Firestore composite index not found. Using fallback query method.',
        });
      }
      throw queryError;
    }
    
    const logs = snapshot.docs.map(doc => ({
      logId: doc.id,
      ...doc.data(),
      executionTime: doc.data().executionTime?.toDate?.()?.toISOString() || doc.data().executionTime,
    }));
    
    res.json({
      success: true,
      data: logs,
      count: logs.length,
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error fetching cron job logs:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch cron job logs',
    });
  }
});

/**
 * @route GET /api/admin/cron-jobs/:jobId
 * @desc Get specific cron job
 */
router.get('/:jobId', async (req, res) => {
  try {
    const { jobId } = req.params;
    const db = admin.firestore();
    const doc = await db.collection('cronJobs').doc(jobId).get();
    
    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Cron job not found',
      });
    }
    
    const job = {
      jobId: doc.id,
      ...doc.data(),
      lastExecutionTime: doc.data().lastExecutionTime?.toDate?.()?.toISOString() || doc.data().lastExecutionTime,
      nextExecutionTime: doc.data().nextExecutionTime?.toDate?.()?.toISOString() || doc.data().nextExecutionTime,
    };
    
    res.json({
      success: true,
      data: job,
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error fetching cron job:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch cron job',
    });
  }
});

/**
 * @route POST /api/admin/cron-jobs/:jobId/enable
 * @desc Enable a cron job
 * Reschedules the job if it was previously disabled
 */
router.post('/:jobId/enable', async (req, res) => {
  try {
    const { jobId } = req.params;
    const db = admin.firestore();
    
    // Get current job data before updating
    const jobDoc = await db.collection('cronJobs').doc(jobId).get();
    if (!jobDoc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Cron job not found',
      });
    }
    
    const jobData = jobDoc.data();
    
    // Prepare update payload
    const updatePayload = {
      isActive: true,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };
    
    // Clear any stale running state when enabling
    // This ensures the job doesn't show as running if it was disabled while running
    if (jobData.isRunning === true || jobData.lastStatus === 'running') {
      updatePayload.isRunning = false;
      updatePayload.lastStatus = null;
    }
    
    // Update job to active and clear running state if needed
    await db.collection('cronJobs').doc(jobId).update(updatePayload);
    
    // Notify CronSchedulerManager to reschedule the job immediately
    // This ensures the job starts running right away instead of waiting for Firestore listener
    try {
      const CronSchedulerManager = require('../services/CronSchedulerManager');
      const schedulerManager = CronSchedulerManager.getInstance();
      if (schedulerManager && schedulerManager.isInitialized) {
        // Prepare job data with updated isActive status for scheduler
        const updatedJobData = {
          jobId,
          ...jobData,
          isActive: true,
        };
        await schedulerManager.handleJobUpdate(updatedJobData);
      }
    } catch (managerError) {
      console.warn(`[ADMIN CRON JOBS] Could not notify scheduler manager: ${managerError.message}`);
      // Continue anyway - Firestore listener should catch the change
    }
    
    res.json({
      success: true,
      message: 'Cron job enabled',
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error enabling cron job:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to enable cron job',
    });
  }
});

/**
 * @route POST /api/admin/cron-jobs/:jobId/disable
 * @desc Disable a cron job
 * Clears running state if job is currently running
 */
router.post('/:jobId/disable', async (req, res) => {
  try {
    const { jobId } = req.params;
    const db = admin.firestore();
    
    // Get current job state to check if it's running
    const jobDoc = await db.collection('cronJobs').doc(jobId).get();
    const isCurrentlyRunning = jobDoc.exists && jobDoc.data().isRunning === true;
    
    // Prepare update payload
    const updatePayload = {
      isActive: false,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };
    
    // If job is currently running, clear the running state
    if (isCurrentlyRunning) {
      updatePayload.isRunning = false;
      updatePayload.lastStatus = null; // Clear running status
    }
    
    await db.collection('cronJobs').doc(jobId).update(updatePayload);
    
    // Notify CronSchedulerManager to unschedule the job (it will handle clearing running state)
    try {
      const CronSchedulerManager = require('../services/CronSchedulerManager');
      const schedulerManager = CronSchedulerManager.getInstance();
      if (schedulerManager && schedulerManager.isInitialized) {
        await schedulerManager.unscheduleJob(jobId);
      }
    } catch (managerError) {
      console.warn(`[ADMIN CRON JOBS] Could not notify scheduler manager: ${managerError.message}`);
    }
    
    res.json({
      success: true,
      message: 'Cron job disabled',
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error disabling cron job:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to disable cron job',
    });
  }
});

/**
 * @route POST /api/admin/cron-jobs/:jobId/trigger
 * @desc Manually trigger a cron job
 * Uses CronSchedulerManager for consistent execution
 */
router.post('/:jobId/trigger', async (req, res) => {
  try {
    const { jobId } = req.params;
    const db = admin.firestore();
    
    console.log(`[ADMIN CRON JOBS] Manual trigger requested for job: ${jobId}`);
    
    // Get job details from Firestore
    const jobDoc = await db.collection('cronJobs').doc(jobId).get();
    if (!jobDoc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Cron job not found',
      });
    }
    
    const jobData = jobDoc.data();
    
    // Use CronSchedulerManager if available (preferred method)
    const CronSchedulerManager = require('../services/CronSchedulerManager');
    const schedulerManager = CronSchedulerManager.getInstance();
    
    if (schedulerManager && schedulerManager.isInitialized) {
      // Use the manager's trigger method
      try {
        const result = await schedulerManager.triggerJob(jobId);
        
        if (result.queued) {
          res.json({
            success: true,
            queued: true,
            message: result.message,
            queueInfo: result.queueInfo,
            executionTime: new Date().toISOString(),
          });
          return;
        }
      
        res.json({
          success: result.success !== false,
          queued: false,
          message: result.success !== false 
            ? `Cron job '${jobData.jobName}' triggered successfully`
            : `Cron job '${jobData.jobName}' execution failed: ${result.error}`,
          executionTime: new Date().toISOString(),
          error: result.error || null,
        });
        return;
      } catch (managerError) {
        console.error(`[ADMIN CRON JOBS] Error triggering via manager: ${managerError.message}`);
        // Fall through to fallback
      }
    }
    
    // Fallback to direct execution if manager not available or failed
    console.warn(`[ADMIN CRON JOBS] Using fallback execution method`);
    
    // Fallback: Execute directly (old method)
    const startTime = Date.now();
    let success = false;
    let errorMessage = null;
    
    try {
      // Execute the actual job based on jobId
      switch (jobId) {
        case 'daily-gameweek-update': {
          const InternalSchedulerService = require('../services/InternalSchedulerService');
          const scheduler = new InternalSchedulerService();
          await scheduler.runDailyGameweekUpdate();
          success = true;
          break;
        }
        // Note: daily-points-calculation has been consolidated into gameweek-auto-processing
        // Use 'gameweek-auto-processing' instead for comprehensive gameweek processing
        case 'weekly-gameweek-finalization': {
          const AutomationService = require('../services/AutomationService');
          const automationService = new AutomationService();
          if (!automationService.isRunning) {
            automationService.start();
          }
          await automationService.runWeeklyGameweekFinalization();
          success = true;
          break;
        }
        case 'team-performance-updates': {
          const AutomationService = require('../services/AutomationService');
          const automationService = new AutomationService();
          if (!automationService.isRunning) {
            automationService.start();
          }
          await automationService.runTeamPerformanceUpdates();
          success = true;
          break;
        }
        case 'fixture-completion-check': {
          const AutomationService = require('../services/AutomationService');
          const automationService = new AutomationService();
          if (!automationService.isRunning) {
            automationService.start();
          }
          await automationService.runFixtureCompletionCheck();
          success = true;
          break;
        }
        case 'draft-reminders': {
          const DraftReminderService = require('../services/DraftReminderService');
          const draftReminderService = new DraftReminderService();
          await draftReminderService.checkIncompleteDrafts();
          success = true;
          break;
        }
        case 'draft-cleanup': {
          const DraftReminderService = require('../services/DraftReminderService');
          const draftReminderService = new DraftReminderService();
          await draftReminderService.cleanupOldDrafts();
          success = true;
          break;
        }
        case 'inactivity-reminders': {
          const InactivityReminderService = require('../services/InactivityReminderService');
          const inactivityReminderService = new InactivityReminderService();
          await inactivityReminderService.checkInactiveUsers();
          success = true;
          break;
        }
        case 'inactivity-cleanup': {
          const InactivityReminderService = require('../services/InactivityReminderService');
          const inactivityReminderService = new InactivityReminderService();
          await inactivityReminderService.cleanupInactivityData();
          success = true;
          break;
        }
        default:
          console.log(`[ADMIN CRON JOBS] Job ${jobId} triggered (no execution method available)`);
          success = true;
          break;
      }
    } catch (executionError) {
      console.error(`[ADMIN CRON JOBS] Error executing job ${jobId}:`, executionError);
      errorMessage = executionError.message;
      success = false;
    }
    
    const duration = Date.now() - startTime;
    
    // Log execution to Firestore
    const CronJobRegistrationService = require('../services/CronJobRegistrationService');
    const cronJobRegistration = new CronJobRegistrationService();
    await cronJobRegistration.logJobExecution(jobId, success, duration, errorMessage);
    
    res.json({
      success: true,
      message: `Cron job '${jobData.jobName}' executed ${success ? 'successfully' : 'with errors'}`,
      executionTime: new Date().toISOString(),
      duration: `${duration}ms`,
      status: success ? 'success' : 'failed',
      error: errorMessage,
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error triggering cron job:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to trigger cron job',
    });
  }
});

/**
 * @route PUT /api/admin/cron-jobs/:jobId/schedule
 * @desc Update cron job schedule
 */
router.put('/:jobId/schedule', async (req, res) => {
  try {
    const { jobId } = req.params;
    const { schedule, manualNextExecutionTime, timezone } = req.body;

    // If client provided a manual one-off execution time, we'll accept it
    // and store it directly. Otherwise, require a cron schedule expression.
    // The frontend sends UTC ISO strings (e.g., "2024-01-15T10:00:00.000Z")
    // new Date() correctly parses ISO strings with 'Z' suffix as UTC
    let nextExecutionTime = null;
    if (manualNextExecutionTime) {
      try {
        // Parse ISO string as UTC (new Date correctly handles 'Z' suffix)
        const manualDate = new Date(manualNextExecutionTime);
        if (isNaN(manualDate.getTime())) throw new Error('Invalid date');
        // Firestore Timestamp stores times in UTC
        nextExecutionTime = admin.firestore.Timestamp.fromDate(manualDate);
      } catch (err) {
        return res.status(400).json({ success: false, error: 'Invalid manualNextExecutionTime' });
      }
    }

    if (!nextExecutionTime && !schedule) {
      return res.status(400).json({
        success: false,
        error: 'Schedule (cron expression) or manualNextExecutionTime is required',
      });
    }

    // If a recurring schedule string was provided, validate it
    if (schedule) {
      let expression = schedule.trim();
      const parts = expression.split(/\s+/);

      if (parts.length === 6) {
        // Remove seconds field for cron-parser
        expression = parts.slice(1).join(' ');
      } else if (parts.length !== 5) {
        return res.status(400).json({
          success: false,
          error: 'Invalid cron expression. Must be 5 or 6 fields (minute hour day month weekday)',
        });
      }

      // Check if cron-parser can parse it
      // Validate in server's local timezone (cron expressions represent local times)
      try {
        const serverTimezone = Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
        cronParser.parseExpression(expression, { tz: serverTimezone });
      } catch (parseError) {
        return res.status(400).json({
          success: false,
          error: `Invalid cron expression: ${parseError.message}`,
        });
      }
    }

    const db = admin.firestore();
    const jobRef = db.collection('cronJobs').doc(jobId);
    const jobDoc = await jobRef.get();

    if (!jobDoc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Cron job not found',
      });
    }

    const jobData = jobDoc.data();
    const scheduleDescription = jobData.scheduleDescription || '';

    // Calculate next execution time using CronJobRegistrationService if not provided
    const CronJobRegistrationService = require('../services/CronJobRegistrationService');
    const cronJobRegistration = new CronJobRegistrationService();
    if (!nextExecutionTime && schedule) {
      // Use provided timezone or server's local timezone (null means use server timezone)
      // Cron expressions represent local times, not UTC times
      // When calculating, we interpret them in the appropriate timezone
      const timezoneForCalculation = timezone || null;
      nextExecutionTime = cronJobRegistration.calculateNextRunTime(schedule, null, timezoneForCalculation);
    }

    // Prepare update payload
    const updatePayload = {
      schedule: schedule || jobData.schedule,
      scheduleDescription,
      nextExecutionTime, // Firestore Timestamp - already set correctly above
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    // Store timezone if provided (for recurring schedules with specific timezone)
    // Most jobs use UTC by default, but we allow storing timezone for future use
    if (timezone) {
      updatePayload.timezone = timezone;
    }

    // If this is a manual one-off schedule, set manualNextExecutionTime and keep nextExecutionTime
    // The nextExecutionTime is already set to the manual time above
    // If this is a recurring schedule, nextExecutionTime was calculated from cron expression
    if (manualNextExecutionTime) {
      updatePayload.manualNextExecutionTime = nextExecutionTime;
    } else {
      // Clear manualNextExecutionTime when switching to recurring schedule
      updatePayload.manualNextExecutionTime = null;
    }

    // Update the job in Firestore
    await jobRef.update(updatePayload);

    // Notify CronSchedulerManager to reschedule if active
    try {
      const CronSchedulerManager = require('../services/CronSchedulerManager');
      const schedulerManager = CronSchedulerManager.getInstance();
      if (schedulerManager && schedulerManager.isInitialized) {
        const updatedJobData = Object.assign({}, jobData, { jobId });
        if (schedule) updatedJobData.schedule = schedule;
        if (manualNextExecutionTime) updatedJobData.manualNextExecutionTime = nextExecutionTime;
        updatedJobData.scheduleDescription = scheduleDescription;
        await schedulerManager.handleJobUpdate(updatedJobData);
      }
    } catch (managerError) {
      console.warn(`[ADMIN CRON JOBS] Could not notify scheduler manager: ${managerError.message}`);
    }

    // Convert Firestore Timestamp to ISO string for response
    // Firestore Timestamps are stored in UTC, and toISOString() outputs UTC with 'Z' suffix
    // Frontend will parse these as UTC and convert to local time for display
    const nextExecutionTimeDate = nextExecutionTime.toDate
      ? nextExecutionTime.toDate()
      : new Date(nextExecutionTime);

    res.json({
      success: true,
      message: 'Cron job schedule updated successfully',
      data: {
        jobId,
        schedule,
        scheduleDescription,
        nextExecutionTime: nextExecutionTimeDate.toISOString(),
      },
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error updating cron job schedule:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to update cron job schedule',
    });
  }
});

/**
 * @route GET /api/admin/cron-jobs/queue/status
 * @desc Get queue status and pending jobs
 */
router.get('/queue/status', async (req, res) => {
  try {
    const db = admin.firestore();
    const CronSchedulerManager = require('../services/CronSchedulerManager');
    const schedulerManager = CronSchedulerManager.getInstance();
    
    // Get pending queue entries
    const queueSnapshot = await db.collection('cronJobQueue')
      .where('status', '==', 'pending')
      .orderBy('priorityValue', 'desc')
      .orderBy('queuedAt', 'asc')
      .get();
    
    const queueEntries = queueSnapshot.docs.map((doc, index) => ({
      queueId: doc.id,
      ...doc.data(),
      position: index + 1,
      queuedAt: doc.data().queuedAt?.toDate?.()?.toISOString() || doc.data().queuedAt
    }));
    
    // Get manager status
    const managerStatus = schedulerManager ? schedulerManager.getStatus() : null;
    
    res.json({
      success: true,
      data: {
        queueSize: queueEntries.length,
        pendingJobs: queueEntries,
        managerStatus: managerStatus
      }
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error fetching queue status:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch queue status',
    });
  }
});

/**
 * @route PUT /api/admin/cron-jobs/config
 * @desc Update global cron job configuration
 */
router.put('/config', async (req, res) => {
  try {
    const { maxConcurrentJobs } = req.body;
    const CronSchedulerManager = require('../services/CronSchedulerManager');
    const schedulerManager = CronSchedulerManager.getInstance();
    
    if (!schedulerManager) {
      return res.status(503).json({
        success: false,
        error: 'Scheduler manager not initialized'
      });
    }
    
    const config = {};
    if (maxConcurrentJobs !== undefined) {
      if (typeof maxConcurrentJobs !== 'number' || maxConcurrentJobs < 1) {
        return res.status(400).json({
          success: false,
          error: 'maxConcurrentJobs must be a positive number'
        });
      }
      config.maxConcurrentJobs = maxConcurrentJobs;
    }
    
    if (Object.keys(config).length === 0) {
      return res.status(400).json({
        success: false,
        error: 'No valid configuration provided'
      });
    }
    
    schedulerManager.updateConfig(config);
    
    res.json({
      success: true,
      message: 'Configuration updated successfully',
      config: schedulerManager.getStatus()
    });
  } catch (error) {
    console.error('[ADMIN CRON JOBS] Error updating configuration:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to update configuration',
    });
  }
});

module.exports = router;


