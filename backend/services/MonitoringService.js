const admin = require('firebase-admin');

class MonitoringService {
  constructor() {
    this.db = admin.firestore();
    this.metrics = new Map();
    this.alerts = new Map();
    this.healthChecks = new Map();
    this.performanceThresholds = {
      maxProcessingTime: 30000, // 30 seconds
      maxQueueSize: 100,
      maxErrorRate: 0.1, // 10%
      maxMemoryUsage: 0.8 // 80%
    };
  }

  /**
   * Initialize monitoring system
   */
  initialize() {
    console.log('[INFO] MonitoringService: Initializing monitoring system...');
    
    // Start periodic health checks
    this.startHealthChecks();
    
    // Start metrics collection
    this.startMetricsCollection();
    
    // Start alert monitoring
    this.startAlertMonitoring();
    
    console.log('[SUCCESS] MonitoringService: Monitoring system initialized');
  }

  /**
   * Start periodic health checks
   */
  startHealthChecks() {
    // Health check every 30 seconds
    setInterval(() => {
      this.performHealthCheck();
    }, 30000);
    
    console.log('[HEALTH] Health checks started (every 30 seconds)');
  }

  /**
   * Start metrics collection
   */
  startMetricsCollection() {
    // Collect metrics every 60 seconds
    setInterval(() => {
      this.collectMetrics();
    }, 60000);
    
    console.log('[STATUS] Metrics collection started (every 60 seconds)');
  }

  /**
   * Start alert monitoring
   */
  startAlertMonitoring() {
    // Check alerts every 2 minutes
    setInterval(() => {
      this.checkAlerts();
    }, 120000);
    
    console.log('[ALERT] Alert monitoring started (every 2 minutes)');
  }

  /**
   * Perform comprehensive health check
   */
  async performHealthCheck() {
    try {
      console.log('[HEALTH] Performing health check...');
      
      const healthStatus = {
        timestamp: new Date().toISOString(),
        services: {},
        overall: 'healthy'
      };
      
      // Check Firebase connectivity
      healthStatus.services.firebase = await this.checkFirebaseHealth();
      
      // Check automation services
      healthStatus.services.automation = await this.checkAutomationHealth();
      
      // Check data change listeners
      healthStatus.services.listeners = await this.checkListenersHealth();
      
      // Check processing queues
      healthStatus.services.queues = await this.checkQueuesHealth();
      
      // Check memory usage
      healthStatus.services.memory = await this.checkMemoryHealth();
      
      // Determine overall health
      const unhealthyServices = Object.values(healthStatus.services)
        .filter(service => service.status !== 'healthy');
      
      if (unhealthyServices.length > 0) {
        healthStatus.overall = 'degraded';
      }
      
      if (unhealthyServices.some(service => service.status === 'critical')) {
        healthStatus.overall = 'critical';
      }
      
      // Store health status
      await this.storeHealthStatus(healthStatus);
      
      // Trigger alerts if needed
      if (healthStatus.overall !== 'healthy') {
        await this.triggerHealthAlert(healthStatus);
      }
      
      console.log(`[HEALTH] Health check completed: ${healthStatus.overall}`);
      
      return healthStatus;
    } catch (error) {
      console.error('[ERROR] Health check failed:', error);
      
      // Log critical health check failure
      await this.logCriticalEvent('health_check_failure', {
        error: error.message,
        timestamp: new Date().toISOString()
      });
      
      return {
        timestamp: new Date().toISOString(),
        overall: 'critical',
        error: error.message
      };
    }
  }

  /**
   * Check Firebase health
   */
  async checkFirebaseHealth() {
    try {
      const startTime = Date.now();
      
      // Test Firestore connectivity
      await this.db.collection('health_checks').doc('test').set({
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        test: 'connectivity'
      });
      
      const responseTime = Date.now() - startTime;
      
      return {
        status: 'healthy',
        responseTime,
        message: 'Firebase connection successful'
      };
    } catch (error) {
      return {
        status: 'critical',
        error: error.message,
        message: 'Firebase connection failed'
      };
    }
  }

  /**
   * Check automation services health
   */
  async checkAutomationHealth() {
    try {
      // Check if automation service is running
      const AutomationService = require('./AutomationService');
      const automationService = new AutomationService();
      
      const status = automationService.getAutomationStatus();
      
      if (!status.isRunning) {
        return {
          status: 'critical',
          message: 'Automation service not running'
        };
      }
      
      if (!status.realTimeEnabled) {
        return {
          status: 'degraded',
          message: 'Real-time processing disabled'
        };
      }
      
      return {
        status: 'healthy',
        message: 'Automation service running normally'
      };
    } catch (error) {
      return {
        status: 'critical',
        error: error.message,
        message: 'Automation service check failed'
      };
    }
  }

