const express = require('express');
const router = express.Router();
const PredictionService = require('../services/PredictionService');
const { serializeFirestoreData } = require('../utils/serialization');

const predictionService = new PredictionService();

// Season Winner Prediction Routes

// Create season winner prediction
router.post('/season-winner', async (req, res) => {
  try {
    console.log('🔮 Create season winner prediction request received:', {
      body: req.body,
      user: req.user
    });
    
    const { leagueId, predictedTeamId, predictedTeamName, reason } = req.body;
    const userId = req.user.uid;
    
    // Validate required fields
    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: 'League ID is required'
      });
    }

    if (!predictedTeamId || !predictedTeamName) {
      return res.status(400).json({
        success: false,
        error: 'Predicted team ID and name are required'
      });
    }

    if (!reason || reason.trim().length === 0) {
      return res.status(400).json({
        success: false,
        error: 'Reason is required'
      });
    }

    if (reason.length > 500) {
      return res.status(400).json({
        success: false,
        error: 'Reason must be 500 characters or less'
      });
    }
    
    const predictionData = {
      leagueId,
      predictedTeamId,
      predictedTeamName,
      reason: reason.trim()
    };
    
    const prediction = await predictionService.createSeasonWinnerPrediction(predictionData, userId);
    
    console.log('✅ Season winner prediction created successfully');
    
    const serializedPrediction = serializeFirestoreData(prediction);
    
    res.json({
      success: true,
      data: serializedPrediction,
      message: 'Season winner prediction created successfully'
    });
  } catch (error) {
    console.error('❌ Error creating season winner prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to create season winner prediction'
    });
  }
});

// Get user's season winner prediction for a league
router.get('/season-winner/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const userId = req.user.uid;
    
    const prediction = await predictionService.getSeasonWinnerPredictionByUser(userId, leagueId);
    
    if (!prediction) {
      return res.json({
        success: true,
        data: null,
        message: 'No season winner prediction found'
      });
    }
    
    const serializedPrediction = serializeFirestoreData(prediction);
    
    res.json({
      success: true,
      data: serializedPrediction,
      message: 'Season winner prediction retrieved successfully'
    });
  } catch (error) {
    console.error('❌ Error getting season winner prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get season winner prediction'
    });
  }
});

// Get all season winner predictions for a league
router.get('/season-winner/league/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    
    const predictions = await predictionService.getSeasonWinnerPredictionsByLeague(leagueId);
    
    const serializedPredictions = predictions.map(prediction => serializeFirestoreData(prediction));
    
    res.json({
      success: true,
      data: serializedPredictions,
      message: 'Season winner predictions retrieved successfully'
    });
  } catch (error) {
    console.error('❌ Error getting season winner predictions:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get season winner predictions'
    });
  }
});

// Weekly Match Prediction Routes

// Create weekly match prediction
router.post('/weekly-match', async (req, res) => {
  try {
    console.log('🔮 Create weekly match prediction request received:', {
      body: req.body,
      user: req.user
    });
    
    const {
      leagueId,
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
    
    const userId = req.user.uid;
    
    // Validate required fields
    if (!leagueId || !matchId) {
      return res.status(400).json({
        success: false,
        error: 'League ID and Match ID are required'
      });
    }

    if (!homeTeamId || !homeTeamName || !awayTeamId || !awayTeamName) {
      return res.status(400).json({
        success: false,
        error: 'Home and away team information is required'
      });
    }

    if (!predictedResult || !['HOME_WIN', 'AWAY_WIN', 'DRAW'].includes(predictedResult)) {
      return res.status(400).json({
        success: false,
        error: 'Valid predicted result is required (HOME_WIN, AWAY_WIN, or DRAW)'
      });
    }

    if (!reason || reason.trim().length === 0) {
      return res.status(400).json({
        success: false,
        error: 'Reason is required'
      });
    }

    if (reason.length > 500) {
      return res.status(400).json({
        success: false,
        error: 'Reason must be 500 characters or less'
      });
    }

    if (!matchKickoff) {
      return res.status(400).json({
        success: false,
        error: 'Match kickoff time is required'
      });
    }
    
    const predictionData = {
      leagueId,
      matchId,
      homeTeamId,
      homeTeamName,
      awayTeamId,
      awayTeamName,
      predictedResult,
      predictedHomeScore: predictedHomeScore || null,
      predictedAwayScore: predictedAwayScore || null,
      reason: reason.trim(),
      matchKickoff: new Date(matchKickoff)
    };
    
    const prediction = await predictionService.createWeeklyMatchPrediction(predictionData, userId);
    
    console.log('✅ Weekly match prediction created successfully');
    
    const serializedPrediction = serializeFirestoreData(prediction);
    
    res.json({
      success: true,
      data: serializedPrediction,
      message: 'Weekly match prediction created successfully'
    });
  } catch (error) {
    console.error('❌ Error creating weekly match prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to create weekly match prediction'
    });
  }
});

