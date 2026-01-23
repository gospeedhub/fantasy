const express = require('express');
const router = express.Router();
const admin = require('firebase-admin');

// Import services
const UserPointsService = require('../services/UserPointsService');

// Middleware for admin authentication
const { authenticateUser, requireAdmin, requirePermission } = require('../middleware/auth');

/**
 * POST /api/admin/user-points/recalculate-all - Recalculate UserPoints for all users (Requires manage_data permission - admin+)
 */
router.post('/recalculate-all', authenticateUser, requireAdmin, requirePermission('manage_data'), async (req, res) => {
  try {
    const { season = '2025/26', batchSize = 100 } = req.body;
    
    console.log(`[ADMIN] Starting batch UserPoints recalculation for season ${season}`);
    
    const userPointsService = new UserPointsService();
    
    // Get all user IDs
    const usersSnapshot = await admin.firestore()
      .collection('users')
      .select()
      .get();
    
    const userIds = usersSnapshot.docs.map(doc => doc.id);
    
    if (userIds.length === 0) {
      return res.json({
        success: true,
        message: 'No users found to recalculate',
        data: {
          totalUsers: 0,
          processed: 0,
          errors: 0
        }
      });
    }
    
    // Process users in batches
    const results = await userPointsService.batchRecalculateUserPoints(userIds, season);
    
    console.log(`[ADMIN] Batch UserPoints recalculation completed: ${results.success} successful, ${results.errors} errors`);
    
    res.json({
      success: true,
      message: 'Batch UserPoints recalculation completed',
      data: {
        totalUsers: results.totalProcessed,
        successful: results.success,
        errors: results.errors,
        season: season,
        completedAt: new Date().toISOString()
      }
    });
    
  } catch (error) {
    console.error('[ADMIN] Error in batch UserPoints recalculation:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to recalculate UserPoints',
      message: error.message
    });
  }
});

/**
 * POST /api/admin/user-points/recalculate-user/:userId - Recalculate UserPoints for specific user (Requires manage_data permission - admin+)
 */
router.post('/recalculate-user/:userId', authenticateUser, requireAdmin, requirePermission('manage_data'), async (req, res) => {
  try {
    const { userId } = req.params;
    const { season = '2025/26' } = req.body;
    
    console.log(`[ADMIN] Recalculating UserPoints for user ${userId}`);
    
    const userPointsService = new UserPointsService();
    const result = await userPointsService.recalculateUserPoints(userId, season);
    
    console.log(`[ADMIN] UserPoints recalculation completed for user ${userId}: ${result.totalPoints} total points`);
    
    res.json({
      success: true,
      message: 'UserPoints recalculated successfully',
      data: {
        userId: userId,
        season: season,
        totalPoints: result.totalPoints,
        breakdown: result.breakdown,
        completedAt: new Date().toISOString()
      }
    });
    
  } catch (error) {
    console.error(`[ADMIN] Error recalculating UserPoints for user ${req.params.userId}:`, error);
    res.status(500).json({
      success: false,
      error: 'Failed to recalculate UserPoints',
      message: error.message
    });
  }
});

/**
 * POST /api/admin/user-points/initialize-missing - Initialize UserPoints for users who don't have them
 */
router.post('/initialize-missing', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { season = '2025/26' } = req.body;
    
    console.log(`[ADMIN] Initializing missing UserPoints documents for season ${season}`);
    
    const userPointsService = new UserPointsService();
    
    // Get all users
    const usersSnapshot = await admin.firestore()
      .collection('users')
      .get();
    
    const results = {
      totalUsers: usersSnapshot.size,
      initialized: 0,
      alreadyExists: 0,
      errors: 0,
      errorDetails: []
    };
    
    // Check each user for missing UserPoints document
    for (const userDoc of usersSnapshot.docs) {
      try {
        const userId = userDoc.id;
        const userPointsDoc = await admin.firestore()
          .collection('userPoints')
          .doc(userId)
          .get();
        
        if (!userPointsDoc.exists) {
          await userPointsService.initializeUserPoints(userId);
          results.initialized++;
          console.log(`[ADMIN] Initialized UserPoints for user ${userId}`);
        } else {
          results.alreadyExists++;
        }
      } catch (error) {
        results.errors++;
        results.errorDetails.push({
          userId: userDoc.id,
          error: error.message
        });
        console.error(`[ADMIN] Error initializing UserPoints for user ${userDoc.id}:`, error);
      }
    }
    
    console.log(`[ADMIN] UserPoints initialization completed: ${results.initialized} initialized, ${results.alreadyExists} already exist, ${results.errors} errors`);
    
    res.json({
      success: true,
      message: 'UserPoints initialization completed',
      data: {
        ...results,
        season: season,
        completedAt: new Date().toISOString()
      }
    });
    
  } catch (error) {
    console.error('[ADMIN] Error initializing missing UserPoints:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to initialize UserPoints',
      message: error.message
    });
  }
});

/**
 * GET /api/admin/user-points/sync-status - Get UserPoints synchronization status
 */
