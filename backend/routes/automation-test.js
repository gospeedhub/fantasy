const express = require('express');
const router = express.Router();
const AutomationService = require('../services/AutomationService');
const DataChangeListenerService = require('../services/DataChangeListenerService');
const RealTimeScoringService = require('../services/RealTimeScoringService');
const MonitoringService = require('../services/MonitoringService');
const ErrorHandlingService = require('../services/ErrorHandlingService');

// Initialize services
const automationService = new AutomationService();
const dataChangeListener = new DataChangeListenerService();
const realTimeScoring = new RealTimeScoringService();
const monitoringService = new MonitoringService();
const errorHandlingService = new ErrorHandlingService();

/**
 * @route GET /api/automation-test/status
 * @desc Get automation system status (NO AUTH REQUIRED)
 */
router.get('/status', async (req, res) => {
  try {
    const status = automationService.getAutomationStatus();
    const monitoringStatus = monitoringService.getMonitoringStatus();
    const errorHandlingStatus = errorHandlingService.getErrorHandlingStatus();
    
    res.json({
      success: true,
      data: {
        automation: status,
        monitoring: monitoringStatus,
        errorHandling: errorHandlingStatus,
        timestamp: new Date().toISOString()
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting automation status:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/start
 * @desc Start automation services (NO AUTH REQUIRED)
 */
router.post('/start', async (req, res) => {
  try {
    console.log('[INFO] Starting automation services...');
    
    // Start automation service
    automationService.start();
    
    // Initialize monitoring
    monitoringService.initialize();
    
    res.json({
      success: true,
      message: 'Automation services started successfully',
      data: {
        automation: automationService.getAutomationStatus(),
        monitoring: monitoringService.getMonitoringStatus()
      }
    });
  } catch (error) {
    console.error('[ERROR] Error starting automation services:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/stop
 * @desc Stop automation services (NO AUTH REQUIRED)
 */
router.post('/stop', async (req, res) => {
  try {
    console.log('[STOP] Stopping automation services...');
    
    // Stop automation service
    automationService.stop();
    
    res.json({
      success: true,
      message: 'Automation services stopped successfully',
      data: {
        automation: automationService.getAutomationStatus()
      }
    });
  } catch (error) {
    console.error('[ERROR] Error stopping automation services:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/real-time/enable
 * @desc Enable real-time processing (NO AUTH REQUIRED)
 */
router.post('/real-time/enable', async (req, res) => {
  try {
    console.log('[REFRESHING] Enabling real-time processing...');
    
    const enabled = automationService.enableRealTimeProcessing();
    
    if (enabled) {
      res.json({
        success: true,
        message: 'Real-time processing enabled successfully',
        data: automationService.getAutomationStatus()
      });
    } else {
      res.status(400).json({
        success: false,
        error: 'Failed to enable real-time processing'
      });
    }
  } catch (error) {
    console.error('[ERROR] Error enabling real-time processing:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/real-time/disable
 * @desc Disable real-time processing (NO AUTH REQUIRED)
 */
router.post('/real-time/disable', async (req, res) => {
  try {
    console.log('[REFRESHING] Disabling real-time processing...');
    
    const disabled = automationService.disableRealTimeProcessing();
    
    if (disabled) {
      res.json({
        success: true,
        message: 'Real-time processing disabled successfully',
        data: automationService.getAutomationStatus()
      });
    } else {
      res.status(400).json({
        success: false,
        error: 'Failed to disable real-time processing'
      });
    }
  } catch (error) {
    console.error('[ERROR] Error disabling real-time processing:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/automation-test/queue/status
 * @desc Get processing queue status (NO AUTH REQUIRED)
 */
router.get('/queue/status', async (req, res) => {
  try {
    const queueStatus = automationService.getProcessingQueueStatus();
    
    res.json({
      success: true,
      data: queueStatus
    });
  } catch (error) {
    console.error('[ERROR] Error getting queue status:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/queue/clear
 * @desc Clear processing queues (NO AUTH REQUIRED)
 */
router.post('/queue/clear', async (req, res) => {
  try {
    console.log('[INFO] Clearing processing queues...');
    
    automationService.clearProcessingQueues();
    
    res.json({
      success: true,
      message: 'Processing queues cleared successfully'
    });
  } catch (error) {
    console.error('[ERROR] Error clearing processing queues:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/automation-test/logs
 * @desc Get automation logs (NO AUTH REQUIRED)
 */
router.get('/logs', async (req, res) => {
  try {
    const { limit = 100, eventType, status, startDate, endDate } = req.query;
    
    let query = automationService.db.collection('automationLogs');
    
    // Apply filters
    if (eventType) {
      query = query.where('eventType', '==', eventType);
    }
    
    if (status) {
      query = query.where('status', '==', status);
    }
    
    if (startDate) {
      query = query.where('timestamp', '>=', new Date(startDate));
    }
    
    if (endDate) {
      query = query.where('timestamp', '<=', new Date(endDate));
    }
    
    // Order by timestamp and limit
    query = query.orderBy('timestamp', 'desc').limit(parseInt(limit));
    
    const snapshot = await query.get();
    const logs = snapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data()
    }));
    
    res.json({
      success: true,
      data: {
        logs,
        count: logs.length,
        filters: {
          limit: parseInt(limit),
          eventType,
          status,
          startDate,
          endDate
        }
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting automation logs:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/automation-test/health
 * @desc Get system health status (NO AUTH REQUIRED)
 */
router.get('/health', async (req, res) => {
  try {
    const healthStatus = await monitoringService.performHealthCheck();
    
    res.json({
      success: true,
      data: healthStatus
    });
  } catch (error) {
    console.error('[ERROR] Error getting health status:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/automation-test/metrics
 * @desc Get system metrics (NO AUTH REQUIRED)
 */
router.get('/metrics', async (req, res) => {
  try {
    const metrics = await monitoringService.collectMetrics();
    
    res.json({
      success: true,
      data: metrics
    });
  } catch (error) {
    console.error('[ERROR] Error getting metrics:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/test/team-deletion
 * @desc Test team deletion cleanup (NO AUTH REQUIRED)
 */
router.post('/test/team-deletion', async (req, res) => {
  try {
    const { userId, teamData } = req.body;
    
    if (!userId) {
      return res.status(400).json({
        success: false,
        error: 'userId is required'
      });
    }
    
    console.log(`[INFO] Testing team deletion cleanup for user: ${userId}`);
    
    // Import RealTimeScoringService
    const RealTimeScoringService = require('../services/RealTimeScoringService');
    const realTimeScoring = new RealTimeScoringService();
    
    // Test the cleanup process
    const cleanupResults = await realTimeScoring.cleanupDeletedTeamData(
      userId, 
      teamData || { userId, teamName: 'Test Team' }
    );
    
    res.json({
      success: true,
      message: 'Team deletion cleanup test completed',
      data: {
        userId,
        cleanupResults
      }
    });
  } catch (error) {
    console.error('[ERROR] Error testing team deletion cleanup:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/test/cleanup-standings
 * @desc Test standings cleanup for a specific user (NO AUTH REQUIRED)
 */
router.post('/test/cleanup-standings', async (req, res) => {
  try {
    const { userId } = req.body;
    
    if (!userId) {
      return res.status(400).json({
        success: false,
        error: 'userId is required'
      });
    }
    
    console.log(`[INFO] Testing standings cleanup for user: ${userId}`);
    
    // Import RealTimeScoringService
    const RealTimeScoringService = require('../services/RealTimeScoringService');
    const realTimeScoring = new RealTimeScoringService();
    
    // Test only the standings cleanup part
    const cleanupResults = await realTimeScoring.cleanupDeletedTeamData(
      userId, 
      { userId, teamName: 'Test Team' }
    );
    
    res.json({
      success: true,
      message: 'Standings cleanup test completed',
      data: {
        userId,
        standingsCleanup: cleanupResults.gameweekStandings,
        totalCleanup: cleanupResults
      }
    });
  } catch (error) {
    console.error('[ERROR] Error testing standings cleanup:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/test/add-to-standings
 * @desc Test adding team to standings (NO AUTH REQUIRED)
 */
router.post('/test/add-to-standings', async (req, res) => {
  try {
    const { userId, teamData, gameweek, season } = req.body;
    
    if (!userId) {
      return res.status(400).json({
        success: false,
        error: 'userId is required'
      });
    }
    
    console.log(`[INFO] Testing add team to standings for user: ${userId}`);
    
    // Import RealTimeScoringService
    const RealTimeScoringService = require('../services/RealTimeScoringService');
    const realTimeScoring = new RealTimeScoringService();
    
    // Test adding team to standings
    const standingsUpdated = await realTimeScoring.addTeamToStandings(
      userId,
      teamData || { userId, teamName: 'Test Team' },
      gameweek || 1,
      season || '2025/26'
    );
    
    res.json({
      success: true,
      message: 'Add team to standings test completed',
      data: {
        userId,
        standingsUpdated,
        gameweek: gameweek || 1,
        season: season || '2025/26'
      }
    });
  } catch (error) {
    console.error('[ERROR] Error testing add team to standings:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation-test/test/add-to-all-gameweek-standings
 * @desc Test adding team to all gameweek standings from 1 to current (NO AUTH REQUIRED)
 */
router.post('/test/add-to-all-gameweek-standings', async (req, res) => {
  try {
    const { userId, teamData, currentGameweek, season } = req.body;
    
    if (!userId) {
      return res.status(400).json({
        success: false,
        error: 'userId is required'
      });
    }
    
    console.log(`[INFO] Testing add team to all gameweek standings for user: ${userId}`);
    
    // Import RealTimeScoringService
    const RealTimeScoringService = require('../services/RealTimeScoringService');
    const realTimeScoring = new RealTimeScoringService();
    
    // Test adding team to all gameweek standings
    const standingsUpdated = await realTimeScoring.addTeamToAllGameweekStandings(
      userId,
      teamData || { userId, teamName: 'Test Team' },
      currentGameweek || 5,
      season || '2025/26'
    );
    
    res.json({
      success: true,
      message: 'Add team to all gameweek standings test completed',
      data: {
        userId,
        standingsUpdated,
        currentGameweek: currentGameweek || 5,
        season: season || '2025/26'
      }
    });
  } catch (error) {
    console.error('[ERROR] Error testing add team to all gameweek standings:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;
