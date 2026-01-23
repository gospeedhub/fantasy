const express = require('express');
const router = express.Router();
const admin = require('firebase-admin');

// Import services
const UserPointsService = require('../services/UserPointsService');
const RealTimeScoringService = require('../services/RealTimeScoringService');

// Middleware for authentication
const { authenticateUser } = require('../middleware/auth');

/**
 * GET /api/user-points/user/:userId - Get user's unified points summary
 */
router.get('/user/:userId', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const requestingUserId = req.user.uid;

    // Users can only access their own points unless they're admin
    if (userId !== requestingUserId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied. You can only view your own points.'
      });
    }

    const userPointsService = new UserPointsService();
    const userPoints = await userPointsService.getUserPoints(userId);

    res.json({
      success: true,
      data: userPoints,
      message: 'User points retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting user points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get user points'
    });
  }
});

/**
 * GET /api/user-points/rankings - Get all users rankings from unified system
 */
router.get('/rankings', authenticateUser, async (req, res) => {
  try {
    const { season, limit = 100 } = req.query;
    const targetSeason = season || '2025/26';

    const userPointsService = new UserPointsService();
    const rankings = await userPointsService.getAllUsersRankings(targetSeason, parseInt(limit));

    res.json({
      success: true,
      data: {
        season: targetSeason,
        rankings,
        totalUsers: rankings.length
      },
      message: 'Rankings retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting rankings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get rankings'
    });
  }
});

/**
 * GET /api/user-points/gameweek-rankings/:gameweek - Get gameweek-specific rankings
 */
router.get('/gameweek-rankings/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season, limit = 100 } = req.query;
    const targetSeason = season || '2025/26';
    const gameweekNumber = parseInt(gameweek);

    if (isNaN(gameweekNumber) || gameweekNumber < 1) {
      return res.status(400).json({
        success: false,
        error: 'Invalid gameweek number'
      });
    }

    const userPointsService = new UserPointsService();
    const rankings = await userPointsService.getGameweekRankings(gameweekNumber, targetSeason, parseInt(limit));

    res.json({
      success: true,
      data: {
        gameweek: gameweekNumber,
        season: targetSeason,
        rankings,
        totalUsers: rankings.length
      },
      message: `Gameweek ${gameweekNumber} rankings retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting gameweek rankings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get gameweek rankings'
    });
  }
});

/**
 * GET /api/user-points/user/:userId/gameweek/:gameweek - Get user's gameweek-specific points
 */
router.get('/user/:userId/gameweek/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { userId, gameweek } = req.params;
    const { season } = req.query;
    const targetSeason = season || '2025/26';
    const gameweekNumber = parseInt(gameweek);
    const requestingUserId = req.user.uid;

    // Users can only access their own points unless they're admin
    if (userId !== requestingUserId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied. You can only view your own points.'
      });
    }

    if (isNaN(gameweekNumber) || gameweekNumber < 1) {
      return res.status(400).json({
        success: false,
        error: 'Invalid gameweek number'
      });
    }

    const userPointsService = new UserPointsService();
    const gameweekPoints = await userPointsService.getUserGameweekPoints(userId, gameweekNumber, targetSeason);

    res.json({
      success: true,
      data: {
        userId,
        gameweek: gameweekNumber,
        season: targetSeason,
        ...gameweekPoints
      },
      message: `User's Gameweek ${gameweekNumber} points retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting user gameweek points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get user gameweek points'
    });
  }
});

/**
 * POST /api/user-points/calculate-gameweek-rankings - Calculate and store gameweek rankings (admin only)
 */
router.post('/calculate-gameweek-rankings', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    if (req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    const { gameweek, season = '2025/26' } = req.body;

    if (!gameweek || isNaN(gameweek) || gameweek < 1) {
      return res.status(400).json({
        success: false,
        error: 'Valid gameweek number is required'
      });
    }

    const userPointsService = new UserPointsService();
    
    // Calculate gameweek rankings
    const rankings = await userPointsService.getGameweekRankings(gameweek, season);
    
    // Store gameweek rankings
    await userPointsService.storeGameweekRankings(gameweek, season, rankings);

    res.json({
      success: true,
      data: {
        gameweek,
        season,
        rankings,
        totalUsers: rankings.length
      },
      message: `Gameweek ${gameweek} rankings calculated and stored successfully`
    });
  } catch (error) {
    console.error('Error calculating gameweek rankings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to calculate gameweek rankings'
    });
  }
});

