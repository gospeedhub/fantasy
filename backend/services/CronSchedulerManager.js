const cron = require('node-cron');
const admin = require('firebase-admin');

// Global instance management (singleton pattern)
// This allows routes and other modules to access the scheduler manager
// without circular dependencies
let cronSchedulerManagerInstance = null;

/**
 * CronSchedulerManager
 * * Dynamic scheduler that reads cron job configurations from Firestore
 * and manages node-cron tasks in real-time. This allows admins to:
 * - Enable/disable jobs dynamically
 * - Change schedules without server restart
 * - Control job execution from the admin panel
 * * Architecture:
 * - Reads job definitions from Firestore 'cronJobs' collection
 * - Maintains a map of active cron tasks (jobId -> task)
 * - Listens to Firestore changes to update schedules in real-time
 * - Executes jobs only if they're marked as active in Firestore
 * * @class CronSchedulerManager
 */
class CronSchedulerManager {
  constructor() {
    this.db = admin.firestore();
    this.activeTasks = new Map(); // jobId -> { task, jobData }
    this.jobExecutors = new Map(); // jobId -> execution function
    this.isInitialized = false;
    this.firestoreListener = null;
    
    // Running jobs tracking
    this.runningJobs = new Map(); // jobId -> { startTime }
    this.currentExecutions = 0; // Current number of concurrent executions
    
    // Resource limits (configurable, defaults below)
    this.maxConcurrentJobs = 5; // Global limit for concurrent job executions
    
    // Job execution promises for tracking
    this.executionPromises = new Map(); // jobId -> Promise
    
    this.logger = {
      info: (msg) => console.log(`[CRON MANAGER] ${msg}`),
      error: (msg) => console.error(`[CRON MANAGER ERROR] ${msg}`),
      success: (msg) => console.log(`[CRON MANAGER SUCCESS] ${msg}`),
      warn: (msg) => console.warn(`[CRON MANAGER WARN] ${msg}`)
    };
  }

  // ==========================================
  // 1. LIFECYCLE & INITIALIZATION
  // ==========================================

  /**
   * Initialize the scheduler manager
   * - Loads all jobs from Firestore
   * - Schedules active jobs
   * - Sets up Firestore listener for real-time updates
   */
  async initialize() {
    if (this.isInitialized) {
      this.logger.warn('Scheduler manager already initialized');
      return;
    }

    try {
      this.logger.info('Initializing CronSchedulerManager...');

      // Load all jobs from Firestore
      const jobsSnapshot = await this.db.collection('cronJobs').get();
      this.logger.info(`Found ${jobsSnapshot.size} cron jobs in Firestore`);

      // Schedule active jobs
      for (const doc of jobsSnapshot.docs) {
        const jobData = { jobId: doc.id, ...doc.data() };
        if (jobData.isActive) {
          await this.scheduleJob(jobData);
        }
      }

      // Set up Firestore listener for real-time updates
      this.setupFirestoreListener();

      this.isInitialized = true;
      this.logger.success(`CronSchedulerManager initialized. ${this.activeTasks.size} active jobs scheduled.`);
      
      // Set global instance for access from routes
      cronSchedulerManagerInstance = this;
    } catch (error) {
      this.logger.error(`Failed to initialize CronSchedulerManager: ${error.message}`);
      throw error;
    }
  }

  /**
   * Stop all scheduled jobs and cleanup
   */
  stop() {
    this.logger.info('Stopping CronSchedulerManager...');

    // Unschedule all jobs (fire and forget during shutdown)
    for (const jobId of this.activeTasks.keys()) {
      this.unscheduleJob(jobId).catch(err => 
        this.logger.warn(`Error unscheduling job ${jobId} during shutdown: ${err.message}`)
      );
    }

    // Remove Firestore listener
    if (this.firestoreListener) {
      this.firestoreListener();
      this.firestoreListener = null;
    }

    this.isInitialized = false;
    this.logger.success('CronSchedulerManager stopped');
  }

