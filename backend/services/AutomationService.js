const cron = require('node-cron');
const admin = require('firebase-admin');
const WeeklyPointsService = require('./WeeklyPointsService');
const GameweekService = require('./GameweekService');
const DataChangeListenerService = require('./DataChangeListenerService');
const RealTimeScoringService = require('./RealTimeScoringService');
const MockDataService = require('./MockDataService');
const fs = require('fs').promises;
const path = require('path');

class AutomationService {
  constructor() {
    this.db = admin.firestore();
    this.weeklyPointsService = new WeeklyPointsService();
    this.gameweekService = new GameweekService();
    this.dataChangeListener = new DataChangeListenerService();
    this.realTimeScoring = new RealTimeScoringService();
    this.mockDataService = new MockDataService();
    
    // Enhanced automation capabilities with parallel processing
    this.cache = new Map(); // Simple cache for performance
    this.cacheTimeout = 30 * 60 * 1000; // 30 minutes
    this.dataHealthStatus = new Map(); // Track data health
    this.processingQueue = new Map(); // Enhanced queue with retry tracking
    this.batchSize = 100; // Increased batch size for better performance
    this.parallelLimit = 15; // Max concurrent operations
    
    // Enhanced retry configuration
    this.retryConfig = {
      maxRetries: 3,
      backoffMultiplier: 2,
      initialDelay: 1000,
      maxDelay: 30000
    };
    
    this.isRunning = false;
    this.realTimeEnabled = false;
    this.intelligentModeEnabled = false;
    
    // Feature flags for selective disabling - now controlled by environment variables
    this.featureFlags = {
      caching: this.getEnvBoolean('ENABLE_CACHING', true),
      processingQueues: this.getEnvBoolean('ENABLE_PROCESSING_QUEUES', true),
      dataHealthMonitoring: this.getEnvBoolean('ENABLE_DATA_HEALTH_MONITORING', true),
      cacheCleanup: this.getEnvBoolean('ENABLE_CACHE_CLEANUP', true),
      startupValidation: this.getEnvBoolean('ENABLE_STARTUP_VALIDATION', true),
      batchProcessing: this.getEnvBoolean('ENABLE_BATCH_PROCESSING', true),
      parallelProcessing: this.getEnvBoolean('ENABLE_PARALLEL_PROCESSING', true),
      retryMechanisms: this.getEnvBoolean('ENABLE_RETRY_MECHANISMS', true)
    };
    
    // Master switch for all intelligent features
    this.intelligentModeEnabled = this.getEnvBoolean('ENABLE_INTELLIGENT_FEATURES', true);
  }

  /**
   * Helper method to get boolean from environment variable
   * @param {string} envVar - Environment variable name
   * @param {boolean} defaultValue - Default value if not set
   * @returns {boolean} Boolean value
   */
  getEnvBoolean(envVar, defaultValue = true) {
    const value = process.env[envVar];
    if (value === undefined) return defaultValue;
    return value.toLowerCase() === 'true';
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
        await this.logAutomationEvent('max_retries_exceeded', {
          context,
          error: error.message,
          retryCount
        });
        throw error;
      }

      const delay = Math.min(
        this.retryConfig.initialDelay * Math.pow(this.retryConfig.backoffMultiplier, retryCount),
        this.retryConfig.maxDelay
      );

      console.log(`[RETRY] Retrying ${context} in ${delay}ms (attempt ${retryCount + 1}/${this.retryConfig.maxRetries})`);
      
      await new Promise(resolve => setTimeout(resolve, delay));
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
      const promise = operation().then(result => {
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
        await new Promise(resolve => setTimeout(resolve, 100));
      }
    }
    
