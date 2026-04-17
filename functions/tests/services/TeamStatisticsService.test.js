const admin = require("firebase-admin");

// Mock Firestore properly
jest.mock("firebase-admin/firestore", () => ({
  FieldValue: {
    serverTimestamp: jest.fn(() => "serverTimestamp()"),
  },
}));

jest.mock("firebase-admin", () => {
  const mockBatch = {
    set: jest.fn().mockReturnValue({}),
    update: jest.fn().mockReturnValue({}),
    commit: jest.fn().mockResolvedValue(true),
  };

  const mockFirestore = {
    collection: jest.fn().mockReturnThis(),
    doc: jest.fn().mockReturnThis(),
    where: jest.fn().mockReturnThis(),
    get: jest.fn(),
    set: jest.fn().mockResolvedValue(true),
    batch: jest.fn(() => mockBatch),
  };

  return {
    firestore: jest.fn(() => mockFirestore),
    apps: [],
    initializeApp: jest.fn(),
  };
});

// Mock dependencies
jest.mock("../../services/PremierLeagueService");
jest.mock("../../services/ScoringEngineService");

const TeamStatisticsService = require("../../services/TeamStatisticsService");
const PremierLeagueService = require("../../services/PremierLeagueService");

describe("TeamStatisticsService - Personal Totals & Idempotency", () => {
  let service;
  let mockDb;

  beforeEach(() => {
    jest.clearAllMocks();
    service = new TeamStatisticsService();
    mockDb = admin.firestore();
  });

  describe("storeTeamManagementStats (Initial Save)", () => {
    test("should initialize a new team with 0 personal points", async () => {
      const userId = "user123";
      const season = "2025/26";
      
      const teamData = {
        userId,
        selectedPlayers: ["p1", "p2"],
        totalTeamValue: 100
      };

      const playerDetails = [
        { playerId: "p1", name: "Player 1", totalPoints: 150 },
        { playerId: "p2", name: "Player 2", totalPoints: 80 }
      ];

      mockDb.get.mockResolvedValueOnce({ exists: false });

      await service.storeTeamManagementStats(userId, teamData, playerDetails, {}, season);

      // Verify the data sent to Firestore
      const savedData = mockDb.set.mock.calls[0][0];
      
      // FIX: totalScore is nested in teamStatistics
      expect(savedData.teamStatistics.totalScore).toBe(0);
      expect(savedData.playersData[0].totalPoints).toBe(0);
      expect(savedData.playersData[1].totalPoints).toBe(0);
    });

    test("should preserve existing personal points for existing players", async () => {
      const userId = "user123";
      
      mockDb.get.mockResolvedValueOnce({
        exists: true,
        data: () => ({
          playersData: [
            { playerId: "p1", totalPoints: 15 }
          ],
          weeklyScores: [{ gameweek: 1, points: 25 }]
        })
      });

      const teamData = { selectedPlayers: ["p1", "newPlayer"] };
      const playerDetails = [
        { playerId: "p1", totalPoints: 150 },
        { playerId: "newPlayer", totalPoints: 100 }
      ];

      await service.storeTeamManagementStats(userId, teamData, playerDetails, {}, "2025/26");

      const savedData = mockDb.set.mock.calls[0][0];
      
      expect(savedData.playersData.find(p => p.playerId === "p1").totalPoints).toBe(15);
      expect(savedData.playersData.find(p => p.playerId === "newPlayer").totalPoints).toBe(0);
      // FIX: totalScore is nested in teamStatistics
      expect(savedData.teamStatistics.totalScore).toBe(25);
    });
  });

  describe("upsertTeamManagementHistorySnapshot (Weekly Sync)", () => {
    test("should add points idempotently (Delta Logic)", async () => {
      const userId = "user123";
      const gameweek = 30;
      const weeklyData = { gameweek, totalPoints: 50 };

      // Mock setup
      mockDb.get.mockImplementation(async () => ({ 
        exists: true, 
        data: () => ({
          totalScore: 100,
          playersData: [{ playerId: "p1", totalPoints: 20 }],
          weeklyScores: [{ gameweek: 29, points: 100 }] // PREVIOUS HISTORY
        })
      }));
      
      // Specifically return the team and history mocks in order
      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => ({ totalScore: 100, playersData: [{playerId: "p1", totalPoints: 20}], weeklyScores: [{gameweek: 29, points: 100}] }) }); // Live
      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => ({ selectedPlayers: ["p1"] }) }); // Team
      mockDb.get.mockResolvedValueOnce({ exists: false }); // History

      service.getPlayerStatisticsBatch = jest.fn().mockResolvedValue([{ playerId: "p1" }]);

      const options = { playerPointsMap: new Map([["p1", 5]]) };
      const result = await service.upsertTeamManagementHistorySnapshot(userId, weeklyData, "2025/26", options);

      expect(result.totalScore).toBe(150); // 100 + 50
      expect(result.playersData[0].totalPoints).toBe(25); // 20 + 5
      
      // Idempotency check
      mockDb.get.mockClear();
      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => result }); // Live (now has 150)
      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => ({ selectedPlayers: ["p1"] }) }); // Team
      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => ({ totalScore: 50, playersData: [{playerId: "p1", gameweekPoints: 5}] }) }); // History

      const resultRerun = await service.upsertTeamManagementHistorySnapshot(userId, weeklyData, "2025/26", options);
      
      expect(resultRerun.totalScore).toBe(150); // Delta is 0, so stays 150
      expect(resultRerun.playersData[0].totalPoints).toBe(25);
    });

    test("should handle point adjustments correctly (Positive Delta)", async () => {
      const userId = "user123";
      const gameweek = 30;

      const liveData = {
        totalScore: 150,
        playersData: [{ playerId: "p1", totalPoints: 25 }],
        weeklyScores: [{ gameweek: 29, points: 100 }, { gameweek: 30, points: 50 }]
      };
      const prevHistory = {
        totalScore: 50,
        playersData: [{ playerId: "p1", gameweekPoints: 5 }]
      };

      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => liveData });
      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => ({ selectedPlayers: ["p1"] }) });
      mockDb.get.mockResolvedValueOnce({ exists: true, data: () => prevHistory });

      service.getPlayerStatisticsBatch = jest.fn().mockResolvedValue([{ playerId: "p1" }]);

      const weeklyData = { gameweek, totalPoints: 60 };
      const options = { playerPointsMap: new Map([["p1", 15]]) };

      const resultAdjustment = await service.upsertTeamManagementHistorySnapshot(userId, weeklyData, "2025/26", options);

      expect(resultAdjustment.totalScore).toBe(160); // 100 (GW29) + 60 (GW30) = 160
      expect(resultAdjustment.playersData[0].totalPoints).toBe(35); // 25 + (15 - 5)
    });
  });
  });

