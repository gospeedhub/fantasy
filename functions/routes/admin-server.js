const express = require("express");
const router = express.Router();
const os = require("os");
const admin = require("firebase-admin");
const { authenticateUser, requireAdmin } = require("../middleware/auth");

router.use(authenticateUser, requireAdmin);

// Store server start time for uptime calculation
const serverStartTime = Date.now();

/**
 * @route GET /api/admin/server/health
 * @desc Get professional system health status
 */
router.get("/health", async (req, res) => {
  try {
    const db = admin.firestore();
    const doc = await db.collection("system_health_summary").doc("latest").get();

    if (!doc.exists) {
      return res.json({
        success: true,
        data: { isHealthy: true, uptime: 100, lastCheck: new Date().toISOString(), issues: ["Observability data initializing..."] }
      });
    }

    const health = doc.data();
    
    //determine if system is functional enough to be called "Healthy"
    const healthyStatuses = ["healthy", "congested", "warning"];
    
    res.json({
      success: true,
      data: {
        isHealthy: healthyStatuses.includes(health.status),
        status: health.status,
        statusMessage: health.statusMessage || "System operational.",
        uptime: 100.0,
        lastCheck: health.lastUpdated?.toDate?.()?.toISOString() || new Date().toISOString(),
        issues: healthyStatuses.includes(health.status) ? [] : [health.statusMessage || "System performance is unstable"],
        details: health
      },
    });
  } catch (error) {
    console.error("[ADMIN SERVER] Error fetching health:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route GET /api/admin/server/metrics
 * @desc Get professional system observability metrics
 */
router.get("/metrics", async (req, res) => {
  try {
    const db = admin.firestore();
    const doc = await db.collection("system_health_summary").doc("latest").get();

    if (!doc.exists) {
      return res.status(404).json({ success: false, error: "Observability data not found" });
    }

    const health = doc.data();

    // Use literal mapping for clarity and to remove technical debt
    const metrics = {
      metricId: `observability-${Date.now()}`,
      timestamp: health.lastUpdated?.toDate?.()?.toISOString() || new Date().toISOString(),
      cpuUsage: health.cpuUsage || 0,
      memoryUsage: health.memoryUsage || 0,
      memoryAvailable: health.memoryUsageMax || 0,
      memoryTotal: 1024 * 1024 * 1024, // 1GB baseline
      networkIn: health.throughput || 0,
      networkOut: 0,
      databaseQueries: health.dependencies?.firestore?.latency || 0,
      apiResponseTime: health.p50Latency || 0,
      p95Latency: health.p95Latency || 0,
      errorRate: health.errorRate || 0,
      activeConnections: health.coldStartsDetected || 0,
      totalInvocations: health.totalInvocations24h || 0,
      metadata: {
        status: health.status,
        invocations: health.totalInvocations24h,
        mode: "Professional Observability V3",
        recentErrors: health.recentErrors || [],
        dependencies: health.dependencies || {}
      },
    };

    res.json({
      success: true,
      data: metrics,
    });
  } catch (error) {
    console.error("[ADMIN SERVER] Error fetching metrics:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});


/**
 * @route GET /api/admin/server/metrics/history
 * @desc Get professional system observability history from Firestore
 */
router.get("/metrics/history", async (req, res) => {
  try {
    const { limit = 100 } = req.query;
    const limitNum = parseInt(limit, 10);

    const db = admin.firestore();
    const snapshot = await db.collection("system_health_history")
      .orderBy("timestamp", "desc")
      .limit(limitNum)
      .get();

    const history = snapshot.docs.map(doc => {
      const health = doc.data();
      return {
        metricId: doc.id,
        timestamp: health.lastUpdated?.toDate?.()?.toISOString() || new Date().toISOString(),
        cpuUsage: health.cpuUsage || 0,
        memoryUsage: health.memoryUsage || 0,
        memoryAvailable: health.memoryUsageMax || 0,
        memoryTotal: 1024 * 1024 * 1024,
        networkIn: health.throughput || 0,
        networkOut: 0,
        databaseQueries: health.dependencies?.firestore?.latency || 0,
        apiResponseTime: health.p50Latency || 0,
        p95Latency: health.p95Latency || 0,
        errorRate: health.errorRate || 0,
        activeConnections: health.coldStartsDetected || 0,
        totalInvocations: health.totalInvocations24h || 0,
        metadata: {
          status: health.status,
          mode: "Professional Observability V3",
          dependencies: health.dependencies || {}
        },
      };
    });

    res.json({
      success: true,
      data: history,
      count: history.length,
    });
  } catch (error) {
    console.error("[ADMIN SERVER] Error fetching metrics history:", error);
    res.status(500).json({ success: false, error: error.message });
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

  cpus.forEach((cpu) => {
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