  // ==========================================
  // 2. EXECUTOR REGISTRATION
  // ==========================================

  /**
   * Register a job executor function
   * This maps a jobId to its actual execution function
   * * @param {string} jobId - Unique job identifier
   * @param {Function} executor - Async function that executes the job
   */
  registerJobExecutor(jobId, executor) {
    if (typeof executor !== 'function') {
      throw new Error(`Executor for job ${jobId} must be a function`);
    }
    this.jobExecutors.set(jobId, executor);
    this.logger.info(`Registered executor for job: ${jobId}`);
  }

  /**
   * Register multiple job executors at once
   * * @param {Object} executors - Map of jobId -> executor function
   */
  registerJobExecutors(executors) {
    for (const [jobId, executor] of Object.entries(executors)) {
      this.registerJobExecutor(jobId, executor);
    }
  }

  // ==========================================
  // 3. FIRESTORE SYNC & REAL-TIME UPDATES
  // ==========================================

  /**
   * Set up Firestore listener to watch for job changes
   * Updates schedules in real-time when admins modify jobs
   */
  setupFirestoreListener() {
    this.logger.info('Setting up Firestore listener for cron job changes...');

    this.firestoreListener = this.db.collection('cronJobs')
      .onSnapshot(
        (snapshot) => {
          snapshot.docChanges().forEach((change) => {
            const jobData = { jobId: change.doc.id, ...change.doc.data() };
            
            if (change.type === 'added' || change.type === 'modified') {
              this.handleJobUpdate(jobData);
            } else if (change.type === 'removed') {
              this.handleJobRemoval(change.doc.id).catch(err => 
                this.logger.warn(`Error handling job removal for ${change.doc.id}: ${err.message}`)
              );
            }
          });
        },
        (error) => {
          this.logger.error(`Firestore listener error: ${error.message}`);
        }
      );

    this.logger.success('Firestore listener active - jobs will update in real-time');
  }

  /**
   * Handle job update (added or modified)
   * * @param {Object} jobData - Job data from Firestore
   */
  async handleJobUpdate(jobData) {
    try {
      // Validate required fields
      if (!jobData.schedule) {
        this.logger.warn(`Job ${jobData.jobId} missing schedule, skipping`);
        return;
      }

      // If we already have this job scheduled in-memory, check whether the
      // Firestore update contains any significant changes that require
      // rescheduling. We should ignore updates that only change timing
      // metadata (nextExecutionTime, lastExecutionTime, updatedAt) to avoid
      // creating a loop where the manager writes nextExecutionTime and then
      // reacts to its own write.
      const existingEntry = this.activeTasks.get(jobData.jobId);
      if (existingEntry && existingEntry.jobData) {
        const existing = existingEntry.jobData;
        const significantKeys = ['schedule', 'isActive', 'manualNextExecutionTime', 'timezone', 'priority'];
        let significantChange = false;
        for (const k of significantKeys) {
          const a = existing[k];
          const b = jobData[k];
          
          // Treat null and undefined as the same to avoid loops
          const valA = a === undefined ? null : a;
          const valB = b === undefined ? null : b;

          // Compare Firestore Timestamps by value if present
          const aVal = valA && valA.toDate ? valA.toDate().toISOString() : JSON.stringify(valA);
          const bVal = valB && valB.toDate ? valB.toDate().toISOString() : JSON.stringify(valB);

          if (aVal !== bVal) {
            significantChange = true;
            break;
          }
        }

        if (!significantChange) {
          // Only metadata changed (likely nextExecutionTime/updatedAt). Update
          // our cached jobData and skip rescheduling to avoid loop.
          this.logger.info(`Ignoring non-significant Firestore update for ${jobData.jobId}`);
          existingEntry.jobData = jobData;
          this.activeTasks.set(jobData.jobId, existingEntry);
          return;
        }
      }
      // Check if executor is registered
      if (!this.jobExecutors.has(jobData.jobId)) {
        this.logger.warn(`No executor registered for job ${jobData.jobId}, skipping`);
        return;
      }

      if (jobData.isActive) {
        // Job is active - schedule or reschedule it
        await this.scheduleJob(jobData);
      } else {
        // Job is inactive - unschedule it and clear running state
        await this.unscheduleJob(jobData.jobId);
      }
    } catch (error) {
      this.logger.error(`Error handling job update for ${jobData.jobId}: ${error.message}`);
    }
  }

