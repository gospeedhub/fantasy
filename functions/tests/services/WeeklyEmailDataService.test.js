const admin = require("firebase-admin");

// Define mocks in a way that avoids hoisting issues
jest.mock("firebase-admin/firestore", () => ({
  FieldValue: {
    serverTimestamp: jest.fn(() => "serverTimestamp()"),
  },
  Timestamp: {
    fromDate: jest.fn((date) => ({ toDate: () => date, toMillis: () => date.getTime() })),
  }
}));

let currentPath = "";

jest.mock("firebase-admin", () => {
  const mockFirestore = {
    collection: jest.fn().mockImplementation(function (col) {
      currentPath = col;
      return this;
    }),
    doc: jest.fn().mockImplementation(function (id) {
      currentPath += "/" + id;
      return this;
    }),
    where: jest.fn().mockReturnThis(),
    limit: jest.fn().mockReturnThis(),
    get: jest.fn(),
    set: jest.fn(),
    FieldValue: {
      serverTimestamp: jest.fn(() => "serverTimestamp()"),
    },
    Timestamp: {
      fromDate: jest.fn((date) => ({ toDate: () => date })),
    }
  };

  const firestoreFn = jest.fn(() => mockFirestore);
  firestoreFn.Timestamp = {
    fromDate: jest.fn((date) => ({ toDate: () => date, toMillis: () => date.getTime() })),
  };
  firestoreFn.FieldValue = {
    serverTimestamp: jest.fn(() => "serverTimestamp()"),
  };

  return {
    firestore: firestoreFn,
    apps: [],
    initializeApp: jest.fn(),
  };
});

// Mock FixtureProcessingService
jest.mock("../../services/FixtureProcessingService", () => {
  return jest.fn().mockImplementation(() => {
    return {
      getFixturesByGameweek: jest.fn().mockResolvedValue([
        { kickoff: "2026-05-17T15:00:00Z", week: 37, id: 1 },
        { kickoff: "2026-05-18T20:00:00Z", week: 37, id: 2 },
      ]),
    };
  });
});

let mockIsGameweekCompleteVal = false;

// Mock GameweekService
jest.mock("../../services/GameweekService", () => {
  return jest.fn().mockImplementation(() => {
    return {
      isGameweekComplete: jest.fn().mockImplementation(async () => mockIsGameweekCompleteVal),
    };
  });
});

const mockSendWeeklySummary = jest.fn().mockResolvedValue(true);
const mockIsConfigured = jest.fn().mockReturnValue(true);

// Mock EmailService
jest.mock("../../email-service", () => {
  return jest.fn().mockImplementation(() => {
    return {
      isConfigured: mockIsConfigured,
      sendWeeklySummary: mockSendWeeklySummary,
    };
  });
});

// Mock WeeklyEmailTemplateService
jest.mock("../../services/WeeklyEmailTemplateService", () => {
  return jest.fn().mockImplementation(() => {
    return {
      generateHTMLTemplate: jest.fn().mockReturnValue("<html></html>"),
      generateTextVersion: jest.fn().mockReturnValue("Text version"),
    };
  });
});

const WeeklyEmailDataService = require("../../services/WeeklyEmailDataService");

