const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const TelemetryService = require("./TelemetryService");
const CloudMonitoringService = require("./CloudMonitoringService");

/**
 * SystemHealthAggregator
 * The "Intelligence Center" for the observability suite.
 * Aggregates app-level telemetry and native GCP metrics into a professional dashboard format.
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
   * Run the full aggregation cycle
   * Usually called by a cron job every 5-15 minutes
   */
  async runAggregation() {
    this.logger.info("Starting system health aggregation cycle...");

    try {
      const startTime = Date.now();
      const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000);

      // 1. Fetch App-Level Telemetry from Firestore with limit to prevent OOM
      const telemetrySnapshot = await this.db.collection("system_telemetry_logs")
        .where("timestamp", ">=", oneHourAgo)
        .orderBy("timestamp", "desc") // Ensure we get the latest events first
        .limit(5000) // Safety boundary for high concurrency (1M users)
        .get();

      const logs = telemetrySnapshot.docs.map(doc => doc.data());
      const appMetrics = this.calculateAppStats(logs);

      // 1b. Harvest Last 10 Errors (The "Truth Feed") from the ALREADY SORTED logs
      const recentErrors = logs
        .filter(l => l.isError)
        .slice(0, 10)
        .map(l => ({
          path: l.path,
          error: l.error || "Request failed",
          timestamp: l.timestamp?.toDate?.()?.toISOString() || new Date().toISOString()
        }));

      // 2. Fetch Native GCP Metrics
      const [invocations, memory, coldStarts, cpu] = await Promise.all([
        CloudMonitoringService.getInvocationCounts(24),
        CloudMonitoringService.getMemoryUsage(),
        CloudMonitoringService.getColdStartTendency(),
        CloudMonitoringService.getCpuUsage()
      ]);

      // 3. Deep Dependencies Ping
      const dependencies = await this.checkDependencies();

      // 4. Construct the Final "Truth"
      const { status, message } = this.determineSystemHealth(appMetrics, dependencies);
      
      const healthSummary = {
        status: status,
        statusMessage: message,
        p50Latency: appMetrics.p50,
        p95Latency: appMetrics.p95,
        errorRate: appMetrics.errorRate,
        recentErrors: recentErrors, 
        throughput: invocations.totalCount / (24 * 60), // Avg per minute over 24h
        totalInvocations24h: invocations.totalCount,
        cpuUsage: cpu,
        memoryUsageMax: memory,
        coldStartsDetected: coldStarts,
        dependencies: dependencies,
        lastUpdated: FieldValue.serverTimestamp(),
        aggregationDuration: Date.now() - startTime
      };

      // 5. Persist the state for the Admin Panel
      await this.db.collection("system_health_summary").doc("latest").set(healthSummary);

      // Also store history for charts (Time-series)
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
   * Calculate P50, P95 and Error Rate from raw logs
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
   * Check "Vitals" of the ecosystem
   */
  async checkDependencies() {
    // Run pings in parallel for performance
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
      // Use dryRun to verify project connectivity and API responsiveness
      // without actually delivering a message.
      await admin.messaging().send({
        token: 'fake-token-for-health-check',
        data: { health: 'ping' }
      }, true); // dryRun = true
      latency = Date.now() - pingStart;
    } catch (e) {
      // We expect "registration-token-not-registered" for a fake token.
      // If we get that, the API is ALIVE. If we get anything else (timeout, 5xx), it's degraded.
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
      // Just list topics (limited) to check service reachability
      await pubsub.getTopics({ pageSize: 1 });
      latency = Date.now() - pingStart;
    } catch (e) {
      status = "unstable";
    }
    return { status, latency };
  }

  /**
   * Determine overall system health using weighted scores and descriptive states.
   */
  determineSystemHealth(metrics, deps) {
    let status = "healthy";
    let message = "All systems operational within normal boundaries.";

    // 1. Check Core Dependencies (Critical)
    if (deps.firestore.status !== "healthy") {
      return { 
        status: "down", 
        message: "Critical: Database connection lost or severely degraded." 
      };
    }

    // 2. Check Errors (Stability)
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

    // 3. Check Latency (Performance)
    // We decoupled "unstable" from latency. If errors are low but speed is low, it's "congested".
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

    // 4. Secondary Dependencies (FCM, PubSub)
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
