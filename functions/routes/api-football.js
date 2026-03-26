const express = require("express");
const router = express.Router();
const ApiFootballService = require("../services/ApiFootballService");
const UnifiedDataService = require("../services/UnifiedDataService");

const apiFootballService = new ApiFootballService();
const unifiedDataService = new UnifiedDataService();

// API-Football integration routes

/**
 * @route GET /api/api-football/teams
 * @desc Get Premier League teams from API-Football
 */
router.get("/teams", async (req, res) => {
  try {
    // Use UnifiedDataService to get teams (checks Firestore first)
    const teams = await unifiedDataService.getTeams();

    res.json({
      success: true,
      data: teams,
      response: teams, // Backward compatibility
      source: "UnifiedDataService",
      count: teams.length,
    });
  } catch (error) {
    console.error("Error fetching teams:", error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: "error",
    });
  }
});

/**
 * @route GET /api/api-football/players
 * @desc Get players from API-Football
 */
router.get("/players", async (req, res) => {
  try {
    // Use UnifiedDataService to get players (checks Firestore first)
    const filters = req.query;
    const players = await unifiedDataService.getPlayers(filters);

    res.json({
      success: true,
      response: players, // Keep 'response' field for partial backward compatibility
      data: players, // Add 'data' field for standard API consistency
      source: "UnifiedDataService",
      count: players.length,
    });
  } catch (error) {
    console.error("Error fetching players:", error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: "error",
    });
  }
});

/**
 * @route GET /api/api-football/players/:id
 * @desc Get specific player from API-Football
 */
router.get("/players/:id", async (req, res) => {
  try {
    const playerId = req.params.id;
    const player = await apiFootballService.getPlayerStatistics(playerId);

    if (!player) {
      return res.status(404).json({
        success: false,
        error: "Player not found",
        source: "error",
      });
    }

    res.json({
      success: true,
      response: player, // Match API-Football response format
      source: "API-Football",
    });
  } catch (error) {
    console.error("Error fetching player:", error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: "error",
    });
  }
});

/**
 * @route GET /api/api-football/players/:id/statistics
 * @desc Get player statistics from API-Football
 */
router.get("/players/:id/statistics", async (req, res) => {
  try {
    const playerId = req.params.id;

    // Use UnifiedDataService with Smart Sync
    const playerStats = await unifiedDataService.getPlayerStatistics(playerId);

    if (!playerStats) {
      return res.status(404).json({
        success: false,
        error: "Player statistics not found",
        source: "UnifiedDataService",
      });
    }

    // Format response to match API-Football structure for frontend compatibility
    // The frontend expects: { response: [{ statistics: [stats], player: {} }] }
    // But UnifiedDataService returns the flat stats object
    // We need to reconstruct the expected structure or update the frontend
    // For now, let's wrap it to maintain compatibility

    // We need player info to complete the structure, but we only have stats
    // Fetch player info briefly
    const player = await unifiedDataService.getPlayer(playerId);

    // Construct response correctly for frontend
    const response = [{
      player: player || { id: playerId, name: "Unknown" },
      statistics: playerStats ? (Array.isArray(playerStats) ? playerStats : [playerStats]) : [],
    }];

    res.json({
      success: true,
      data: playerStats,
      response: response, // Backward compatibility
      source: "UnifiedDataService",
    });
  } catch (error) {
    console.error("Error fetching player statistics:", error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: "error",
    });
  }
});

/**
 * @route GET /api/api-football/standings
 * @desc Get Premier League standings from API-Football
 */
router.get("/standings", async (req, res) => {
  try {
    // Use UnifiedDataService to get standings (checks Firestore first)
    // This implements "Smart Sync" - fetches from API only if missing/stale
    const standings = await unifiedDataService.getStandings();

    res.json({
      success: true,
      data: standings,
      response: standings, // Backward compatibility
      source: "UnifiedDataService",
      count: standings.length,
    });
  } catch (error) {
    console.error("Error fetching standings:", error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: "error",
    });
  }
});

/**
 * @route GET /api/api-football/fixtures
 * @desc Get Premier League fixtures from API-Football
 */
router.get("/fixtures", async (req, res) => {
  try {
    // Use UnifiedDataService to get fixtures (checks Firestore first)
    // Default to getting all fixtures if no status provided
    const fixtures = await unifiedDataService.getFixtures();

    res.json({
      success: true,
      data: fixtures,
      response: fixtures, // Backward compatibility
      source: "UnifiedDataService",
      count: fixtures.length,
    });
  } catch (error) {
    console.error("Error fetching fixtures:", error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: "error",
    });
  }
});

/**
 * @route POST /api/api-football/sync
 * @desc Sync all data from API-Football
 */
router.post("/sync", async (req, res) => {
  try {
    const { dataType } = req.body;

    if (dataType) {
      // Sync specific data type
      const result = await unifiedDataService.syncDataType(dataType);
      res.json({
        success: true,
        message: `Successfully synced ${dataType}`,
        result: result,
      });
    } else {
      // Sync all data
      const result = await unifiedDataService.syncAllData();
      res.json({
        success: true,
        message: "Full data synchronization completed",
        result: result,
      });
    }
  } catch (error) {
    console.error("Error syncing data:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

/**
 * @route GET /api/api-football/usage
 * @desc Get API usage statistics (public)
 */
router.get("/usage", async (req, res) => {
  try {
    const usage = await unifiedDataService.getApiUsageStats();
    res.json({
      success: true,
      data: usage,
    });
  } catch (error) {
    console.error("Error getting API usage:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

/**
 * @route GET /api/api-football/sync-status
 * @desc Get data sync status
 */
router.get("/sync-status", async (req, res) => {
  try {
    const status = await unifiedDataService.getSyncStatus();
    res.json({
      success: true,
      data: status,
    });
  } catch (error) {
    console.error("Error getting sync status:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

/**
 * @route GET /api/api-football/data-source
 * @desc Get current data source information
 */
router.get("/data-source", async (req, res) => {
  try {
    const info = await unifiedDataService.getDataSourceInfo();
    res.json({
      success: true,
      data: info,
    });
  } catch (error) {
    console.error("Error getting data source info:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

/**
 * @route POST /api/api-football/toggle-source
 * @desc Toggle between real data and mock data
 */
router.post("/toggle-source", async (req, res) => {
  try {
    const info = await unifiedDataService.toggleDataSource();
    res.json({
      success: true,
      message: "Data source toggled successfully",
      data: info,
    });
  } catch (error) {
    console.error("Error toggling data source:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

/**
 * @route GET /api/api-football/health
 * @desc Health check for API-Football integration
 */
router.get("/health", async (req, res) => {
  try {
    const health = await unifiedDataService.healthCheck();
    res.json(health);
  } catch (error) {
    console.error("Error in health check:", error);
    res.status(500).json({
      status: "unhealthy",
      error: error.message,
      timestamp: new Date().toISOString(),
    });
  }
});

module.exports = router;