/**
 * POST /api/user-points/recalculate/:userId - Force recalculation of user's points
 */
router.post('/recalculate/:userId', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const requestingUserId = req.user.uid;

    // Users can only recalculate their own points unless they're admin
    if (userId !== requestingUserId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied. You can only recalculate your own points.'
      });
    }

    const { season = '2025/26' } = req.body;
    const userPointsService = new UserPointsService();
    
    const result = await userPointsService.recalculateUserPoints(userId, season);

    res.json({
      success: true,
      data: result,
      message: 'User points recalculated successfully'
    });
  } catch (error) {
    console.error('Error recalculating user points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to recalculate user points'
    });
  }
});

/**
 * POST /api/user-points/batch-recalculate - Batch recalculate points for multiple users (admin only)
 */
router.post('/batch-recalculate', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    if (req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    const { userIds, season = '2025/26' } = req.body;

    if (!userIds || !Array.isArray(userIds) || userIds.length === 0) {
      return res.status(400).json({
        success: false,
        error: 'userIds array is required'
      });
    }

    const userPointsService = new UserPointsService();
    const result = await userPointsService.batchRecalculateUserPoints(userIds, season);

    res.json({
      success: true,
      data: result,
      message: `Batch recalculation completed for ${userIds.length} users`
    });
  } catch (error) {
    console.error('Error batch recalculating user points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to batch recalculate user points'
    });
  }
});

/**
 * GET /api/user-points/validate-consistency - Validate points consistency (admin only)
 */
router.get('/validate-consistency', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    if (req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    const { season = '2025/26' } = req.query;
    const db = admin.firestore();

    // Get users from both collections
    const usersSnapshot = await db.collection('users').get();
    const userPointsSnapshot = await db.collection('userPoints').get();

    const inconsistencies = [];
    let totalUsersInUsers = 0;
    let totalUsersInUserPoints = 0;
    let totalPointsInUsers = 0;
    let totalPointsInUserPoints = 0;

    // Check each user in the users collection
    for (const userDoc of usersSnapshot.docs) {
      const userId = userDoc.id;
      const userData = userDoc.data();
      totalUsersInUsers++;
      totalPointsInUsers += userData.totalPoints || 0;

      // Check if user exists in userPoints collection
      const userPointsDoc = await db.collection('userPoints').doc(userId).get();
      
      if (!userPointsDoc.exists) {
        inconsistencies.push({
          type: 'missing_in_userpoints',
          userId,
          issue: 'User exists in users collection but not in userPoints collection'
        });
      } else {
        const userPointsData = userPointsDoc.data();
        totalUsersInUserPoints++;
        totalPointsInUserPoints += userPointsData.totalPoints || 0;

        // Check points consistency
        const usersTotalPoints = userData.totalPoints || 0;
        const unifiedTotalPoints = userPointsData.totalPoints || 0;

        if (Math.abs(usersTotalPoints - unifiedTotalPoints) > 0.01) {
          inconsistencies.push({
            type: 'points_mismatch',
            userId,
            issue: `Points mismatch: users collection has ${usersTotalPoints}, userPoints collection has ${unifiedTotalPoints}`,
            usersTotalPoints,
            unifiedTotalPoints,
            difference: Math.abs(usersTotalPoints - unifiedTotalPoints)
          });
        }

        // Validate points breakdown
        const breakdown = userPointsData.pointsBreakdown || {};
        const calculatedTotal = Object.values(breakdown).reduce((sum, points) => sum + (points || 0), 0);
        
        if (Math.abs(calculatedTotal - unifiedTotalPoints) > 0.01) {
          inconsistencies.push({
            type: 'breakdown_mismatch',
            userId,
            issue: `Points breakdown doesn't match total: breakdown sum is ${calculatedTotal}, total is ${unifiedTotalPoints}`,
            breakdownSum: calculatedTotal,
            total: unifiedTotalPoints,
            breakdown
          });
        }
      }
    }

    // Check for users in userPoints collection but not in users collection
    for (const userPointsDoc of userPointsSnapshot.docs) {
      const userId = userPointsDoc.id;
      const userDoc = await db.collection('users').doc(userId).get();
      
      if (!userDoc.exists) {
        inconsistencies.push({
          type: 'missing_in_users',
          userId,
          issue: 'User exists in userPoints collection but not in users collection'
        });
      }
    }

    const validationResult = {
      timestamp: new Date().toISOString(),
      season,
      summary: {
        totalUsersInUsers,
        totalUsersInUserPoints,
        totalPointsInUsers,
        totalPointsInUserPoints,
        totalInconsistencies: inconsistencies.length,
        isConsistent: inconsistencies.length === 0
      },
      inconsistencies,
      recommendations: []
    };

    // Add recommendations based on findings
    if (inconsistencies.length > 0) {
      validationResult.recommendations.push('Run migration script to fix inconsistencies');
      validationResult.recommendations.push('Check for data corruption or concurrent updates');
    }

    if (totalUsersInUsers !== totalUsersInUserPoints) {
      validationResult.recommendations.push('User count mismatch detected - check migration completeness');
    }

    if (Math.abs(totalPointsInUsers - totalPointsInUserPoints) > 0.01) {
      validationResult.recommendations.push('Total points mismatch detected - investigate points calculation logic');
    }

    res.json({
      success: true,
      data: validationResult,
      message: `Validation completed: ${inconsistencies.length} inconsistencies found`
    });
  } catch (error) {
    console.error('Error validating consistency:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to validate consistency'
    });
  }
});

