const cron = require('node-cron');
const admin = require('firebase-admin');
const WeeklyPointsService = require('./WeeklyPointsService');
const GameweekService = require('./GameweekService');

class AutomationService {
  constructor() {
    this.db = admin.firestore();
    this.weeklyPointsService = new WeeklyPointsService();
    this.gameweekService = new GameweekService();
    this.isRunning = false;
  }

  /**
   * Start all automation services
   */
  start() {
    if (this.isRunning) {
      console.log('⚠️ AutomationService: Already running');
      return;
    }

    console.log('🚀 AutomationService: Starting automation services...');
    this.isRunning = true;

    // Schedule daily points calculation (2 AM daily)
    this.scheduleDailyPointsCalculation();
    
    // Schedule weekly gameweek finalization (Monday 6 AM)
    this.scheduleWeeklyGameweekFinalization();
    
    // Schedule team performance history updates (Sunday 11 PM)
    this.scheduleTeamPerformanceUpdates();

    console.log('✅ AutomationService: All automation services started');
  }

  /**
   * Stop all automation services
   */
  stop() {
    if (!this.isRunning) {
      console.log('⚠️ AutomationService: Not running');
      return;
    }

    console.log('🛑 AutomationService: Stopping automation services...');
    this.isRunning = false;

    // Note: node-cron doesn't provide a direct way to stop all tasks
    // In production, you might want to track individual tasks
    console.log('✅ AutomationService: Automation services stopped');
  }

  /**
   * Schedule daily points calculation
   * Runs every day at 2 AM to calculate points for completed matches
   */
  scheduleDailyPointsCalculation() {
    const task = cron.schedule('0 2 * * *', async () => {
      console.log('🔄 AutomationService: Running daily points calculation...');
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
      console.log('🔄 AutomationService: Running weekly gameweek finalization...');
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
      console.log('🔄 AutomationService: Running team performance updates...');
      await this.runTeamPerformanceUpdates();
    }, {
      scheduled: true,
      timezone: 'Europe/London'
    });

    console.log('📅 AutomationService: Team performance updates scheduled (Sunday 11 PM)');
    return task;
  }

  /**
   * Run daily points calculation
   */
  async runDailyPointsCalculation() {
    try {
      console.log('🔄 AutomationService: Starting daily points calculation...');

      // Get current gameweek
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      
      // Check if current gameweek is complete
      const isComplete = await this.gameweekService.isGameweekComplete(currentGameweek);
      
      if (isComplete) {
        console.log(`✅ Gameweek ${currentGameweek} is complete, calculating points...`);
        
        // Calculate weekly points for current gameweek
        const result = await this.weeklyPointsService.calculateWeeklyPoints(currentGameweek);
        
        if (result.success) {
          console.log(`✅ Daily calculation completed for Gameweek ${currentGameweek}: ${result.successCount} users processed`);
          
          // Log to automation log
          await this.logAutomationEvent('daily_points_calculation', {
            gameweek: currentGameweek,
            successCount: result.successCount,
            errorCount: result.errorCount,
            totalUsers: result.totalUsers
          });
        } else {
          console.error(`❌ Daily calculation failed for Gameweek ${currentGameweek}`);
        }
      } else {
        console.log(`⏳ Gameweek ${currentGameweek} is not complete yet, skipping calculation`);
      }
    } catch (error) {
      console.error('❌ AutomationService: Error in daily points calculation:', error);
      
      // Log error to automation log
      await this.logAutomationEvent('daily_points_calculation_error', {
        error: error.message,
        timestamp: new Date()
      });
    }
  }

