const admin = require("firebase-admin");

// Define mocks in a way that avoids hoisting issues
jest.mock("firebase-admin/firestore", () => ({
    FieldValue: {
        increment: jest.fn((val) => ({ type: "increment", value: val })),
        serverTimestamp: jest.fn(() => "serverTimestamp()"),
    },
}));

jest.mock("firebase-admin", () => {
    const mockBatch = {
        update: jest.fn(),
        set: jest.fn(),
        commit: jest.fn().mockResolvedValue(true),
    };

    const mockFirestore = {
        collection: jest.fn().mockReturnThis(),
        doc: jest.fn().mockReturnThis(),
        where: jest.fn().mockReturnThis(),
        limit: jest.fn().mockReturnThis(),
        get: jest.fn(),
        batch: jest.fn(() => mockBatch),
        FieldValue: {
            increment: jest.fn((val) => ({ type: "increment", value: val })),
            serverTimestamp: jest.fn(() => "serverTimestamp()"),
        },
    };

    return {
        firestore: jest.fn(() => mockFirestore),
        apps: [],
        initializeApp: jest.fn(),
    };
});

// Now require the service AFTER mocks are set up
const UserPointsService = require("../../services/UserPointsService");

describe("UserPointsService - Additive Logic", () => {
    let userPointsService;
    let mockDb;
    let mockBatch;

    beforeEach(() => {
        jest.clearAllMocks();
        userPointsService = new UserPointsService();
        mockDb = admin.firestore();
        mockBatch = mockDb.batch();
        
        mockDb.get.mockImplementation(async () => {
            return {
                exists: true,
                empty: true, 
                docs: [],
                data: () => ({
                    displayName: "Test User",
                    totalPoints: 100,
                    gameweekBreakdown: {
                        "31": {
                            referralPoints: 5,
                            teamPerformance: 20
                        }
                    }
                })
            };
        });
    });

    test("should accumulate referralPoints (Additive)", async () => {
        const userId = "user123";
        const pointsToAdd = 3;
        const gameweek = 31;

        await userPointsService.updateUserPoints(userId, "referral_bonus", pointsToAdd, {
            gameweek,
            season: "2025/26"
        });

        const updateData = mockBatch.update.mock.calls[0][1];
        const fieldName = `gameweekBreakdown.${gameweek}.referralPoints`;

        expect(updateData[fieldName]).toBeDefined();
        expect(updateData[fieldName].value).toBe(pointsToAdd);
        expect(updateData[fieldName].type).toBe("increment");
    });

    test("should overwrite teamPerformance (Absolute/Idempotent)", async () => {
        const userId = "user123";
        const newTotalPoints = 25; 
        const gameweek = 31;

        await userPointsService.updateUserPoints(userId, "teamPerformance", newTotalPoints, {
            gameweek,
            season: "2025/26"
        });

        const updateData = mockBatch.update.mock.calls[0][1];
        const fieldName = `gameweekBreakdown.${gameweek}.teamPerformance`;

        expect(updateData[fieldName]).toBe(newTotalPoints);
        expect(updateData[fieldName].type).toBeUndefined();
    });

    test("should accumulate predictionPoints (Additive)", async () => {
        const userId = "user123";
        const pointsToAdd = 10;
        const gameweek = 31;

        await userPointsService.updateUserPoints(userId, "prediction_points", pointsToAdd, {
            gameweek,
            season: "2025/26"
        });

        const updateData = mockBatch.update.mock.calls[0][1];
        const fieldName = `gameweekBreakdown.${gameweek}.predictionPoints`;

        expect(updateData[fieldName]).toBeDefined();
        expect(updateData[fieldName].value).toBe(pointsToAdd);
        expect(updateData[fieldName].type).toBe("increment");
    });
});