  /**
   * Check data change listeners health
   */
  async checkListenersHealth() {
    try {
      const DataChangeListenerService = require('./DataChangeListenerService');
      const listenerService = new DataChangeListenerService();
      
      const status = listenerService.getStatus();
      
      if (!status.isRunning) {
        return {
          status: 'critical',
          message: 'Data change listeners not running'
        };
      }
      
      if (status.activeListeners.length === 0) {
        return {
          status: 'critical',
          message: 'No active listeners'
        };
      }
      
      return {
        status: 'healthy',
        message: `${status.activeListeners.length} listeners active`
      };
    } catch (error) {
      return {
        status: 'critical',
        error: error.message,
        message: 'Listener health check failed'
      };
    }
  }

  /**
   * Check processing queues health
   */
  async checkQueuesHealth() {
    try {
      const DataChangeListenerService = require('./DataChangeListenerService');
      const RealTimeScoringService = require('./RealTimeScoringService');
      
      const listenerService = new DataChangeListenerService();
      const scoringService = new RealTimeScoringService();
      
      const listenerQueue = listenerService.getProcessingQueueStatus();
      const scoringQueue = scoringService.getProcessingQueueStatus();
      
      const totalQueueSize = listenerQueue.queueSize + scoringQueue.queueSize;
      
      if (totalQueueSize > this.performanceThresholds.maxQueueSize) {
        return {
          status: 'degraded',
          message: `Processing queue overloaded: ${totalQueueSize} items`,
          queueSize: totalQueueSize
        };
      }
      
      return {
        status: 'healthy',
        message: `Processing queues normal: ${totalQueueSize} items`,
        queueSize: totalQueueSize
      };
    } catch (error) {
      return {
        status: 'critical',
        error: error.message,
        message: 'Queue health check failed'
      };
    }
  }

  /**
   * Check memory health
   */
  async checkMemoryHealth() {
    try {
      const memUsage = process.memoryUsage();
      const memoryUsagePercent = memUsage.heapUsed / memUsage.heapTotal;
      
      if (memoryUsagePercent > this.performanceThresholds.maxMemoryUsage) {
        return {
          status: 'degraded',
          message: `High memory usage: ${(memoryUsagePercent * 100).toFixed(1)}%`,
          memoryUsage: memoryUsagePercent
        };
      }
      
      return {
        status: 'healthy',
        message: `Memory usage normal: ${(memoryUsagePercent * 100).toFixed(1)}%`,
        memoryUsage: memoryUsagePercent
      };
    } catch (error) {
      return {
        status: 'critical',
        error: error.message,
        message: 'Memory health check failed'
      };
    }
  }

  /**
   * Collect system metrics
   */
  async collectMetrics() {
    try {
      console.log('[STATUS] Collecting system metrics...');
      
      const metrics = {
        timestamp: new Date().toISOString(),
        system: await this.collectSystemMetrics(),
        automation: await this.collectAutomationMetrics(),
        performance: await this.collectPerformanceMetrics()
      };
      
      // Store metrics
      await this.storeMetrics(metrics);
      
      // Update internal metrics
      this.updateInternalMetrics(metrics);
      
      console.log('[STATUS] System metrics collected');
      
      return metrics;
    } catch (error) {
      console.error('[ERROR] Error collecting metrics:', error);
    }
  }

  /**
   * Collect system metrics
   */
  async collectSystemMetrics() {
    const memUsage = process.memoryUsage();
    const cpuUsage = process.cpuUsage();
    
    return {
      memory: {
        heapUsed: memUsage.heapUsed,
        heapTotal: memUsage.heapTotal,
        external: memUsage.external,
        rss: memUsage.rss
      },
      cpu: {
        user: cpuUsage.user,
        system: cpuUsage.system
      },
      uptime: process.uptime(),
      nodeVersion: process.version,
      platform: process.platform
    };
  }