// Get user's weekly match prediction for a specific match
router.get('/weekly-match/:matchId', async (req, res) => {
  try {
    const { matchId } = req.params;
    const userId = req.user.uid;
    
    const prediction = await predictionService.getWeeklyMatchPredictionByUser(userId, matchId);
    
    if (!prediction) {
      return res.json({
        success: true,
        data: null,
        message: 'No weekly match prediction found'
      });
    }
    
    const serializedPrediction = serializeFirestoreData(prediction);
    
    res.json({
      success: true,
      data: serializedPrediction,
      message: 'Weekly match prediction retrieved successfully'
    });
  } catch (error) {
    console.error('❌ Error getting weekly match prediction:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get weekly match prediction'
    });
  }
});

// Get all weekly match predictions for a league
router.get('/weekly-match/league/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const { gameweek } = req.query;
    
    const predictions = await predictionService.getWeeklyMatchPredictionsByLeague(
      leagueId,
      gameweek ? parseInt(gameweek) : null
    );
    
    const serializedPredictions = predictions.map(prediction => serializeFirestoreData(prediction));
    
    res.json({
      success: true,
      data: serializedPredictions,
      message: 'Weekly match predictions retrieved successfully'
    });
  } catch (error) {
    console.error('❌ Error getting weekly match predictions:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get weekly match predictions'
    });
  }
});

// Get upcoming matches for prediction
router.get('/upcoming-matches/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const { limit = 10 } = req.query;
    
    const matches = await predictionService.getUpcomingMatchesForPrediction(
      leagueId,
      parseInt(limit)
    );
    
    const serializedMatches = matches.map(match => ({
      ...match,
      kickoff: match.kickoff.toDate ? match.kickoff.toDate() : match.kickoff
    }));
    
    res.json({
      success: true,
      data: serializedMatches,
      message: 'Upcoming matches retrieved successfully'
    });
  } catch (error) {
    console.error('❌ Error getting upcoming matches:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get upcoming matches'
    });
  }
});

// Prediction Stats Routes

// Get user's prediction stats for a league
router.get('/stats/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const userId = req.user.uid;
    
    const stats = await predictionService.getPredictionStats(userId, leagueId);
    
    const serializedStats = serializeFirestoreData(stats);
    
    res.json({
      success: true,
      data: serializedStats,
      message: 'Prediction stats retrieved successfully'
    });
  } catch (error) {
    console.error('❌ Error getting prediction stats:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get prediction stats'
    });
  }
});

// Get league prediction leaderboard
router.get('/leaderboard/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    
    const leaderboard = await predictionService.getLeaguePredictionLeaderboard(leagueId);
    
    const serializedLeaderboard = leaderboard.map(stats => serializeFirestoreData(stats));
    
    res.json({
      success: true,
      data: serializedLeaderboard,
      message: 'Prediction leaderboard retrieved successfully'
    });
  } catch (error) {
    console.error('❌ Error getting prediction leaderboard:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get prediction leaderboard'
    });
  }
});

// Admin Routes (for processing results)

// Process match result (admin only)
router.post('/admin/process-match-result', async (req, res) => {
  try {
    const { matchId, actualResult, actualHomeScore, actualAwayScore } = req.body;
    
    // Validate required fields
    if (!matchId || !actualResult) {
      return res.status(400).json({
        success: false,
        error: 'Match ID and actual result are required'
      });
    }

    if (!['HOME_WIN', 'AWAY_WIN', 'DRAW'].includes(actualResult)) {
      return res.status(400).json({
        success: false,
        error: 'Valid actual result is required (HOME_WIN, AWAY_WIN, or DRAW)'
      });
    }
    
    await predictionService.processMatchResult(matchId, actualResult, actualHomeScore, actualAwayScore);
    
    res.json({
      success: true,
      message: 'Match result processed successfully'
    });
  } catch (error) {
    console.error('❌ Error processing match result:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to process match result'
    });
  }
});

// Process season end (admin only)
router.post('/admin/process-season-end', async (req, res) => {
  try {
    const { leagueId, actualWinnerTeamId } = req.body;
    
    // Validate required fields
    if (!leagueId || !actualWinnerTeamId) {
      return res.status(400).json({
        success: false,
        error: 'League ID and actual winner team ID are required'
      });
    }
    
    await predictionService.processSeasonEnd(leagueId, actualWinnerTeamId);
    
    res.json({
      success: true,
      message: 'Season end processed successfully'
    });
  } catch (error) {
    console.error('❌ Error processing season end:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to process season end'
    });
  }
});

module.exports = router;
