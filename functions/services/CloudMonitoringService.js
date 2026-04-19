const { MetricServiceClient } = require("@google-cloud/monitoring");

/**
 * CloudMonitoringService
 * Elite-level service that pulls native infrastructure metrics directly from 
 * the Google Cloud Monitoring (Stackdriver) API.
 */
class CloudMonitoringService {
  constructor() {
    this._client = null;
    this.projectId = process.env.GCP_PROJECT_ID || process.env.GCLOUD_PROJECT || "gospeed-hub";
    this.logger = {
      info: (msg) => console.log(`[CLOUD MONITORING] ${msg}`),
      error: (msg) => console.error(`[CLOUD MONITORING ERROR] ${msg}`),
    };
  }

  /**
   * Lazy load the client to avoid crashing during construction if credentials missing
   */
  async getClient() {
    if (this._client) return this._client;
    try {
      this._client = new MetricServiceClient();
      return this._client;
    } catch (error) {
      this.logger.error(`Could not initialize Monitoring Client (likely missing credentials locally): ${error.message}`);
      return null;
    }
  }

  /**
   * Fetch system-wide execution counts for the last X hours
   */
  async getInvocationCounts(hours = 24) {
    try {
      const client = await this.getClient();
      if (!client) return { totalCount: 0, error: "Cloud Monitoring client not initialized" };

      const name = client.projectPath(this.projectId);
      const request = {
        name: name,
        filter: 'metric.type="cloudfunctions.googleapis.com/function/execution_count"',
        interval: {
          startTime: {
            seconds: Date.now() / 1000 - hours * 3600,
          },
          endTime: {
            seconds: Date.now() / 1000,
          },
        },
      };

      const [timeSeries] = await client.listTimeSeries(request);
      
      let totalCount = 0;
      timeSeries.forEach(series => {
        series.points.forEach(point => {
          // GCP int64Value is often returned as a string to prevent JS precision issues.
          // We must cast it to Number to avoid string concatenation ("0" + "1" = "01").
          const val = point.value.int64Value;
          totalCount += val ? Number(val) : 0;
        });
      });

      return { totalCount, series: timeSeries.length };
    } catch (error) {
      if (error.code === 5) {
        this.logger.info(`Metric not found yet (Execution Count). This is expected if nobody has used the app recently or if running in the emulator.`);
      } else {
        this.logger.error(`Failed to fetch invocation counts: ${error.message}`);
      }
      return { totalCount: 0, error: error.message };
    }
  }

  /**
   * Fetch memory metrics across the cluster
   */
  async getMemoryUsage() {
    try {
      const client = await this.getClient();
      if (!client) return 0;

      const name = client.projectPath(this.projectId);
      const request = {
        name: name,
        filter: 'metric.type="cloudfunctions.googleapis.com/function/user_memory_usage"',
        interval: {
          startTime: {
            seconds: Date.now() / 1000 - 3600, // Last 1 hour
          },
          endTime: {
            seconds: Date.now() / 1000,
          },
        },
      };

      const [timeSeries] = await client.listTimeSeries(request);
      
      let maxUsage = 0;
      timeSeries.forEach(series => {
        series.points.forEach(point => {
          maxUsage = Math.max(maxUsage, point.value.doubleValue || 0);
        });
      });

      return maxUsage; // Returns in Bytes
    } catch (error) {
      if (error.code === 5) {
        this.logger.info(`Metric not found yet (Memory Usage). This is expected in new environments or local emulators.`);
      } else {
        this.logger.error(`Failed to fetch memory usage: ${error.message}`);
      }
      return 0;
    }
  }

  /**
   * Fetch CPU utilization across the cluster
   */
  async getCpuUsage() {
    try {
      const client = await this.getClient();
      if (!client) return 0;

      const name = client.projectPath(this.projectId);
      const request = {
        name: name,
        filter: 'metric.type="cloudfunctions.googleapis.com/function/user_cpu_utilization"',
        interval: {
          startTime: {
            seconds: Date.now() / 1000 - 3600, // Last 1 hour
          },
          endTime: {
            seconds: Date.now() / 1000,
          },
        },
      };

      const [timeSeries] = await client.listTimeSeries(request);
      
      let maxCpu = 0;
      timeSeries.forEach(series => {
        series.points.forEach(point => {
          // Normalize to percentage if possible, but for now we take the max utilization value
          maxCpu = Math.max(maxCpu, point.value.doubleValue || 0);
        });
      });

      // Utilization is typically 0.0 to 1.0 (or more if multi-core/high burst)
      // Convert to percentage for the dashboard (0-100)
      return parseFloat((maxCpu * 100).toFixed(2));
    } catch (error) {
      if (error.code === 5) {
        this.logger.info(`Metric not found yet (CPU Usage). This is expected in new environments or local emulators.`);
      } else {
        this.logger.error(`Failed to fetch CPU usage: ${error.message}`);
      }
      return 0;
    }
  }

  /**
   * Scan for latent "Cold Start" signatures
   * (Infers cold starts by looking for extreme latency outliers in the GCP dataset)
   */
  async getColdStartTendency() {
    try {
      const client = await this.getClient();
      if (!client) return 0;

      const name = client.projectPath(this.projectId);
      const request = {
        name: name,
        filter: 'metric.type="cloudfunctions.googleapis.com/function/execution_times"',
        interval: {
          startTime: {
            seconds: Date.now() / 1000 - 3600, // Last 1 hour
          },
          endTime: {
            seconds: Date.now() / 1000,
          },
        },
      };

      const [timeSeries] = await client.listTimeSeries(request);
      
      let outliers = 0;
      timeSeries.forEach(series => {
        series.points.forEach(point => {
          const latency = point.value.doubleValue || 0;
          if (latency > 5000000) { // > 5 seconds (5*10^6 microseconds usually)
            outliers++;
          }
        });
      });

      return outliers;
    } catch (error) {
      if (error.code === 5) {
        this.logger.info(`Metric not found yet (Execution Times). Skipping cold start detection.`);
      } else {
        this.logger.error(`Failed to detect cold starts: ${error.message}`);
      }
      return 0;
    }
  }
}

module.exports = new CloudMonitoringService();
