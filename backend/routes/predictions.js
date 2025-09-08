const express = require('express');
const router = express.Router();
const PredictionService = require('../services/PredictionService');
const FixtureProcessingService = require('../services/FixtureProcessingService');

// Get fixtures with prediction status
router.get('/fixtures/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const { gameweek } = req.query;
    const userId = req.user?.uid || req.headers['user-id'];
    
    if (!userId) {
      return res.status(401).json({
        success: false,
        error: 'User ID is required'
      });
    }
    
    const predictionService = new PredictionService();
    const fixtures = await predictionService.getFixturesWithPredictionStatus(userId, leagueId, gameweek);
    
    res.json({
      success: true,
      data: fixtures,
      message: 'Fixtures retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting fixtures:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get live match updates
router.get('/live-matches', async (req, res) => {
  try {
    const predictionService = new PredictionService();
    const liveMatches = await predictionService.getLiveMatchUpdates();
    
    res.json({
      success: true,
      data: liveMatches,
      message: 'Live matches retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting live matches:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get upcoming matches for prediction
router.get('/upcoming-matches', async (req, res) => {
  try {
    const { limit } = req.query;
    
    const predictionService = new PredictionService();
    const upcomingMatches = await predictionService.getUpcomingMatchesForPrediction(
      limit ? parseInt(limit) : 10
    );
    
    res.json({
      success: true,
      data: upcomingMatches,
      message: 'Upcoming matches retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting upcoming matches:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get upcoming fixtures for home screen display
router.get('/upcoming-fixtures', async (req, res) => {
  try {
    const { limit, gameweek } = req.query;
    
    const predictionService = new PredictionService();
    const fixtureService = predictionService.fixtureService;
    
    // Get upcoming fixtures sorted by kickoff time
    const fixtures = await fixtureService.getProcessedFixtures({ 
      upcoming: true,
      gameweek: gameweek ? parseInt(gameweek) : null
    });
    
    // Sort by kickoff time (earliest first)
    fixtures.sort((a, b) => new Date(a.kickoff) - new Date(b.kickoff));
    
    // Apply limit if specified
    const limitedFixtures = limit ? fixtures.slice(0, parseInt(limit)) : fixtures;
    
    // Format for frontend display
    const formattedFixtures = limitedFixtures.map(fixture => ({
      id: fixture.id,
      matchId: fixture.matchId,
      homeTeamId: fixture.homeTeamId,
      homeTeamName: fixture.homeTeamName,
      homeTeamLogo: fixture.homeTeam?.logo || null,
      awayTeamId: fixture.awayTeamId,
      awayTeamName: fixture.awayTeamName,
      awayTeamLogo: fixture.awayTeam?.logo || null,
      kickoff: fixture.kickoff,
      gameweek: fixture.week,
      status: fixture.status,
      canPredict: fixture.canPredict,
      lockTime: fixture.lockTime,
      venue: fixture.venue || 'TBD',
      competition: 'Premier League'
    }));
    
    res.json({
      success: true,
      data: formattedFixtures,
      total: fixtures.length,
      message: 'Upcoming fixtures retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting upcoming fixtures:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get fixtures by gameweek
router.get('/fixtures/gameweek/:gameweek', async (req, res) => {
  try {
    const { gameweek } = req.params;
    
    const predictionService = new PredictionService();
    const fixtures = await predictionService.getFixturesByGameweek(parseInt(gameweek));
    
    res.json({
      success: true,
      data: fixtures,
      message: `Fixtures for gameweek ${gameweek} retrieved successfully`
    });
  } catch (error) {
    console.error('Error getting fixtures by gameweek:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get current gameweek
router.get('/gameweek/current', async (req, res) => {
  try {
    const predictionService = new PredictionService();
    const currentGameweek = predictionService.getCurrentGameweek();
    const nextGameweek = predictionService.getNextGameweek();
    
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
      error: error.message
    });
  }
});

// Create season winner prediction
router.post('/season-winner', async (req, res) => {
  try {
    const { 
      predictedTeamId, 
      predictedTeamName, 
      reason,
      predictedGoals,
      topScorer
    } = req.body;
    const userId = req.user?.uid || req.headers['user-id'];
    
    if (!userId) {
      return res.status(401).json({
        success: false,
        error: 'User ID is required'
      });
    }
    
    const predictionService = new PredictionService();
    const prediction = await predictionService.createSeasonWinnerPrediction({
      predictedTeamId,
      predictedTeamName,
      reason,
      predictedGoals,
      topScorer
    }, userId);
    
    res.json({
      success: true,
      data: prediction,
      message: 'Season winner prediction created successfully'
    });
  } catch (error) {
    console.error('Error creating season winner prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Create weekly match prediction
router.post('/weekly-match', async (req, res) => {
  try {
    const { 
      matchId, 
      homeTeamId, 
      homeTeamName, 
      awayTeamId, 
      awayTeamName,
      predictedResult,
      predictedHomeScore,
      predictedAwayScore,
      reason,
      matchKickoff
    } = req.body;
    const userId = req.user?.uid || req.headers['user-id'];
    
    if (!userId) {
      return res.status(401).json({
        success: false,
        error: 'User ID is required'
      });
    }
    
    const predictionService = new PredictionService();
    const prediction = await predictionService.createWeeklyMatchPrediction({
      matchId,
      homeTeamId,
      homeTeamName,
      awayTeamId,
      awayTeamName,
      predictedResult,
      predictedHomeScore,
      predictedAwayScore,
      reason,
      matchKickoff: new Date(matchKickoff)
    }, userId);
    
    res.json({
      success: true,
      data: prediction,
      message: 'Weekly match prediction created successfully'
    });
  } catch (error) {
    console.error('Error creating weekly match prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Get user's prediction stats
router.get('/stats/:userId', async (req, res) => {
  try {
    const { userId } = req.params;
    
    const predictionService = new PredictionService();
    const stats = await predictionService.getPredictionStats(userId);
    
    // Convert to the format expected by frontend
    const formattedStats = {
      userId: userId,
      leagueId: '', // Empty since we removed leagueId
      totalSeasonPredictions: stats.seasonPrediction,
      correctSeasonPredictions: 0, // Would need to calculate from actual results
      totalWeeklyPredictions: stats.weeklyPredictions,
      correctWeeklyPredictions: 0, // Would need to calculate from actual results
      totalPointsEarned: 0, // Would need to calculate from actual results
      accuracyPercentage: 0.0, // Would need to calculate
      updatedAt: new Date()
    };
    
    res.json({
      success: true,
      data: formattedStats,
      message: 'Prediction stats retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting prediction stats:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get prediction leaderboard
router.get('/leaderboard', async (req, res) => {
  try {
    const predictionService = new PredictionService();
    const leaderboard = await predictionService.getPredictionLeaderboard();
    
    res.json({
      success: true,
      data: leaderboard,
      message: 'Prediction leaderboard retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting prediction leaderboard:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get user's season winner prediction
router.get('/season-winner/:userId', async (req, res) => {
  try {
    const { userId } = req.params;
    
    const predictionService = new PredictionService();
    const prediction = await predictionService.getSeasonWinnerPredictionByUser(userId);
    
    res.json({
      success: true,
      data: prediction,
      message: 'Season winner prediction retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting season winner prediction:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get user's weekly match predictions
router.get('/weekly-matches/:userId', async (req, res) => {
  try {
    const { userId } = req.params;
    const { gameweek } = req.query;
    
    const predictionService = new PredictionService();
    const predictions = await predictionService.getWeeklyMatchPredictionsByUser(userId, gameweek);
    
    res.json({
      success: true,
      data: predictions,
      message: 'Weekly match predictions retrieved successfully'
    });
  } catch (error) {
    console.error('Error getting weekly match predictions:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Update season winner prediction
router.put('/season-winner/:predictionId', async (req, res) => {
  try {
    const { predictionId } = req.params;
    const updates = req.body;
    
    const predictionService = new PredictionService();
    const prediction = await predictionService.updateSeasonWinnerPrediction(predictionId, updates);
    
    res.json({
      success: true,
      data: prediction,
      message: 'Season winner prediction updated successfully'
    });
  } catch (error) {
    console.error('Error updating season winner prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Update weekly match prediction
router.put('/weekly-match/:predictionId', async (req, res) => {
  try {
    const { predictionId } = req.params;
    const updates = req.body;
    
    const predictionService = new PredictionService();
    const prediction = await predictionService.updateWeeklyMatchPrediction(predictionId, updates);
    
    res.json({
      success: true,
      data: prediction,
      message: 'Weekly match prediction updated successfully'
    });
  } catch (error) {
    console.error('Error updating weekly match prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Process match results (admin only)
router.post('/process-match-result', async (req, res) => {
  try {
    const { matchId, actualResult, actualHomeScore, actualAwayScore } = req.body;
    
    const predictionService = new PredictionService();
    await predictionService.processMatchResult(matchId, actualResult, actualHomeScore, actualAwayScore);
    
    res.json({
      success: true,
      message: 'Match result processed successfully'
    });
  } catch (error) {
    console.error('Error processing match result:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Process season end (admin only)
router.post('/process-season-end', async (req, res) => {
  try {
    const { leagueId, actualWinnerTeamId } = req.body;
    
    const predictionService = new PredictionService();
    await predictionService.processSeasonEnd(leagueId, actualWinnerTeamId);
    
    res.json({
      success: true,
      message: 'Season end processed successfully'
    });
  } catch (error) {
    console.error('Error processing season end:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;