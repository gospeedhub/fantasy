const RegistrationService = require("../../services/RegistrationService");
const admin = require("firebase-admin");

// Mock dependencies
const mockDb = {
  collection: jest.fn(),
  batch: jest.fn(),
};

const mockReferralService = {
  calculateReferralPath: jest.fn(),
  distributeReferralRewards: jest.fn(),
};

const mockUserPointsService = {
  updateUserPoints: jest.fn().mockResolvedValue({ success: true }),
  initializeUserPoints: jest.fn(),
};

const mockFcmService = {
  sendNotificationToUserId: jest.fn().mockResolvedValue({ success: true }),
};

// Mock GameweekService
jest.mock("../../services/GameweekService", () => {
  return jest.fn().mockImplementation(() => ({
    getCurrentGameweek: jest.fn().mockResolvedValue(7),
  }));
});

describe("RegistrationService", () => {
  let registrationService;
  let mockBatch;

  beforeEach(() => {
    jest.clearAllMocks();
    
    mockBatch = {
      set: jest.fn().mockReturnThis(),
      update: jest.fn().mockReturnThis(),
      commit: jest.fn().mockResolvedValue(true),
    };
    mockDb.batch.mockReturnValue(mockBatch);

    registrationService = new RegistrationService(
      mockDb,
      mockReferralService,
      mockUserPointsService,
      mockFcmService
    );
  });

  describe("registerUser", () => {
    const userId = "test_user_123";
    const regData = {
      displayName: "Test User",
      email: "test@example.com",
    };

    const createMockDoc = (exists, data = {}) => ({
        exists,
        data: () => data
    });

    test("should register a new user successfully without referral", async () => {
      const mockUserRef = { 
          get: jest.fn()
            .mockResolvedValueOnce(createMockDoc(false)) // First check
            .mockResolvedValueOnce(createMockDoc(true, { ...regData })), // Final return
          id: userId 
      };
      
      mockDb.collection.mockImplementation((name) => {
        if (name === "users") return { doc: jest.fn().mockReturnValue(mockUserRef) };
        if (name === "inviteCodes") {
            return { doc: jest.fn().mockImplementation(() => ({
                get: jest.fn().mockResolvedValue(createMockDoc(false))
            }))};
        }
        return { doc: jest.fn().mockReturnValue({ id: "random_id" }) };
      });

      const result = await registrationService.registerUser(userId, regData);

      expect(result.success).toBe(true);
      expect(result.isNewUser).toBe(true);
      expect(mockBatch.set).toHaveBeenCalledWith(mockUserRef, expect.anything());
    });

    test("should handle registration with a valid referral code", async () => {
      const referralCode = "REF12345";
      const referrerId = "referrer_abc";
      const referralPath = [referrerId];
      
      const mockUserRef = { 
          get: jest.fn()
            .mockResolvedValueOnce(createMockDoc(false))
            .mockResolvedValueOnce(createMockDoc(true, { ...regData })),
          id: userId 
      };
      const mockReferrerRef = {
          get: jest.fn().mockResolvedValue(createMockDoc(true, { referralPath: [] }))
      };
      const mockInviteCodeRef = {
          get: jest.fn().mockResolvedValue(createMockDoc(true, { userId: referrerId, isActive: true }))
      };

      mockDb.collection.mockImplementation((name) => {
        if (name === "users") {
            return { doc: jest.fn().mockImplementation(id => id === userId ? mockUserRef : mockReferrerRef) };
        }
        if (name === "inviteCodes") {
            return { doc: jest.fn().mockImplementation(code => code === referralCode ? mockInviteCodeRef : { 
                get: jest.fn().mockResolvedValue(createMockDoc(false)) 
            }) };
        }
        return { doc: jest.fn().mockReturnValue({ id: "random_id" }) };
      });

      mockReferralService.calculateReferralPath.mockReturnValue(referralPath);
      mockReferralService.distributeReferralRewards.mockResolvedValue([
          { userId: referrerId, points: 5, source: "referral_bonus", metadata: {} }
      ]);

      const result = await registrationService.registerUser(userId, { ...regData, referralCode });

      expect(result.success).toBe(true);
      expect(mockReferralService.distributeReferralRewards).toHaveBeenCalledWith(
          mockBatch,
          userId,
          regData.displayName,
          referralPath,
          7,
          "2025/26"
      );
    });

    test("should prevent self-referral error during invite mapping", async () => {
        const referralCode = "SELF_REF";
        const mockUserRef = { 
            get: jest.fn()
                .mockResolvedValueOnce(createMockDoc(false))
                .mockResolvedValueOnce(createMockDoc(true, { ...regData })),
            id: userId 
        };
        const mockSelfInviteRef = {
            get: jest.fn().mockResolvedValue(createMockDoc(true, { userId: userId, isActive: true }))
        };

        mockDb.collection.mockImplementation((name) => {
            if (name === "users") return { doc: jest.fn().mockReturnValue(mockUserRef) };
            if (name === "inviteCodes") {
                return { doc: jest.fn().mockImplementation(code => code === referralCode ? mockSelfInviteRef : {
                    get: jest.fn().mockResolvedValue(createMockDoc(false))
                })};
            }
            return { doc: jest.fn().mockReturnValue({ id: "random_id" }) };
        });

        const result = await registrationService.registerUser(userId, { ...regData, referralCode });
        expect(result.success).toBe(true);
        expect(mockReferralService.distributeReferralRewards).not.toHaveBeenCalled();
    });
  });
});
