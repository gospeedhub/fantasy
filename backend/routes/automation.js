const express = require('express');
const router = express.Router();
const AutomationService = require('../services/AutomationService');
const DataChangeListenerService = require('../services/DataChangeListenerService');
const RealTimeScoringService = require('../services/RealTimeScoringService');
const MonitoringService = require('../services/MonitoringService');
const ErrorHandlingService = require('../services/ErrorHandlingService');
const { authenticateUser, requireAdmin } = require('../middleware/auth');

// Initialize services
const automationService = new AutomationService();
const dataChangeListener = new DataChangeListenerService();
const realTimeScoring = new RealTimeScoringService();
const monitoringService = new MonitoringService();
const errorHandlingService = new ErrorHandlingService();

/**
 * @route GET /api/automation/status
 * @desc Get automation system status including intelligent features
 * @access Admin
 */
router.get('/status', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const status = automationService.getAutomationStatus();
    const monitoringStatus = monitoringService.getMonitoringStatus();
    const errorHandlingStatus = errorHandlingService.getErrorHandlingStatus();
    const dataHealthStatus = automationService.getDataHealthStatus();
    
    res.json({
      success: true,
      data: {
        automation: status,
        monitoring: monitoringStatus,
        errorHandling: errorHandlingStatus,
        dataHealth: dataHealthStatus,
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
 * @route POST /api/automation/start
 * @desc Start automation services
 * @access Admin
 */
router.post('/start', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route POST /api/automation/stop
 * @desc Stop automation services
 * @access Admin
 */
router.post('/stop', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route POST /api/automation/real-time/enable
 * @desc Enable real-time processing
 * @access Admin
 */
router.post('/real-time/enable', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route POST /api/automation/real-time/disable
 * @desc Disable real-time processing
 * @access Admin
 */
router.post('/real-time/disable', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route POST /api/automation/trigger/player
 * @desc Manually trigger player processing
 * @access Admin
 */
router.post('/trigger/player', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { playerId, matchId, gameweek } = req.body;
    
    if (!playerId || !matchId || !gameweek) {
      return res.status(400).json({
        success: false,
        error: 'playerId, matchId, and gameweek are required'
      });
    }
    
    console.log(`[REFRESHING] Manually triggering player processing: ${playerId}`);
    
    const result = await automationService.triggerPlayerProcessing(playerId, matchId, gameweek);
    
    if (result.success) {
      res.json({
        success: true,
        message: 'Player processing triggered successfully',
        data: result
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error
      });
    }
  } catch (error) {
    console.error('[ERROR] Error triggering player processing:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation/trigger/match
 * @desc Manually trigger match processing
 * @access Admin
 */
router.post('/trigger/match', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { matchId, gameweek } = req.body;
    
    if (!matchId || !gameweek) {
      return res.status(400).json({
        success: false,
        error: 'matchId and gameweek are required'
      });
    }
    
    console.log(`[REFRESHING] Manually triggering match processing: ${matchId}`);
    
    const result = await automationService.triggerMatchProcessing(matchId, gameweek);
    
    if (result.success) {
      res.json({
        success: true,
        message: 'Match processing triggered successfully',
        data: result
      });
    } else {
      res.status(500).json({
        success: false,
        error: result.error
      });
    }
  } catch (error) {
    console.error('[ERROR] Error triggering match processing:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route GET /api/automation/queue/status
 * @desc Get processing queue status
 * @access Admin
 */
router.get('/queue/status', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route POST /api/automation/queue/clear
 * @desc Clear processing queues
 * @access Admin
 */
router.post('/queue/clear', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route GET /api/automation/logs
 * @desc Get automation logs
 * @access Admin
 */
router.get('/logs', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route GET /api/automation/health
 * @desc Get system health status
 * @access Admin
 */
router.get('/health', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route GET /api/automation/metrics
 * @desc Get system metrics
 * @access Admin
 */
router.get('/metrics', authenticateUser, requireAdmin, async (req, res) => {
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
 * @route GET /api/automation/alerts
 * @desc Get recent alerts
 * @access Admin
 */
router.get('/alerts', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { limit = 50, severity } = req.query;
    
    let query = automationService.db.collection('alerts');
    
    if (severity) {
      query = query.where('severity', '==', severity);
    }
    
    query = query.orderBy('timestamp', 'desc').limit(parseInt(limit));
    
    const snapshot = await query.get();
    const alerts = snapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data()
    }));
    
    res.json({
      success: true,
      data: {
        alerts,
        count: alerts.length,
        filters: {
          limit: parseInt(limit),
          severity
        }
      }
    });
  } catch (error) {
    console.error('[ERROR] Error getting alerts:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation/config/performance-thresholds
 * @desc Update performance thresholds
 * @access Admin
 */
router.post('/config/performance-thresholds', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { thresholds } = req.body;
    
    if (!thresholds || typeof thresholds !== 'object') {
      return res.status(400).json({
        success: false,
        error: 'thresholds object is required'
      });
    }
    
    monitoringService.updatePerformanceThresholds(thresholds);
    
    res.json({
      success: true,
      message: 'Performance thresholds updated successfully',
      data: monitoringService.getMonitoringStatus()
    });
  } catch (error) {
    console.error('[ERROR] Error updating performance thresholds:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation/config/error-handling
 * @desc Update error handling configuration
 * @access Admin
 */
router.post('/config/error-handling', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { config } = req.body;
    
    if (!config || typeof config !== 'object') {
      return res.status(400).json({
        success: false,
        error: 'config object is required'
      });
    }
    
    errorHandlingService.updateConfiguration(config);
    
    res.json({
      success: true,
      message: 'Error handling configuration updated successfully',
      data: errorHandlingService.getErrorHandlingStatus()
    });
  } catch (error) {
    console.error('[ERROR] Error updating error handling configuration:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation/test/health-check
 * @desc Trigger manual health check
 * @access Admin
 */
router.post('/test/health-check', authenticateUser, requireAdmin, async (req, res) => {
  try {
    console.log('[HEALTH] Triggering manual health check...');
    
    const healthStatus = await monitoringService.performHealthCheck();
    
    res.json({
      success: true,
      message: 'Health check completed',
      data: healthStatus
    });
  } catch (error) {
    console.error('[ERROR] Error performing health check:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

/**
 * @route POST /api/automation/test/metrics-collection
 * @desc Trigger manual metrics collection
 * @access Admin
 */
router.post('/test/metrics-collection', authenticateUser, requireAdmin, async (req, res) => {
  try {
    console.log('[STATUS] Triggering manual metrics collection...');
    
    const metrics = await monitoringService.collectMetrics();
    
    res.json({
      success: true,
      message: 'Metrics collection completed',
      data: metrics
    });
  } catch (error) {
    console.error('[ERROR] Error collecting metrics:', error);
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ===== INTELLIGENT AUTOMATION ENDPOINTS =====

/**
 * @route POST /api/automation/validate-data
 * @desc Trigger comprehensive data validation and auto-fix
 * @access Admin
 */
router.post('/validate-data', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { season } = req.body;
    
    console.log('[DEBUG] Triggering comprehensive data validation...');
    const result = await automationService.triggerDataValidationAndFix(season || '2025/26');
    
    res.json({
      success: result.success,
      data: result,
      message: result.success ? 'Data validation completed' : 'Data validation failed'
    });
  } catch (error) {
    console.error('[ERROR] Error validating data:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to validate data'
    });
  }
});

/**
 * @route GET /api/automation/data-health
 * @desc Get current data health status
 * @access Admin
 */
router.get('/data-health', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const dataHealthStatus = automationService.getDataHealthStatus();
    
    res.json({
      success: true,
      data: dataHealthStatus,
      message: 'Data health status retrieved successfully'
    });
  } catch (error) {
    console.error('[ERROR] Error getting data health status:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get data health status'
    });
  }
});

/**
 * @route POST /api/automation/trigger-health-check
 * @desc Trigger manual data health check
 * @access Admin
 */
router.post('/trigger-health-check', authenticateUser, requireAdmin, async (req, res) => {
  try {
    console.log('[DEBUG] Triggering manual data health check...');
    const result = await automationService.performDataHealthCheck();
    
    res.json({
      success: true,
      data: result,
      message: 'Data health check completed'
    });
  } catch (error) {
    console.error('[ERROR] Error triggering health check:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to trigger health check'
    });
  }
});

// Mock data change detection route removed as requested

/**
 * @route POST /api/automation/clear-cache
 * @desc Clear automation cache
 * @access Admin
 */
router.post('/clear-cache', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { collection } = req.body;
    
    if (collection) {
      automationService.clearCacheForCollection(collection);
      res.json({
        success: true,
        message: `Cache cleared for collection: ${collection}`
      });
    } else {
      // Clear all cache
      automationService.cache.clear();
      res.json({
        success: true,
        message: 'All cache cleared'
      });
    }
  } catch (error) {
    console.error('[ERROR] Error clearing cache:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to clear cache'
    });
  }
});

/**
 * @route GET /api/automation/cache-stats
 * @desc Get cache statistics
 * @access Admin
 */
router.get('/cache-stats', authenticateUser, requireAdmin, async (req, res) => {
  try {
    const cacheStats = {
      size: automationService.cache.size,
      timeout: automationService.cacheTimeout,
      entries: Array.from(automationService.cache.keys())
    };
    
    res.json({
      success: true,
      data: cacheStats,
      message: 'Cache statistics retrieved successfully'
    });
  } catch (error) {
    console.error('[ERROR] Error getting cache stats:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to get cache statistics'
    });
  }
});

module.exports = router;
