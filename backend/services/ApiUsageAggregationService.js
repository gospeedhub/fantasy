const admin = require('firebase-admin');

class ApiUsageAggregationService {
    constructor() {
        this.db = admin.firestore();
        this.apiUsageCollection = 'apiUsage';
        this.dailyUsageCollection = 'dailyApiUsage';
    }

    /**
     * Aggregate API usage for a specific date (or yesterday by default)
     * This method is called by the cron job
     */
    async aggregateDailyUsage(targetDate = null) {
        try {
            console.log('📊 Starting daily API usage aggregation...');

            // Determine date range
            const date = targetDate ? new Date(targetDate) : new Date();
            if (!targetDate) {
                // If no date provided, default to yesterday (since we usually run this early morning for the previous day)
                date.setDate(date.getDate() - 1);
            }

            const dateString = date.toISOString().split('T')[0]; // YYYY-MM-DD

            const startOfDay = new Date(dateString);
            startOfDay.setHours(0, 0, 0, 0);

            const endOfDay = new Date(dateString);
            endOfDay.setHours(23, 59, 59, 999);

            console.log(`[AGGREGATION] Processing logs for date: ${dateString}`);

            // Query logs for the day
            const snapshot = await this.db.collection(this.apiUsageCollection)
                .where('requestTime', '>=', startOfDay)
                .where('requestTime', '<=', endOfDay)
                .get();

            if (snapshot.empty) {
                console.log(`[AGGREGATION] No API logs found for ${dateString}`);
                // Create an empty record just to show we checked
                await this.saveDailySummary(dateString, {
                    totalRequests: 0,
                    successfulRequests: 0,
                    failedRequests: 0,
                    totalCost: 0,
                    endpoints: {},
                    methods: {},
                    averageResponseTime: 0
                });
                return;
            }

            console.log(`[AGGREGATION] Found ${snapshot.size} logs. Aggregating...`);

            // Initialize counters
            let totalRequests = 0;
            let successfulRequests = 0;
            let failedRequests = 0;
            let totalCost = 0;
            let totalResponseTime = 0;
            const endpoints = {};
            const methods = {};
            const statusCodes = {};

            snapshot.forEach(doc => {
                const data = doc.data();

                totalRequests++;

                if (data.success) {
                    successfulRequests++;
                } else {
                    failedRequests++;
                }

                if (data.cost) {
                    totalCost += Number(data.cost);
                }

                if (data.responseTime) {
                    totalResponseTime += Number(data.responseTime);
                }

                // Aggregate by endpoint (remove query params if needed, but endpoint usually is clean)
                const endpoint = data.endpoint || 'unknown';
                endpoints[endpoint] = (endpoints[endpoint] || 0) + 1;

                // Aggregate by method
                const method = data.method || 'GET';
                methods[method] = (methods[method] || 0) + 1;

                // Aggregate by status code
                const code = data.statusCode || 0;
                statusCodes[code] = (statusCodes[code] || 0) + 1;
            });

            const summary = {
                date: dateString,
                totalRequests,
                successfulRequests,
                failedRequests,
                totalCost: Number(totalCost.toFixed(6)),
                averageResponseTime: totalRequests > 0 ? Math.round(totalResponseTime / totalRequests) : 0,
                endpoints,
                methods,
                statusCodes,
                aggregatedAt: admin.firestore.FieldValue.serverTimestamp()
            };

            await this.saveDailySummary(dateString, summary);

            console.log(`[SUCCESS] Aggregated usage for ${dateString}: ${totalRequests} requests, Cost: $${summary.totalCost}`);

            // Cleanup old detailed logs (optional, maybe keep for 30 days)
            await this.cleanupOldLogs(30);

        } catch (error) {
            console.error('[ERROR] Failed to aggregate API usage:', error);
            throw error;
        }
    }

    /**
     * Save the aggregated summary to Firestore
     */
    async saveDailySummary(dateString, summary) {
        await this.db.collection(this.dailyUsageCollection).doc(dateString).set(summary);
    }

    /**
     * Cleanup detailed logs older than specific days to save storage
     */
    async cleanupOldLogs(daysToKeep = 30) {
        try {
            const cleanupDate = new Date();
            cleanupDate.setDate(cleanupDate.getDate() - daysToKeep);

            console.log(`[CLEANUP] Removing API logs older than ${cleanupDate.toISOString().split('T')[0]}`);

            const snapshot = await this.db.collection(this.apiUsageCollection)
                .where('requestTime', '<', cleanupDate)
                .limit(500) // Batch delete to avoid timeout
                .get();

            if (snapshot.empty) {
                return;
            }

            const batch = this.db.batch();
            snapshot.docs.forEach(doc => {
                batch.delete(doc.ref);
            });

            await batch.commit();
            console.log(`[CLEANUP] Deleted ${snapshot.size} old API logs`);

            // If we hit the limit, recurse to delete more
            if (snapshot.size === 500) {
                await this.cleanupOldLogs(daysToKeep);
            }

        } catch (error) {
            console.log(`[WARNING] Log cleanup minor error: ${error.message}`);
        }
    }

    /**
     * Get historical usage data for admin panel
     */
    async getHistory(days = 7) {
        try {
            const endDate = new Date();
            const startDate = new Date();
            startDate.setDate(startDate.getDate() - days);

            const startDateStr = startDate.toISOString().split('T')[0];

            const snapshot = await this.db.collection(this.dailyUsageCollection)
                .where(admin.firestore.FieldPath.documentId(), '>=', startDateStr)
                .orderBy(admin.firestore.FieldPath.documentId(), 'desc')
                .get();

            return snapshot.docs.map(doc => doc.data());
        } catch (error) {
            console.error('Error getting usage history:', error);
            return [];
        }
    }
}

module.exports = ApiUsageAggregationService;
