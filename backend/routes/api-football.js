const express = require('express');
const router = express.Router();
const ApiFootballService = require('../services/ApiFootballService');

const apiFootballService = new ApiFootballService();

// API-Football integration routes

/**
 * @route GET /api/api-football/teams
 * @desc Get Premier League teams from API-Football
 */
router.get('/teams', async (req, res) => {
  try {
    // Get raw API-Football data instead of processed data
    const rawData = await apiFootballService.makeRequest('/teams', {
      league: 39,
      season: 2023
    });
    
    res.json({
      success: true,
      response: rawData.response, // Raw API-Football response format
      source: 'API-Football',
      count: rawData.response.length
    });
  } catch (error) {
    console.error('Error fetching teams:', error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: 'error'
    });
  }
});

/**
 * @route GET /api/api-football/players
 * @desc Get players from API-Football
 */
router.get('/players', async (req, res) => {
  try {
    const { teamId } = req.query;
    let rawData;
    
    if (teamId) {
      // Get raw players data for specific team
      rawData = await apiFootballService.makeRequest('/players', {
        team: teamId,
        season: 2023
      });
    } else {
      // Get all players (this will be expensive for free plan)
      rawData = await apiFootballService.makeRequest('/players', {
        league: 39,
        season: 2023
      });
    }
    
    res.json({
      success: true,
      response: rawData.response, // Raw API-Football response format
      source: 'API-Football',
      count: rawData.response.length
    });
  } catch (error) {
    console.error('Error fetching players:', error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: 'error'
    });
  }
});

/**
 * @route GET /api/api-football/players/:id
 * @desc Get specific player from API-Football
 */
router.get('/players/:id', async (req, res) => {
  try {
    const playerId = req.params.id;
    const player = await apiFootballService.getPlayerStatistics(playerId);
    
    if (!player) {
      return res.status(404).json({
        success: false,
        error: 'Player not found',
        source: 'error'
      });
    }

    res.json({
      success: true,
      response: player, // Match API-Football response format
      source: 'API-Football'
    });
  } catch (error) {
    console.error('Error fetching player:', error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: 'error'
    });
  }
});

/**
 * @route GET /api/api-football/players/:id/statistics
 * @desc Get player statistics from API-Football
 */
router.get('/players/:id/statistics', async (req, res) => {
  try {
    const playerId = req.params.id;
    // Get raw player statistics data
    const rawData = await apiFootballService.makeRequest('/players', {
      id: playerId,
      season: 2023
    });
    
    if (!rawData.response || rawData.response.length === 0) {
      return res.status(404).json({
        success: false,
        error: 'Player statistics not found',
        source: 'error'
      });
    }

    res.json({
      success: true,
      response: rawData.response, // Raw API-Football response format
      source: 'API-Football'
    });
  } catch (error) {
    console.error('Error fetching player statistics:', error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: 'error'
    });
  }
});

/**
 * @route GET /api/api-football/standings
 * @desc Get Premier League standings from API-Football
 */
router.get('/standings', async (req, res) => {
  try {
    // Get raw standings data
    const rawData = await apiFootballService.makeRequest('/standings', {
      league: 39,
      season: 2023
    });
    
    res.json({
      success: true,
      response: rawData.response, // Raw API-Football response format
      source: 'API-Football',
      count: rawData.response.length
    });
  } catch (error) {
    console.error('Error fetching standings:', error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: 'error'
    });
  }
});

/**
 * @route GET /api/api-football/fixtures
 * @desc Get Premier League fixtures from API-Football
 */
router.get('/fixtures', async (req, res) => {
  try {
    // Get raw fixtures data
    const rawData = await apiFootballService.makeRequest('/fixtures', {
      league: 39,
      season: 2023
    });
    
    res.json({
      success: true,
      response: rawData.response, // Raw API-Football response format
      source: 'API-Football',
      count: rawData.response.length
    });
  } catch (error) {
    console.error('Error fetching fixtures:', error);
    res.status(500).json({
      success: false,
      error: error.message,
      source: 'error'
    });
  }
});

/**
 * @route POST /api/api-football/sync
 * @desc Sync all data from API-Football
 */
router.post('/sync', async (req, res) => {
  try {
    const { dataType } = req.body;
    
    if (dataType) {
      // Sync specific data type
      const result = await unifiedDataService.syncDataType(dataType);
      res.json({
        success: true,
        message: `Successfully synced ${dataType}`,
        result: result
      });
    } else {
      // Sync all data
      const result = await unifiedDataService.syncAllData();
      res.json({
        success: true,
        message: 'Full data synchronization completed',
        result: result
      });
    }
  } catch (error) {
    console.error('Error syncing data:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/api-football/usage
 * @desc Get API usage statistics
 */
router.get('/usage', async (req, res) => {
  try {
    const usage = unifiedDataService.getApiUsageStats();
    res.json({
      success: true,
      data: usage
    });
  } catch (error) {
    console.error('Error getting API usage:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/api-football/sync-status
 * @desc Get data sync status
 */
router.get('/sync-status', async (req, res) => {
  try {
    const status = await unifiedDataService.getSyncStatus();
    res.json({
      success: true,
      data: status
    });
  } catch (error) {
    console.error('Error getting sync status:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/api-football/data-source
 * @desc Get current data source information
 */
router.get('/data-source', async (req, res) => {
  try {
    const info = unifiedDataService.getDataSourceInfo();
    res.json({
      success: true,
      data: info
    });
  } catch (error) {
    console.error('Error getting data source info:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/api-football/toggle-source
 * @desc Toggle between real data and mock data
 */
router.post('/toggle-source', async (req, res) => {
  try {
    const info = unifiedDataService.toggleDataSource();
    res.json({
      success: true,
      message: 'Data source toggled successfully',
      data: info
    });
  } catch (error) {
    console.error('Error toggling data source:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/api-football/health
 * @desc Health check for API-Football integration
 */
router.get('/health', async (req, res) => {
  try {
    const health = await unifiedDataService.healthCheck();
    res.json(health);
  } catch (error) {
    console.error('Error in health check:', error);
    res.status(500).json({
      status: 'unhealthy',
      error: error.message,
      timestamp: new Date().toISOString()
    });
  }
});

module.exports = router;
