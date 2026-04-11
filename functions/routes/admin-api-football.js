const express = require("express");
const router = express.Router();
const admin = require("firebase-admin");
const { authenticateUser, requireAdmin } = require("../middleware/auth");
const ApiFootballService = require("../services/ApiFootballService");
const PremierLeagueService = require("../services/PremierLeagueService");

router.use(authenticateUser, requireAdmin);

/**
 * @route POST /api/admin/api-football/sync/statistics
 * @desc Manually trigger full league statistics sync (admin)
 */
router.post("/sync/statistics", async (req, res) => {
  try {
    const { season } = req.body;
    const premierLeagueService = new PremierLeagueService();

    // We don't await this because it can take a long time
    premierLeagueService.syncLeagueStatistics(season).catch((err) => {
      console.error("[ADMIN-SYNC] Background league sync failed:", err);
    });

    res.json({
      success: true,
      message: "Full league statistics sync started in the background. This will take ~5-10 minutes.",
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Error starting statistics sync:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/api-football/sync/teams
 * @desc Manually trigger teams and standings sync (admin)
 */
router.post("/sync/teams", async (req, res) => {
  try {
    const premierLeagueService = new PremierLeagueService();
    
    // This is relatively fast, so we can await it
    await premierLeagueService.syncAllTeamsToFirestore();

    res.json({
      success: true,
      message: "Teams and standings synced successfully.",
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Error syncing teams:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/api-football/sync/fixtures
 * @desc Manually trigger fixtures sync (admin)
 */
router.post("/sync/fixtures", async (req, res) => {
  try {
    const { season } = req.body;
    const premierLeagueService = new PremierLeagueService();

    // Await this as it's a manageable amount of data (380 matches)
    await premierLeagueService.syncFixturesToFirestore(season);

    res.json({
      success: true,
      message: "Fixtures and match results synced successfully.",
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Error syncing fixtures:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});
/**
 * @route POST /api/admin/api-football/sync/full
 * @desc Coordinate a full system sync (Teams -> Fixtures -> Stats)
 */
router.post("/sync/full", async (req, res) => {
  try {
    const { season } = req.body;
    const premierLeagueService = new PremierLeagueService();
    
    // 1. Sync Teams & Standings (Await this as it's the foundation and fast)
    await premierLeagueService.syncAllTeamsToFirestore();
    
    // 2. Sync Fixtures (Await this so we know the schedule is in)
    await premierLeagueService.syncFixturesToFirestore(season);
    
    // 3. Sync Player Stats (Trigger in background as it takes minutes)
    premierLeagueService.syncLeagueStatistics(season).catch(err => {
      console.error("[FULL-SYNC] Background stats sync failed:", err);
    });

    res.json({
      success: true,
      message: "Full System Sync initiated. Teams and Fixtures are updated. Player statistics are syncing in the background.",
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Full sync failed:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route GET /api/admin/api-football/usage
 * @desc Get API usage statistics (admin)
 * @query startDate - ISO date string (optional, defaults to 30 days ago)
 * @query endDate - ISO date string (optional, defaults to now)
 */
router.get("/usage", async (req, res) => {
  try {
    const db = admin.firestore();

    // Get actual quota limit from ApiFootballService
    const apiFootballService = new ApiFootballService();
    const quotaLimit = apiFootballService.dailyLimit; // Get actual quota (default: 100 for free plan)

    // Parse date range from query parameters
    let startDate; let endDate;
    if (req.query.startDate && req.query.endDate) {
      startDate = new Date(req.query.startDate);
      endDate = new Date(req.query.endDate);
      // Set endDate to end of day
      endDate.setHours(23, 59, 59, 999);
    } else {
      // Default to last 30 days
      endDate = new Date();
      endDate.setHours(23, 59, 59, 999);
      startDate = new Date(endDate);
      startDate.setDate(startDate.getDate() - 30);
    }

    // Ensure startDate is at beginning of day
    startDate.setHours(0, 0, 0, 0);

    console.log(`[ADMIN API FOOTBALL] Fetching usage stats from ${startDate.toISOString()} to ${endDate.toISOString()}`);

    // Get usage logs from Firestore for the date range
    // Note: ApiFootballService logs with 'requestTime' field
    const snapshot = await db.collection("apiUsage")
      .where("requestTime", ">=", admin.firestore.Timestamp.fromDate(startDate))
      .where("requestTime", "<=", admin.firestore.Timestamp.fromDate(endDate))
      .get();

    const logs = snapshot.docs.map((doc) => doc.data());
    const successful = logs.filter((log) => log.success === true).length;
    const failed = logs.filter((log) => log.success === false).length;
    const totalRequests = logs.length;

    // Calculate quota usage using actual limit
    const quotaUsed = logs.length;
    const quotaRemaining = Math.max(0, quotaLimit - quotaUsed);

    // Calculate total cost from logs (sum of individual costs)
    const totalCost = logs.reduce((sum, log) => {
      return sum + (log.cost || 0);
    }, 0);

    // Calculate average response time (if available)
    const responseTimes = logs
      .filter((log) => log.responseTime)
      .map((log) => log.responseTime);
    const avgResponseTime = responseTimes.length > 0 ?
      responseTimes.reduce((a, b) => a + b, 0) / responseTimes.length :
      0;

    // Group by endpoint
    const requestsByEndpoint = {};
    logs.forEach((log) => {
      const endpoint = log.endpoint || "unknown";
      requestsByEndpoint[endpoint] = (requestsByEndpoint[endpoint] || 0) + 1;
    });

    // Group by method
    const requestsByMethod = {};
    logs.forEach((log) => {
      const method = log.method || "GET";
      requestsByMethod[method] = (requestsByMethod[method] || 0) + 1;
    });

    // Group by status code
    const requestsByStatusCode = {};
    logs.forEach((log) => {
      const statusCode = log.statusCode || 200;
      requestsByStatusCode[statusCode] = (requestsByStatusCode[statusCode] || 0) + 1;
    });

    const usage = {
      totalRequests: totalRequests,
      successfulRequests: successful,
      failedRequests: failed,
      quotaUsed: quotaUsed,
      quotaRemaining: quotaRemaining,
      quotaLimit: quotaLimit,
      totalCost: parseFloat(totalCost.toFixed(2)),
      averageResponseTime: Math.round(avgResponseTime),
      successRate: totalRequests > 0 ? parseFloat(((successful / totalRequests) * 100).toFixed(1)) : 0.0,
      quotaUsagePercentage: parseFloat(((quotaUsed / quotaLimit) * 100).toFixed(1)),
      requestsByEndpoint: requestsByEndpoint,
      requestsByMethod: requestsByMethod,
      requestsByStatusCode: requestsByStatusCode,
      dateRange: {
        start: startDate.toISOString(),
        end: endDate.toISOString(),
      },
      lastUpdated: new Date().toISOString(),
    };

    res.json({
      success: true,
      data: usage,
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Error fetching usage stats:", error);
    res.status(500).json({
      success: false,
      error: error.message || "Unable to fetch API usage statistics",
    });
  }
});

/**
 * @route GET /api/admin/api-football/quota
 * @desc Get API quota information
 */
router.get("/quota", async (req, res) => {
  try {
    const db = admin.firestore();
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    const snapshot = await db.collection("apiUsage")
      .where("timestamp", ">=", admin.firestore.Timestamp.fromDate(today))
      .where("timestamp", "<", admin.firestore.Timestamp.fromDate(tomorrow))
      .get();

    // Get actual quota limit from ApiFootballService
    const apiFootballService = new ApiFootballService();
    const quotaLimit = apiFootballService.dailyLimit; // Get actual quota (default: 100 for free plan)
    const quotaUsed = snapshot.size;
    const quotaRemaining = Math.max(0, quotaLimit - quotaUsed);

    // Calculate reset date (next day at midnight)
    const resetDate = new Date(tomorrow);

    res.json({
      success: true,
      data: {
        quotaUsed: quotaUsed,
        quotaLimit: quotaLimit,
        quotaRemaining: quotaRemaining,
        resetDate: resetDate.toISOString(),
      },
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Error fetching quota:", error);
    res.status(500).json({
      success: false,
      error: error.message || "Unable to fetch quota information",
    });
  }
});

/**
 * @route GET /api/admin/api-football/requests
 * @desc Get API request logs
 * @query limit - Number of logs to return (default: 100)
 * @query startDate - ISO date string (optional)
 * @query endDate - ISO date string (optional)
 */
router.get("/requests", async (req, res) => {
  try {
    const { limit = 100, startDate, endDate } = req.query;
    const db = admin.firestore();

    // ApiFootballService logs with 'requestTime' field
    let query = db.collection("apiUsage");

    // Apply date range filter if provided
    if (startDate && endDate) {
      const start = new Date(startDate);
      start.setHours(0, 0, 0, 0);
      const end = new Date(endDate);
      end.setHours(23, 59, 59, 999);

      // When filtering by requestTime, we need to orderBy the same field
      // Firestore requires where clauses before orderBy when using the same field
      query = query
        .where("requestTime", ">=", admin.firestore.Timestamp.fromDate(start))
        .where("requestTime", "<=", admin.firestore.Timestamp.fromDate(end))
        .orderBy("requestTime", "desc");
    } else {
      // No date filter, just order by requestTime
      query = query.orderBy("requestTime", "desc");
    }

    const snapshot = await query.limit(parseInt(limit, 10)).get();

    const logs = snapshot.docs.map((doc) => {
      const data = doc.data();
      // ApiFootballService uses 'requestTime' field
      const requestTime = data.requestTime;
      return {
        logId: doc.id,
        ...data,
        requestTime: requestTime?.toDate?.()?.toISOString() || requestTime,
        // Also include as 'timestamp' for model compatibility
        timestamp: requestTime?.toDate?.()?.toISOString() || requestTime,
      };
    });

    res.json({
      success: true,
      data: logs,
      count: logs.length,
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Error fetching request logs:", error);
    res.status(500).json({
      success: false,
      error: error.message || "Unable to fetch request logs",
    });
  }
});

/**
 * @route GET /api/admin/api-football/status
 * @desc Get real-time API account status directly from the provider (authoritative)
 */
router.get("/status", async (req, res) => {
  try {
    const apiFootballService = new ApiFootballService();
    const status = await apiFootballService.getApiUsageStats();

    res.json({
      success: true,
      data: status,
    });
  } catch (error) {
    console.error("[ADMIN API FOOTBALL] Error fetching real status:", error);
    res.status(500).json({
      success: false,
      error: error.message || "Unable to fetch real API status",
    });
  }
});

module.exports = router;

