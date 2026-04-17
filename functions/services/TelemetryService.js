const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");

/**
 * TelemetryService
 * Handles professional application-level performance tracking.
 * Uses sampling to ensure high scalability for up to 1,000,000 users.
 */
class TelemetryService {
  constructor() {
    this.db = admin.firestore();
    this.collectionName = "system_telemetry_logs";
    // Default sampling rate of 1% for high scale (1M users)
    // Adjust to 0.1 (10%) for lower traffic to get more granular data
    this.samplingRate = 0.05; 
  }

  /**
   * Record a professional telemetry data point
   * @param {Object} data - Metric data: { path, method, duration, statusCode, isCron }
   */
  async recordMetric(data) {
    try {
      // Deterministic sampling
      if (Math.random() > this.samplingRate) {
        return;
      }

      const logEntry = {
        timestamp: FieldValue.serverTimestamp(),
        path: data.path || "unknown",
        method: data.method || "unknown",
        duration: data.duration || 0,
        statusCode: data.statusCode || 200,
        error: data.error || null,
        isError: data.statusCode >= 400,
        isCron: !!data.isCron,
        // Add expiration for auto-cleanup (TTL) - 48 hours retention
        expiresAt: new Date(Date.now() + 48 * 60 * 60 * 1000)
      };

      // Background write (Fire and forget from the request perspective)
      // Note: In Cloud Functions, this might be risky, but since it's the 
      // last thing in the middleware, it's generally safe.
      await this.db.collection(this.collectionName).add(logEntry);
    } catch (error) {
      // SILENT FAIL for telemetry: Metric collection should never break the main app
      console.error("[TELEMETRY ERROR] Failed to record metric:", error.message);
    }
  }

  /**
   * Set the sampling rate (0.0 to 1.0)
   */
  setSamplingRate(rate) {
    this.samplingRate = Math.max(0, Math.min(1, rate));
  }
}

module.exports = new TelemetryService();
