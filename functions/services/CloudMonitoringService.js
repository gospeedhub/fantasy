const { MetricServiceClient } = require("@google-cloud/monitoring");
const { Logging } = require("@google-cloud/logging");

/**
 * CloudMonitoringService
 * Retrieves native infrastructure metrics from the Google Cloud Monitoring API.
 */
class CloudMonitoringService {
  constructor() {
    this._client = null;
    this._loggingClient = null;
    this.projectId = process.env.GCP_PROJECT_ID || process.env.GCLOUD_PROJECT || "gospeed-hub";
    this.logger = {
      info: (msg) => console.log(`[CLOUD MONITORING] ${msg}`),
      error: (msg) => console.error(`[CLOUD MONITORING ERROR] ${msg}`),
    };
  }

  /**
   * Initialize and return the Monitoring client.
   */
  async getClient() {
    if (this._client) return this._client;
    try {
      this._client = new MetricServiceClient();
      return this._client;
    } catch (error) {
      this.logger.error(`Could not initialize Monitoring Client: ${error.message}`);
      return null;
    }
  }

  /**
   * Initialize and return the Logging client.
   */
  async getLoggingClient() {
    if (this._loggingClient) return this._loggingClient;
    try {
      this._loggingClient = new Logging({ projectId: this.projectId });
      return this._loggingClient;
    } catch (error) {
      this.logger.error(`Could not initialize Logging Client: ${error.message}`);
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
          // Convert metric value to number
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
            seconds: Date.now() / 1000 - 900, // Last 15 minutes (optimized for 5-min cron)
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
            seconds: Date.now() / 1000 - 900, // Last 15 minutes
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
          // Calculate CPU utilization value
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
   * Detect potential cold starts from latency data.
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
            seconds: Date.now() / 1000 - 900, // Last 15 minutes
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
          if (latency > 5000000) { // > 5 seconds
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

  /**
   * Fetch latency and execution metrics across functions.
   */
  async getGlobalExecutionSummary(hours = 1) {
    try {
      const client = await this.getClient();
      if (!client) return null;

      const name = client.projectPath(this.projectId);
      const now = Date.now() / 1000;
      const startTime = now - hours * 3600;

      // Fetch metric time series data
      const [latencyResponse, countResponse, errorResponse] = await Promise.all([
        client.listTimeSeries({
          name: name,
          filter: 'metric.type="cloudfunctions.googleapis.com/function/execution_times"',
          interval: { startTime: { seconds: startTime }, endTime: { seconds: now } },
        }),
        client.listTimeSeries({
          name: name,
          filter: 'metric.type="cloudfunctions.googleapis.com/function/execution_count"',
          interval: { startTime: { seconds: startTime }, endTime: { seconds: now } },
        }),
        client.listTimeSeries({
          name: name,
          filter: 'metric.type="cloudfunctions.googleapis.com/function/execution_count" AND metric.labels.status="error"',
          interval: { startTime: { seconds: startTime }, endTime: { seconds: now } },
        })
      ]);

      const latencySeries = latencyResponse[0];
      const countSeries = countResponse[0];
      const errorSeries = errorResponse[0];

      // 1. Calculate Global Latency
      const allLatencies = [];
      latencySeries.forEach(series => {
        series.points.forEach(point => {
          if (point.value) {
            if (point.value.doubleValue !== undefined && point.value.doubleValue !== null) {
              allLatencies.push(point.value.doubleValue / 1000);
            } else if (point.value.distributionValue && point.value.distributionValue.mean !== undefined) {
              // GCP distribution mean for execution_times is in nanoseconds. 
              // Convert to milliseconds (divide by 1,000,000).
              allLatencies.push(point.value.distributionValue.mean / 1000000);
            }
          }
        });
      });

      allLatencies.sort((a, b) => a - b);
      const p50 = allLatencies.length > 0 ? allLatencies[Math.floor(allLatencies.length * 0.5)] : 0;
      const p95 = allLatencies.length > 0 ? allLatencies[Math.floor(allLatencies.length * 0.95)] : 0;

      // 2. Calculate Global Execution Volume & Error Rate
      let totalInvocations = 0;
      countSeries.forEach(series => {
        series.points.forEach(point => {
          totalInvocations += Number(point.value.int64Value || 0);
        });
      });

      let totalErrors = 0;
      errorSeries.forEach(series => {
        series.points.forEach(point => {
          totalErrors += Number(point.value.int64Value || 0);
        });
      });

      const errorRate = totalInvocations > 0 ? (totalErrors / totalInvocations) * 100 : 0;

      this.logger.info(`GCM DATA | P50: ${p50.toFixed(2)}ms | P95: ${p95.toFixed(2)}ms | Errors: ${totalErrors} | Invocations: ${totalInvocations}`);

      return {
        p50: parseFloat(p50.toFixed(2)),
        p95: parseFloat(p95.toFixed(2)),
        errorRate: parseFloat(errorRate.toFixed(2)),
        totalInvocations,
        totalErrors,
        dataPoints: allLatencies.length
      };
    } catch (error) {
      this.logger.error(`Failed to fetch global execution summary: ${error.message}`);
      return null;
    }
  }

  /**
   * Fetch recent native errors from Cloud Logging.
   */
  async getRecentNativeErrors(limit = 15) {
    try {
      const logging = await this.getLoggingClient();
      if (!logging) return [];

      // Look back 15 minutes to match aggregation window
      const filter = `
        timestamp >= "${new Date(Date.now() - 15 * 60 * 1000).toISOString()}"
        severity >= ERROR
        resource.type="cloud_function"
      `;

      const [entries] = await logging.getEntries({
        filter,
        pageSize: limit,
        orderBy: "timestamp desc"
      });

      return entries.map(entry => {
        const metadata = entry.metadata;
        const functionName = metadata.resource?.labels?.function_name || "Unknown Function";
        
        // Extract plain text message from log entry (could be string or JSON)
        let message = "Log entry unreadable";
        if (typeof entry.data === "string") {
          message = entry.data;
        } else if (entry.data && entry.data.message) {
          message = entry.data.message;
        } else if (entry.data && typeof entry.data === "object") {
          message = JSON.stringify(entry.data).substring(0, 500);
        }

        return {
          id: metadata.insertId,
          timestamp: metadata.timestamp,
          functionName,
          message,
          severity: metadata.severity,
          resource: metadata.resource?.type
        };
      });
    } catch (error) {
      this.logger.error(`Failed to fetch native error logs: ${error.message}`);
      return [];
    }
  }
}

module.exports = new CloudMonitoringService();
