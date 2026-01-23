const express = require('express');
const router = express.Router();
const os = require('os');
const { authenticateUser, requireAdmin } = require('../middleware/auth');

router.use(authenticateUser, requireAdmin);

// Store server start time for uptime calculation
const serverStartTime = Date.now();

/**
 * @route GET /api/admin/server/health
 * @desc Get server health status
 */
router.get('/health', async (req, res) => {
  try {
    const uptimeSeconds = Math.floor((Date.now() - serverStartTime) / 1000);
    const uptimeHours = uptimeSeconds / 3600;
    const uptimePercentage = Math.min(99.99, 100 - (uptimeHours / 1000)); // Simple calculation
    
    const health = {
      isHealthy: true,
      uptime: uptimePercentage,
      lastCheck: new Date().toISOString(),
      issues: [],
      details: {
        serverUptime: uptimeSeconds,
        serverUptimeFormatted: formatUptime(uptimeSeconds),
        nodeVersion: process.version,
        platform: os.platform(),
        arch: os.arch(),
        region: process.env.REGION || 'local',
      },
    };
    
    res.json({
      success: true,
      data: health,
    });
  } catch (error) {
    console.error('[ADMIN SERVER] Error fetching server health:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch server health',
    });
  }
});

/**
 * @route GET /api/admin/server/metrics
 * @desc Get current server metrics from memory
 */
router.get('/metrics', async (req, res) => {
  try {
    // Get metrics from ServerMetricsCollector if available
    let metrics = null;
    try {
      const ServerMetricsCollector = require('../services/ServerMetricsCollector');
      const metricsCollector = ServerMetricsCollector.getInstance ? ServerMetricsCollector.getInstance() : null;
      
      if (metricsCollector) {
        metrics = metricsCollector.getCurrentMetric();
      }
    } catch (err) {
      // Metrics collector not available, fall through to direct calculation
    }
    
    // Fallback to direct calculation if collector not available
    if (!metrics) {
      const totalMem = os.totalmem();
      const freeMem = os.freemem();
      const usedMem = totalMem - freeMem;
      const memUsagePercent = (usedMem / totalMem) * 100;
      
      const cpus = os.cpus();
      const cpuUsage = calculateCpuUsage(cpus);
      
      metrics = {
        metricId: `metric-${Date.now()}`,
        timestamp: new Date().toISOString(),
        cpuUsage: cpuUsage,
        memoryUsage: memUsagePercent,
        memoryAvailable: freeMem,
        memoryTotal: totalMem,
        networkIn: 0,
        networkOut: 0,
        databaseQueries: 0,
        apiResponseTime: 0,
        errorRate: 0,
        activeConnections: 0,
        metadata: {
          hostname: os.hostname(),
          platform: os.platform(),
          nodeVersion: process.version,
        },
      };
    }
    
    res.json({
      success: true,
      data: metrics,
    });
  } catch (error) {
    console.error('[ADMIN SERVER] Error fetching server metrics:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch server metrics',
    });
  }
});

/**
 * @route GET /api/admin/server/metrics/history
 * @desc Get server metrics history from memory
 */
router.get('/metrics/history', async (req, res) => {
  try {
    const { limit = 100 } = req.query;
    const limitNum = parseInt(limit, 10);
    
    // Get metrics from ServerMetricsCollector if available
    let metrics = [];
    try {
      const ServerMetricsCollector = require('../services/ServerMetricsCollector');
      const metricsCollector = ServerMetricsCollector.getInstance ? ServerMetricsCollector.getInstance() : null;
      
      if (metricsCollector) {
        metrics = metricsCollector.getMetricsHistory(limitNum);
      }
    } catch (err) {
      // Metrics collector not available, fall through to direct calculation
    }
    
    // Fallback to current metrics if collector not available
    if (metrics.length === 0) {
      const totalMem = os.totalmem();
      const freeMem = os.freemem();
      const usedMem = totalMem - freeMem;
      const memUsagePercent = (usedMem / totalMem) * 100;
      
      const cpus = os.cpus();
      const cpuUsage = calculateCpuUsage(cpus);
      
      metrics = [{
        metricId: `metric-${Date.now()}`,
        timestamp: new Date().toISOString(),
        cpuUsage: cpuUsage,
        memoryUsage: memUsagePercent,
        memoryAvailable: freeMem,
        memoryTotal: totalMem,
        networkIn: 0,
        networkOut: 0,
        databaseQueries: 0,
        apiResponseTime: 0,
        errorRate: 0,
        activeConnections: 0,
        metadata: {
          hostname: os.hostname(),
          platform: os.platform(),
        },
      }];
    }
    
    res.json({
      success: true,
      data: metrics,
      count: metrics.length,
    });
  } catch (error) {
    console.error('[ADMIN SERVER] Error fetching metrics history:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch metrics history',
    });
  }
});

function formatUptime(seconds) {
  const days = Math.floor(seconds / 86400);
  const hours = Math.floor((seconds % 86400) / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  return `${days}d ${hours}h ${minutes}m`;
}

function calculateCpuUsage(cpus) {
  // Simple CPU usage calculation
  // In production, you'd want to track CPU usage over time
  let totalIdle = 0;
  let totalTick = 0;
  
  cpus.forEach(cpu => {
    for (const type in cpu.times) {
      totalTick += cpu.times[type];
    }
    totalIdle += cpu.times.idle;
  });
  
  const idle = totalIdle / cpus.length;
  const total = totalTick / cpus.length;
  const usage = 100 - ~~(100 * idle / total);
  
  return Math.max(0, Math.min(100, usage));
}

module.exports = router;


