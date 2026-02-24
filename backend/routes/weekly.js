const express = require('express');
const router = express.Router();
const WeeklyPointsService = require('../services/WeeklyPointsService');
const GameweekService = require('../services/GameweekService');
const RealTimeScoringService = require('../services/RealTimeScoringService');
const { authenticateUser } = require('../middleware/auth');

// Initialize services
const weeklyPointsService = new WeeklyPointsService();
const gameweekService = new GameweekService();
const realTimeScoringService = new RealTimeScoringService();

// GET /api/weekly/current-gameweek - Get current gameweek
router.get('/current-gameweek', async (req, res) => {
  try {
    const currentGameweek = await gameweekService.getCurrentGameweek();
    const nextGameweek = await gameweekService.getNextGameweek();

    res.json({
      success: true,
      data: {
        current: currentGameweek,
        next: nextGameweek
      },
      message: 'Current gameweek retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting current gameweek:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get current gameweek'
    });
  }
});

// GET /api/weekly/gameweek/:gameweek/status - Get gameweek status
router.get('/gameweek/:gameweek/status', async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.query;

    const status = await gameweekService.getGameweekStatus(parseInt(gameweek), season);

    res.json({
      success: true,
      data: status,
      message: `Gameweek ${gameweek} status retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting gameweek status:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get gameweek status'
    });
  }
});

// GET /api/weekly/gameweek/:gameweek/fixtures - Get gameweek fixtures
router.get('/gameweek/:gameweek/fixtures', async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.query;

    const fixtures = await gameweekService.getGameweekFixtures(parseInt(gameweek), season);

    res.json({
      success: true,
      data: fixtures,
      message: `Gameweek ${gameweek} fixtures retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting gameweek fixtures:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get gameweek fixtures'
    });
  }
});

// GET /api/weekly/performance/:userId/:gameweek - Get user's weekly performance
router.get('/performance/:userId/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { userId, gameweek } = req.params;
    const { season } = req.query;

    // Check if user is requesting their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    const performance = await weeklyPointsService.getUserWeeklyPerformance(
      userId,
      parseInt(gameweek),
      season
    );

    if (!performance) {
      return res.status(404).json({
        success: false,
        error: 'Weekly performance not found'
      });
    }

    res.json({
      success: true,
      data: performance,
      message: `Weekly performance for user ${userId} in Gameweek ${gameweek} retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting user weekly performance:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get user weekly performance'
    });
  }
});

/**
 * @route   GET /api/weekly/team-management/:userId/:gameweek
 * @desc    Get user's team management stats for a specific gameweek
 * @access  Authenticated (Self or Admin)
 */
router.get('/team-management/:userId/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { userId, gameweek } = req.params;
    const { season = '2025/26' } = req.query;

    // Check if user is requesting their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    const TeamStatisticsService = require('../services/TeamStatisticsService');
    const teamStatsService = new TeamStatisticsService();

    // First try to get from history
    const snapshotId = `${userId}_${gameweek}_${season.toString().replace('/', '_')}`;
    const snapshot = await teamStatsService.db.collection('teamManagementStatsHistory').doc(snapshotId).get();

    if (snapshot.exists) {
      console.log(`[SNAPSHOT-HIT] Served historical stats for ${userId} GW${gameweek}`);
      return res.json({
        success: true,
        data: snapshot.data(),
        message: `Historical stats for Gameweek ${gameweek} retrieved successfully`
      });
    }

    // Fallback: If it's the current gameweek, try to get from current stats
    const gameweekService = new GameweekService();
    const currentGW = await gameweekService.getCurrentGameweek();

    if (parseInt(gameweek) === currentGW) {
      const liveStats = await teamStatsService.db.collection('teamManagementStats').doc(userId).get();
      if (liveStats.exists) {
        console.log(`[LIVE-FALLBACK] Served live stats for ${userId} GW${gameweek}`);
        return res.json({
          success: true,
          data: liveStats.data(),
          message: `Current stats for Gameweek ${gameweek} retrieved successfully`
        });
      }
    }

    res.status(404).json({
      success: false,
      error: `No historical data found for Gameweek ${gameweek}`
    });
  } catch (error) {
    console.error('Error getting historical team management stats:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get historical team management stats'
    });
  }
});

// GET /api/weekly/history/:userId - Get user's team performance history
router.get('/history/:userId', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const { season } = req.query;

    console.log(`[DEBUG] Weekly Routes: Getting team history for user: ${userId}`);
    console.log(`[DEBUG] Weekly Routes: Request from user: ${req.user.uid}`);
    console.log(`[DEBUG] Weekly Routes: User role: ${req.user.role}`);

    // Check if user is requesting their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      console.log(`[ERROR] Weekly Routes: Access denied for user ${req.user.uid} requesting data for ${userId}`);
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    console.log(`[SUCCESS] Weekly Routes: Access granted, fetching team history`);
    const teamHistory = await weeklyPointsService.getTeamPerformanceHistory(userId, season);

    if (!teamHistory) {
      console.log(`[ERROR] Weekly Routes: No team history found for user ${userId}`);
      return res.status(404).json({
        success: false,
        error: 'Team performance history not found'
      });
    }

    console.log(`[SUCCESS] Weekly Routes: Team history retrieved successfully for user ${userId}`);
    res.json({
      success: true,
      data: teamHistory,
      message: `Team performance history for user ${userId} retrieved successfully`
    });
  } catch (error) {
    console.error('[ERROR] Weekly Routes: Error getting team performance history:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get team performance history'
    });
  }
});

// GET /api/weekly/standings/:gameweek - Get gameweek standings
router.get('/standings/:gameweek', async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season, limit } = req.query;

    const standings = await weeklyPointsService.getGameweekStandings(
      parseInt(gameweek),
      season
    );

    if (!standings) {
      return res.status(404).json({
        success: false,
        error: 'Gameweek standings not found'
      });
    }

    // Apply limit if specified
    let standingsData = standings.standings;
    if (limit) {
      standingsData = standingsData.slice(0, parseInt(limit));
    }

    res.json({
      success: true,
      data: {
        gameweek: standings.gameweek,
        season: standings.season,
        standings: standingsData,
        totalParticipants: standings.totalParticipants,
        averagePoints: standings.averagePoints
      },
      message: `Gameweek ${gameweek} standings retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting gameweek standings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get gameweek standings'
    });
  }
});