  /**
   * Run weekly gameweek finalization
   */
  async runWeeklyGameweekFinalization() {
    try {
      console.log('🔄 AutomationService: Starting weekly gameweek finalization...');

      // Get previous gameweek (current - 1)
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      const previousGameweek = Math.max(1, currentGameweek - 1);
      
      console.log(`📊 Finalizing Gameweek ${previousGameweek}...`);
      
      // Ensure all points are calculated for the previous gameweek
      const result = await this.weeklyPointsService.calculateWeeklyPoints(previousGameweek);
      
      if (result.success) {
        console.log(`✅ Gameweek ${previousGameweek} finalized: ${result.successCount} users processed`);
        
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
        console.error(`❌ Gameweek ${previousGameweek} finalization failed`);
      }
    } catch (error) {
      console.error('❌ AutomationService: Error in weekly gameweek finalization:', error);
      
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
      console.log('🔄 AutomationService: Starting team performance updates...');
      
      await this.updateAllTeamPerformanceHistories();
      
      console.log('✅ Team performance updates completed');
      
      // Log to automation log
      await this.logAutomationEvent('team_performance_updates', {
        timestamp: new Date(),
        status: 'completed'
      });
    } catch (error) {
      console.error('❌ AutomationService: Error in team performance updates:', error);
      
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
      console.log('🔄 AutomationService: Updating all team performance histories...');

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

      console.log(`📊 Found ${userIds.length} users to update`);

      let successCount = 0;
      let errorCount = 0;

      // Update each user's team performance history
      for (const userId of userIds) {
        try {
          await this.weeklyPointsService.updateTeamPerformanceHistory(userId);
          successCount++;
        } catch (error) {
          console.error(`❌ Error updating team performance for user ${userId}:`, error);
          errorCount++;
        }
      }

      console.log(`✅ Team performance updates completed: ${successCount} success, ${errorCount} errors`);
      
      return {
        success: true,
        successCount,
        errorCount,
        totalUsers: userIds.length
      };
    } catch (error) {
      console.error('❌ AutomationService: Error updating team performance histories:', error);
      throw error;
    }
  }

  /**
   * Log automation events
   */
  async logAutomationEvent(eventType, data) {
    try {
      const logEntry = {
        eventType,
        data,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        status: 'completed'
      };

      await this.db
        .collection('automationLogs')
        .add(logEntry);

      console.log(`📝 AutomationService: Logged event ${eventType}`);
    } catch (error) {
      console.error('❌ AutomationService: Error logging automation event:', error);
    }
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
    console.log('🔄 AutomationService: Manually triggering daily calculation...');
    await this.runDailyPointsCalculation();
  }

  /**
   * Manually trigger weekly finalization (for testing)
   */
  async triggerWeeklyFinalization() {
    console.log('🔄 AutomationService: Manually triggering weekly finalization...');
    await this.runWeeklyGameweekFinalization();
  }

  /**
   * Manually trigger team performance updates (for testing)
   */
  async triggerTeamPerformanceUpdates() {
    console.log('🔄 AutomationService: Manually triggering team performance updates...');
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
      console.log(`🤖 AutomationService: Manually triggering player points assignment for Gameweek ${gameweek}`);
      
      const result = await this.weeklyPointsService.assignWeeklyPlayerPoints(gameweek, season);
      
      if (result.success) {
        console.log(`✅ AutomationService: Player points assignment completed for Gameweek ${gameweek}`);
        console.log(`📊 Processed ${result.data.totalPlayers} players`);
      } else {
        console.error(`❌ AutomationService: Player points assignment failed: ${result.error}`);
      }
      
      return result;
    } catch (error) {
      console.error(`❌ AutomationService: Error in player points assignment:`, error);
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
      console.log(`🤖 AutomationService: Manually triggering complete weekly calculation for Gameweek ${gameweek}`);
      
      // Step 1: Assign weekly points to all players first
      console.log(`🎯 Step 1: Assigning weekly points to all players`);
      const playerAssignmentResult = await this.weeklyPointsService.assignWeeklyPlayerPoints(gameweek, season);
      
      if (!playerAssignmentResult.success) {
        console.error(`❌ AutomationService: Player points assignment failed: ${playerAssignmentResult.error}`);
        return {
          success: false,
          error: `Player points assignment failed: ${playerAssignmentResult.error}`
        };
      }
      
      console.log(`✅ Player points assigned: ${playerAssignmentResult.data.totalPlayers} players processed`);
      
      // Step 2: Calculate user team performances
      console.log(`📊 Step 2: Calculating user team performances`);
      const result = await this.weeklyPointsService.calculateWeeklyPoints(gameweek, season);
      
      if (result.success) {
        console.log(`✅ AutomationService: Complete weekly calculation finished for Gameweek ${gameweek}`);
        console.log(`📊 Processed ${result.data.summary.totalTeams} teams`);
      } else {
        console.error(`❌ AutomationService: Weekly calculation failed for Gameweek ${gameweek}: ${result.error}`);
      }
      
      return result;
    } catch (error) {
      console.error(`❌ AutomationService: Error in complete weekly calculation:`, error);
      throw error;
    }
  }
}

module.exports = AutomationService;

