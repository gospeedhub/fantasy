const ReferralService = require('../../services/ReferralService');
const admin = require('firebase-admin');

// Mock Firebase Admin
jest.mock('firebase-admin', () => {
  const mockFieldValue = {
    increment: jest.fn((val) => `increment(${val})`),
    serverTimestamp: jest.fn(() => 'serverTimestamp()'),
    arrayUnion: jest.fn((val) => `arrayUnion(${val})`),
  };

  const mockBatch = {
    set: jest.fn(),
    update: jest.fn(),
    commit: jest.fn(),
  };

  const mockFirestore = {
    collection: jest.fn().mockReturnThis(),
    doc: jest.fn().mockReturnThis(),
    get: jest.fn(),
    set: jest.fn(),
    update: jest.fn(),
    batch: jest.fn(() => mockBatch),
    FieldValue: mockFieldValue,
  };

  const mockAdmin = {
    firestore: jest.fn(() => mockFirestore),
    apps: [],
    initializeApp: jest.fn(),
  };

  // Some code uses admin.firestore.FieldValue, others use firestore().FieldValue
  mockAdmin.firestore.FieldValue = mockFieldValue;

  return mockAdmin;
});

describe('ReferralService', () => {
  let referralService;
  let mockBatch;

  beforeEach(() => {
    referralService = new ReferralService();
    mockBatch = admin.firestore().batch();
    jest.clearAllMocks();
  });

  describe('calculateReferralPath', () => {
    test('should return [referrerId] for a direct referral with no upstream', () => {
      const path = referralService.calculateReferralPath('referrer1', []);
      expect(path).toEqual(['referrer1']);
    });

    test('should append to referrer path and slice to 3 levels', () => {
      const path1 = referralService.calculateReferralPath('referrer1', ['grandparent']);
      expect(path1).toEqual(['referrer1', 'grandparent']);

      const path2 = referralService.calculateReferralPath('referrer1', ['grandparent', 'greatgrandparent']);
      expect(path2).toEqual(['referrer1', 'grandparent', 'greatgrandparent']);

      const path3 = referralService.calculateReferralPath('referrer1', ['grandparent', 'greatgrandparent', 'ignored']);
      expect(path3).toEqual(['referrer1', 'grandparent', 'greatgrandparent']);
    });
  });

  describe('distributeReferralRewards', () => {
    const newUserId = 'child';
    const displayName = 'Child User';

    test('should award 5 points for direct referral (Level 1)', async () => {
      const referralPath = ['parent'];
      const updates = await referralService.distributeReferralRewards(mockBatch, newUserId, displayName, referralPath);

      expect(updates).toHaveLength(1);
      expect(updates[0]).toMatchObject({
        userId: 'parent',
        points: 5,
        source: 'referral_bonus'
      });
      expect(mockBatch.update).toHaveBeenCalledWith(
        expect.anything(),
        expect.objectContaining({ totalPoints: expect.anything() })
      );
    });

    test('should award 5, 3 points for secondary referral (Level 2)', async () => {
      const referralPath = ['parent', 'grandparent'];
      const updates = await referralService.distributeReferralRewards(mockBatch, newUserId, displayName, referralPath);

      expect(updates).toHaveLength(2);
      expect(updates[0].points).toBe(5); // Parent
      expect(updates[1].points).toBe(3); // Grandparent
    });

    test('should award 5, 3, 1 points for tertiary referral (Level 3)', async () => {
      const referralPath = ['parent', 'grandparent', 'greatgrandparent'];
      const updates = await referralService.distributeReferralRewards(mockBatch, newUserId, displayName, referralPath);

      expect(updates).toHaveLength(3);
      expect(updates[0].points).toBe(5);
      expect(updates[1].points).toBe(3);
      expect(updates[2].points).toBe(1);
     
      updates.forEach(update => {
        expect(update.source).toBe('referral_bonus');
      });
    });

    test('should create referral transactions and hierarchy updates', async () => {
      const referralPath = ['parent'];
      const result = await referralService.distributeReferralRewards(
        mockBatch,
        newUserId,
        displayName,
        referralPath,
        7, // gameweek
        "2025/26" // season
      );

      // Verify transaction creation and hierarchy initialization
      // set is called for:
      // 1. pointsTransactions doc
      // 2. referralHierarchy doc
      expect(mockBatch.set).toHaveBeenCalledTimes(2); 
      // Verify user points update (only the direct parent in this test scenario)
      expect(mockBatch.update).toHaveBeenCalledTimes(1); 
    });
  });

  describe('getReferralBonusStats', () => {
    test('should calculate correct stats from transactions', async () => {
      const mockTransactions = [
        { data: () => ({ type: 'level1_bonus', points: 5 }) },
        { data: () => ({ type: 'level1_bonus', points: 5 }) },
        { data: () => ({ type: 'level2_bonus', points: 3 }) },
        { data: () => ({ type: 'level3_bonus', points: 1 }) },
      ];

      const mockFirestore = admin.firestore();
      mockFirestore.collection.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        get: jest.fn().mockResolvedValue(mockTransactions),
      });

      const stats = await referralService.getReferralBonusStats('user123');

      expect(stats.totalBonusPoints).toBe(14);
      expect(stats.level1.points).toBe(10);
      expect(stats.level1.count).toBe(2);
      expect(stats.level2.points).toBe(3);
      expect(stats.level3.points).toBe(1);
    });
  });
});