// GET /api/weekly/history/:userId - Get user's team performance history
router.get('/history/:userId', authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const { season } = req.query;

    console.log(`[DEBUG] Weekly API: History request for user ${userId}, season: ${season || 'default'}`);
    console.log(`[DEBUG] Weekly API: Authenticated user: ${req.user?.uid}, role: ${req.user?.role}`);

    // Check if user is requesting their own data or is admin
    if (req.user.uid !== userId && req.user.role !== 'admin') {
      console.log(`[ERROR] Weekly API: Access denied - user ${req.user.uid} requesting data for ${userId}`);
      return res.status(403).json({
        success: false,
        error: 'Access denied'
      });
    }

    console.log(`[SUCCESS] Weekly API: Access granted, calling getTeamPerformanceHistory`);
    const history = await weeklyPointsService.getTeamPerformanceHistory(userId, season);

    if (!history) {
      console.log(`[ERROR] Weekly API: No history found for user ${userId}`);
      return res.status(404).json({
        success: false,
        error: 'Team performance history not found'
      });
    }

    console.log(`[SUCCESS] Weekly API: History found for user ${userId}, returning data`);
    res.json({
      success: true,
      data: history,
      message: `Team performance history for user ${userId} retrieved successfully`
    });
  } catch (error) {
    console.error('[ERROR] Weekly API: Error getting team performance history:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get team performance history'
    });
  }
});

// POST /api/weekly/calculate/:gameweek - Trigger weekly points calculation (admin only)
router.post('/calculate/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;
    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    console.log(`[INFO] Admin ${req.user.uid} triggered weekly calculation for Gameweek ${gameweek}`);

    const result = await gameweekService.triggerWeeklyCalculation(
      parseInt(gameweek),
      season
    );

    res.json({
      success: result.success,
      data: result,
      message: result.success
        ? `Weekly calculation for Gameweek ${gameweek} completed successfully`
        : `Weekly calculation failed: ${result.error}`
    });
  } catch (error) {
    console.error('Error triggering weekly calculation:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to trigger weekly calculation'
    });
  }
});

// GET /api/weekly/schedule - Get season schedule
router.get('/schedule', async (req, res) => {
  try {
    const { season } = req.query;

    const schedule = await gameweekService.getSeasonSchedule(season);

    res.json({
      success: true,
      data: schedule,
      message: 'Season schedule retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting season schedule:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get season schedule'
    });
  }
});