/**
 * POST /api/user-points/fix-inconsistencies - Fix detected inconsistencies (admin only)
 */
router.post('/fix-inconsistencies', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    if (req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    const { userIds, dryRun = false } = req.body;
    const db = admin.firestore();
    const userPointsService = new UserPointsService();

    let fixedCount = 0;
    let errorCount = 0;
    const results = [];

    // If no specific userIds provided, get all users
    let usersToFix = userIds;
    if (!usersToFix || usersToFix.length === 0) {
      const usersSnapshot = await db.collection('users').get();
      usersToFix = usersSnapshot.docs.map(doc => doc.id);
    }

    for (const userId of usersToFix) {
      try {
        // Check if user exists in both collections
        const userDoc = await db.collection('users').doc(userId).get();
        const userPointsDoc = await db.collection('userPoints').doc(userId).get();

        if (!userDoc.exists) {
          results.push({
            userId,
            status: 'skipped',
            reason: 'User not found in users collection'
          });
          continue;
        }

        if (!userPointsDoc.exists) {
          if (!dryRun) {
            // Initialize user in unified points system
            await userPointsService.initializeUserPoints(userId);
          }
          
          results.push({
            userId,
            status: 'fixed',
            action: 'initialized_userpoints_document',
            dryRun
          });
          fixedCount++;
          continue;
        }

        // Recalculate points for existing user
        if (!dryRun) {
          await userPointsService.recalculateUserPoints(userId, '2025/26');
        }

        results.push({
          userId,
          status: 'fixed',
          action: 'recalculated_points',
          dryRun
        });
        fixedCount++;

      } catch (error) {
        console.error(`Error fixing user ${userId}:`, error);
        results.push({
          userId,
          status: 'error',
          error: error.message
        });
        errorCount++;
      }
    }

    res.json({
      success: true,
      data: {
        totalProcessed: usersToFix.length,
        fixedCount,
        errorCount,
        dryRun,
        results
      },
      message: `${dryRun ? 'Dry run completed' : 'Inconsistencies fixed'}: ${fixedCount} users processed, ${errorCount} errors`
    });
  } catch (error) {
    console.error('Error fixing inconsistencies:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fix inconsistencies'
    });
  }
});

/**
 * GET /api/user-points/stats - Get unified points system statistics (admin only)
 */