describe("WeeklyEmailDataService", () => {
  let service;
  let mockDb;
  let mockRankingsDocExists;
  let mockRankingsData;
  let mockUsersDocs;

  beforeEach(() => {
    jest.clearAllMocks();
    service = new WeeklyEmailDataService();
    mockDb = admin.firestore();

    // Default mock states
    mockIsGameweekCompleteVal = false;
    mockRankingsDocExists = false;
    mockRankingsData = [];
    mockUsersDocs = [];
    currentPath = "";

    mockDb.get.mockImplementation(async () => {
      const path = currentPath;
      currentPath = "";

      if (path.includes("gameweekRankings")) {
        return {
          exists: mockRankingsDocExists,
          empty: !mockRankingsDocExists,
          data: () => ({ rankings: mockRankingsData })
        };
      }

      if (path.includes("users")) {
        return {
          exists: true,
          empty: mockUsersDocs.length === 0,
          size: mockUsersDocs.length,
          docs: mockUsersDocs.map(doc => ({
            id: doc.id,
            data: () => doc.data
          }))
        };
      }

      // Fallback response for document and query checks
      return {
        exists: false,
        empty: true,
        docs: [],
        data: () => ({})
      };
    });
  });

  test("getWeeklyStats should fallback to placeholders correctly", async () => {
    mockDb.get.mockResolvedValue({
      exists: true,
      data: () => ({
        displayName: "Manager",
        gameweekBreakdown: {}
      })
    });

    const stats = await service.getWeeklyStats("user123", 37);
    expect(stats.weeklyPoints).toBe(0);
    expect(stats.weeklyPosition).toBe("-");
    expect(stats.rankChange).toBe("-");
  });

  test("formatGameweekDates should correctly span kickoff dates", async () => {
    const dates = await service.formatGameweekDates(37);
    expect(dates).toBe("12 May-18 May, 2026");
  });

  test("sendWeeklySummaries should reschedule if matches are incomplete", async () => {
    mockIsGameweekCompleteVal = false;

    const result = await service.sendWeeklySummaries();
    expect(result.success).toBe(false);
    expect(result.message).toContain("matches are not completed");
    expect(mockDb.set).toHaveBeenCalled();
  });

  test("sendWeeklySummaries should reschedule if matches are complete but rankings are missing", async () => {
    mockIsGameweekCompleteVal = true;
    mockRankingsDocExists = false;

    const result = await service.sendWeeklySummaries();
    expect(result.success).toBe(false);
    expect(result.message).toContain("Rankings are not calculated");
    expect(mockDb.set).toHaveBeenCalled();
  });

  test("sendWeeklySummaries should return successfully with 0 users when no email users exist", async () => {
    mockIsGameweekCompleteVal = true;
    mockRankingsDocExists = true;
    mockRankingsData = [{ userId: "user1", rank: 1 }];
    mockUsersDocs = [];

    const result = await service.sendWeeklySummaries();
    expect(result.success).toBe(true);
    expect(result.count).toBe(0);
  });

  test("sendWeeklySummaries should complete successfully and send emails", async () => {
    mockIsGameweekCompleteVal = true;
    mockRankingsDocExists = true;
    mockRankingsData = [{ userId: "user1", rank: 1 }];
    mockUsersDocs = [
      {
        id: "user1",
        data: {
          email: "user1@example.com",
          displayName: "User One",
          emailNotifications: { weeklySummary: true }
        }
      }
    ];

    // Mock generateEmailDataForUser to bypass squad/points parsing
    jest.spyOn(service, "generateEmailDataForUser").mockResolvedValue({
      gameweek: 37,
      weeklyPoints: 50,
      weeklyPosition: 1,
      totalPoints: 1000,
      overallPosition: 1,
      squadName: "User Squad",
      topPerformer: "Player A",
      topPerformerPoints: 15,
      worstPerformer: "Player B",
      worstPerformerPoints: 2,
      gwRank: 1,
      rankChange: 0,
      gameweekDates: "17 May-18 May, 2026"
    });

    const result = await service.sendWeeklySummaries();
    expect(result.success).toBe(true);
    expect(result.sentCount).toBe(1);
    expect(mockSendWeeklySummary).toHaveBeenCalled();
  });

  test("sendWeeklySummaries should skip users who have opted out of weekly summaries", async () => {
    mockIsGameweekCompleteVal = true;
    mockRankingsDocExists = true;
    mockRankingsData = [{ userId: "user1", rank: 1 }];
    mockUsersDocs = [
      {
        id: "user1",
        data: {
          email: "user1@example.com",
          displayName: "User One",
          emailNotifications: { weeklySummary: false }
        }
      }
    ];

    const result = await service.sendWeeklySummaries();
    expect(result.success).toBe(true);
    expect(result.sentCount).toBe(0);
    expect(mockSendWeeklySummary).not.toHaveBeenCalled();
  });
});