  /**
   * Collect automation metrics
   */
  async collectAutomationMetrics() {
    try {
      // Get automation logs from last hour
      const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000);
      const logsSnapshot = await this.db
        .collection('automationLogs')
        .where('timestamp', '>=', oneHourAgo)
        .get();
      
      const logs = logsSnapshot.docs.map(doc => doc.data());
      
      // Calculate metrics
      const totalEvents = logs.length;
      const errorEvents = logs.filter(log => log.status === 'error').length;
      const successEvents = logs.filter(log => log.status === 'completed').length;
      const errorRate = totalEvents > 0 ? errorEvents / totalEvents : 0;
      
      // Group by event type
      const eventTypes = {};
      logs.forEach(log => {
        eventTypes[log.eventType] = (eventTypes[log.eventType] || 0) + 1;
      });
      
      return {
        totalEvents,
        errorEvents,
        successEvents,
        errorRate,
        eventTypes,
        timeRange: '1 hour'
      };
    } catch (error) {
      console.error('[ERROR] Error collecting automation metrics:', error);
      return {
        totalEvents: 0,
        errorEvents: 0,
        successEvents: 0,
        errorRate: 0,
        eventTypes: {},
        error: error.message
      };
    }
  }

  /**
   * Collect performance metrics
   */
  async collectPerformanceMetrics() {
    try {
      // Get processing times from recent logs
      const recentLogs = await this.db
        .collection('automationLogs')
        .where('timestamp', '>=', new Date(Date.now() - 30 * 60 * 1000))
        .orderBy('timestamp', 'desc')
        .limit(100)
        .get();
      
      const processingTimes = [];
      recentLogs.forEach(doc => {
        const data = doc.data();
        if (data.data && data.data.duration) {
          processingTimes.push(data.data.duration);
        }
      });
      
      const avgProcessingTime = processingTimes.length > 0 
        ? processingTimes.reduce((sum, time) => sum + time, 0) / processingTimes.length 
        : 0;
      
      const maxProcessingTime = processingTimes.length > 0 
        ? Math.max(...processingTimes) 
        : 0;
      
      return {
        avgProcessingTime,
        maxProcessingTime,
        sampleSize: processingTimes.length,
        timeRange: '30 minutes'
      };
    } catch (error) {
      console.error('[ERROR] Error collecting performance metrics:', error);
      return {
        avgProcessingTime: 0,
        maxProcessingTime: 0,
        sampleSize: 0,
        error: error.message
      };
    }
  }

  /**
   * Check for alerts
   */
  async checkAlerts() {
    try {
      console.log('[ALERT] Checking for alerts...');
      
      const alerts = [];
      
      // Check error rate alert
      const errorRateAlert = await this.checkErrorRateAlert();
      if (errorRateAlert) alerts.push(errorRateAlert);
      
      // Check processing time alert
      const processingTimeAlert = await this.checkProcessingTimeAlert();
      if (processingTimeAlert) alerts.push(processingTimeAlert);
      
      // Check queue size alert
      const queueSizeAlert = await this.checkQueueSizeAlert();
      if (queueSizeAlert) alerts.push(queueSizeAlert);
      
      // Check memory usage alert
      const memoryAlert = await this.checkMemoryUsageAlert();
      if (memoryAlert) alerts.push(memoryAlert);
      
      // Process alerts
      for (const alert of alerts) {
        await this.processAlert(alert);
      }
      
      if (alerts.length > 0) {
        console.log(`[ALERT] ${alerts.length} alerts triggered`);
      }
      
      return alerts;
    } catch (error) {
      console.error('[ERROR] Error checking alerts:', error);
    }
  }

  /**
   * Check error rate alert
   */
  async checkErrorRateAlert() {
    try {
      const metrics = this.metrics.get('automation') || {};
      const errorRate = metrics.errorRate || 0;
      
      if (errorRate > this.performanceThresholds.maxErrorRate) {
        return {
          type: 'error_rate_high',
          severity: 'warning',
          message: `Error rate is ${(errorRate * 100).toFixed(1)}%, exceeding threshold of ${(this.performanceThresholds.maxErrorRate * 100)}%`,
          value: errorRate,
          threshold: this.performanceThresholds.maxErrorRate,
          timestamp: new Date().toISOString()
        };
      }
      
      return null;
    } catch (error) {
      console.error('[ERROR] Error checking error rate alert:', error);
      return null;
    }
  }

  /**
   * Check processing time alert
   */
  async checkProcessingTimeAlert() {
    try {
      const metrics = this.metrics.get('performance') || {};
      const avgProcessingTime = metrics.avgProcessingTime || 0;
      
      if (avgProcessingTime > this.performanceThresholds.maxProcessingTime) {
        return {
          type: 'processing_time_high',
          severity: 'warning',
          message: `Average processing time is ${avgProcessingTime}ms, exceeding threshold of ${this.performanceThresholds.maxProcessingTime}ms`,
          value: avgProcessingTime,
          threshold: this.performanceThresholds.maxProcessingTime,
          timestamp: new Date().toISOString()
        };
      }
      
      return null;
    } catch (error) {
      console.error('[ERROR] Error checking processing time alert:', error);
      return null;
    }
  }

  /**
   * Check queue size alert
   */
  async checkQueueSizeAlert() {
    try {
      const DataChangeListenerService = require('./DataChangeListenerService');
      const RealTimeScoringService = require('./RealTimeScoringService');
      
      const listenerService = new DataChangeListenerService();
      const scoringService = new RealTimeScoringService();
      
      const listenerQueue = listenerService.getProcessingQueueStatus();
      const scoringQueue = scoringService.getProcessingQueueStatus();
      
      const totalQueueSize = listenerQueue.queueSize + scoringQueue.queueSize;
      
      if (totalQueueSize > this.performanceThresholds.maxQueueSize) {
        return {
          type: 'queue_size_high',
          severity: 'critical',
          message: `Processing queue size is ${totalQueueSize}, exceeding threshold of ${this.performanceThresholds.maxQueueSize}`,
          value: totalQueueSize,
          threshold: this.performanceThresholds.maxQueueSize,
          timestamp: new Date().toISOString()
        };
      }
      
      return null;
    } catch (error) {
      console.error('[ERROR] Error checking queue size alert:', error);
      return null;
    }
  }

  /**
   * Check memory usage alert
   */
  async checkMemoryUsageAlert() {
    try {
      const memUsage = process.memoryUsage();
      const memoryUsagePercent = memUsage.heapUsed / memUsage.heapTotal;
      
      if (memoryUsagePercent > this.performanceThresholds.maxMemoryUsage) {
        return {
          type: 'memory_usage_high',
          severity: 'warning',
          message: `Memory usage is ${(memoryUsagePercent * 100).toFixed(1)}%, exceeding threshold of ${(this.performanceThresholds.maxMemoryUsage * 100)}%`,
          value: memoryUsagePercent,
          threshold: this.performanceThresholds.maxMemoryUsage,
          timestamp: new Date().toISOString()
        };
      }
      
      return null;
    } catch (error) {
      console.error('[ERROR] Error checking memory usage alert:', error);
      return null;
    }
  }

  /**
   * Process alert
   */
  async processAlert(alert) {
    try {
      console.log(`[ALERT] Processing alert: ${alert.type} - ${alert.message}`);
      
      // Store alert
      await this.storeAlert(alert);
      
      // Log critical event
      if (alert.severity === 'critical') {
        await this.logCriticalEvent('critical_alert', alert);
      }
      
      // Send notification (implement based on your notification system)
      await this.sendNotification(alert);
      
    } catch (error) {
      console.error('[ERROR] Error processing alert:', error);
    }
  }

  /**
   * Store health status
   */
  async storeHealthStatus(healthStatus) {
    try {
      await this.db
        .collection('health_status')
        .doc(healthStatus.timestamp)
        .set(healthStatus);
    } catch (error) {
      console.error('[ERROR] Error storing health status:', error);
    }
  }

  /**
   * Store metrics
   */
  async storeMetrics(metrics) {
    try {
      await this.db
        .collection('system_metrics')
        .doc(metrics.timestamp)
        .set(metrics);
    } catch (error) {
      console.error('[ERROR] Error storing metrics:', error);
    }
  }

  /**
   * Store alert
   */
  async storeAlert(alert) {
    try {
      await this.db
        .collection('alerts')
        .add(alert);
    } catch (error) {
      console.error('[ERROR] Error storing alert:', error);
    }
  }

  /**
   * Log critical event
   */
  async logCriticalEvent(eventType, data) {
    try {
      const logEntry = {
        eventType,
        data,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        status: 'critical',
        source: 'MonitoringService'
      };

      await this.db
        .collection('automationLogs')
        .add(logEntry);
    } catch (error) {
      console.error('[ERROR] Error logging critical event:', error);
    }
  }

  /**
   * Send notification
   */
  async sendNotification(alert) {
    // Implement notification logic based on your system
    // This could be email, Slack, Discord, etc.
    console.log(`📧 Notification sent for alert: ${alert.type}`);
  }

  /**
   * Update internal metrics
   */
  updateInternalMetrics(metrics) {
    this.metrics.set('system', metrics.system);
    this.metrics.set('automation', metrics.automation);
    this.metrics.set('performance', metrics.performance);
  }

  /**
   * Trigger health alert
   */
  async triggerHealthAlert(healthStatus) {
    const alert = {
      type: 'health_check_failed',
      severity: healthStatus.overall === 'critical' ? 'critical' : 'warning',
      message: `System health is ${healthStatus.overall}`,
      data: healthStatus,
      timestamp: new Date().toISOString()
    };
    
    await this.processAlert(alert);
  }

  /**
   * Get monitoring status
   */
  getMonitoringStatus() {
    return {
      metrics: Object.fromEntries(this.metrics),
      performanceThresholds: this.performanceThresholds,
      timestamp: new Date().toISOString()
    };
  }

  /**
   * Update performance thresholds
   */
  updatePerformanceThresholds(thresholds) {
    this.performanceThresholds = { ...this.performanceThresholds, ...thresholds };
    console.log('[SETTINGS] Performance thresholds updated:', this.performanceThresholds);
  }
}

module.exports = MonitoringService;
