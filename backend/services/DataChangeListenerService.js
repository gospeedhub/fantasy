const admin = require('firebase-admin');

class DataChangeListenerService {
  constructor() {
    this.db = admin.firestore();
    this.listeners = new Map();
    this.isRunning = false;
    this.processingQueue = new Map(); // Enhanced queue with retry tracking
    this.eventHandlers = new Map();
    this.userDisplayNames = new Map(); // Track previous displayName values
    this.retryConfig = {
      maxRetries: 3,
      backoffMultiplier: 2,
      initialDelay: 1000,
      maxDelay: 30000
    };
    this.batchSize = 50; // Process changes in batches
    this.parallelLimit = 10; // Max concurrent operations
    
    // Initialize event handlers
    this.initializeEventHandlers();
  }

  /**
   * Initialize event handlers for different data changes
   */
  initializeEventHandlers() {
    this.eventHandlers.set('player_stats_change', this.handlePlayerStatsChange.bind(this));
    this.eventHandlers.set('match_completion', this.handleMatchCompletion.bind(this));
    this.eventHandlers.set('user_team_change', this.handleUserTeamChange.bind(this));
    this.eventHandlers.set('user_team_deletion', this.handleUserTeamDeletion.bind(this));
    this.eventHandlers.set('user_change', this.handleUserChange.bind(this));
    this.eventHandlers.set('scoring_ruleset_change', this.handleScoringRulesetChange.bind(this));
    this.eventHandlers.set('standings_change', this.handleStandingsChange.bind(this));
    this.eventHandlers.set('seasonal_rankings_change', this.handleSeasonalRankingsChange.bind(this));
    this.eventHandlers.set('user_points_change', this.handleUserPointsChange.bind(this));
    this.eventHandlers.set('points_transaction_change', this.handlePointsTransactionChange.bind(this));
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
   * Process changes in batches for better performance
   */
  async processBatchChanges(changes, handler, context) {
    const batches = [];
    for (let i = 0; i < changes.length; i += this.batchSize) {
      batches.push(changes.slice(i, i + this.batchSize));
    }

    const results = [];
    for (const batch of batches) {
      const batchOperations = batch.map(change => 
        () => this.retryOperation(
          () => handler(change),
          `${context}_batch_${batch.indexOf(change)}`
        )
      );

      const batchResults = await this.processInParallel(batchOperations);
      results.push(...batchResults);
    }

    return results;
  }

  /**
   * Start all data change listeners
   */
  start() {
    if (this.isRunning) {
      console.log('[WARNING] DataChangeListenerService: Already running');
      return;
    }

    console.log('[INFO] DataChangeListenerService: Starting data change listeners...');
    this.isRunning = true;

    // Start individual listeners
    this.startPlayerStatsListener();
    this.startMatchCompletionListener();
    this.startUserTeamChangeListener();
    this.startUserChangeListener();
    this.startScoringRulesetListener();
    
    // Start standings change listeners (COMMENTED OUT - causing errors)
    // this.startStandingsChangeListener();
    // this.startSeasonalRankingsListener();

    console.log('[SUCCESS] DataChangeListenerService: All listeners started');
  }

  /**
   * Stop all data change listeners
   */
  stop() {
    if (!this.isRunning) {
      console.log('[WARNING] DataChangeListenerService: Not running');
      return;
    }

    console.log('[STOP] DataChangeListenerService: Stopping data change listeners...');
    
    // Stop all listeners
    this.listeners.forEach((listener, key) => {
      try {
        listener();
        console.log(`[SUCCESS] Stopped listener: ${key}`);
      } catch (error) {
        console.error(`[ERROR] Error stopping listener ${key}:`, error);
      }
    });

    this.listeners.clear();
    this.isRunning = false;
    console.log('[SUCCESS] DataChangeListenerService: All listeners stopped');
  }

  /**
   * Start listener for player match statistics changes (Optimized with parallel processing)
   */
  startPlayerStatsListener() {
    console.log('[STARTING] Starting optimized player stats listener...');
    
    let isInitialLoad = true;
    let pendingChanges = [];
    let batchTimeout = null;
    
    const listener = this.db.collection('player_match_stats')
      .onSnapshot((snapshot) => {
        // Skip processing on initial load to avoid processing existing data
        if (isInitialLoad) {
          console.log('[STATUS] Initial load detected, skipping existing player stats...');
          isInitialLoad = false;
          return;
        }
        
        // Collect changes for batch processing
        const newChanges = snapshot.docChanges()
          .filter(change => change.type === 'added' || change.type === 'modified')
          .map(change => ({
            type: change.type,
            data: change.doc.data(),
            processingKey: `player_stats_${change.doc.data().playerId}_${change.doc.data().matchId}`
          }))
          .filter(change => !this.processingQueue.has(change.processingKey));
        
        if (newChanges.length === 0) return;
        
        // Add to pending changes
        pendingChanges.push(...newChanges);
        
        // Clear existing timeout
        if (batchTimeout) {
          clearTimeout(batchTimeout);
        }
        
        // Process batch after short delay or when batch is full
        if (pendingChanges.length >= this.batchSize) {
          this.processPlayerStatsBatch([...pendingChanges]);
          pendingChanges = [];
        } else {
          batchTimeout = setTimeout(() => {
            if (pendingChanges.length > 0) {
              this.processPlayerStatsBatch([...pendingChanges]);
              pendingChanges = [];
            }
          }, 100); // Process batch after 100ms delay
        }
      }, (error) => {
        console.error('[ERROR] Player stats listener error:', error);
      });

    this.listeners.set('player_stats', listener);
    console.log('[SUCCESS] Optimized player stats listener started');
  }

  /**
   * Process player stats changes in parallel batches
   */
  async processPlayerStatsBatch(changes) {
    console.log(`[BATCH] Processing ${changes.length} player stats changes in parallel`);
    
    // Add all changes to processing queue
    changes.forEach(change => {
      this.processingQueue.set(change.processingKey, {
        timestamp: Date.now(),
        retryCount: 0
      });
    });
    
    try {
      const results = await this.processBatchChanges(
        changes,
        (change) => this.handlePlayerStatsChange(change.data),
        'player_stats'
      );
      
      // Log results
      const successCount = results.filter(r => r.status === 'fulfilled').length;
      const errorCount = results.filter(r => r.status === 'rejected').length;
      
      console.log(`[SUCCESS] Player stats batch processed: ${successCount} successful, ${errorCount} errors`);
      
      await this.logAutomationEvent('player_stats_batch_processed', {
        totalChanges: changes.length,
        successCount,
        errorCount
      });
      
    } catch (error) {
      console.error('[ERROR] Error processing player stats batch:', error);
    } finally {
      // Clean up processing queue
      changes.forEach(change => {
        this.processingQueue.delete(change.processingKey);
      });
    }
  }

  /**
   * Start listener for match completion
   */
  startMatchCompletionListener() {
    console.log('[STARTING] Starting match completion listener...');
    
    let isInitialLoad = true;
    
    const listener = this.db.collection('matches')
      .where('status', '==', 'FT')
      .onSnapshot((snapshot) => {
        // Skip processing on initial load to avoid processing existing data
        if (isInitialLoad) {
          console.log('[STATUS] Initial load detected, skipping existing completed matches...');
          isInitialLoad = false;
          return;
        }
        
        snapshot.docChanges().forEach((change) => {
          if (change.type === 'added') {
            const data = change.doc.data();
            const processingKey = `match_completion_${data.matchId}`;
            
            if (this.processingQueue.has(processingKey)) {
              return;
            }
            
            this.processingQueue.set(processingKey, {
              timestamp: Date.now(),
              retryCount: 0
            });
            
            this.handleMatchCompletion(data)
              .finally(() => {
                this.processingQueue.delete(processingKey);
              });
          }
        });
      }, (error) => {
        console.error('[ERROR] Match completion listener error:', error);
      });

    this.listeners.set('match_completion', listener);
    console.log('[SUCCESS] Match completion listener started');
  }

  /**
   * Start listener for user team changes (Optimized with parallel processing)
   */
  startUserTeamChangeListener() {
    console.log('[STARTING] Starting optimized user team change listener...');
    
    let isInitialLoad = true;
    let pendingChanges = [];
    let batchTimeout = null;
    
    const listener = this.db.collection('userTeams')
      .onSnapshot((snapshot) => {
        // Skip processing on initial load to avoid processing existing data
        if (isInitialLoad) {
          console.log('[STATUS] Initial load detected, skipping existing teams...');
          isInitialLoad = false;
          return;
        }
        
        // Collect changes for batch processing
        const newChanges = snapshot.docChanges()
          .map(change => ({
            type: change.type,
            data: change.doc.data(),
            processingKey: change.type === 'removed' 
              ? `user_team_deletion_${change.doc.data().userId}`
              : `user_team_${change.doc.data().userId}`
          }))
          .filter(change => !this.processingQueue.has(change.processingKey));
        
        if (newChanges.length === 0) return;
        
        // Add to pending changes
        pendingChanges.push(...newChanges);
        
        // Clear existing timeout
        if (batchTimeout) {
          clearTimeout(batchTimeout);
        }
        
        // Process batch after short delay or when batch is full
        if (pendingChanges.length >= this.batchSize) {
          this.processUserTeamBatch([...pendingChanges]);
          pendingChanges = [];
        } else {
          batchTimeout = setTimeout(() => {
            if (pendingChanges.length > 0) {
              this.processUserTeamBatch([...pendingChanges]);
              pendingChanges = [];
            }
          }, 150); // Process batch after 150ms delay
        }
      }, (error) => {
        console.error('[ERROR] User team change listener error:', error);
      });

    this.listeners.set('user_team', listener);
    console.log('[SUCCESS] Optimized user team change listener started');
  }

  /**
   * Process user team changes in parallel batches
   */
  async processUserTeamBatch(changes) {
    console.log(`[BATCH] Processing ${changes.length} user team changes in parallel`);
    
    // Separate changes by type for different handling
    const teamChanges = changes.filter(c => c.type === 'added' || c.type === 'modified');
    const teamDeletions = changes.filter(c => c.type === 'removed');
    
    // Add all changes to processing queue
    changes.forEach(change => {
      this.processingQueue.set(change.processingKey, {
        timestamp: Date.now(),
        retryCount: 0
      });
    });
    
    try {
      const results = [];
      
      // Process team changes and deletions in parallel
      if (teamChanges.length > 0) {
        const teamChangeResults = await this.processBatchChanges(
          teamChanges,
          (change) => this.handleUserTeamChange(change.data),
          'user_team_change'
        );
        results.push(...teamChangeResults);
      }
      
      if (teamDeletions.length > 0) {
        const deletionResults = await this.processBatchChanges(
          teamDeletions,
          (change) => this.handleUserTeamDeletion(change.data),
          'user_team_deletion'
        );
        results.push(...deletionResults);
      }
      
      // Log results
      const successCount = results.filter(r => r.status === 'fulfilled').length;
      const errorCount = results.filter(r => r.status === 'rejected').length;
      
      console.log(`[SUCCESS] User team batch processed: ${successCount} successful, ${errorCount} errors`);
      
      await this.logAutomationEvent('user_team_batch_processed', {
        totalChanges: changes.length,
        teamChanges: teamChanges.length,
        teamDeletions: teamDeletions.length,
        successCount,
        errorCount
      });
      
    } catch (error) {
      console.error('[ERROR] Error processing user team batch:', error);
    } finally {
      // Clean up processing queue
      changes.forEach(change => {
        this.processingQueue.delete(change.processingKey);
      });
    }
  }

  /**
   * Start listener for user profile changes (display name, etc.)
   */
  startUserChangeListener() {
    console.log('[STARTING] Starting user change listener...');
    
    let isInitialLoad = true;
    
    const listener = this.db.collection('users')
      .onSnapshot((snapshot) => {
        // Skip processing on initial load to avoid processing existing data
        if (isInitialLoad) {
          console.log('[STATUS] Initial load detected, initializing displayName tracking...');
          // Initialize displayName tracking for all existing users
          snapshot.docs.forEach(doc => {
            const data = doc.data();
            this.userDisplayNames.set(doc.id, data.displayName || '');
          });
          console.log(`[STATUS] Initialized displayName tracking for ${snapshot.docs.length} users`);
          isInitialLoad = false;
          return;
        }
        
        snapshot.docChanges().forEach((change) => {
          if (change.type === 'modified') {
            const data = change.doc.data();
            const processingKey = `user_change_${change.doc.id}`;
            
            if (this.processingQueue.has(processingKey)) {
              return;
            }
            
            // Only process if displayName specifically changed
            if (this.isDisplayNameChange(change)) {
              this.processingQueue.set(processingKey, {
                timestamp: Date.now(),
                retryCount: 0
              });
              
              this.handleUserChange(data)
                .finally(() => {
                  this.processingQueue.delete(processingKey);
                });
            } else {
              console.log(`[SKIP] User ${change.doc.id} updated but displayName unchanged - skipping profile update processing`);
            }
          }
        });
      }, (error) => {
        console.error('[ERROR] User change listener error:', error);
      });

    this.listeners.set('user_change', listener);
    console.log('[SUCCESS] User change listener started');
  }

  /**
   * Start listener for scoring ruleset changes
   */
  startScoringRulesetListener() {
    console.log('[STARTING] Starting scoring ruleset listener...');
    
    let isInitialLoad = true;
    
    const listener = this.db.collection('scoring_rulesets')
      .where('isActive', '==', true)
      .onSnapshot((snapshot) => {
        // Skip processing on initial load to avoid processing existing data
        if (isInitialLoad) {
          console.log('[STATUS] Initial load detected, skipping existing scoring rulesets...');
          isInitialLoad = false;
          return;
        }
        
        snapshot.docChanges().forEach((change) => {
          if (change.type === 'added' || change.type === 'modified') {
            const data = change.doc.data();
            const processingKey = `scoring_ruleset_${data.rulesetId}`;
            
            if (this.processingQueue.has(processingKey)) {
              return;
            }
            
            this.processingQueue.set(processingKey, {
              timestamp: Date.now(),
              retryCount: 0
            });
            
            this.handleScoringRulesetChange(data)
              .finally(() => {
                this.processingQueue.delete(processingKey);
              });
          }
        });
      }, (error) => {
        console.error('[ERROR] Scoring ruleset listener error:', error);
      });

    this.listeners.set('scoring_ruleset', listener);
    console.log('[SUCCESS] Scoring ruleset listener started');
  }

  /**
   * Start listener for standings changes (gameweekStandings, leaderboards, overallStandings)
   * COMMENTED OUT - causing errors
   */
  startStandingsChangeListener() {
    console.log('[STARTING] Starting standings change listener...');
    
    const standingsCollections = ['gameweekStandings', 'leaderboards', 'overallStandings'];
    
    standingsCollections.forEach(collectionName => {
      let isInitialLoad = true;
      
      const listener = this.db.collection(collectionName)
        .onSnapshot((snapshot) => {
          // Skip processing on initial load to avoid processing existing data
          if (isInitialLoad) {
            console.log(`[STATUS] Initial load detected for ${collectionName}, skipping existing data...`);
            isInitialLoad = false;
            return;
          }
          
          snapshot.docChanges().forEach((change) => {
            const processingKey = `standings_change_${collectionName}_${change.doc.id}`;
            
            if (this.processingQueue.has(processingKey)) {
              return;
            }
            
            this.processingQueue.set(processingKey, {
              timestamp: Date.now(),
              retryCount: 0
            });
            
            this.handleStandingsChange({
              collectionName,
              changeType: change.type,
              docId: change.doc.id,
              data: change.doc.data(),
              oldData: change.doc.metadata?.hasPendingWrites ? null : change.doc.data()
            })
              .finally(() => {
                this.processingQueue.delete(processingKey);
              });
          });
        }, (error) => {
          console.error(`[ERROR] ${collectionName} listener error:`, error);
        });

      this.listeners.set(`standings_${collectionName}`, listener);
    });
    
    console.log('[SUCCESS] Standings change listeners started');
  }

  /**
   * Start listener for seasonal rankings changes
   */
  startSeasonalRankingsListener() {
    console.log('[STARTING] Starting seasonal rankings change listener...');
    
    let isInitialLoad = true;
    
    const listener = this.db.collection('seasonalRankings')
      .onSnapshot((snapshot) => {
        // Skip processing on initial load to avoid processing existing data
        if (isInitialLoad) {
          console.log('[STATUS] Initial load detected for seasonalRankings, skipping existing data...');
          isInitialLoad = false;
          return;
        }
        
        snapshot.docChanges().forEach((change) => {
          const processingKey = `seasonal_rankings_change_${change.doc.id}`;
          
          if (this.processingQueue.has(processingKey)) {
            return;
          }
          
          this.processingQueue.set(processingKey, {
            timestamp: Date.now(),
            retryCount: 0
          });
          
          this.handleSeasonalRankingsChange({
            changeType: change.type,
            docId: change.doc.id,
            data: change.doc.data(),
            oldData: change.doc.metadata?.hasPendingWrites ? null : change.doc.data()
          })
            .finally(() => {
              this.processingQueue.delete(processingKey);
            });
        });
      }, (error) => {
        console.error('[ERROR] Seasonal rankings listener error:', error);
      });

    this.listeners.set('seasonal_rankings', listener);
    console.log('[SUCCESS] Seasonal rankings listener started');
  }

  /**
   * Handle player statistics change
   */
  async handlePlayerStatsChange(playerStats) {
    try {
      console.log(`[REFRESHING] Processing player stats change: ${playerStats.playerId} in match ${playerStats.matchId}`);
      
      // Import services dynamically to avoid circular dependencies
      const RealTimeScoringService = require('./RealTimeScoringService');
      const realTimeScoring = new RealTimeScoringService();
      
      // Process the player stats change
      await realTimeScoring.processPlayerStatsRealtime(playerStats);
      
      // Log the event
      await this.logAutomationEvent('player_stats_change', {
        playerId: playerStats.playerId,
        matchId: playerStats.matchId,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] Player stats change processed: ${playerStats.playerId}`);
    } catch (error) {
      console.error('[ERROR] Error handling player stats change:', error);
      
      // Log the error
      await this.logAutomationEvent('player_stats_change_error', {
        playerId: playerStats.playerId,
        matchId: playerStats.matchId,
        error: error.message
      });
    }
  }

  /**
   * Handle match completion
   */
  async handleMatchCompletion(matchData) {
    try {
      console.log(`[FINISH] Processing match completion: ${matchData.matchId}`);
      
      // Import services dynamically
      const RealTimeScoringService = require('./RealTimeScoringService');
      const realTimeScoring = new RealTimeScoringService();
      
      // Process match completion
      await realTimeScoring.processMatchCompletion(matchData);
      
      // Log the event
      await this.logAutomationEvent('match_completion', {
        matchId: matchData.matchId,
        gameweek: matchData.gameweek,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] Match completion processed: ${matchData.matchId}`);
    } catch (error) {
      console.error('[ERROR] Error handling match completion:', error);
      
      await this.logAutomationEvent('match_completion_error', {
        matchId: matchData.matchId,
        error: error.message
      });
    }
  }

  /**
   * Handle user team change
   */
  async handleUserTeamChange(teamData) {
    try {
      console.log(`👥 Processing user team change: ${teamData.userId}`);
      
      // Skip if team statistics are already computed (prevent duplicate processing)
      if (teamData.lastStatisticsUpdate) {
        console.log(`[SKIP] Team statistics already computed for ${teamData.userId}, skipping...`);
        return;
      }
      
      // Import services dynamically
      const RealTimeScoringService = require('./RealTimeScoringService');
      const realTimeScoring = new RealTimeScoringService();
      
      // Process user team change
      await realTimeScoring.processUserTeamChange(teamData);
      
      // Log the event
      await this.logAutomationEvent('user_team_change', {
        userId: teamData.userId,
        teamName: teamData.teamName,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] User team change processed: ${teamData.userId}`);
    } catch (error) {
      console.error('[ERROR] Error handling user team change:', error);
      
      await this.logAutomationEvent('user_team_change_error', {
        userId: teamData.userId,
        error: error.message
      });
    }
  }

  /**
   * Handle user team deletion
   */
  async handleUserTeamDeletion(teamData) {
    try {
      console.log(`[DELETE] Processing user team deletion: ${teamData.userId}`);
      
      // Import services dynamically
      const RealTimeScoringService = require('./RealTimeScoringService');
      const realTimeScoring = new RealTimeScoringService();
      
      // Process user team deletion cleanup
      await realTimeScoring.processUserTeamDeletion(teamData);
      
      // Log the event
      await this.logAutomationEvent('user_team_deletion', {
        userId: teamData.userId,
        teamName: teamData.teamName,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] User team deletion processed: ${teamData.userId}`);
    } catch (error) {
      console.error('[ERROR] Error handling user team deletion:', error);
      
      await this.logAutomationEvent('user_team_deletion_error', {
        userId: teamData.userId,
        error: error.message
      });
    }
  }

  /**
   * Check if the change is specifically a displayName change
   * @param {Object} change - Firestore document change
   * @returns {boolean} True if displayName changed
   */
  isDisplayNameChange(change) {
    if (change.type !== 'modified') {
      return false;
    }

    const userId = change.doc.id;
    const newData = change.doc.data();
    const newDisplayName = newData.displayName || '';
    
    // Get the previous displayName from our tracking
    const previousDisplayName = this.userDisplayNames.get(userId) || '';
    
    // Update our tracking with the new displayName
    this.userDisplayNames.set(userId, newDisplayName);
    
    // Check if displayName actually changed
    const hasChanged = previousDisplayName !== newDisplayName;
    
    if (hasChanged) {
      console.log(`[DETECTED] DisplayName change for user ${userId}: "${previousDisplayName}" → "${newDisplayName}"`);
    }
    
    return hasChanged;
  }

  /**
   * Handle user profile change (display name update)
   */
  async handleUserChange(userData) {
    try {
      console.log(`[INFO] Processing user profile change: ${userData.uid}`);
      
      // Import services dynamically
      const RealTimeScoringService = require('./RealTimeScoringService');
      const WeeklyPointsService = require('./WeeklyPointsService');
      const GameweekService = require('./GameweekService');
      
      const realTimeScoring = new RealTimeScoringService();
      const weeklyPoints = new WeeklyPointsService();
      const gameweekService = new GameweekService();
      
      // Get current gameweek to update standings for all completed gameweeks
      const currentGameweek = await gameweekService.getCurrentGameweek();
      
      // Update gameweek standings display names for the specific user only
      console.log(`[STATUS] Updating display names in gameweek standings for user ${userData.uid} in gameweeks 1-${currentGameweek}...`);
      for (let gameweek = 1; gameweek <= currentGameweek; gameweek++) {
        try {
          console.log(`[REFRESHING] Updating display name for user ${userData.uid} in gameweek ${gameweek} standings...`);
          await realTimeScoring.updateUserDisplayNameInGameweekStandings(userData.uid, userData.displayName, gameweek, '2025/26');
          console.log(`[SUCCESS] Updated display name for user ${userData.uid} in gameweek ${gameweek} standings`);
        } catch (error) {
          console.log(`[WARNING] Error updating display name for user ${userData.uid} in gameweek ${gameweek}: ${error.message}`);
        }
      }
      
      // Update seasonal rankings display name for the specific user only
      console.log(`[STATUS] Updating seasonal rankings display name for user ${userData.uid}...`);
      try {
        await realTimeScoring.updateUserDisplayNameInSeasonalRankings(userData.uid, userData.displayName, '2025/26');
        console.log(`[SUCCESS] Updated seasonal rankings display name for user ${userData.uid}`);
        } catch (error) {
        console.log(`[WARNING] Error updating seasonal rankings display name for user ${userData.uid}: ${error.message}`);
      }
      
      // Log the event
      await this.logAutomationEvent('user_profile_change', {
        userId: userData.uid,
        displayName: userData.displayName,
        gameweeksUpdated: currentGameweek,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] User profile change processed: ${userData.uid} - Updated ${currentGameweek} gameweeks`);
    } catch (error) {
      console.error('[ERROR] Error handling user profile change:', error);
      
      // Log the error
      await this.logAutomationEvent('user_profile_change_error', {
        userId: userData.uid,
        error: error.message
      });
    }
  }

  /**
   * Handle scoring ruleset change
   */
  async handleScoringRulesetChange(rulesetData) {
    try {
      console.log(`[STATUS] Processing scoring ruleset change: ${rulesetData.rulesetId}`);
      
      // Import services dynamically
      const ScoringEngineService = require('./ScoringEngineService');
      const scoringEngine = new ScoringEngineService();
      
      // Clear scoring engine cache to use new ruleset
      scoringEngine.clearCache();
      
      // Log the event
      await this.logAutomationEvent('scoring_ruleset_change', {
        rulesetId: rulesetData.rulesetId,
        season: rulesetData.season,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] Scoring ruleset change processed: ${rulesetData.rulesetId}`);
    } catch (error) {
      console.error('[ERROR] Error handling scoring ruleset change:', error);
      
      await this.logAutomationEvent('scoring_ruleset_change_error', {
        rulesetId: rulesetData.rulesetId,
        error: error.message
      });
    }
  }

  /**
   * Handle standings change
  //  */
  async handleStandingsChange(changeData) {
    try {
      const { collectionName, changeType, docId, data, oldData } = changeData;
      console.log(`[STATUS] Processing standings change: ${collectionName} - ${changeType} - ${docId}`);
      
      // Import services dynamically to avoid circular dependencies
      const RealTimeScoringService = require('./RealTimeScoringService');
      const realTimeScoring = new RealTimeScoringService();
      
      if (changeType === 'removed') {
        console.log(`[DELETE] Standings document removed: ${collectionName}/${docId}`);
        
        // If a standings document is removed, we need to recalculate standings
        if (collectionName === 'gameweekStandings') {
          // Extract gameweek from docId (format: "gameweek_season")
          const gameweekMatch = docId.match(/^(\d+)_/);
          if (gameweekMatch) {
            const gameweek = parseInt(gameweekMatch[1]);
            console.log(`[REFRESHING] Recalculating standings for gameweek ${gameweek} due to document removal`);
            
            // Recalculate standings for this specific gameweek
            await realTimeScoring.recalculateGameweekStandings(gameweek, '2025/26');
          }
        } else if (collectionName === 'seasonalRankings') {
          console.log(`[REFRESHING] Recalculating seasonal rankings due to document removal`);
          await realTimeScoring.calculateSeasonalRankings('2025/26');
        }
      } else if (changeType === 'modified') {
        console.log(`[INFO] Standings document modified: ${collectionName}/${docId}`);
        
        // Check if the modification affects rankings
        const standings = data.standings || data.leaderboard || [];
        const oldStandings = oldData ? (oldData.standings || oldData.leaderboard || []) : [];
        
        // Check if rankings need to be recalculated
        const needsRecalculation = this.checkIfRankingsNeedUpdate(standings, oldStandings);
        
        if (needsRecalculation) {
          console.log(`[REFRESHING] Rankings need recalculation for ${collectionName}/${docId}`);
          
          if (collectionName === 'gameweekStandings') {
            // Extract gameweek from docId
            const gameweekMatch = docId.match(/^(\d+)_/);
            if (gameweekMatch) {
              const gameweek = parseInt(gameweekMatch[1]);
              await realTimeScoring.recalculateGameweekStandings(gameweek, '2025/26');
            }
          } else if (collectionName === 'seasonalRankings') {
            await realTimeScoring.calculateSeasonalRankings('2025/26');
          }
        }
      } else if (changeType === 'added') {
        console.log(`➕ New standings document added: ${collectionName}/${docId}`);
        // New documents are usually created by our own processes, so no action needed
      }
      
      // Log the event
      await this.logAutomationEvent('standings_change', {
        collectionName,
        changeType,
        docId,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] Standings change processed: ${collectionName}/${docId}`);
    } catch (error) {
      console.error('[ERROR] Error handling standings change:', error);
      
      // Log the error
      await this.logAutomationEvent('standings_change_error', {
        collectionName: changeData.collectionName,
        docId: changeData.docId,
        error: error.message
      });
    }
  }

  /**
   * Handle seasonal rankings change
   * COMMENTED OUT - causing errors
   */
  async handleSeasonalRankingsChange(changeData) {
    try {
      const { changeType, docId, data, oldData } = changeData;
      console.log(`[SUCCESS] Processing seasonal rankings change: ${changeType} - ${docId}`);
      
      // Import services dynamically to avoid circular dependencies
      const RealTimeScoringService = require('./RealTimeScoringService');
      const realTimeScoring = new RealTimeScoringService();
      
      if (changeType === 'removed') {
        console.log(`[DELETE] Seasonal rankings document removed: ${docId}`);
        
        // Recalculate seasonal rankings
        await realTimeScoring.calculateSeasonalRankings('2025/26');
      } else if (changeType === 'modified') {
        console.log(`[INFO] Seasonal rankings document modified: ${docId}`);
        
        // Check if rankings need to be recalculated
        const rankings = data.rankings || [];
        const oldRankings = oldData ? (oldData.rankings || []) : [];
        
        const needsRecalculation = this.checkIfRankingsNeedUpdate(rankings, oldRankings);
        
        if (needsRecalculation) {
          console.log(`[REFRESHING] Seasonal rankings need recalculation`);
          await realTimeScoring.calculateSeasonalRankings('2025/26');
        }
      }
      
      // Log the event
      await this.logAutomationEvent('seasonal_rankings_change', {
        changeType,
        docId,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] Seasonal rankings change processed: ${docId}`);
    } catch (error) {
      console.error('[ERROR] Error handling seasonal rankings change:', error);
      
      // Log the error
      await this.logAutomationEvent('seasonal_rankings_change_error', {
        docId: changeData.docId,
        error: error.message
      });
    }
  }

  /**
   * Check if rankings need to be updated based on changes
   */
  checkIfRankingsNeedUpdate(newRankings, oldRankings) {
    if (!oldRankings || oldRankings.length === 0) {
      return true; // New rankings, needs update
    }
    
    if (newRankings.length !== oldRankings.length) {
      return true; // Different number of participants
    }
    
    // Check if any user's points or rank changed
    for (let i = 0; i < newRankings.length; i++) {
      const newRanking = newRankings[i];
      const oldRanking = oldRankings.find(r => r.userId === newRanking.userId);
      
      if (!oldRanking) {
        return true; // New user added
      }
      
      if (newRanking.totalPoints !== oldRanking.totalPoints || 
          newRanking.rank !== oldRanking.rank) {
        return true; // Points or rank changed
      }
    }
    
    return false; // No significant changes
  }

  /**
   * Log automation events (DISABLED)
   */
  async logAutomationEvent(eventType, data) {
    // Automation logging disabled to reduce Firestore writes
    // console.log(`[INFO] Automation event: ${eventType}`, data);
  }

  /**
   * Get listener status
   */
  getStatus() {
    return {
      isRunning: this.isRunning,
      activeListeners: Array.from(this.listeners.keys()),
      processingQueue: Array.from(this.processingQueue),
      totalListeners: this.listeners.size
    };
  }

  /**
   * Get processing queue status
   */
  getProcessingQueueStatus() {
    return {
      queueSize: this.processingQueue.size,
      items: Array.from(this.processingQueue)
    };
  }

  /**
   * Clear processing queue (for debugging)
   */
  clearProcessingQueue() {
    this.processingQueue.clear();
    console.log('[INFO] Processing queue cleared');
  }

  /**
   * Handle user points change in unified system
   */
  async handleUserPointsChange(changeData) {
    try {
      const { changeType, docId, data, oldData } = changeData;
      console.log(`[SUCCESS] Processing user points change: ${changeType} - ${docId}`);
      
      if (changeType === 'modified') {
        // Check if total points changed - if so, update rankings
        const oldTotalPoints = oldData?.totalPoints || 0;
        const newTotalPoints = data?.totalPoints || 0;
        
        if (oldTotalPoints !== newTotalPoints) {
          console.log(`[RANKING] User ${docId} points changed from ${oldTotalPoints} to ${newTotalPoints} - updating rankings`);
          
          // Import services dynamically to avoid circular dependencies
          const RealTimeScoringService = require('./RealTimeScoringService');
          const realTimeScoring = new RealTimeScoringService();
          
          // Update user's ranking
          await realTimeScoring.updateUserRankingAsync(docId);
          
          // Recalculate seasonal rankings if significant change
          if (Math.abs(newTotalPoints - oldTotalPoints) >= 10) {
            await realTimeScoring.calculateSeasonalRankings('2025/26');
          }
        }
      }
      
      // Log the event
      await this.logAutomationEvent('user_points_change', {
        changeType,
        docId,
        oldTotalPoints: oldData?.totalPoints || 0,
        newTotalPoints: data?.totalPoints || 0,
        status: 'processed'
      });
      
      console.log(`[SUCCESS] User points change processed: ${docId}`);
    } catch (error) {
      console.error('[ERROR] Error handling user points change:', error);
      
      // Log the error
      await this.logAutomationEvent('user_points_change_error', {
        docId: changeData.docId,
        error: error.message
      });
    }
  }

  /**
   * Handle points transaction change
   */
  async handlePointsTransactionChange(changeData) {
    try {
      const { changeType, docId, data } = changeData;
      console.log(`[SUCCESS] Processing points transaction change: ${changeType} - ${docId}`);
      
      if (changeType === 'added' && data?.userId) {
        // New transaction added - update user's unified points
        const userId = data.userId;
        const points = data.points || 0;
        const source = data.source || 'unknown';
        
        console.log(`[TRANSACTION] New transaction for user ${userId}: +${points} points from ${source}`);
        
        // Import services dynamically to avoid circular dependencies
        const UserPointsService = require('./UserPointsService');
        const userPointsService = new UserPointsService();
        
        // Update unified points (this will also update rankings)
        await userPointsService.updateUserPoints(userId, source, points, data.metadata || {});
      }
      
      // Log the event
      await this.logAutomationEvent('points_transaction_change', {
        changeType,
        docId,
        userId: data?.userId,
        points: data?.points || 0,
        source: data?.source || 'unknown',
        status: 'processed'
      });
      
      console.log(`[SUCCESS] Points transaction change processed: ${docId}`);
    } catch (error) {
      console.error('[ERROR] Error handling points transaction change:', error);
      
      // Log the error
      await this.logAutomationEvent('points_transaction_change_error', {
        docId: changeData.docId,
        error: error.message
      });
    }
  }
}

module.exports = DataChangeListenerService;
