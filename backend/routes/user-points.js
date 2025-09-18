const express = require('express');
const router = express.Router();
const UserPointsService = require('../services/UserPointsService');
const { authenticateUser } = require('../middleware/auth');

const userPointsService = new UserPointsService();

// GET /api/user-points/summary/:userId - Get user's points summary
router.get('/summary/:userId', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    
    // Ensure user can only access their own data
    if (req.user.uid !== userId) {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    console.log(`[STATUS] Getting points summary for user ${userId}`);
    const summary = await userPointsService.getUserPointsSummary(userId);
    
    res.json({
      success: true,
      data: summary
    });
  } catch (error) {
    console.error('Error getting user points summary:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get points summary'
    });
  }
});

// GET /api/user-points/transactions/:userId - Get user's transaction history
router.get('/transactions/:userId', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const { limit = 50, source } = req.query;
    
    // Ensure user can only access their own data
    if (req.user.uid !== userId) {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    console.log(`[STATUS] Getting transaction history for user ${userId}`);
    const transactions = await userPointsService.getUserTransactionHistory(
      userId, 
      parseInt(limit), 
      source
    );
    
    res.json({
      success: true,
      data: transactions
    });
  } catch (error) {
    console.error('Error getting user transaction history:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get transaction history'
    });
  }
});

// POST /api/user-points/update-team-points - Update user's team points (admin only)
router.post('/update-team-points', authenticateUser, async (req, res) => {
  try {
    const { userId, teamPoints, season = '2025/26', gameweek = 0, metadata = {} } = req.body;
    
    // Check if user is admin (you might want to implement proper admin check)
    if (!req.user.isAdmin) {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    if (!userId || teamPoints === undefined) {
      return res.status(400).json({
        success: false,
        error: 'userId and teamPoints are required'
      });
    }

    console.log(`[TARGET] Updating team points for user ${userId}: +${teamPoints} points`);
    const result = await userPointsService.updateUserTeamPoints(
      userId, 
      teamPoints, 
      season, 
      gameweek, 
      metadata
    );
    
    res.json({
      success: true,
      data: result.data
    });
  } catch (error) {
    console.error('Error updating user team points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to update team points'
    });
  }
});

// POST /api/user-points/remove-team-points - Remove user's team points (admin only)
router.post('/remove-team-points', authenticateUser, async (req, res) => {
  try {
    const { userId, pointsToRemove, reason = 'Team deleted' } = req.body;
    
    // Check if user is admin
    if (!req.user.isAdmin) {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    if (!userId || pointsToRemove === undefined) {
      return res.status(400).json({
        success: false,
        error: 'userId and pointsToRemove are required'
      });
    }

    console.log(`[DELETE] Removing team points for user ${userId}: -${pointsToRemove} points`);
    const result = await userPointsService.removeUserTeamPoints(userId, pointsToRemove, reason);
    
    res.json({
      success: true,
      data: result.data
    });
  } catch (error) {
    console.error('Error removing user team points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to remove team points'
    });
  }
});

// POST /api/user-points/update-all-team-points - Update team points for all users (admin only)
router.post('/update-all-team-points', authenticateUser, async (req, res) => {
  try {
    const { gameweek, season = '2025/26' } = req.body;
    
    // Check if user is admin
    if (!req.user.isAdmin) {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    if (!gameweek) {
      return res.status(400).json({
        success: false,
        error: 'gameweek is required'
      });
    }

    console.log(`[REFRESHING] Updating team points for all users - Gameweek ${gameweek}`);
    const result = await userPointsService.updateAllUsersTeamPoints(gameweek, season);
    
    res.json({
      success: true,
      data: result
    });
  } catch (error) {
    console.error('Error updating all users team points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to update all users team points'
    });
  }
});

// GET /api/user-points/team-points/:userId/:gameweek - Get team points for specific gameweek
router.get('/team-points/:userId/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { userId, gameweek } = req.params;
    const { season = '2025/26' } = req.query;
    
    // Ensure user can only access their own data
    if (req.user.uid !== userId) {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    console.log(`[CALCULATE] Calculating team points for user ${userId}, Gameweek ${gameweek}`);
    const teamPoints = await userPointsService.calculateTeamPointsForGameweek(
      userId, 
      parseInt(gameweek), 
      season
    );
    
    res.json({
      success: true,
      data: {
        userId,
        gameweek: parseInt(gameweek),
        season,
        teamPoints
      }
    });
  } catch (error) {
    console.error('Error calculating team points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to calculate team points'
    });
  }
});

module.exports = router;

