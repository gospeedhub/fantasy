const admin = require("firebase-admin");
const ExecutionBridgeService = require("../services/ExecutionBridgeService");

/**
 * ExecutionBridgeService Unit Tests
 * Verifies that all 12 Cron Job IDs correctly map to the intended service methods.
 */
describe("ExecutionBridgeService Connectivity", () => {
    let bridge;

    beforeAll(() => {
        // Mock Firestore for these tests
        if (admin.apps.length === 0) {
            admin.initializeApp({ projectId: "gospeed-hub-test" });
        }
        bridge = ExecutionBridgeService.getInstance();
    });

    /**
     * Helper to verify a job mapping
     * @param {string} jobId - The job ID as defined in CronJobRegistrationService
     */
    const testJobMapping = async (jobId) => {
        const executor = await bridge._getExecutor(jobId);
        expect(executor).toBeDefined();
        expect(typeof executor).toBe("function");
        return executor;
    };

    test("1. draft-reminders maps successfully", async () => {
        await testJobMapping("draft-reminders");
    });

    test("2. draft-cleanup maps successfully", async () => {
        await testJobMapping("draft-cleanup");
    });

    test("3. inactivity-reminders maps successfully", async () => {
        await testJobMapping("inactivity-reminders");
    });

    test("4. inactivity-cleanup maps successfully", async () => {
        await testJobMapping("inactivity-cleanup");
    });

    test("5. prediction-open-notifications maps successfully", async () => {
        await testJobMapping("prediction-open-notifications");
    });

    test("6. daily-gameweek-update maps successfully", async () => {
        await testJobMapping("daily-gameweek-update");
    });

    test("7. daily-points-calculation maps successfully", async () => {
        await testJobMapping("daily-points-calculation");
    });

    test("8. data-health-monitoring maps successfully", async () => {
        await testJobMapping("data-health-monitoring");
    });

    test("9. realtime-scoring-check maps successfully", async () => {
        await testJobMapping("realtime-scoring-check");
    });

    test("10. fixture-completion-check maps successfully", async () => {
        await testJobMapping("fixture-completion-check");
    });

    test("11. gameweek-auto-processing maps successfully", async () => {
        await testJobMapping("gameweek-auto-processing");
    });

    test("12. send-weekly-summary maps successfully", async () => {
        await testJobMapping("send-weekly-summary");
    });

    test("13. aggregate-api-usage maps successfully", async () => {
        await testJobMapping("aggregate-api-usage");
    });

    test("Handles unknown jobIds gracefully", async () => {
        const executor = await bridge._getExecutor("non-existent-job");
        expect(executor).toBeNull();
    });
});
