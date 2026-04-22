const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const TelemetryService = require("./TelemetryService");
const CloudMonitoringService = require("./CloudMonitoringService");

/**
 * SystemHealthAggregator
 * Aggregates application telemetry and native GCP metrics into a dashboard format.
 */
class SystemHealthAggregator {
  constructor() {
    this.db = admin.firestore();
    this.logger = {
      info: (msg) => console.log(`[AGGREGATOR] ${msg}`),
      error: (msg) => console.error(`[AGGREGATOR ERROR] ${msg}`),
    };
  }

  /**
   * Run the full aggregation cycle.
   */
  async runAggregation() {
    this.logger.info("Starting system health aggregation cycle...");

    try {
      const startTime = Date.now();
      const recentWindow = new Date(Date.now() - 15 * 60 * 1000); // 15-minute window for active health

      // 1. Fetch application telemetry logs
      const telemetrySnapshot = await this.db.collection("system_telemetry_logs")
        .where("timestamp", ">=", recentWindow)
        .orderBy("timestamp", "desc")
        .limit(5000)
        .get();

      const logs = telemetrySnapshot.docs.map(doc => doc.data());
      
      // 2. Fetch system metrics and native logs
      const [invocations, memory, coldStarts, cpu, gcpMetrics, nativeErrors] = await Promise.all([
        CloudMonitoringService.getInvocationCounts(24),
        CloudMonitoringService.getMemoryUsage(),
        CloudMonitoringService.getColdStartTendency(),
        CloudMonitoringService.getCpuUsage(),
        CloudMonitoringService.getGlobalExecutionSummary(0.25), // 15-minute summary
        CloudMonitoringService.getRecentNativeErrors(20)
      ]);

      const appMetrics = this.calculateAppStats(logs);
      
      // 3. Set metrics from available sources
      let p50 = 0;
      let p95 = 0;
      let errorRate = 0;
      const totalInvocations24h = invocations.totalCount;

      if (gcpMetrics && gcpMetrics.dataPoints > 0) {
        this.logger.info("SOURCE: Native GCP Metrics (High Accuracy)");
        p50 = gcpMetrics.p50;
        p95 = gcpMetrics.p95;
        errorRate = gcpMetrics.errorRate;
      } else {
        this.logger.info("SOURCE: Sampled Telemetry Logs (Fallback)");
        p50 = appMetrics.p50;
        p95 = appMetrics.p95;
        errorRate = appMetrics.errorRate;
      }

      this.logger.info(`FINAL METRICS | Latency: ${p50}ms (p50) / ${p95}ms (p95) | Error Rate: ${errorRate}%`);
      this.logger.info(`TRAFFIC | 15m Tracker: ${gcpMetrics?.totalInvocations || "N/A"} | 24h Total: ${totalInvocations24h}`);

      // 4. Extract and merge recent error logs
      const applicationErrors = logs
        .filter(l => l.isError)
        .map(l => ({
          source: "Application",
          functionName: l.path || "API",
          error: l.error || l.message || "Request failed",
          timestamp: l.timestamp?.toDate?.()?.toISOString() || new Date(l.timestamp).toISOString()
        }));

      const nativeErrorLogs = (nativeErrors || []).map(l => ({
        source: "Native (GCP)",
        functionName: l.functionName,
        error: l.message,
        timestamp: new Date(l.timestamp).toISOString()
      }));

      // Combine and sort by newest first
      const allRecentErrors = [...applicationErrors, ...nativeErrorLogs]
        .sort((a, b) => new Date(b.timestamp) - new Date(a.timestamp))
        .slice(0, 25); // Keep top 25 for deep observation

      // Log detailed error summary to console for observation
      if (allRecentErrors.length > 0) {
        this.logger.info(`--- RECENT ERRORS DETECTED (${allRecentErrors.length}) ---`);
        allRecentErrors.forEach((err, idx) => {
          this.logger.info(`[${idx + 1}] SOURCE: ${err.source} | FUNC: ${err.functionName} | ERROR: ${err.error.substring(0, 200)}`);
        });
        this.logger.info(`---------------------------------------`);
      } else {
        this.logger.info("No errors detected in the last 15 minutes.");
      }

      // 5. Check dependencies
      const dependencies = await this.checkDependencies();

      // 6. Generate health summary
      const { status, message } = this.determineSystemHealth({ p50, p95, errorRate }, dependencies);
      
      const healthSummary = {
        status: status,
        statusMessage: message,
        p50Latency: p50,
        p95Latency: p95,
        errorRate: errorRate,
        recentErrors: allRecentErrors, 
        throughput: totalInvocations24h / (24 * 60), // Avg per minute over 24h
        totalInvocations24h: totalInvocations24h,
        cpuUsage: cpu,
        memoryUsageMax: memory,
        coldStartsDetected: coldStarts,
        dependencies: dependencies,
        lastUpdated: FieldValue.serverTimestamp(),
        aggregationDuration: Date.now() - startTime
      };

      // 7. Persist for Admin Panel
      await this.db.collection("system_health_summary").doc("latest").set(healthSummary);

      // Store history for charts
      await this.db.collection("system_health_history").add({
        ...healthSummary,
        timestamp: FieldValue.serverTimestamp()
      });

      this.logger.info(`Aggregation completed. Status: ${status}`);
      return healthSummary;
    } catch (error) {
      this.logger.error(`Aggregation failed: ${error.message}`);
      throw error;
    }
  }