    return results;
  }

  /**
   * Start all automation services
   */
  start() {
    if (this.isRunning) {
      console.log('[WARNING] AutomationService: Already running');
      return;
    }

    console.log('[INFO] AutomationService: Starting automation services...');
    this.isRunning = true;

    // Schedule daily points calculation (2 AM daily)
    this.scheduleDailyPointsCalculation();
    
    // Schedule weekly gameweek finalization (Monday 6 AM)
    this.scheduleWeeklyGameweekFinalization();
    
    // Schedule team performance history updates (Sunday 11 PM)
    this.scheduleTeamPerformanceUpdates();

    // Start real-time data change listeners
    this.startRealTimeListeners();

    // Start intelligent automation features
    this.startIntelligentFeatures();

    console.log('[SUCCESS] AutomationService: All automation services started');
  }

  /**
   * Stop all automation services
   */
  stop() {
    if (!this.isRunning) {
      console.log('[WARNING] AutomationService: Not running');
      return;
    }

    console.log('[STOP] AutomationService: Stopping automation services...');
    this.isRunning = false;

    // Stop real-time listeners
    this.stopRealTimeListeners();

    // Stop intelligent automation features
    this.stopIntelligentFeatures();

    // Note: node-cron doesn't provide a direct way to stop all tasks
    // In production, you might want to track individual tasks
    console.log('[SUCCESS] AutomationService: Automation services stopped');
  }

  /**
   * Schedule daily points calculation
   * Runs every day at 2 AM to calculate points for completed matches
   */
  scheduleDailyPointsCalculation() {
    const task = cron.schedule('0 2 * * *', async () => {
      console.log('[REFRESHING] AutomationService: Running daily points calculation...');
      await this.runDailyPointsCalculation();
    }, {
      scheduled: true,
      timezone: 'Europe/London' // Premier League timezone
    });

    console.log('📅 AutomationService: Daily points calculation scheduled (2 AM daily)');
    return task;
  }

  /**
   * Schedule weekly gameweek finalization
   * Runs every Monday at 6 AM to finalize the previous gameweek
   */
  scheduleWeeklyGameweekFinalization() {
    const task = cron.schedule('0 6 * * 1', async () => {
      console.log('[REFRESHING] AutomationService: Running weekly gameweek finalization...');
      await this.runWeeklyGameweekFinalization();
    }, {
      scheduled: true,
      timezone: 'Europe/London'
    });

    console.log('📅 AutomationService: Weekly gameweek finalization scheduled (Monday 6 AM)');
    return task;
  }

  /**
   * Schedule team performance history updates
   * Runs every Sunday at 11 PM to update team performance histories
   */
  scheduleTeamPerformanceUpdates() {
    const task = cron.schedule('0 23 * * 0', async () => {
      console.log('[REFRESHING] AutomationService: Running team performance updates...');
      await this.runTeamPerformanceUpdates();
    }, {
      scheduled: true,
      timezone: 'Europe/London'
    });

    console.log('📅 AutomationService: Team performance updates scheduled (Sunday 11 PM)');
    return task;
  }

  /**
   * Run daily points calculation (Optimized with parallel processing)
   */
  async runDailyPointsCalculation() {
    try {
      console.log('[REFRESHING] AutomationService: Starting optimized daily points calculation...');

      // Get current gameweek with retry mechanism
      const currentGameweek = await this.retryOperation(
        () => this.gameweekService.getCurrentGameweek(),
        'get_current_gameweek'
      );
      
      // Check if current gameweek is complete with retry mechanism
      const isComplete = await this.retryOperation(
        () => this.gameweekService.isGameweekComplete(currentGameweek),
        'check_gameweek_completion'
      );
      
      if (isComplete) {
        console.log(`[SUCCESS] Gameweek ${currentGameweek} is complete, calculating points with parallel processing...`);
        
        // Calculate weekly points for current gameweek with retry mechanism
        const result = await this.retryOperation(
          () => this.weeklyPointsService.calculateWeeklyPoints(currentGameweek),
          'calculate_weekly_points'
        );
        
        if (result.success) {
          console.log(`[SUCCESS] Optimized daily calculation completed for Gameweek ${currentGameweek}: ${result.successCount} users processed`);
          
          // Log to automation log
          await this.logAutomationEvent('optimized_daily_points_calculation', {
            gameweek: currentGameweek,
            successCount: result.successCount,
            errorCount: result.errorCount,
            totalUsers: result.totalUsers,
            processingType: 'parallel'
          });
        } else {
          console.error(`[ERROR] Optimized daily calculation failed for Gameweek ${currentGameweek}`);
          await this.logAutomationEvent('optimized_daily_points_calculation_failed', {
            gameweek: currentGameweek,
            error: result.error || 'Unknown error'
          });
        }
      } else {
        console.log(`⏳ Gameweek ${currentGameweek} is not complete yet, skipping calculation`);
        await this.logAutomationEvent('gameweek_not_complete', {
          gameweek: currentGameweek,
          status: 'skipped'
        });
      }
    } catch (error) {
      console.error('[ERROR] AutomationService: Error in optimized daily points calculation:', error);
      
      // Log error to automation log
      await this.logAutomationEvent('optimized_daily_points_calculation_error', {
        error: error.message,
        timestamp: new Date(),
        processingType: 'parallel'
      });
    }
  }

  /**
   * Run weekly gameweek finalization
   */
  async runWeeklyGameweekFinalization() {
    try {
      console.log('[REFRESHING] AutomationService: Starting weekly gameweek finalization...');

      // Get previous gameweek (current - 1)
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      const previousGameweek = Math.max(1, currentGameweek - 1);
      
      console.log(`[STATUS] Finalizing Gameweek ${previousGameweek}...`);
      
      // Ensure all points are calculated for the previous gameweek
      const result = await this.weeklyPointsService.calculateWeeklyPoints(previousGameweek);
      
      if (result.success) {
        console.log(`[SUCCESS] Gameweek ${previousGameweek} finalized: ${result.successCount} users processed`);
        
        // Update all team performance histories
        await this.updateAllTeamPerformanceHistories();
        
        // Log to automation log
        await this.logAutomationEvent('weekly_gameweek_finalization', {
          gameweek: previousGameweek,
          successCount: result.successCount,
          errorCount: result.errorCount,
          totalUsers: result.totalUsers
        });
      } else {
        console.error(`[ERROR] Gameweek ${previousGameweek} finalization failed`);
      }
    } catch (error) {
      console.error('[ERROR] AutomationService: Error in weekly gameweek finalization:', error);
      
      // Log error to automation log
      await this.logAutomationEvent('weekly_finalization_error', {
        error: error.message,
        timestamp: new Date()
      });
    }
  }

  /**
   * Run team performance updates
   */
  async runTeamPerformanceUpdates() {
    try {
      console.log('[REFRESHING] AutomationService: Starting team performance updates...');
      
      await this.updateAllTeamPerformanceHistories();
      
      console.log('[SUCCESS] Team performance updates completed');
      
      // Log to automation log
      await this.logAutomationEvent('team_performance_updates', {
        timestamp: new Date(),
        status: 'completed'
      });
    } catch (error) {
      console.error('[ERROR] AutomationService: Error in team performance updates:', error);
      
      // Log error to automation log
      await this.logAutomationEvent('team_performance_updates_error', {
        error: error.message,
        timestamp: new Date()
      });
    }
  }

  /**
   * Update all team performance histories
   */
  async updateAllTeamPerformanceHistories() {
    try {
      console.log('[REFRESHING] AutomationService: Updating all team performance histories...');

      // Get all users with teams
      const userTeamsSnapshot = await this.db
        .collection('userTeams')
        .where('isComplete', '==', true)
        .get();

      const userIds = [];
      userTeamsSnapshot.forEach(doc => {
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
        totalUsers: userIds.length
      };
    } catch (error) {
      console.error('[ERROR] AutomationService: Error updating team performance histories:', error);
      throw error;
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
        dailyPointsCalculation: '0 2 * * *',
        weeklyGameweekFinalization: '0 6 * * 1',
        teamPerformanceUpdates: '0 23 * * 0'
      }
    };
  }

  /**
   * Manually trigger daily calculation (for testing)
   */
  async triggerDailyCalculation() {
    console.log('[REFRESHING] AutomationService: Manually triggering daily calculation...');
    await this.runDailyPointsCalculation();
  }

  /**
   * Manually trigger weekly finalization (for testing)
   */
  async triggerWeeklyFinalization() {
    console.log('[REFRESHING] AutomationService: Manually triggering weekly finalization...');
    await this.runWeeklyGameweekFinalization();
  }

  /**
   * Manually trigger team performance updates (for testing)
   */
  async triggerTeamPerformanceUpdates() {
    console.log('[REFRESHING] AutomationService: Manually triggering team performance updates...');
    await this.runTeamPerformanceUpdates();
  }

  /**
   * Manually trigger weekly player points assignment
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Assignment result
   */
  async triggerWeeklyPlayerPointsAssignment(gameweek, season = '2025/26') {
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
      console.error(`[ERROR] AutomationService: Error in player points assignment:`, error);
      throw error;
    }
  }

  /**
   * Manually trigger complete weekly calculation (player assignment + team performance)
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Calculation result
   */
  async triggerCompleteWeeklyCalculation(gameweek, season = '2025/26') {
    try {
      console.log(`[ROBOT] AutomationService: Manually triggering complete weekly calculation for Gameweek ${gameweek}`);
      
      // Step 1: Assign weekly points to all players first
      console.log(`[TARGET] Step 1: Assigning weekly points to all players`);
      const playerAssignmentResult = await this.weeklyPointsService.assignWeeklyPlayerPoints(gameweek, season);
      
      if (!playerAssignmentResult.success) {
        console.error(`[ERROR] AutomationService: Player points assignment failed: ${playerAssignmentResult.error}`);
        return {
          success: false,
          error: `Player points assignment failed: ${playerAssignmentResult.error}`
        };
      }
      
      console.log(`[SUCCESS] Player points assigned: ${playerAssignmentResult.data.totalPlayers} players processed`);
      
      // Step 2: Calculate user team performances
      console.log(`[STATUS] Step 2: Calculating user team performances`);
      const result = await this.weeklyPointsService.calculateWeeklyPoints(gameweek, season);
      
      if (result.success) {
        console.log(`[SUCCESS] AutomationService: Complete weekly calculation finished for Gameweek ${gameweek}`);
        console.log(`[STATUS] Processed ${result.data.summary.totalTeams} teams`);
      } else {
        console.error(`[ERROR] AutomationService: Weekly calculation failed for Gameweek ${gameweek}: ${result.error}`);
      }
      
      return result;
    } catch (error) {
      console.error(`[ERROR] AutomationService: Error in complete weekly calculation:`, error);
      throw error;
    }
  }

  /**
   * Start real-time data change listeners
   */
  startRealTimeListeners() {
    try {
      console.log('[INFO] AutomationService: Starting real-time listeners...');
      
      // Start data change listener service
      this.dataChangeListener.start();
      this.realTimeEnabled = true;
      
      console.log('[SUCCESS] AutomationService: Real-time listeners started');
      
      // Log the event
      this.logAutomationEvent('real_time_listeners_started', {
        status: 'success',
        timestamp: new Date().toISOString()
      });
    } catch (error) {
      console.error('[ERROR] AutomationService: Error starting real-time listeners:', error);
      
      // Log the error
      this.logAutomationEvent('real_time_listeners_error', {
        error: error.message,
        status: 'error',
        timestamp: new Date().toISOString()
      });
    }
  }

  /**
   * Stop real-time data change listeners
   */
  stopRealTimeListeners() {
    try {
      console.log('[STOP] AutomationService: Stopping real-time listeners...');
      
      // Stop data change listener service
      this.dataChangeListener.stop();
      this.realTimeEnabled = false;
      
      console.log('[SUCCESS] AutomationService: Real-time listeners stopped');
      
      // Log the event
      this.logAutomationEvent('real_time_listeners_stopped', {
        status: 'success',
        timestamp: new Date().toISOString()
      });
    } catch (error) {
      console.error('[ERROR] AutomationService: Error stopping real-time listeners:', error);
      
      // Log the error
      this.logAutomationEvent('real_time_listeners_stop_error', {
        error: error.message,
        status: 'error',
        timestamp: new Date().toISOString()
      });
    }
  }

  /**
   * Enable real-time processing
   */
  enableRealTimeProcessing() {
    if (!this.isRunning) {
      console.log('[WARNING] AutomationService: Must start automation service first');
      return false;
    }

    if (this.realTimeEnabled) {
      console.log('[WARNING] AutomationService: Real-time processing already enabled');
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
      console.log('[WARNING] AutomationService: Real-time processing not enabled');
      return false;
    }

    this.stopRealTimeListeners();
    return !this.realTimeEnabled;
  }

  /**
   * Get automation status including real-time status
   */
  getAutomationStatus() {
    const baseStatus = {
      isRunning: this.isRunning,
      realTimeEnabled: this.realTimeEnabled,
      timestamp: new Date().toISOString()
    };

    if (this.realTimeEnabled) {
      const listenerStatus = this.dataChangeListener.getStatus();
      const processingStatus = this.realTimeScoring.getProcessingQueueStatus();
      
      return {
        ...baseStatus,
        realTimeStatus: {
          listeners: listenerStatus,
          processing: processingStatus
        }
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
        .collection('player_match_stats')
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
      this.logAutomationEvent('manual_player_processing', {
        playerId,
        matchId,
        gameweek,
        status: 'success'
      });
      
      return { success: true, message: 'Player processing completed' };
    } catch (error) {
      console.error(`[ERROR] AutomationService: Error in manual player processing:`, error);
      
      // Log the error
      this.logAutomationEvent('manual_player_processing_error', {
        playerId,
        matchId,
        gameweek,
        error: error.message,
        status: 'error'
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
        .collection('matches')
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
      this.logAutomationEvent('manual_match_processing', {
        matchId,
        gameweek,
        status: 'success'
      });
      
      return { success: true, message: 'Match processing completed' };
    } catch (error) {
      console.error(`[ERROR] AutomationService: Error in manual match processing:`, error);
      
      // Log the error
      this.logAutomationEvent('manual_match_processing_error', {
        matchId,
        gameweek,
        error: error.message,
        status: 'error'
      });
      
      return { success: false, error: error.message };
    }
  }

  /**
   * Get processing queue status
   */
  getProcessingQueueStatus() {
    if (!this.realTimeEnabled) {
      return { message: 'Real-time processing not enabled' };
    }

    return {
      dataChangeListener: this.dataChangeListener.getProcessingQueueStatus(),
      realTimeScoring: this.realTimeScoring.getProcessingQueueStatus()
    };
  }

  /**
   * Clear processing queues (for debugging)
   */
  clearProcessingQueues() {
    if (!this.realTimeEnabled) {
      console.log('[WARNING] AutomationService: Real-time processing not enabled');
      return;
    }

    this.dataChangeListener.clearProcessingQueue();
    this.realTimeScoring.clearProcessingQueue();
    
    console.log('[INFO] AutomationService: Processing queues cleared');
    
    // Log the event
    this.logAutomationEvent('processing_queues_cleared', {
      status: 'success',
      timestamp: new Date().toISOString()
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
      console.log('[WARNING] AutomationService: Intelligent features already enabled');
      return;
    }

    console.log('[BRAIN] AutomationService: Starting intelligent automation features...');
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

    console.log('[SUCCESS] AutomationService: Intelligent automation features started');
  }

  /**
   * Disable specific intelligent features
   * @param {Array} features - Array of feature names to disable
   */
  disableIntelligentFeatures(features = []) {
    if (features.length === 0) {
      // Disable all features
      Object.keys(this.featureFlags).forEach(key => {
        this.featureFlags[key] = false;
      });
      console.log('[BLOCK] AutomationService: All intelligent features disabled');
    } else {
      features.forEach(feature => {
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
      Object.keys(this.featureFlags).forEach(key => {
        this.featureFlags[key] = true;
      });
      console.log('[SUCCESS] AutomationService: All intelligent features enabled');
    } else {
      features.forEach(feature => {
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
   * @returns {Object} Current feature flags with environment variable info
   */
  getFeatureFlagsStatus() {
    return {
      ...this.featureFlags,
      intelligentModeEnabled: this.intelligentModeEnabled,
      environmentVariables: {
        ENABLE_INTELLIGENT_FEATURES: process.env.ENABLE_INTELLIGENT_FEATURES || 'not set (default: true)',
        ENABLE_CACHING: process.env.ENABLE_CACHING || 'not set (default: true)',
        ENABLE_PROCESSING_QUEUES: process.env.ENABLE_PROCESSING_QUEUES || 'not set (default: true)',
        ENABLE_DATA_HEALTH_MONITORING: process.env.ENABLE_DATA_HEALTH_MONITORING || 'not set (default: true)',
        ENABLE_CACHE_CLEANUP: process.env.ENABLE_CACHE_CLEANUP || 'not set (default: true)',
        ENABLE_STARTUP_VALIDATION: process.env.ENABLE_STARTUP_VALIDATION || 'not set (default: true)',
        ENABLE_BATCH_PROCESSING: process.env.ENABLE_BATCH_PROCESSING || 'not set (default: true)'
      }
    };
  }

  /**
   * Stop intelligent automation features
   */
  stopIntelligentFeatures() {
    if (!this.intelligentModeEnabled) {
      console.log('[WARNING] AutomationService: Intelligent features not enabled');
      return;
    }

    console.log('[STOP] AutomationService: Stopping intelligent automation features...');
    this.intelligentModeEnabled = false;

    console.log('[SUCCESS] AutomationService: Intelligent automation features stopped');
  }

  /**
   * Schedule startup data validation with proper flow
   * Runs once when automation starts to ensure all data is available
   */
  scheduleStartupDataValidation() {
    // Run startup validation after a short delay to allow other services to initialize
    setTimeout(async () => {
      console.log('[DEBUG] AutomationService: Running startup data validation...');
      try {
        const validationResult = await this.validateAndFixDataAvailability();
        
        if (validationResult.missingData.length > 0) {
          console.log(`[WARNING] Found missing data in ${validationResult.missingData.length} collections`);
          console.log('🔧 Auto-calculating missing data with proper flow...');
          
          // Trigger intelligent batch processing with proper flow
          await this.processMissingDataWithFlow(validationResult.missingData);
        }
        
        console.log('[SUCCESS] Startup data validation completed');
      } catch (error) {
        console.error('[ERROR] Startup data validation failed:', error);
      }
    }, 5000); // 5 second delay

    console.log('📅 AutomationService: Startup data validation scheduled');
  }

  /**
   * Schedule data health monitoring
   * Runs every 30 minutes to monitor data health and auto-fix issues
   */
  scheduleDataHealthMonitoring() {
    const task = cron.schedule('*/30 * * * *', async () => {
      console.log('[DEBUG] AutomationService: Running periodic data health check...');
      try {
        await this.performDataHealthCheck();
      } catch (error) {
        console.error('[ERROR] Data health check failed:', error);
      }
    }, {
      scheduled: true,
      timezone: 'Europe/London'
    });

    console.log('📅 AutomationService: Data health monitoring scheduled (30 min intervals)');
  }

  // Mock data change detection method removed as requested

  /**
   * Schedule cache cleanup
   * Runs every 10 minutes to clean up expired cache entries
   */
  scheduleCacheCleanup() {
    const task = cron.schedule('*/10 * * * *', async () => {
      try {
        const cleanedCount = this.cleanupCache();
        if (cleanedCount > 0) {
          console.log(`[INFO] AutomationService: Cleaned up ${cleanedCount} cache entries`);
        }
      } catch (error) {
        console.error('[ERROR] AutomationService: Cache cleanup failed:', error);
      }
    }, {
      scheduled: true,
      timezone: 'Europe/London'
    });

    console.log('📅 AutomationService: Cache cleanup scheduled (10 min intervals)');
  }

  /**
   * Validate and fix data availability with proper flow
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Validation results
   */
  async validateAndFixDataAvailability(season = '2025/26') {
    console.log('[DEBUG] AutomationService: Validating data availability...');
    
    const currentGameweek = await this.gameweekService.getCurrentGameweek();
    const missingData = [];
    
    // Define collection dependencies and validation rules
    const collectionRules = {
      'weekly_player_points': {
        dependencies: ['player_match_stats'],
        canCalculate: true,
        requiredGameweeks: Array.from({ length: currentGameweek }, (_, i) => i + 1)
      },
      'userWeeklyPerformance': {
        dependencies: ['weekly_player_points', 'userTeams'],
        canCalculate: false, // Deprecated - skip this collection
        requiredGameweeks: []
      },
      'user_season_totals': {
        dependencies: ['gameweekStandings'], // Now depends on standings, not userWeeklyPerformance
        canCalculate: true,
        requiredGameweeks: Array.from({ length: currentGameweek }, (_, i) => i + 1)
      },
      'teamScores': {
        dependencies: ['gameweekStandings'], // Now depends on standings, not userWeeklyPerformance
        canCalculate: true,
        requiredGameweeks: Array.from({ length: currentGameweek }, (_, i) => i + 1)
      },
      'gameweekStandings': {
        dependencies: ['weekly_player_points', 'userTeams'], // Direct dependency on player points
        canCalculate: true,
        requiredGameweeks: Array.from({ length: currentGameweek }, (_, i) => i + 1)
      },
      'seasonalRankings': {
        dependencies: ['gameweekStandings'], // Now depends directly on standings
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
          canCalculate: rules.canCalculate
        });
      }
    }

    console.log(`[STATUS] Validation complete: ${missingData.length} collections need data`);
    
    // If no missing data, skip processing
    if (missingData.length === 0) {
      console.log('[SUCCESS] All collections have required data - skipping startup processing');
    }
    
    return {
      season,
      currentGameweek,
      missingData,
      timestamp: new Date().toISOString()
    };
  }

  /**
   * Check if collection has data for required gameweeks
   * @param {string} collection - Collection name
   * @param {Array} requiredGameweeks - Required gameweeks
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Missing gameweeks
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
          timestamp: Date.now()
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
   * @returns {Promise<boolean>} Whether data exists
   */
  async checkGameweekDataInFirestore(collection, gameweek, season) {
    try {
      let query = this.db.collection(collection);
      
      switch (collection) {
        case 'weekly_player_points':
        case 'userWeeklyPerformance':
        case 'teamScores':
          query = query.where('gameweek', '==', gameweek).where('season', '==', season).limit(1);
          break;
          
        case 'gameweekStandings':
          const safeSeason = season.replace(/\//g, '-');
          const standingsDocId = `${gameweek}_${safeSeason}`;
          const doc = await this.db.collection(collection).doc(standingsDocId).get();
          return doc.exists;
          
        case 'user_season_totals':
          query = query.where('season', '==', season);
          break;
          
        case 'seasonalRankings':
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
   * @returns {Promise<Object>} Processing results
   */
  async processMissingDataWithFlow(missingData) {
    console.log('[REFRESHING] AutomationService: Processing missing data with proper flow...');
    
    const results = {
      processed: [],
      errors: [],
      summary: {
        totalProcessed: 0,
        totalErrors: 0
      }
    };

    // Sort by dependencies: source data first, then calculated data
    const sortedCollections = this.sortByDependencies(missingData);
    
    for (const data of sortedCollections) {
      if (!data.canCalculate) {
        console.log(`[WARNING] Cannot auto-calculate ${data.collection}, skipping...`);
        continue;
      }

      try {
        console.log(`🔧 Processing ${data.collection} for gameweeks: ${data.missingGameweeks.join(', ')}`);
        
        // Process in batches for efficiency
        const batchResult = await this.processCollectionBatch(
          data.collection, 
          data.missingGameweeks, 
          '2025/26'
        );

        results.processed.push({
          collection: data.collection,
          gameweeks: data.missingGameweeks,
          ...batchResult
        });

        results.summary.totalProcessed += batchResult.processed || 0;
        results.summary.totalErrors += batchResult.errors || 0;

      } catch (error) {
        console.error(`[ERROR] Error processing ${data.collection}:`, error);
        results.errors.push({
          collection: data.collection,
          error: error.message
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
   * @returns {Array} Sorted collections
   */
  sortByDependencies(missingData) {
    const dependencyOrder = [
      'weekly_player_points',    // Step 1: Assign player points
      'gameweekStandings',       // Step 2: Create standings from player points
      'user_season_totals',      // Step 3: Update season totals
      'teamScores',             // Step 4: Update team scores
      'seasonalRankings'        // Step 5: Calculate seasonal rankings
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
   * @returns {Promise<Object>} Batch processing result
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
            timestamp: Date.now()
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
      message: `Processed ${processed}/${gameweeks.length} gameweeks for ${collection}`
    };
  }

  /**
   * Process a specific collection for a specific gameweek
   * @param {string} collection - Collection name
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Processing result
   */
  async processCollectionForGameweek(collection, gameweek, season) {
    try {
      let result;

      switch (collection) {
        case 'weekly_player_points':
          // Only assign player points, don't create standings
          result = await this.weeklyPointsService.assignWeeklyPlayerPoints(gameweek, season);
          break;
          
        case 'userWeeklyPerformance':
          // This collection is deprecated - we now create standings directly
          console.log(`[WARNING] userWeeklyPerformance is deprecated, skipping...`);
          result = { success: true, message: 'Skipped deprecated collection' };
          break;
          
        case 'user_season_totals':
          result = await this.realTimeScoring.updateUserSeasonTotals(gameweek, season);
          break;
          
        case 'teamScores':
          result = await this.realTimeScoring.updateTeamScores(gameweek, season);
          break;
          
        case 'gameweekStandings':
          // Create standings directly from weekly_player_points
          result = await this.weeklyPointsService.calculateRealWeeklyStandings(gameweek, season);
          break;
          
        case 'seasonalRankings':
          result = await this.realTimeScoring.calculateSeasonalRankings(season);
          break;
          
        default:
          throw new Error(`Unknown collection: ${collection}`);
      }

      return {
        success: result && result.success !== false,
        message: result?.message || `Successfully processed ${collection} for gameweek ${gameweek}`
      };

    } catch (error) {
      return {
        success: false,
        error: error.message
      };
    }
  }

  // Mock data change detection method removed as requested

  // Mock data change handling method removed as requested

  /**
   * Perform periodic data health check
   * @returns {Promise<Object>} Health check results
   */
  async performDataHealthCheck() {
    console.log('[DEBUG] AutomationService: Performing data health check...');
    
    try {
      const validationResult = await this.validateAndFixDataAvailability();
      
      if (validationResult.missingData.length > 0) {
        console.log(`[WARNING] Health check found ${validationResult.missingData.length} collections with missing data`);
        await this.processMissingDataWithFlow(validationResult.missingData);
      } else {
        console.log('[SUCCESS] Data health check: All collections are healthy');
      }

      // Update health status
      this.dataHealthStatus.set('lastCheck', {
        timestamp: new Date().toISOString(),
        status: validationResult.missingData.length === 0 ? 'healthy' : 'needs_attention',
        missingCollections: validationResult.missingData.length
      });

      return validationResult;

    } catch (error) {
      console.error('[ERROR] Data health check failed:', error);
      return {
        success: false,
        error: error.message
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
   * @returns {number} Number of entries cleaned up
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
   * @returns {Promise} Promise that resolves after delay
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms));
  }

  /**
   * Get automation status including intelligent features
   * @returns {Object} Complete automation status
   */
  getAutomationStatus() {
    return {
      isRunning: this.isRunning,
      realTimeEnabled: this.realTimeEnabled,
      intelligentModeEnabled: this.intelligentModeEnabled,
      cacheSize: this.cache.size,
      dataHealthStatus: this.dataHealthStatus.get('lastCheck'),
      mockDataFilesTracked: this.mockDataHashes.size
    };
  }

  /**
   * Get data health status
   * @returns {Object} Data health status
   */
  getDataHealthStatus() {
    return {
      lastCheck: this.dataHealthStatus.get('lastCheck'),
      cacheStats: {
        size: this.cache.size,
        timeout: this.cacheTimeout
      },
      mockDataTracking: {
        filesTracked: this.mockDataHashes.size,
        files: Array.from(this.mockDataHashes.keys())
      }
    };
  }

  /**
   * Trigger manual data validation and fix
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Validation and fix results
   */
  async triggerDataValidationAndFix(season = '2025/26') {
    console.log('[DEBUG] AutomationService: Triggering manual data validation...');
    
    try {
      const validationResult = await this.validateAndFixDataAvailability(season);
      
      if (validationResult.missingData.length > 0) {
        const processingResult = await this.processMissingDataWithFlow(validationResult.missingData);
        
        return {
          validation: validationResult,
          processing: processingResult,
          success: true
        };
      }

      return {
        validation: validationResult,
        processing: null,
        success: true,
        message: 'All data is healthy, no processing needed'
      };

    } catch (error) {
      console.error('[ERROR] AutomationService: Data validation and fix failed:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }
}

module.exports = AutomationService;

