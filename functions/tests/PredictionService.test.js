const admin = require("firebase-admin");
if (admin.apps.length === 0) {
    admin.initializeApp({ projectId: "gospeed-hub-test" });
}

// Mock FixtureProcessingService to avoid its own recursive dependencies during unit tests
jest.mock("../services/FixtureProcessingService", () => {
    return jest.fn().mockImplementation(() => ({}));
});

const PredictionService = require("../services/PredictionService");

/**
 * PredictionService.evaluatePredictionStatus Unit Tests
 * 
 * Requirement: System must support strict per-match granular control.
 * Requirement: All 4 modes (auto_24h, scheduled, forced_open, forced_closed) must be respected.
 * Requirement: Logic must be implementation-agnostic and based on business rules.
 */
describe("PredictionService: Granular Per-Match Availability", () => {
    let service;
    const now = new Date("2026-04-09T10:00:00Z"); // Fixed "now" for deterministic testing

    beforeAll(() => {
        service = new PredictionService();
        // Mocking Date globally for test environment consistency
        jest.useFakeTimers().setSystemTime(now);
    });

    afterAll(() => {
        jest.useRealTimers();
    });

    /**
     * Requirement: Auto Mode (24h Window)
     * Predictions open exactly 24 hours before kickoff.
     */
    describe("Mode: auto_24h", () => {
        test("test_match_is_open_when_auto_24h_and_at_T_minus_23h", async () => {
            const kickoff = new Date(now.getTime() + 23 * 60 * 60 * 1000);
            const matchData = { kickoff: kickoff.toISOString(), predictionStatus: "auto_24h" };
            
            const result = await service.evaluatePredictionStatus(matchData);
            
            expect(result.isOpen).toBe(true);
            expect(result.status).toBe("auto_24h");
        });

        test("test_match_is_closed_when_auto_24h_and_at_T_minus_25h", async () => {
            const kickoff = new Date(now.getTime() + 25 * 60 * 60 * 1000);
            const matchData = { kickoff: kickoff.toISOString(), predictionStatus: "auto_24h" };
            
            const result = await service.evaluatePredictionStatus(matchData);
            
            expect(result.isOpen).toBe(false);
        });
    });

    /**
     * Requirement: Forced Overrides
     * Admin manually opens or closes the match regardless of time.
     */
    describe("Mode: Forced Overrides", () => {
        test("test_match_is_open_when_forced_open_far_future", async () => {
            const kickoff = new Date(now.getTime() + 10 * 24 * 60 * 60 * 1000); // 10 days away
            const matchData = { kickoff: kickoff.toISOString(), predictionStatus: "forced_open" };
            
            const result = await service.evaluatePredictionStatus(matchData);
            
            expect(result.isOpen).toBe(true);
            expect(result.status).toBe("forced_open");
        });

        test("test_match_is_closed_when_forced_closed_immediate", async () => {
            const kickoff = new Date(now.getTime() + 1 * 60 * 60 * 1000); // 1 hour away
            const matchData = { kickoff: kickoff.toISOString(), predictionStatus: "forced_closed" };
            
            const result = await service.evaluatePredictionStatus(matchData);
            
            expect(result.isOpen).toBe(false);
            expect(result.status).toBe("forced_closed");
        });
    });

    /**
     * Requirement: Scheduled Windows
     * Predictions follow a specific temporal window set by the admin.
     */
    describe("Mode: scheduled", () => {
        test("test_match_is_open_when_scheduled_and_current_time_is_within_window", async () => {
            const openingTime = new Date(now.getTime() - 1 * 60 * 60 * 1000); // Started 1h ago
            const closingTime = new Date(now.getTime() + 1 * 60 * 60 * 1000); // Closes in 1h
            const matchData = { 
                predictionStatus: "scheduled", 
                predictionOpeningTime: openingTime.toISOString(),
                predictionClosingTime: closingTime.toISOString()
            };
            
            const result = await service.evaluatePredictionStatus(matchData);
            
            expect(result.isOpen).toBe(true);
        });

        test("test_match_is_closed_when_scheduled_and_before_opening_time", async () => {
            const openingTime = new Date(now.getTime() + 1 * 60 * 60 * 1000); // Opens in 1h
            const matchData = { 
                predictionStatus: "scheduled", 
                predictionOpeningTime: openingTime.toISOString(),
                predictionClosingTime: new Date(now.getTime() + 5 * 60 * 60 * 1000).toISOString()
            };
            
            const result = await service.evaluatePredictionStatus(matchData);
            
            expect(result.isOpen).toBe(false);
        });
    });

    /**
     * Requirement: Robustness
     * System should default to secure 'auto_24h' logic if settings are missing.
     */
    test("test_missing_status_defaults_to_auto_24h_logic", async () => {
        const kickoff = new Date(now.getTime() + 48 * 60 * 60 * 1000); // 48h away
        const matchData = { kickoff: kickoff.toISOString() }; // NO status
        
        const result = await service.evaluatePredictionStatus(matchData);
        
        expect(result.isOpen).toBe(false);
        expect(result.status).toBe("auto_24h"); // Default assigned
    });

    /**
     * Requirement: Submission Logic Consistency
     * The evaluation logic should behave the same during submission (passing full match data).
     */
    describe("Submission Logic Integrity", () => {
        test("test_submission_allowed_for_forced_open_fixture_outside_24h", async () => {
            // Case: match is 48h away, but admin manually opened it
            const kickoff = new Date(now.getTime() + 48 * 60 * 60 * 1000); 
            const matchData = { 
                kickoff: kickoff.toISOString(), 
                predictionStatus: "forced_open" 
            };
            
            const result = await service.evaluatePredictionStatus(matchData);
            
            expect(result.isOpen).toBe(true);
            expect(result.status).toBe("forced_open");
        });
    });

    /**
     * Requirement: Advanced Prediction Orchestration
     * These tests verify that the service correctly interacts with Firestore
     * and respects granular match status during the transactional submission flow.
     */
    describe("Advanced Prediction Transactional Logic", () => {
        let mockTransaction;

        beforeEach(() => {
            mockTransaction = {
                get: jest.fn(),
                set: jest.fn(),
            };
            
            // Shared mock for collection/doc/where/limit chaining
            const mockDb = {
                collection: jest.fn().mockReturnThis(),
                doc: jest.fn().mockReturnThis(),
                where: jest.fn().mockReturnThis(),
                limit: jest.fn().mockReturnThis(),
                runTransaction: jest.fn((callback) => callback(mockTransaction)),
            };
            
            service.db = mockDb;
        });

        test("createAdvancedPrediction should succeed when match is forced_open even if far in future", async () => {
            const userId = "user123";
            const kickoffTime = new Date(now.getTime() + 10 * 24 * 60 * 60 * 1000); 
            const predictionData = {
                matchId: "match_123",
                homeTeamId: "teamA",
                homeTeamName: "Team A",
                awayTeamId: "teamB",
                awayTeamName: "Team B",
                matchKickoff: kickoffTime.toISOString(),
                predictedResult: "HOME_WIN",
                selections: { winner: "teamA" }
            };

            const forcedOpenMatch = {
                predictionStatus: "forced_open",
                kickoff: predictionData.matchKickoff
            };
            
            mockTransaction.get.mockImplementation(() => {
                // In our implementation, first call is match fetch, second is duplicate check
                if (mockTransaction.get.mock.calls.length === 1) {
                    return Promise.resolve({ exists: true, data: () => forcedOpenMatch });
                }
                return Promise.resolve({ empty: true });
            });

            const result = await service.createAdvancedPrediction(predictionData, userId);
            
            expect(mockTransaction.get).toHaveBeenCalled();
            expect(mockTransaction.set).toHaveBeenCalled();
            expect(result).toBeDefined();
        });

        test("createAdvancedPrediction should throw error when match is forced_closed", async () => {
            const userId = "user123";
            const kickoffTime = new Date(now.getTime() + 1 * 60 * 60 * 1000);
            const predictionData = {
                matchId: "match_123",
                homeTeamId: "teamA",
                homeTeamName: "Team A",
                awayTeamId: "teamB",
                awayTeamName: "Team B",
                matchKickoff: kickoffTime.toISOString(),
                predictedResult: "HOME_WIN",
                selections: { winner: "teamA" }
            };

            const forcedClosedMatch = {
                predictionStatus: "forced_closed",
                kickoff: predictionData.matchKickoff
            };
            
            mockTransaction.get.mockImplementation(() => {
                return Promise.resolve({ exists: true, data: () => forcedClosedMatch });
            });

            await expect(service.createAdvancedPrediction(predictionData, userId))
                .rejects.toThrow("Predictions are currently closed for this match");
        });
    });
});