  /**
   * Calculate latency and error stats from logs.
   */
  calculateAppStats(logs) {
    if (logs.length === 0) {
      return { p50: 0, p95: 0, errorRate: 0 };
    }

    const durations = logs.map(l => l.duration).sort((a, b) => a - b);
    const errors = logs.filter(l => l.isError).length;

    return {
      p50: durations[Math.floor(durations.length * 0.5)] || 0,
      p95: durations[Math.floor(durations.length * 0.95)] || 0,
      errorRate: parseFloat(((errors / logs.length) * 100).toFixed(2))
    };
  }

  /**
   * Check connection status of dependencies.
   */
  async checkDependencies() {
    const [firestore, fcm, pubsub] = await Promise.all([
      this.checkFirestoreHealth(),
      this.checkFCMHealth(),
      this.checkPubSubHealth()
    ]);

    return { firestore, fcm, pubsub };
  }

  async checkFirestoreHealth() {
    let status = "healthy";
    let latency = 0;
    try {
      const pingStart = Date.now();
      await this.db.collection("_internal_health").doc("ping").set({ 
        lastPing: Date.now(),
        presence_source: "SystemHealthAggregator" 
      });
      latency = Date.now() - pingStart;
    } catch (e) {
      status = "unstable";
    }
    return { status, latency };
  }

  async checkFCMHealth() {
    let status = "healthy";
    let latency = 0;
    const pingStart = Date.now();
    try {
      await admin.messaging().send({
        token: 'fake-token-for-health-check',
        data: { health: 'ping' }
      }, true);
      latency = Date.now() - pingStart;
    } catch (e) {
      latency = Date.now() - pingStart;
      if (e.code === 'messaging/invalid-argument' || e.code === 'messaging/registration-token-not-registered') {
        status = "healthy";
      } else {
        status = "unstable";
      }
    }
    return { status, latency };
  }

  async checkPubSubHealth() {
    let status = "healthy";
    let latency = 0;
    try {
      const { PubSub } = require('@google-cloud/pubsub');
      const pubsub = new PubSub();
      const pingStart = Date.now();
      // List topics to verify service reachability.
      await pubsub.getTopics({ pageSize: 1 });
      latency = Date.now() - pingStart;
    } catch (e) {
      status = "unstable";
    }
    return { status, latency };
  }

  /**
   * Determine overall system health state.
   */
  determineSystemHealth(metrics, deps) {
    let status = "healthy";
    let message = "All systems operational within normal operation.";

    // 1. Check database status
    if (deps.firestore.status !== "healthy") {
      return { 
        status: "down", 
        message: "Major database connection failure or severe degradation." 
      };
    }

    // 2. Check error rates
    if (metrics.errorRate > 10) {
      status = "unstable";
      message = "High error rate detected. System reliability is compromised.";
    } else if (metrics.errorRate > 3) {
      status = "degraded";
      message = "Elevated error rate detected. Monitoring closely.";
    } else if (metrics.errorRate > 1) {
      status = "warning";
      message = "Minor uptick in request failures.";
    }

    // 3. Check latency thresholds
    if (metrics.p95 > 4000) {
      if (status === "healthy" || status === "warning") {
        status = "congested";
        message = "Heavy performance lag detected. Functional but very slow.";
      }
    } else if (metrics.p95 > 2000) {
      if (status === "healthy") {
        status = "congested";
        message = "Performance congestion detected. System is slow.";
      }
    }

    // 4. Check background service status
    if (deps.fcm.status !== "healthy" || deps.pubsub.status !== "healthy") {
      if (status === "healthy" || status === "congested") {
        status = "warning";
        message = "Core API is healthy, but some background features are delayed.";
      }
    }

    return { status, message };
  }
}

module.exports = new SystemHealthAggregator();