  /**
   * Handle job removal
   * * @param {string} jobId - Job ID to remove
   */
  async handleJobRemoval(jobId) {
    this.logger.info(`Job ${jobId} removed from Firestore, unscheduling...`);
    await this.unscheduleJob(jobId);
  }

  // ==========================================
  // 4. SCHEDULING LOGIC
  // ==========================================

  /**
   * Schedule a cron job
   * Creates or updates a node-cron task based on Firestore configuration
   * * @param {Object} jobData - Job configuration from Firestore
   */
  async scheduleJob(jobData) {
    const { jobId, schedule, scheduleDescription } = jobData;

    try {
      // Validate cron expression
      const cronExpression = this.normalizeCronExpression(schedule);
      if (!cron.validate(cronExpression)) {
        throw new Error(`Invalid cron expression: ${schedule}`);
      }

      // Stop existing task if any
      if (this.activeTasks.has(jobId)) {
        this.logger.info(`Rescheduling job: ${jobId}`);
        await this.unscheduleJob(jobId);
      } else {
        this.logger.info(`Scheduling new job: ${jobId}`);
      }

      // Get executor function
      const executor = this.jobExecutors.get(jobId);
      if (!executor) {
        throw new Error(`No executor registered for job ${jobId}`);
      }

      // Create cron task
      // Use job's timezone if provided, otherwise use server's local timezone
      // This ensures cron expressions are interpreted in the correct timezone
      const serverTimezone = Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
      const taskTimezone = jobData.timezone || serverTimezone;
      
      const task = cron.schedule(cronExpression, async () => {
        const result = await this.executeJob(jobId, true);
        if (result.queued) {
          this.logger.info(`Scheduled execution of ${jobId} queued: ${result.message}`);
        }
      }, {
        scheduled: true,
        timezone: taskTimezone
      });

      // Store task and job data
      const activeEntry = {
        task,
        jobData,
        scheduledAt: new Date(),
        manualTimer: null
      };

      // If admin set a manualNextExecutionTime (one-off), schedule a one-off timer
      // Firestore Timestamp stores times in UTC, so manualDate is in UTC
      try {
        const manualTs = jobData.manualNextExecutionTime;
        if (manualTs) {
          // Firestore Timestamp -> Date (UTC)
          // Both toDate() and getTime() work with UTC, ensuring correct scheduling
          const manualDate = manualTs.toDate ? manualTs.toDate() : new Date(manualTs);
          const now = new Date(); // Current time in UTC (Date objects in JS use UTC internally)
          // Calculate milliseconds until execution (using UTC timestamps)
          const msUntil = manualDate.getTime() - now.getTime();
          if (msUntil > 1000) {
            this.logger.info(`Scheduling one-off manual execution for ${jobId} at ${manualDate.toISOString()} UTC`);
            const timerId = setTimeout(async () => {
              try {
                await this.executeJob(jobId, false);
              } catch (err) {
                this.logger.error(`Manual scheduled execution for ${jobId} failed: ${err.message}`);
              }
            }, msUntil);
            activeEntry.manualTimer = timerId;
          } else if (msUntil > -60000) {
            // If manual time is within the last minute, trigger immediately
            this.logger.info(`Manual execution time for ${jobId} is imminent/past; triggering now`);
            setImmediate(() => this.executeJob(jobId, false).catch(err => this.logger.error(err.message)));
          }
        }
      } catch (err) {
        this.logger.warn(`Failed to schedule manualNextExecutionTime for ${jobId}: ${err.message}`);
      }

      this.activeTasks.set(jobId, activeEntry);

      // Update next execution time in Firestore
      // Skip this if manualNextExecutionTime is set (one-off manual schedule)
      // The PUT endpoint already set nextExecutionTime correctly for manual schedules
      if (!jobData.manualNextExecutionTime) {
        // Use job's timezone when recalculating, if available (null means use server timezone)
        const jobTimezone = jobData.timezone || null;
        await this.updateNextExecutionTime(jobId, schedule, jobTimezone);
      }

      this.logger.success(`Job ${jobId} scheduled: ${scheduleDescription || schedule}`);
    } catch (error) {
      this.logger.error(`Failed to schedule job ${jobId}: ${error.message}`);
      throw error;
    }
  }