// GET /api/weekly/available-gameweeks - Get available gameweeks
router.get('/available-gameweeks', async (req, res) => {
  try {
    const { season } = req.query;

    const gameweeks = await gameweekService.getAvailableGameweeks(season);

    res.json({
      success: true,
      data: gameweeks,
      message: 'Available gameweeks retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting available gameweeks:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get available gameweeks'
    });
  }
});

// GET /api/weekly/gameweeks-with-standings - Get gameweeks that have standings data
router.get('/gameweeks-with-standings', async (req, res) => {
  try {
    const { season } = req.query;

    const gameweeks = await weeklyPointsService.getGameweeksWithStandings(season);

    res.json({
      success: true,
      data: gameweeks,
      message: `${gameweeks.length} gameweeks have standings data`
    });
  } catch (error) {
    console.error('Error getting gameweeks with standings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get gameweeks with standings'
    });
  }
});

// POST /api/weekly/create-mock-fixtures/:gameweek - Create mock fixtures for testing (admin only)
router.post('/create-mock-fixtures/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;
    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    await gameweekService.createMockFixtures(parseInt(gameweek), season);

    res.json({
      success: true,
      message: `Mock fixtures for Gameweek ${gameweek} created successfully`
    });
  } catch (error) {
    console.error('Error creating mock fixtures:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to create mock fixtures'
    });
  }
});

// POST /api/weekly/trigger-automation/:action - Trigger automation actions (admin only)
router.post('/trigger-automation/:action', authenticateUser, async (req, res) => {
  try {
    const { action } = req.params;
    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    const AutomationService = require('../services/AutomationService');
    const automationService = new AutomationService();

    let result;
    switch (action) {
      case 'daily-calculation':
        await automationService.triggerDailyCalculation();
        result = { message: 'Daily calculation triggered successfully' };
        break;
      case 'weekly-finalization':
        await automationService.triggerWeeklyFinalization();
        result = { message: 'Weekly finalization triggered successfully' };
        break;
      case 'team-performance-updates':
        await automationService.triggerTeamPerformanceUpdates();
        result = { message: 'Team performance updates triggered successfully' };
        break;
      default:
        return res.status(400).json({
          success: false,
          error: 'Invalid automation action'
        });
    }

    res.json({
      success: true,
      data: result,
      message: `Automation action '${action}' completed successfully`
    });
  } catch (error) {
    console.error('Error triggering automation:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to trigger automation'
    });
  }
});

// GET /api/weekly/automation-status - Get automation status (admin only)
router.get('/automation-status', authenticateUser, async (req, res) => {
  try {
    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    const AutomationService = require('../services/AutomationService');
    const automationService = new AutomationService();

    const status = automationService.getStatus();

    res.json({
      success: true,
      data: status,
      message: 'Automation status retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting automation status:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get automation status'
    });
  }
});

// POST /api/weekly/assign-player-points/:gameweek - Assign weekly points to all players (admin only)
router.post('/assign-player-points/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;
    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    console.log(`[INFO] Admin ${req.user.uid} triggered player points assignment for Gameweek ${gameweek}`);

    const result = await weeklyPointsService.assignWeeklyPlayerPoints(
      parseInt(gameweek),
      season
    );

    res.json({
      success: result.success,
      data: result.data,
      message: result.success
        ? `Player points assignment for Gameweek ${gameweek} completed successfully`
        : `Player points assignment failed: ${result.error}`
    });
  } catch (error) {
    console.error('Error assigning player points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to assign player points'
    });
  }
});

