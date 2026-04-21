const { onSchedule } = require("firebase-functions/v2/scheduler");
const ExecutionBridgeService = require("./services/ExecutionBridgeService");

/**
 * Native Cron Scheduler
 * Definitive source for all scheduled tasks.
 * These are deployed as separate Cloud Functions and triggered by Google Cloud Scheduler.
 */

// 1. Draft Reminders - Daily at 10 AM
exports.draftReminders = onSchedule({
  schedule: "0 10 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("draft-reminders");
});

// 2. Draft Cleanup - Daily at 2 AM
exports.draftCleanup = onSchedule({
  schedule: "0 2 * * *",
  timeZone: "UTC",
  memory: "256MiB",
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("draft-cleanup");
});

// 3. Inactivity Reminders - Daily at 12 PM
exports.inactivityReminders = onSchedule({
  schedule: "0 12 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("inactivity-reminders");
});

// 4. Inactivity Cleanup - Daily at 3 PM
exports.inactivityCleanup = onSchedule({
  schedule: "0 15 * * *",
  timeZone: "UTC",
  memory: "256MiB",
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("inactivity-cleanup");
});

// 5. Prediction Open Notifications - Daily at 9 AM
exports.predictionOpenNotifications = onSchedule({
  schedule: "0 9 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("prediction-open-notifications");
});

// 6. Daily Gameweek Update - Daily at 6:00 AM
exports.dailyGameweekUpdate = onSchedule({
  schedule: "0 6 * * *",
  timeZone: "UTC",
  memory: "256MiB",
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("daily-gameweek-update");
});

// 7. Data Health Monitoring - Daily at 1 AM
exports.dataHealthMonitoring = onSchedule({
  schedule: "0 1 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("data-health-monitoring");
});

// 8. Real-time Scoring Check - Daily at 2 PM
exports.realtimeScoringCheck = onSchedule({
  schedule: "0 14 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("realtime-scoring-check");
});

// 9. Fixture Completion Check - Daily at 4 PM
exports.fixtureCompletionCheck = onSchedule({
  schedule: "0 16 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("fixture-completion-check");
});

// 10. Weekly Gameweek Scoring & Rankings - Daily at 2:00 AM
exports.gameweekAutoProcessing = onSchedule({
  schedule: "0 2 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("gameweek-auto-processing");
});

// 11. Weekly Summary Emails - Every Monday at 9 AM
exports.sendWeeklySummary = onSchedule({
  schedule: "0 9 * * 1",
  timeZone: "Europe/London",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("send-weekly-summary");
});

// 12. API Usage Aggregation - Daily at 5 AM
exports.aggregateApiUsage = onSchedule({
  schedule: "0 5 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("aggregate-api-usage");
});

// 13. Weekly Gameweek Finalization - Every Monday at 6 AM
exports.gameweekFinalization = onSchedule({
  schedule: "0 6 * * 1",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("gameweek-finalization");
});


// 14. Live Fixture Heartbeat - Every 1 Minute
// This job checks if any matches are live. API calls only happen during active match windows.
exports.liveFixtureHeartbeat = onSchedule({
  schedule: "* * * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 55,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("live-fixture-sync");
});

// 15. Dynamic Scheduler Watchdog - Every 1 Minute
// Checks Firestore for jobs scheduled by the Admin for a specific manualNextExecutionTime.
exports.dynamicSchedulerWatchdog = onSchedule({
  schedule: "* * * * *",
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 55,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  // We execute it through the bridge so that it logs its own heartbeat in Firestore
  await bridge.execute("dynamic-scheduler-watchdog");
});

// 16. System Health Aggregator - Every 5 Minutes
// Synthesizes raw telemetry and cloud metrics into the dashboard.
exports.systemHealthAggregator = onSchedule({
  schedule: "*/5 * * * *",
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 120,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("system-observability-aggregator");
});
// 17. Daily Player Roster Sync - Daily at 4:00 AM
// Refreshes all team rosters from API-Football
exports.dailyPlayerRosterSync = onSchedule({
  schedule: "0 4 * * *",
  timeZone: "UTC",
  memory: "512MiB",
  timeoutSeconds: 540,
}, async (event) => {
  const bridge = ExecutionBridgeService.getInstance();
  await bridge.execute("daily-player-roster-sync");
});
