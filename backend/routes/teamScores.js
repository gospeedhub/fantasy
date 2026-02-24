const express = require('express');
const router = express.Router();
const TeamScoreService = require('../services/TeamScoreService');
const { authenticateUser } = require('../middleware/auth');

const teamScoreService = new TeamScoreService();

// GET /api/team-scores/:userId - Get all team scores for a user
router.get('/:userId', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const { season = '2025-26' } = req.query;

    // Check if user is accessing their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    const scores = await teamScoreService.getAllTeamScores(userId, season);

    res.json({
      success: true,
      data: {
        userId,
        season,
        scores,
        totalScores: scores.length
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting team scores:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get team scores'
    });
  }
});

// GET /api/team-scores/:userId/weekly/:gameweek - Get team score for specific gameweek
router.get('/:userId/weekly/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { userId, gameweek } = req.params;
    const { season = '2025-26' } = req.query;

    // Check if user is accessing their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    const score = await teamScoreService.getTeamScore(userId, parseInt(gameweek), season);

    if (!score) {
      return res.status(404).json({
        success: false,
        error: 'Team score not found for this gameweek'
      });
    }

    res.json({
      success: true,
      data: {
        userId,
        gameweek: parseInt(gameweek),
        season,
        score
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting team score:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get team score'
    });
  }
});

// POST /api/team-scores/:userId/calculate - Calculate team score for a gameweek
router.post('/:userId/calculate', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const { gameweek, season = '2025-26' } = req.body;

    // Check if user is accessing their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    if (!gameweek) {
      return res.status(400).json({
        success: false,
        error: 'Gameweek is required'
      });
    }

    const result = await teamScoreService.calculateTeamScore(userId, gameweek, season);

    if (!result.success) {
      return res.status(400).json(result);
    }

    res.json(result);
  } catch (error) {
    console.error('[ERROR] Error calculating team score:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to calculate team score'
    });
  }
});

// GET /api/team-scores/:userId/seasonal-stats - Get seasonal team statistics
router.get('/:userId/seasonal-stats', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const { season = '2025-26' } = req.query;

    // Check if user is accessing their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    const stats = await teamScoreService.calculateSeasonalStats(userId, season);

    res.json({
      success: true,
      data: {
        userId,
        season,
        stats
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting seasonal stats:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get seasonal stats'
    });
  }
});

// POST /api/team-scores/calculate-all - Calculate team scores for all users (admin only)
router.post('/calculate-all', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    if (req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Admin access required'
      });
    }

    const { gameweek, season = '2025-26' } = req.body;

    if (!gameweek) {
      return res.status(400).json({
        success: false,
        error: 'Gameweek is required'
      });
    }

    const result = await teamScoreService.calculateAllTeamScores(gameweek, season);

    res.json(result);
  } catch (error) {
    console.error('[ERROR] Error calculating all team scores:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to calculate all team scores'
    });
  }
});

// GET /api/team-scores/leaderboard/:season - Get team leaderboard for a season
router.get('/leaderboard/:season', authenticateUser, async (req, res) => {
  try {
    const { season } = req.params;

    const leaderboard = await teamScoreService.getTeamLeaderboard(season);

    res.json({
      success: true,
      data: {
        season,
        leaderboard,
        totalTeams: leaderboard.length
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting team leaderboard:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get team leaderboard'
    });
  }
});

// GET /api/team-scores/leaderboard - Get current season team leaderboard
router.get('/leaderboard', authenticateUser, async (req, res) => {
  try {
    const { season = '2025-26' } = req.query;

    const leaderboard = await teamScoreService.getTeamLeaderboard(season);

    res.json({
      success: true,
      data: {
        season,
        leaderboard,
        totalTeams: leaderboard.length
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting team leaderboard:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get team leaderboard'
    });
  }
});

// POST /api/team-scores/trigger-season-winner/:season - Trigger season winner selection (admin only)
router.post('/trigger-season-winner/:season', authenticateUser, async (req, res) => {
  try {
    const { season } = req.params;

    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    console.log(`[INFO] Admin ${req.user?.uid} triggered season winner selection for Season ${season}`);

    const WinnerSelectionService = require('../services/WinnerSelectionService');
    const winnerSelectionService = new WinnerSelectionService();

    const result = await winnerSelectionService.processSeasonWinner(season);

    if (result.success) {
      res.json({
        success: true,
        data: result.data,
        message: `Season winner for ${season} successfully assigned`
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error || 'Failed to assign season winner'
      });
    }
  } catch (error) {
    console.error('Error triggering season winner selection:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to trigger season winner selection'
    });
  }
});

module.exports = router;