// GET /api/weekly/player-points/:playerId/:gameweek - Get player's weekly points
router.get('/player-points/:playerId/:gameweek', async (req, res) => {
  try {
    const { playerId, gameweek } = req.params;
    const { season } = req.query;

    const db = require('firebase-admin').firestore();
    const safeSeason = (season || '2025/26').replace(/\//g, '-'); // Replace / with - for Firestore compatibility
    const doc = await db
      .collection('weekly_player_points')
      .doc(`${playerId}_${gameweek}_${safeSeason}`)
      .get();

    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Player points not found for this gameweek'
      });
    }

    res.json({
      success: true,
      data: doc.data(),
      message: `Player points for Gameweek ${gameweek} retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting player points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get player points'
    });
  }
});

// GET /api/weekly/player-points/gameweek/:gameweek - Get all player points for a gameweek
router.get('/player-points/gameweek/:gameweek', async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season, limit } = req.query;

    const db = require('firebase-admin').firestore();
    const safeSeason = (season || '2025/26').replace(/\//g, '-'); // Replace / with - for Firestore compatibility
    let query = db
      .collection('weekly_player_points')
      .where('gameweek', '==', parseInt(gameweek))
      .where('season', '==', safeSeason)
      .orderBy('pointsTotal', 'desc');

    if (limit) {
      query = query.limit(parseInt(limit));
    }

    const snapshot = await query.get();
    const playerPoints = [];

    snapshot.forEach(doc => {
      playerPoints.push(doc.data());
    });

    res.json({
      success: true,
      data: {
        gameweek: parseInt(gameweek),
        season: season || '2025/26',
        playerPoints,
        totalPlayers: playerPoints.length
      },
      message: `Player points for Gameweek ${gameweek} retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting gameweek player points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get gameweek player points'
    });
  }
});

// POST /api/weekly/trigger-complete-calculation/:gameweek - Trigger complete weekly calculation (admin only)
router.post('/trigger-complete-calculation/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;
    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    console.log(`[INFO] Admin ${req.user.uid} triggered complete weekly calculation for Gameweek ${gameweek}`);

    const AutomationService = require('../services/AutomationService');
    const automationService = new AutomationService();

    const result = await automationService.triggerCompleteWeeklyCalculation(
      parseInt(gameweek),
      season
    );

    res.json({
      success: result.success,
      data: result.data,
      message: result.success
        ? `Complete weekly calculation for Gameweek ${gameweek} completed successfully`
        : `Complete weekly calculation failed: ${result.error}`
    });
  } catch (error) {
    console.error('Error triggering complete weekly calculation:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to trigger complete weekly calculation'
    });
  }
});

// POST /api/weekly/pause-assignment - Pause the current assignment process (admin only)
router.post('/pause-assignment', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    const { reason } = req.body;
    weeklyPointsService.pauseProcess(reason || 'Manual pause');

    res.json({
      success: true,
      message: 'Assignment process paused successfully',
      data: weeklyPointsService.getProcessStatus()
    });
  } catch (error) {
    console.error('Error pausing assignment:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to pause assignment process'
    });
  }
});

// POST /api/weekly/resume-assignment - Resume the paused assignment process (admin only)
router.post('/resume-assignment', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    weeklyPointsService.resumeProcess();

    res.json({
      success: true,
      message: 'Assignment process resumed successfully',
      data: weeklyPointsService.getProcessStatus()
    });
  } catch (error) {
    console.error('Error resuming assignment:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to resume assignment process'
    });
  }
});

// POST /api/weekly/stop-assignment - Stop the current assignment process (admin only)
router.post('/stop-assignment', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    weeklyPointsService.stopProcess();

    res.json({
      success: true,
      message: 'Assignment process stopped successfully',
      data: weeklyPointsService.getProcessStatus()
    });
  } catch (error) {
    console.error('Error stopping assignment:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to stop assignment process'
    });
  }
});

// GET /api/weekly/assignment-status - Get current assignment process status (admin only)
router.get('/assignment-status', authenticateUser, async (req, res) => {
  try {
    // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    const status = weeklyPointsService.getProcessStatus();

    res.json({
      success: true,
      data: status,
      message: 'Assignment status retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting assignment status:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get assignment status'
    });
  }
});

// POST /api/weekly/calculate-real-standings/:gameweek - Calculate real standings based on user teams
router.post('/calculate-real-standings/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;

    console.log(`[SUCCESS] Calculating real standings for Gameweek ${gameweek}`);

    const result = await weeklyPointsService.calculateRealWeeklyStandings(parseInt(gameweek), season || '2025/26');

    if (result.success) {
      res.json({
        success: true,
        data: result.data,
        message: `Real standings calculated for Gameweek ${gameweek}`
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error
      });
    }
  } catch (error) {
    console.error('Error calculating real standings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to calculate real standings'
    });
  }
});

// POST /api/weekly/generate-mock-standings/:gameweek - Generate mock standings for testing
router.post('/generate-mock-standings/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;

    console.log(`[INFO] Generating mock standings for Gameweek ${gameweek}`);

    const result = await weeklyPointsService.generateMockStandings(parseInt(gameweek), season || '2025/26');

    if (result.success) {
      res.json({
        success: true,
        data: result.data,
        message: `Mock standings generated for Gameweek ${gameweek}`
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error
      });
    }
  } catch (error) {
    console.error('Error generating mock standings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to generate mock standings'
    });
  }
});