  /**
   * Unschedule a cron job
   * Stops and removes the node-cron task
   * * @param {string} jobId - Job ID to unschedule
   */
  async unscheduleJob(jobId) {
    if (this.activeTasks.has(jobId)) {
      const entry = this.activeTasks.get(jobId);
      const { task, manualTimer } = entry;
      try {
        if (task && typeof task.destroy === 'function') {
          task.destroy();
        }
      } catch (err) {
        this.logger.warn(`Error destroying cron task for ${jobId}: ${err.message}`);
      }

      // Clear any manual one-off timer
      try {
        if (manualTimer) {
          clearTimeout(manualTimer);
        }
      } catch (err) {
        this.logger.warn(`Error clearing manual timer for ${jobId}: ${err.message}`);
      }

      this.activeTasks.delete(jobId);
      this.logger.info(`Job ${jobId} unscheduled`);
    }
    
    // Clear running state in Firestore if job is currently running
    // This ensures the UI updates correctly when a job is disabled while running
    try {
      const jobDoc = await this.db.collection('cronJobs').doc(jobId).get();
      if (jobDoc.exists) {
        const jobData = jobDoc.data();
        if (jobData.isRunning === true) {
          await this.db.collection('cronJobs').doc(jobId).update({
            isRunning: false,
            lastStatus: null, // Clear running status
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          this.logger.info(`Cleared running state for disabled job: ${jobId}`);
        }
      }
    } catch (err) {
      this.logger.warn(`Error clearing running state for ${jobId}: ${err.message}`);
    }
  }

  // ==========================================
  // 5. JOB EXECUTION & QUEUING
  // ==========================================

  /**
   * Execute a cron job with concurrent execution prevention and resource limits
   * Jobs run to completion without timeout restrictions
   * * @param {string} jobId - Job ID to execute
   * @param {boolean} fromQueue - Whether this execution is from queue
   * @returns {Promise<Object>} Execution result with queue info if queued
   */
  async executeJob(jobId, fromQueue = false) {
    // Check if job is already running
    const isRunning = await this.isJobRunning(jobId);
    if (isRunning) {
      // Job is running, add to queue
      const jobDoc = await this.db.collection('cronJobs').doc(jobId).get();
      const jobData = jobDoc.exists ? jobDoc.data() : {};
      const priority = jobData.priority || 'medium';
      
      const queueInfo = await this.addToQueue(jobId, fromQueue ? 'scheduled' : 'manual', priority);
      
      this.logger.warn(`Job ${jobId} is already running, queued for later execution (position: ${queueInfo.position})`);
      
      return {
        queued: true,
        queueInfo: queueInfo,
        message: `Job is currently running. It has been queued and will run after the current execution finishes (position: ${queueInfo.position})`
      };
    }
    
    // Check resource limits
    if (this.currentExecutions >= this.maxConcurrentJobs) {
      // At capacity, add to queue
      const jobDoc = await this.db.collection('cronJobs').doc(jobId).get();
      const jobData = jobDoc.exists ? jobDoc.data() : {};
      const priority = jobData.priority || 'medium';
      
      const queueInfo = await this.addToQueue(jobId, fromQueue ? 'scheduled' : 'manual', priority);
      
      this.logger.warn(`Max concurrent jobs reached (${this.maxConcurrentJobs}), job ${jobId} queued (position: ${queueInfo.position})`);
      
      return {
        queued: true,
        queueInfo: queueInfo,
        message: `Maximum concurrent jobs limit reached. Job has been queued and will run when capacity is available (position: ${queueInfo.position})`
      };
    }
    
    // Proceed with execution
    return await this._executeJobInternal(jobId);
  }

  /**
   * Internal job execution - jobs run to completion without timeout restrictions
   * * @param {string} jobId - Job ID to execute
   * @returns {Promise<Object>} Execution result
   */
  async _executeJobInternal(jobId) {
    const startTime = Date.now();
    let success = false;
    let errorMessage = null;

    try {
      // Get job configuration
      const jobDoc = await this.db.collection('cronJobs').doc(jobId).get();
      
      if (!jobDoc.exists) {
        this.logger.warn(`Job ${jobId} no longer exists in Firestore, unscheduling...`);
        await this.unscheduleJob(jobId);
        return { success: false, error: 'Job no longer exists' };
      }

      const jobData = jobDoc.data();
      if (!jobData.isActive) {
        this.logger.info(`Job ${jobId} is inactive, skipping execution`);
        await this.unscheduleJob(jobId);
        return { success: false, error: 'Job is inactive' };
      }

      // Update status to running in Firestore
      await this.db.collection('cronJobs').doc(jobId).update({
        isRunning: true,
        lastStatus: 'running',
        lastExecutionTime: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Track running job
      this.currentExecutions++;
      const runningJobInfo = {
        startTime: startTime
      };
      this.runningJobs.set(jobId, runningJobInfo);

      this.logger.info(`Executing job: ${jobId} (running to completion)`);

      // Get executor
      const executor = this.jobExecutors.get(jobId);
      if (!executor) {
        throw new Error(`No executor registered for job ${jobId}`);
      }

      // Execute job - run to completion without timeout
      await executor();

      success = true;
      this.logger.success(`Job ${jobId} executed successfully`);
    } catch (error) {
      errorMessage = error.message;
      this.logger.error(`Job ${jobId} execution failed: ${errorMessage}`);
    } finally {
      // Cleanup
      this.runningJobs.delete(jobId);
      this.currentExecutions = Math.max(0, this.currentExecutions - 1);
      
      // Update Firestore status
      await this.db.collection('cronJobs').doc(jobId).update({
        isRunning: false,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Log execution result
      const duration = Date.now() - startTime;
      await this.logJobExecution(jobId, success, duration, errorMessage);
      
      // Process queue after execution completes
      setImmediate(() => this.processQueue().catch(err => {
        this.logger.error(`Error processing queue: ${err.message}`);
      }));
    }

    return {
      success: success,
      error: errorMessage,
      queued: false
    };
  }

  /**
   * Manually trigger a job execution
   * Bypasses the cron schedule and runs immediately or queues if needed
   * * @param {string} jobId - Job ID to trigger
   * @returns {Promise<Object>} Execution result with queue info if queued
   */
  async triggerJob(jobId) {
    if (!this.jobExecutors.has(jobId)) {
      throw new Error(`No executor registered for job ${jobId}`);
    }

    this.logger.info(`Manually triggering job: ${jobId}`);
    const result = await this.executeJob(jobId, false);
    
    if (result.queued) {
      return {
        queued: true,
        queueInfo: result.queueInfo,
        message: result.message
      };
    }
    
    return {
      queued: false,
      success: result.success,
      error: result.error
    };
  }

  // ==========================================
  // 6. QUEUE DATABASE OPERATIONS
  // ==========================================

  /**
   * Add job to queue in Firestore
   * * @param {string} jobId - Job ID to queue
   * @param {string} triggerType - 'scheduled' or 'manual'
   * @param {string} priority - 'high', 'medium', or 'low'
   * @returns {Promise<Object>} Queue entry with position
   */
  async addToQueue(jobId, triggerType = 'manual', priority = 'medium') {
    const priorityValues = { high: 3, medium: 2, low: 1 };
    const priorityValue = priorityValues[priority] || 2;
    
    // Get current queue to calculate position
    const queueSnapshot = await this.db.collection('cronJobQueue')
      .where('jobId', '==', jobId)
      .where('status', '==', 'pending')
      .orderBy('priority', 'desc')
      .orderBy('queuedAt', 'asc')
      .get();
    
    const position = queueSnapshot.size + 1;
    
    const queueEntry = {
      jobId: jobId,
      triggerType: triggerType,
      priority: priority,
      priorityValue: priorityValue,
      status: 'pending',
      queuedAt: admin.firestore.FieldValue.serverTimestamp(),
      position: position
    };
    
    const queueRef = await this.db.collection('cronJobQueue').add(queueEntry);
    
    this.logger.info(`Job ${jobId} queued (position: ${position}, priority: ${priority})`);
    
    return {
      queueId: queueRef.id,
      jobId: jobId,
      position: position,
      priority: priority
    };
  }

  /**
   * Get next job from queue based on priority
   * * @returns {Promise<Object|null>} Next queue entry or null if queue is empty
   */
  async getNextQueuedJob() {
    const queueSnapshot = await this.db.collection('cronJobQueue')
      .where('status', '==', 'pending')
      .orderBy('priorityValue', 'desc')
      .orderBy('queuedAt', 'asc')
      .limit(1)
      .get();
    
    if (queueSnapshot.empty) {
      return null;
    }
    
    const doc = queueSnapshot.docs[0];
    return {
      queueId: doc.id,
      ...doc.data()
    };
  }

  /**
   * Update queue entry status
   * * @param {string} queueId - Queue entry ID
   * @param {string} status - New status ('processing', 'completed', 'failed')
   * @param {string|null} errorMessage - Error message if failed
   */
  async updateQueueStatus(queueId, status, errorMessage = null) {
    const updateData = {
      status: status,
      updatedAt: admin.firestore.FieldValue.serverTimestamp()
    };
    
    if (status === 'processing') {
      updateData.startedAt = admin.firestore.FieldValue.serverTimestamp();
    } else if (status === 'completed' || status === 'failed') {
      updateData.completedAt = admin.firestore.FieldValue.serverTimestamp();
      if (errorMessage) {
        updateData.errorMessage = errorMessage;
      }
    }
    
    await this.db.collection('cronJobQueue').doc(queueId).update(updateData);
  }

  /**
   * Process queue - check for pending jobs and execute if resources available
   */
  async processQueue() {
    // Check if we have capacity
    if (this.currentExecutions >= this.maxConcurrentJobs) {
      return; // No capacity, wait
    }
    
    // Get next job from queue
    const queueEntry = await this.getNextQueuedJob();
    if (!queueEntry) {
      return; // Queue is empty
    }
    
    // Check if job is already running
    const isRunning = await this.isJobRunning(queueEntry.jobId);
    if (isRunning) {
      // Job is running, skip this queue entry (will be processed when current execution finishes)
      this.logger.warn(`Job ${queueEntry.queueId} from queue is already running, skipping`);
      await this.updateQueueStatus(queueEntry.queueId, 'failed', 'Job already running');
      // Try next job
      await this.processQueue();
      return;
    }
    
    // Mark queue entry as processing
    await this.updateQueueStatus(queueEntry.queueId, 'processing');
    
    // Execute the job
    try {
      await this.executeJob(queueEntry.jobId);
      await this.updateQueueStatus(queueEntry.queueId, 'completed');
    } catch (error) {
      await this.updateQueueStatus(queueEntry.queueId, 'failed', error.message);
    }
    
    // Process next job in queue
    await this.processQueue();
  }

  // ==========================================
  // 7. UTILITIES & REPORTING
  // ==========================================

  /**
   * Check if a job is currently running
   * * @param {string} jobId - Job ID to check
   * @returns {boolean} True if job is running
   */
  async isJobRunning(jobId) {
    // Check in-memory first (faster)
    if (this.runningJobs.has(jobId)) {
      return true;
    }
    
    // Also check Firestore for consistency
    const jobDoc = await this.db.collection('cronJobs').doc(jobId).get();
    if (jobDoc.exists) {
      const jobData = jobDoc.data();
      return jobData.isRunning === true;
    }
    
    return false;
  }

  /**
   * Update next execution time in Firestore
   * * @param {string} jobId - Job ID
   * @param {string} schedule - Cron expression
   */
  async updateNextExecutionTime(jobId, schedule, timezone = null) {
    try {
      const CronJobRegistrationService = require('./CronJobRegistrationService');
      const cronJobRegistration = new CronJobRegistrationService();
      // Use provided timezone when calculating next run time (null means use server timezone)
      const nextExecutionTime = cronJobRegistration.calculateNextRunTime(schedule, null, timezone);

      await this.db.collection('cronJobs').doc(jobId).update({
        nextExecutionTime: nextExecutionTime,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    } catch (error) {
      this.logger.error(`Failed to update next execution time for ${jobId}: ${error.message}`);
    }
  }

  /**
   * Log job execution to Firestore
   * * @param {string} jobId - Job ID
   * @param {boolean} success - Whether execution succeeded
   * @param {number} duration - Execution duration in milliseconds
   * @param {string|null} errorMessage - Error message if failed
   */
  async logJobExecution(jobId, success, duration, errorMessage = null) {
    try {
      const CronJobRegistrationService = require('./CronJobRegistrationService');
      const cronJobRegistration = new CronJobRegistrationService();
      await cronJobRegistration.logJobExecution(jobId, success, duration, errorMessage);
    } catch (error) {
      this.logger.error(`Failed to log execution for ${jobId}: ${error.message}`);
    }
  }

  /**
   * Normalize cron expression to 6-field format (node-cron format)
   * Handles both 5-field and 6-field expressions
   * * @param {string} expression - Cron expression
   * @returns {string} Normalized 6-field expression
   */
  normalizeCronExpression(expression) {
    const parts = expression.trim().split(/\s+/);
    
    if (parts.length === 5) {
      // Add seconds field (0) at the beginning
      return `0 ${expression}`;
    } else if (parts.length === 6) {
      return expression;
    } else {
      throw new Error(`Invalid cron expression format: ${expression}`);
    }
  }

  /**
   * Get status of all scheduled jobs
   * * @returns {Object} Status information
   */
  getStatus() {
    return {
      isInitialized: this.isInitialized,
      activeJobCount: this.activeTasks.size,
      registeredExecutorCount: this.jobExecutors.size,
      activeJobs: Array.from(this.activeTasks.keys()),
      registeredExecutors: Array.from(this.jobExecutors.keys()),
      runningJobs: Array.from(this.runningJobs.keys()),
      currentExecutions: this.currentExecutions,
      maxConcurrentJobs: this.maxConcurrentJobs
    };
  }

  /**
   * Update global configuration
   * * @param {Object} config - Configuration object
   * @param {number} config.maxConcurrentJobs - Maximum concurrent job executions
   */
  updateConfig(config) {
    if (config.maxConcurrentJobs !== undefined) {
      this.maxConcurrentJobs = config.maxConcurrentJobs;
      this.logger.info(`Updated maxConcurrentJobs to ${this.maxConcurrentJobs}`);
    }
  }
}

// Export the class and instance management functions
module.exports = CronSchedulerManager;
module.exports.getInstance = () => cronSchedulerManagerInstance;
module.exports.setInstance = (instance) => {
  cronSchedulerManagerInstance = instance;
};