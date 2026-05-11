const express = require("express");
const router = express.Router();
const PredictionService = require("../services/PredictionService");
const FixtureProcessingService = require("../services/FixtureProcessingService");

// In-memory cache for high-frequency data (Scalability for 1M+ users)
let bracketConfigCache = null;
let knockoutMatchesCache = null;
let lastCacheUpdate = 0;
const CACHE_TTL = 60 * 1000; // 1 minute TTL

// Get global prediction settings
router.get("/settings", async (req, res) => {
  try {
    const admin = require("firebase-admin");
    const db = admin.firestore();
    const predictionService = new PredictionService();
    const currentGameweek = await predictionService.getCurrentGameweek();
    const nextGameweek = await predictionService.getNextGameweek();
    const scorableGameweeks = await predictionService.getScorableGameweeks();

    const settingsDoc = await db.collection("systemConfig").doc("predictions").get();
    const settings = settingsDoc.exists ? settingsDoc.data() : { status: "auto_24h" };

    const data = {
      status: settings.status || "auto_24h",
      reason: settings.reason || "",
      updatedBy: settings.updatedBy || "System",
      currentGameweek: currentGameweek,
      nextGameweek: nextGameweek,
      scorableGameweeks: scorableGameweeks,
      lastUpdated: settings.updatedAt || settings.lastUpdated || new Date().toISOString(),
    };

    // Include scheduling timestamps if they exist
    if (settings.predictionOpeningTime) data.predictionOpeningTime = settings.predictionOpeningTime.toDate().toISOString();
    if (settings.predictionClosingTime) data.predictionClosingTime = settings.predictionClosingTime.toDate().toISOString();

    res.json({
      success: true,
      data: data,
      message: "Prediction settings retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting prediction settings:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

/**
 * @swagger
 * /api/predictions/scorable-gameweeks:
 *   get:
 *     summary: Get list of gameweeks that can be scored (completed)
 *     tags: [Predictions]
 */
router.get("/scorable-gameweeks", async (req, res) => {
  try {
    const predictionService = new PredictionService();
    const scorableGameweeks = await predictionService.getScorableGameweeks();

    res.json({
      success: true,
      data: scorableGameweeks,
    });
  } catch (error) {
    console.error("Get scorable gameweeks error:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get fixtures with prediction status
router.get("/fixtures/:leagueId", async (req, res) => {
  try {
    const { leagueId } = req.params;
    const { gameweek } = req.query;
    const userId = req.user?.uid || req.headers["user-id"];

    if (!userId) {
      return res.status(401).json({
        success: false,
        error: "User ID is required",
      });
    }

    const predictionService = new PredictionService();
    const fixtures = await predictionService.getFixturesWithPredictionStatus(userId, leagueId, gameweek);

    res.json({
      success: true,
      data: fixtures,
      message: "Fixtures retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting fixtures:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get live match updates
router.get("/live-matches", async (req, res) => {
  try {
    const fixtureService = new FixtureProcessingService();
    const liveMatches = await fixtureService.getLiveMatchUpdates();

    res.json({
      success: true,
      data: liveMatches,
      message: "Live match updates retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting live match updates:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get match results for a specific week
router.get("/match-results", async (req, res) => {
  try {
    const { week } = req.query;
    const fixtureService = new FixtureProcessingService();
    const results = await fixtureService.getMatchResults(week);

    res.json({
      success: true,
      data: results,
      message: "Match results retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting match results:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get upcoming matches for prediction
// filterWithin24Hours query param: if true (default), only returns matches within 24 hours (for making predictions)
//                                   if false, returns all upcoming matches (for banner countdown)
router.get("/upcoming-matches", async (req, res) => {
  try {
    const { limit, filterWithin24Hours, admin: isAdminParam } = req.query;
    const isAdmin = isAdminParam === "true";

    const predictionService = new PredictionService();
    // Default to true (filter to 24 hours) for predictions screen
    // Set to false for banner to get all upcoming matches
    const shouldFilter = filterWithin24Hours === "false" ? false : true;

    const upcomingMatches = await predictionService.getUpcomingMatchesForPrediction(
      limit ? parseInt(limit) : 10,
      shouldFilter,
      isAdmin,
    );

    res.json({
      success: true,
      data: upcomingMatches,
      message: "Upcoming matches retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting upcoming matches:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get upcoming fixtures for home screen display (no auth required)
router.get("/upcoming-fixtures", async (req, res) => {
  try {
    const { limit, gameweek } = req.query;

    const predictionService = new PredictionService();
    const fixtureService = predictionService.fixtureService;

    // Get upcoming fixtures sorted by kickoff time
    // Only filter by gameweek if specifically requested, otherwise show all upcoming fixtures
    const fixtures = await fixtureService.getProcessedFixtures({
      upcoming: true,
      gameweek: gameweek ? parseInt(gameweek) : undefined,
    });

    // Sort by kickoff time (earliest first)
    fixtures.sort((a, b) => new Date(a.kickoff) - new Date(b.kickoff));

    // Apply limit if specified
    const limitedFixtures = limit ? fixtures.slice(0, parseInt(limit)) : fixtures;

    // Format for frontend display
    const formattedFixtures = limitedFixtures.map((fixture) => ({
      id: fixture.id,
      matchId: fixture.matchId,
      homeTeamId: fixture.homeTeamId,
      homeTeamName: fixture.homeTeamName,
      homeTeamLogo: fixture.homeTeam?.logoUrl || fixture.homeTeam?.logo || null,
      awayTeamId: fixture.awayTeamId,
      awayTeamName: fixture.awayTeamName,
      awayTeamLogo: fixture.awayTeam?.logoUrl || fixture.awayTeam?.logo || null,
      kickoff: fixture.kickoff,
      week: fixture.week,
      status: fixture.status,
      canPredict: fixture.canPredict,
      lockTime: fixture.lockTime,
      venue: fixture.venue || "TBD",
      competition: "Premier League",
    }));

    res.json({
      success: true,
      data: formattedFixtures,
      total: fixtures.length,
      message: "Upcoming fixtures retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting upcoming fixtures:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get fixtures by gameweek
router.get("/fixtures/gameweek/:gameweek", async (req, res) => {
  try {
    const { gameweek } = req.params;

    const predictionService = new PredictionService();
    const fixtures = await predictionService.getFixturesByGameweek(parseInt(gameweek));

    res.json({
      success: true,
      data: fixtures,
      message: `Fixtures for gameweek ${gameweek} retrieved successfully`,
    });
  } catch (error) {
    console.error("Error getting fixtures by gameweek:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get current gameweek
router.get("/gameweek/current", async (req, res) => {
  try {
    const predictionService = new PredictionService();
    const currentGameweek = await predictionService.getCurrentGameweek();
    const nextGameweek = await predictionService.getNextGameweek();

    res.json({
      success: true,
      data: {
        current: currentGameweek,
        next: nextGameweek,
      },
      message: "Current gameweek retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting current gameweek:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Create season winner prediction
router.post("/season-winner", async (req, res) => {
  try {
    const {
      predictedTeamId,
      predictedTeamName,
      predictedGoals,
      topScorer,
    } = req.body;
    const userId = req.user?.uid || req.headers["user-id"];

    if (!userId) {
      return res.status(401).json({
        success: false,
        error: "User ID is required",
      });
    }

    const predictionService = new PredictionService();
    const prediction = await predictionService.createSeasonWinnerPrediction({
      predictedTeamId,
      predictedTeamName,
      predictedGoals,
      topScorer,
    }, userId);

    res.json({
      success: true,
      data: prediction,
      message: "Season winner prediction created successfully",
    });
  } catch (error) {
    console.error("Error creating season winner prediction:", error);
    res.status(400).json({
      success: false,
      error: error.message,
    });
  }
});

// Create weekly match prediction
router.post("/weekly-match", async (req, res) => {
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
      matchKickoff,
    } = req.body;
    const userId = req.user?.uid || req.headers["user-id"];

    if (!userId) {
      return res.status(401).json({
        success: false,
        error: "User ID is required",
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
      matchKickoff: new Date(matchKickoff),
    }, userId);

    res.json({
      success: true,
      data: prediction,
      message: "Weekly match prediction created successfully",
    });
  } catch (error) {
    console.error("Error creating weekly match prediction:", error);
    res.status(400).json({
      success: false,
      error: error.message,
    });
  }
});

// Create bulk weekly match predictions
router.post("/bulk-weekly", async (req, res) => {
  try {
    const { predictions } = req.body;
    const userId = req.user?.uid || req.headers["user-id"];

    if (!userId) {
      return res.status(401).json({
        success: false,
        error: "User ID is required",
      });
    }

    if (!predictions || !Array.isArray(predictions) || predictions.length === 0) {
      return res.status(400).json({
        success: false,
        error: "Predictions array is required and must not be empty",
      });
    }

    const predictionService = new PredictionService();
    const result = await predictionService.createBulkPredictions(predictions, userId);

    res.json({
      success: true,
      data: result,
      message: `Bulk predictions processed: ${result.successCount} succeeded, ${result.failedCount} failed`,
    });
  } catch (error) {
    console.error("Error creating bulk weekly match predictions:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get user's prediction stats
router.get("/stats/:userId", async (req, res) => {
  try {
    const { userId } = req.params;

    const predictionService = new PredictionService();
    const stats = await predictionService.getPredictionStats(userId);

    // Convert to the format expected by frontend
    const formattedStats = {
      userId: userId,
      leagueId: "", // Empty since we removed leagueId
      totalSeasonPredictions: stats.seasonPrediction,
      correctSeasonPredictions: 0, // Would need to calculate from actual results
      totalWeeklyPredictions: stats.weeklyPredictions,
      correctWeeklyPredictions: 0, // Would need to calculate from actual results
      totalPointsEarned: 0, // Would need to calculate from actual results
      accuracyPercentage: 0.0, // Would need to calculate
      updatedAt: new Date(),
    };

    res.json({
      success: true,
      data: formattedStats,
      message: "Prediction stats retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting prediction stats:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get prediction leaderboard
router.get("/leaderboard", async (req, res) => {
  try {
    const predictionService = new PredictionService();
    const leaderboard = await predictionService.getPredictionLeaderboard();

    res.json({
      success: true,
      data: leaderboard,
      message: "Prediction leaderboard retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting prediction leaderboard:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get user's season winner prediction
router.get("/season-winner/:userId", async (req, res) => {
  try {
    const { userId } = req.params;

    const predictionService = new PredictionService();
    const prediction = await predictionService.getSeasonWinnerPredictionByUser(userId);

    res.json({
      success: true,
      data: prediction,
      message: "Season winner prediction retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting season winner prediction:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get user's weekly match predictions
router.get("/weekly-matches/:userId", async (req, res) => {
  try {
    const { userId } = req.params;
    const { gameweek } = req.query;

    const predictionService = new PredictionService();
    const predictions = await predictionService.getWeeklyMatchPredictionsByUser(userId, gameweek);

    res.json({
      success: true,
      data: predictions,
      message: "Weekly match predictions retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting weekly match predictions:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Season winner picks are immutable after first submit (scoring uses service internals, not this route)
router.put("/season-winner/:predictionId", async (req, res) => {
  return res.status(403).json({
    success: false,
    error: "Season winner predictions cannot be edited after submission.",
  });
});

// Update weekly match prediction
router.put("/weekly-match/:predictionId", async (req, res) => {
  try {
    const { predictionId } = req.params;
    const updates = req.body;

    const predictionService = new PredictionService();
    const prediction = await predictionService.updateWeeklyMatchPrediction(predictionId, updates);

    res.json({
      success: true,
      data: prediction,
      message: "Weekly match prediction updated successfully",
    });
  } catch (error) {
    console.error("Error updating weekly match prediction:", error);
    res.status(400).json({
      success: false,
      error: error.message,
    });
  }
});

// Enhanced match result processing with sophisticated scoring
router.post("/process-match-result", async (req, res) => {
  try {
    const { matchId, actualResult, actualHomeScore, actualAwayScore, matchData = {} } = req.body;

    const predictionService = new PredictionService();
    const result = await predictionService.processMatchResult(matchId, actualResult, actualHomeScore, actualAwayScore, matchData);

    res.json({
      success: true,
      data: result,
      message: `Match result processed successfully. ${result.processed} predictions processed with ${result.accuracy}% accuracy`,
    });
  } catch (error) {
    console.error("Error processing match result:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Process season end (admin only)
router.post("/process-season-end", async (req, res) => {
  try {
    const { leagueId, actualWinnerTeamId } = req.body;

    const predictionService = new PredictionService();
    await predictionService.processSeasonEnd(leagueId, actualWinnerTeamId);

    res.json({
      success: true,
      message: "Season end processed successfully",
    });
  } catch (error) {
    console.error("Error processing season end:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Process player statistics for player-specific predictions
router.post("/process-player-stats", async (req, res) => {
  try {
    const { playerId, matchId, stats } = req.body;

    if (!playerId || !matchId || !stats) {
      return res.status(400).json({
        success: false,
        error: "Player ID, Match ID, and stats are required",
      });
    }

    const predictionService = new PredictionService();
    const result = await predictionService.processPlayerStatistics(playerId, matchId, stats);

    res.json({
      success: true,
      data: result,
      message: `Player statistics processed successfully. ${result.processed} player predictions processed`,
    });
  } catch (error) {
    console.error("Error processing player statistics:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get prediction analytics for user
router.get("/analytics/:userId/:leagueId", async (req, res) => {
  try {
    const { userId, leagueId } = req.params;

    if (!userId || !leagueId) {
      return res.status(400).json({
        success: false,
        error: "User ID and League ID are required",
      });
    }

    const predictionService = new PredictionService();
    const analytics = await predictionService.generatePredictionAnalytics(userId, leagueId);

    res.json({
      success: true,
      data: analytics,
      message: "Prediction analytics retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting prediction analytics:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Calculate enhanced points for a prediction
router.post("/calculate-points", async (req, res) => {
  try {
    const { prediction, matchData } = req.body;

    if (!prediction || !matchData) {
      return res.status(400).json({
        success: false,
        error: "Prediction and match data are required",
      });
    }

    const predictionService = new PredictionService();
    const scoringResult = await predictionService.calculateEnhancedPoints(prediction, matchData);

    res.json({
      success: true,
      data: scoringResult,
      message: "Points calculation completed",
    });
  } catch (error) {
    console.error("Error calculating points:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get enhanced prediction leaderboard
router.get("/leaderboard/:leagueId", async (req, res) => {
  try {
    const { leagueId } = req.params;
    const { limit = 50, sortBy = "totalPointsEarned" } = req.query;

    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: "League ID is required",
      });
    }

    const predictionService = new PredictionService();
    const leaderboard = await predictionService.getLeaguePredictionLeaderboard(leagueId);

    res.json({
      success: true,
      data: leaderboard,
      message: `Prediction leaderboard retrieved for league ${leagueId}`,
    });
  } catch (error) {
    console.error("Error getting prediction leaderboard:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Create advanced prediction
router.post("/advanced", async (req, res) => {
  try {
    const predictionData = req.body;
    const userId = req.user?.uid || req.headers["user-id"];

    if (!userId) {
      return res.status(401).json({
        success: false,
        error: "User ID is required",
      });
    }

    const predictionService = new PredictionService();
    const prediction = await predictionService.createAdvancedPrediction(predictionData, userId);

    res.json({
      success: true,
      data: prediction,
      message: "Advanced prediction created successfully",
    });
  } catch (error) {
    console.error("Error creating advanced prediction:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get prediction options/odds for a match
router.get("/options/:matchId", async (req, res) => {
  try {
    const { matchId } = req.params;
    const predictionService = new PredictionService();
    const options = await predictionService.getPredictionOptions(matchId);

    res.json({
      success: true,
      data: options,
      message: "Prediction options retrieved successfully",
    });
  } catch (error) {
    console.error("Error getting prediction options:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Get authoritative prediction status (Single Source of Truth)
router.get("/status", async (req, res) => {
  try {
    const { kickoff } = req.query;
    const predictionService = new PredictionService();
    const status = await predictionService.evaluatePredictionStatus(kickoff);

    res.json({
      success: true,
      data: status,
      message: "Prediction status evaluated successfully",
    });
  } catch (error) {
    console.error("Error evaluating prediction status:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Save user bracket prediction with backend validation
router.post("/bracket/save", async (req, res) => {
  try {
    const { predictions, lastUpdated, isFinalized } = req.body;
    
    // SECURITY: Strictly resolve userId from authenticated token only
    const userId = req.user?.uid;
    if (!userId) {
      return res.status(401).json({
        success: false,
        error: "Authentication required. Please login to save predictions.",
      });
    }

    if (!predictions || typeof predictions !== "object") {
      return res.status(400).json({
        success: false,
        error: "Predictions payload is invalid or missing",
      });
    }

    // SECURITY: Limit number of predictions to prevent DB bloat/DoS
    const predictedMatchIds = Object.keys(predictions);
    if (predictedMatchIds.length > 64) {
      return res.status(400).json({
        success: false,
        error: "Too many predictions in a single request.",
      });
    }

    const admin = require("firebase-admin");
    const db = admin.firestore();
    const now = new Date();

    // SCALABILITY: Use in-memory cache for config and matches to handle 1M+ users
    const currentTime = Date.now();
    if (!bracketConfigCache || !knockoutMatchesCache || (currentTime - lastCacheUpdate > CACHE_TTL)) {
      console.log("[CACHE] Refreshing bracket configuration and matches data...");
      
      const [configDoc, matchesSnapshot] = await Promise.all([
        db.collection("systemConfig").doc("bracket").get(),
        db.collection("knockout_stages").doc("fifa_2026").collection("matches").get()
      ]);

      bracketConfigCache = configDoc.exists ? configDoc.data() : {};
      
      const matchesData = {};
      matchesSnapshot.forEach(doc => {
        matchesData[doc.id] = doc.data();
      });
      knockoutMatchesCache = matchesData;
      
      lastCacheUpdate = currentTime;
    }

    // 1. Validate Global Window config
    if (bracketConfigCache.isPredictionOpen !== true) {
      return res.status(403).json({
        success: false,
        error: "Bracket prediction window is currently closed.",
      });
    }

    if (bracketConfigCache.windowOpensAt && now < bracketConfigCache.windowOpensAt.toDate()) {
      return res.status(403).json({
        success: false,
        error: "Bracket prediction window has not opened yet.",
      });
    }

    if (bracketConfigCache.windowClosesAt && now > bracketConfigCache.windowClosesAt.toDate()) {
      return res.status(403).json({
        success: false,
        error: "Bracket prediction window has closed.",
      });
    }

    // 2. Validate individual matches
    for (const matchId of predictedMatchIds) {
      const match = knockoutMatchesCache[matchId];
      if (!match) {
        return res.status(400).json({
          success: false,
          error: `Invalid match ID in predictions: ${matchId}`,
        });
      }

      // If match is completed, the frontend should NOT send it (it should send a diff)
      // If it IS sent, it must NOT have a winnerId already recorded in our authoritative cache
      if (match.winnerId) {
        return res.status(403).json({
          success: false,
          error: `Match ${matchId} has already been completed. You cannot submit predictions for completed matches.`,
        });
      }
    }

    // 3. Save prediction securely
    const predictionData = {
      userId,
      predictions,
      lastUpdated: lastUpdated || now.toISOString(),
      isFinalized: isFinalized || false,
    };

    await db.collection("user_bracket_predictions").doc(userId).set(predictionData, { merge: true });

    res.json({
      success: true,
      message: "Bracket predictions saved successfully",
      data: predictionData
    });
  } catch (error) {
    console.error("[PREDICTION_BRACKET] Error saving bracket predictions:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

module.exports = router;
