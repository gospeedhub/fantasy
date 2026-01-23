const admin = require('firebase-admin');
const os = require('os');

/**
 * Server Metrics Collector Service
 * Periodically collects server metrics and stores them in memory
 * Metrics are provided via API endpoint when requested
 */
class ServerMetricsCollector {
  constructor() {
    this.intervalId = null;
    this.isCollecting = false;
    this.collectionInterval = 10000; // 10 seconds
    this.metricsHistory = []; // In-memory storage for metrics
    this.maxHistorySize = 1000; // Keep last 1000 metrics in memory
    this.currentMetric = null; // Most recent metric
  }

  /**
   * Start collecting metrics periodically
   */
  start(intervalMs = 10000) {
    if (this.isCollecting) {
      console.log('[METRICS] Already collecting metrics');
      return;
    }

    this.collectionInterval = intervalMs;
    this.isCollecting = true;
    
    // Collect immediately
    this.collectMetricsOnly();
    
    // Then collect periodically
    this.intervalId = setInterval(() => {
      this.collectMetricsOnly();
    }, this.collectionInterval);

    console.log(`[METRICS] Started collecting server metrics every ${intervalMs / 1000}s (in-memory only)`);
  }

  /**
   * Stop collecting metrics
   */
  stop() {
    if (this.intervalId) {
      clearInterval(this.intervalId);
      this.intervalId = null;
    }
    this.isCollecting = false;
    console.log('[METRICS] Stopped collecting server metrics');
  }

  /**
   * Collect current server metrics
   */
  async collectMetrics() {
    try {
      const totalMem = os.totalmem();
      const freeMem = os.freemem();
      const usedMem = totalMem - freeMem;
      const memUsagePercent = (usedMem / totalMem) * 100;
      
      const cpus = os.cpus();
      const cpuUsage = this.calculateCpuUsage(cpus);
      
      // Get process memory usage
      const processMem = process.memoryUsage();
      const heapUsagePercent = (processMem.heapUsed / processMem.heapTotal) * 100;

      const timestamp = new Date().toISOString();
      
      return {
        metricId: `metric-${Date.now()}`,
        timestamp: timestamp,
        cpuUsage: Math.round(cpuUsage * 10) / 10, // Round to 1 decimal
        memoryUsage: Math.round(memUsagePercent * 10) / 10,
        heapUsage: Math.round(heapUsagePercent * 10) / 10,
        memoryAvailable: freeMem,
        memoryTotal: totalMem,
        memoryUsed: usedMem,
        networkIn: 0, // Would need network monitoring library
        networkOut: 0, // Would need network monitoring library
        databaseQueries: 0, // Would need database query tracking
        apiResponseTime: 0, // Would need API response time tracking
        errorRate: 0, // Would need error tracking
        activeConnections: 0, // Would need connection tracking
        metadata: {
          hostname: os.hostname(),
          platform: os.platform(),
          nodeVersion: process.version,
          uptime: process.uptime(),
        },
      };
    } catch (error) {
      console.error('[METRICS] Error collecting metrics:', error);
      throw error;
    }
  }

  /**
   * Collect metrics and store in memory only
   */
  async collectMetricsOnly() {
    try {
      const metrics = await this.collectMetrics();
      
      // Store in memory
      this.currentMetric = metrics;
      this.metricsHistory.push(metrics);
      
      // Keep only last N metrics in memory
      if (this.metricsHistory.length > this.maxHistorySize) {
        this.metricsHistory = this.metricsHistory.slice(-this.maxHistorySize);
      }

      return metrics;
    } catch (error) {
      console.error('[METRICS] Error collecting metrics:', error);
    }
  }

  /**
   * Get current metric
   */
  getCurrentMetric() {
    return this.currentMetric;
  }

  /**
   * Get metrics history from memory
   */
  getMetricsHistory(limit = 100) {
    const history = this.metricsHistory.slice(-limit);
    return history;
  }

  /**
   * Calculate CPU usage percentage
   */
  calculateCpuUsage(cpus) {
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

  /**
   * Get latest metrics from memory
   */
  getLatestMetrics(limit = 100) {
    return this.getMetricsHistory(limit);
  }
}

// Singleton instance management
let serverMetricsCollectorInstance = null;

module.exports = ServerMetricsCollector;
module.exports.getInstance = () => serverMetricsCollectorInstance;
module.exports.setInstance = (instance) => {
  serverMetricsCollectorInstance = instance;
};