// GET /api/weekly/seasonal-rankings - Get seasonal rankings
router.get('/seasonal-rankings', authenticateUser, async (req, res) => {
  try {
    const { season } = req.query;
    const targetSeason = season || '2025/26';

    console.log(`[SUCCESS] Fetching seasonal rankings for ${targetSeason}`);

    // Try to get existing seasonal rankings
    const safeSeason = targetSeason.replace(/\//g, '-');
    const rankingsDoc = await realTimeScoringService.db
      .collection('seasonalRankings')
      .doc(safeSeason)
      .get();

    if (rankingsDoc.exists) {
      const rankingsData = rankingsDoc.data();
      console.log(`[SUCCESS] Found existing seasonal rankings: ${rankingsData.totalParticipants} participants`);

      res.json({
        success: true,
        data: rankingsData,
        message: `Seasonal rankings for ${targetSeason} retrieved successfully`
      });
    } else {
      console.log(`[WARNING] No seasonal rankings found for ${targetSeason}, calculating now...`);

      // Calculate seasonal rankings
      const result = await realTimeScoringService.calculateSeasonalRankings(targetSeason);

      if (result.success) {
        res.json({
          success: true,
          data: result.data,
          message: `Seasonal rankings for ${targetSeason} calculated successfully`
        });
      } else {
        res.status(500).json({
          success: false,
          error: result.error || 'Failed to calculate seasonal rankings'
        });
      }
    }
  } catch (error) {
    console.error('Error getting seasonal rankings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get seasonal rankings'
    });
  }
});

// POST /api/weekly/calculate-seasonal-rankings - Calculate seasonal rankings
router.post('/calculate-seasonal-rankings', authenticateUser, async (req, res) => {
  try {
    const { season } = req.body;
    const targetSeason = season || '2025/26';

    console.log(`[SUCCESS] Calculating seasonal rankings for ${targetSeason}`);

    const result = await realTimeScoringService.calculateSeasonalRankings(targetSeason);

    if (result.success) {
      res.json({
        success: true,
        data: result.data,
        message: `Seasonal rankings for ${targetSeason} calculated successfully`
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error || 'Failed to calculate seasonal rankings'
      });
    }
  } catch (error) {
    console.error('Error calculating seasonal rankings:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to calculate seasonal rankings'
    });
  }
});

// POST /api/weekly/process-all-players/:gameweek - Process all players for a gameweek (5-step process)
router.post('/process-all-players/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;

    console.log(`[TARGET] Processing all players for Gameweek ${gameweek}`);

    const result = await realTimeScoringService.processAllPlayersForGameweek(
      parseInt(gameweek),
      season || '2025/26'
    );

    if (result.success) {
      res.json({
        success: true,
        data: result.data,
        message: `All players processed for Gameweek ${gameweek}`
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error || 'Failed to process all players'
      });
    }
  } catch (error) {
    console.error('Error processing all players:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to process all players'
    });
  }
});

// POST /api/weekly/trigger-weekly-winner/:gameweek - Trigger weekly winner selection (admin only)
router.post('/trigger-weekly-winner/:gameweek', authenticateUser, async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season } = req.body;

    // TEMPORARILY COMMENTED OUT FOR DEVELOPMENT
    // // Check if user is admin
    // if (req.user.role !== 'admin') {
    //   return res.status(403).json({
    //     success: false,
    //     error: 'Admin access required'
    //   });
    // }

    console.log(`[INFO] Admin ${req.user?.uid} triggered weekly winner selection for Gameweek ${gameweek}`);

    const WinnerSelectionService = require('../services/WinnerSelectionService');
    const winnerSelectionService = new WinnerSelectionService();

    const result = await winnerSelectionService.processWeeklyWinner(
      parseInt(gameweek),
      season || '2025/26'
    );

    if (result.success) {
      res.json({
        success: true,
        data: result.data,
        message: `Weekly winner for Gameweek ${gameweek} successfully assigned`
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error || 'Failed to assign weekly winner'
      });
    }
  } catch (error) {
    console.error('Error triggering weekly winner selection:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to trigger weekly winner selection'
    });
  }
});

module.exports = router;