router.get('/sync-status', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { limit = 1000 } = req.query;
    
    console.log(`[ADMIN] Checking UserPoints synchronization status`);
    
    // Get sample of users to check sync status
    const usersSnapshot = await admin.firestore()
      .collection('users')
      .limit(parseInt(limit))
      .get();
    
    const userPointsService = new UserPointsService();
    const statusResults = [];
    
    for (const userDoc of usersSnapshot.docs) {
      try {
        const userId = userDoc.id;
        const userData = userDoc.data();
        
        // Get UserPoints document
        const userPointsDoc = await admin.firestore()
          .collection('userPoints')
          .doc(userId)
          .get();
        
        if (!userPointsDoc.exists) {
          statusResults.push({
            userId: userId,
            status: 'missing',
            hasUserPoints: false,
            userData: {
              signupBonus: userData.signupBonus || 0,
              draftBonus: userData.draftBonus || 0,
              totalPoints: userData.totalPoints || 0
            }
          });
          continue;
        }
        
        const userPointsData = userPointsDoc.data();
        
        // Recalculate points to check sync
        const recalculatedPoints = await userPointsService.calculateAllPointsSources(userId);
        
        const isInSync = (
          userPointsData.totalPoints === recalculatedPoints.totalPoints &&
          userPointsData.pointsBreakdown.teamPerformance === recalculatedPoints.breakdown.teamPerformance &&
          userPointsData.pointsBreakdown.signupBonus === recalculatedPoints.breakdown.signupBonus &&
          userPointsData.pointsBreakdown.draftBonus === recalculatedPoints.breakdown.draftBonus &&
          userPointsData.pointsBreakdown.referralPoints === recalculatedPoints.breakdown.referralPoints &&
          userPointsData.pointsBreakdown.predictionPoints === recalculatedPoints.breakdown.predictionPoints
        );
        
        statusResults.push({
          userId: userId,
          status: isInSync ? 'synced' : 'out_of_sync',
          hasUserPoints: true,
          userPointsData: {
            totalPoints: userPointsData.totalPoints,
            pointsBreakdown: userPointsData.pointsBreakdown
          },
          recalculatedData: {
            totalPoints: recalculatedPoints.totalPoints,
            pointsBreakdown: recalculatedPoints.breakdown
          },
          lastUpdated: userPointsData.lastUpdated
        });
        
      } catch (error) {
        statusResults.push({
          userId: userDoc.id,
          status: 'error',
          error: error.message
        });
      }
    }
    
    // Calculate summary
    const summary = {
      totalChecked: statusResults.length,
      synced: statusResults.filter(r => r.status === 'synced').length,
      outOfSync: statusResults.filter(r => r.status === 'out_of_sync').length,
      missing: statusResults.filter(r => r.status === 'missing').length,
      errors: statusResults.filter(r => r.status === 'error').length
    };
    
    console.log(`[ADMIN] UserPoints sync status check completed: ${summary.synced} synced, ${summary.outOfSync} out of sync, ${summary.missing} missing, ${summary.errors} errors`);
    
    res.json({
      success: true,
      message: 'UserPoints synchronization status retrieved',
      data: {
        summary: summary,
        details: statusResults,
        checkedAt: new Date().toISOString()
      }
    });
    
  } catch (error) {
    console.error('[ADMIN] Error checking UserPoints sync status:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to check UserPoints sync status',
      message: error.message
    });
  }
});

/**
 * POST /api/admin/user-points/trigger-data-change-listeners - Manually trigger data change listeners for testing
 */
router.post('/trigger-data-change-listeners', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { userId, changeType = 'team_scores_change' } = req.body;
    
    if (!userId) {
      return res.status(400).json({
        success: false,
        error: 'userId is required'
      });
    }
    
    console.log(`[ADMIN] Manually triggering data change listener for user ${userId}, change type: ${changeType}`);
    
    const DataChangeListenerService = require('../services/DataChangeListenerService');
    const dataChangeListener = new DataChangeListenerService();
    
    // Create mock change data based on change type
    let changeData = { userId: userId };
    
    switch (changeType) {
      case 'team_scores_change':
        changeData = {
          userId: userId,
          gameweek: 1,
          season: '2025/26'
        };
        break;
      case 'referrals_change':
        changeData = {
          referrerId: userId,
          referredUserId: 'test_referred_user'
        };
        break;
      case 'predictions_change':
        changeData = {
          userId: userId,
          matchId: 'test_match',
          gameweek: 1
        };
        break;
      case 'users_change':
        changeData = {
          userId: userId,
          changeType: 'bonus_update'
        };
        break;
    }
    
    // Trigger the appropriate handler
    await dataChangeListener.eventHandlers.get(changeType)(changeData);
    
    console.log(`[ADMIN] Data change listener triggered successfully for user ${userId}`);
    
    res.json({
      success: true,
      message: 'Data change listener triggered successfully',
      data: {
        userId: userId,
        changeType: changeType,
        changeData: changeData,
        triggeredAt: new Date().toISOString()
      }
    });
    
  } catch (error) {
    console.error(`[ADMIN] Error triggering data change listener:`, error);
    res.status(500).json({
      success: false,
      error: 'Failed to trigger data change listener',
      message: error.message
    });
  }
});

/**
 * GET /api/admin/user-points/triggers/status - Get DataChangeListenerService status
 */
router.get('/triggers/status', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const DataChangeListenerService = require('../services/DataChangeListenerService');
    const dataChangeListener = new DataChangeListenerService();
    
    // Get recent trigger events from userPointsTriggers collection
    const recentEventsSnapshot = await admin.firestore()
      .collection('userPointsTriggers')
      .orderBy('timestamp', 'desc')
      .limit(10)
      .get();

    const recentEvents = recentEventsSnapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data()
    }));

    const status = {
      serviceName: 'DataChangeListenerService',
      isRunning: dataChangeListener.isRunning,
      activeListeners: Array.from(dataChangeListener.listeners.keys()),
      recentEvents: recentEvents
    };
    
    res.json({
      success: true,
      message: 'DataChangeListenerService status retrieved',
      data: status
    });
    
  } catch (error) {
    console.error('[ADMIN] Error getting DataChangeListenerService status:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get DataChangeListenerService status',
      message: error.message
    });
  }
});

module.exports = router;