router.get('/stats', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    if (req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    const db = admin.firestore();
    
    // Get collection statistics
    const usersSnapshot = await db.collection('users').get();
    const userPointsSnapshot = await db.collection('userPoints').get();
    const transactionsSnapshot = await db.collection('userPointsTransactions').get();

    // Calculate points breakdown statistics
    let totalPointsBySource = {
      teamPerformance: 0,
      signupBonus: 0,
      draftBonus: 0,
      referralPoints: 0,
      predictionPoints: 0
    };

    let userPointsData = [];
    for (const doc of userPointsSnapshot.docs) {
      const data = doc.data();
      userPointsData.push(data);
      
      const breakdown = data.pointsBreakdown || {};
      totalPointsBySource.teamPerformance += breakdown.teamPerformance || 0;
      totalPointsBySource.signupBonus += breakdown.signupBonus || 0;
      totalPointsBySource.draftBonus += breakdown.draftBonus || 0;
      totalPointsBySource.referralPoints += breakdown.referralPoints || 0;
      totalPointsBySource.predictionPoints += breakdown.predictionPoints || 0;
    }

    // Calculate statistics
    const totalPoints = userPointsData.reduce((sum, user) => sum + (user.totalPoints || 0), 0);
    const averagePoints = userPointsData.length > 0 ? totalPoints / userPointsData.length : 0;
    
    const pointsDistribution = userPointsData.map(user => user.totalPoints || 0).sort((a, b) => b - a);
    const medianPoints = pointsDistribution.length > 0 ? 
      pointsDistribution[Math.floor(pointsDistribution.length / 2)] : 0;

    const stats = {
      timestamp: new Date().toISOString(),
      collections: {
        users: usersSnapshot.size,
        userPoints: userPointsSnapshot.size,
        transactions: transactionsSnapshot.size
      },
      points: {
        totalPoints,
        averagePoints: Math.round(averagePoints * 100) / 100,
        medianPoints,
        totalPointsBySource,
        pointsDistribution: {
          min: pointsDistribution.length > 0 ? Math.min(...pointsDistribution) : 0,
          max: pointsDistribution.length > 0 ? Math.max(...pointsDistribution) : 0,
          range: pointsDistribution.length > 0 ? Math.max(...pointsDistribution) - Math.min(...pointsDistribution) : 0
        }
      },
      users: {
        total: userPointsData.length,
        withZeroPoints: userPointsData.filter(user => (user.totalPoints || 0) === 0).length,
        withTeamPerformance: userPointsData.filter(user => (user.pointsBreakdown?.teamPerformance || 0) > 0).length,
        withSignupBonus: userPointsData.filter(user => (user.pointsBreakdown?.signupBonus || 0) > 0).length,
        withDraftBonus: userPointsData.filter(user => (user.pointsBreakdown?.draftBonus || 0) > 0).length,
        withReferralPoints: userPointsData.filter(user => (user.pointsBreakdown?.referralPoints || 0) > 0).length,
        withPredictionPoints: userPointsData.filter(user => (user.pointsBreakdown?.predictionPoints || 0) > 0).length
      }
    };

    res.json({
      success: true,
      data: stats,
      message: 'Unified points system statistics retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting unified points stats:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get unified points statistics'
    });
  }
});

/**
 * POST /api/user-points/trigger-weekly-automation
 * Admin endpoint to trigger complete weekly automation (including gameweek rankings)
 */
router.post('/trigger-weekly-automation', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    if (req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    const { gameweek, season = '2025/26' } = req.body;
    
    if (!gameweek || gameweek < 1 || gameweek > 38) {
      return res.status(400).json({
        success: false,
        error: 'Valid gameweek number (1-38) is required'
      });
    }

    console.log(`[API] Manual weekly automation requested for Gameweek ${gameweek}`);
    
    const AutomationService = require('../services/AutomationService');
    const automationService = new AutomationService();
    
    const result = await automationService.triggerCompleteWeeklyCalculation(gameweek, season);

    res.json({
      success: result.success,
      message: result.success ? 
        `Weekly automation completed for Gameweek ${gameweek}` : 
        `Weekly automation failed for Gameweek ${gameweek}`,
      data: result.data || null,
      error: result.error || null
    });
  } catch (error) {
    console.error('[ERROR] Error triggering weekly automation:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;
