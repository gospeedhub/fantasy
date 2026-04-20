const admin = require("firebase-admin");
const appConfig = require("../config/app_config");
const { FieldValue } = require("firebase-admin/firestore");

/**
 * Service for handling hierarchical referral logic.
 * Replaces static user levels with a relative, distance-based system.
 */
class ReferralService {
  /**
   * @param {admin.firestore.Firestore} db - Firestore database instance.
   */
  constructor(db) {
    this.db = db || admin.firestore();
  }

  /**
   * Calculates the referral path for a new user.
   * Path format: [ParentUID, GrandparentUID, GreatGrandparentUID]
   *
   * @param {string} referrerId - The direct sponsor's UID.
   * @param {string[]} referrerPath - The direct sponsor's own referralPath.
   * @returns {string[]} The new user's referralPath.
   */
  calculateReferralPath(referrerId, referrerPath = []) {
    if (!referrerId) return [];
    
    // Direct parent is index 0, grandparent index 1, etc.
    // New path = [Referrer, ...ReferrerAncestors]
    const path = [referrerId, ...(referrerPath || [])];
    
    // Limit to 3 levels as per requirements
    return path.slice(0, 3);
  }

  /**
   * Distributes rewards to the entire referral chain.
   * Awards 5 points to direct parent, 3 to grandparent, 1 to great-grandparent.
   *
   * @param {admin.firestore.WriteBatch} batch - Firestore write batch.
   * @param {string} newUserId - UID of the newly registered user.
   * @param {string} displayName - Name of the new user (for hierarchy logs).
   * @param {string[]} referralPath - Ancestor array of the new user.
   * @param {number} gameweek - Current gameweek for tracking.
   * @param {string} season - Current season for tracking.
   * @returns {Promise<Object[]>} List of updates for the unified points system.
   */
  async distributeReferralRewards(batch, newUserId, displayName, referralPath, gameweek, season) {
    if (!referralPath || referralPath.length === 0) return [];

    const unifiedUpdates = [];
    const rewards = [5, 3, 1]; // Points for Level 1, 2, 3

    // Iterate through ancestors (Level 1 to Level 3)
    for (let i = 0; i < referralPath.length; i++) {
        const referrerId = referralPath[i];
        const pointsToAward = rewards[i];
        const level = i + 1;

        if (!referrerId || pointsToAward <= 0) continue;

        // 1. Update referrer's user document
        const updateData = {
            totalPoints: FieldValue.increment(pointsToAward),
            updatedAt: FieldValue.serverTimestamp(),
        };
        
        // Only increment totalReferrals for the direct parent (Level 1)
        if (level === 1) {
            updateData.totalReferrals = FieldValue.increment(1);
        }

        batch.update(this.db.collection("users").doc(referrerId), updateData);

        // 2. Create points transaction record
        // Points transaction
        const transactionId = `ref_bonus_${level}_${newUserId}`;
        batch.set(this.db.collection("pointsTransactions").doc(transactionId), {
            id: transactionId,
            userId: referrerId,
            type: `level${level}_bonus`,
            points: pointsToAward,
            referralId: `ref_${newUserId}`,
            description: `Level ${level} referral bonus`,
            referredUserId: newUserId,
            createdAt: FieldValue.serverTimestamp(),
        });

        // 3. Update referral hierarchy (legacy structure support & scalable counts)
        const hierarchyRef = this.db.collection("referralHierarchy").doc(referrerId);
        batch.set(hierarchyRef, {
            [`level${level}`]: FieldValue.arrayUnion(newUserId),
            [`level${level}Count`]: FieldValue.increment(1),
            [`userNames.${newUserId}`]: displayName,
            // Store who invited this user (direct parent) so UIs don't rely on the users doc later.
            // This is safe to write into *all* ancestors' hierarchy docs because it is immutable per user.
            [`invitedBy.${newUserId}`]: referralPath[0] || referrerId,
            totalNetwork: FieldValue.increment(1),
            updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });

        // 3b. Scalable network storage: store each referral as its own doc (no 1MiB doc growth)
        const directInviterId = referralPath[0] || referrerId;
        const networkEntryRef = hierarchyRef.collection("network").doc(newUserId);
        batch.set(networkEntryRef, {
            referredUserId: newUserId,
            displayName: displayName,
            invitedBy: directInviterId,
            level: level, // relative to this ancestor doc
            season: season || appConfig.getCurrentSeasonString(),
            gameweek: gameweek || 0,
            createdAt: FieldValue.serverTimestamp(),
            updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });

        // 4. Queue update for unified points system
        unifiedUpdates.push({
            userId: referrerId,
            points: pointsToAward,
            source: "referral_bonus",
            metadata: {
                source: "referral_points",
                referralId: `ref_${newUserId}`,
                referredUserId: newUserId,
                description: `Referral bonus (Level ${level})`,
                level: level,
                gameweek: gameweek || 0,
                season: season || appConfig.getCurrentSeasonString()
            },
        });
    }

    return unifiedUpdates;
  }

  /**
   * Gets referral bonus statistics for a user.
   * @param {string} userId - User UID.
   * @returns {Promise<Object>} Statistics breakdown.
   */
  async getReferralBonusStats(userId) {
    try {
      const transactionsSnapshot = await this.db.collection("pointsTransactions")
        .where("userId", "==", userId)
        .where("type", "in", ["level1_bonus", "level2_bonus", "level3_bonus"])
        .get();

      const stats = {
        totalBonusPoints: 0,
        level1: { points: 0, count: 0 },
        level2: { points: 0, count: 0 },
        level3: { points: 0, count: 0 },
      };

      transactionsSnapshot.forEach(doc => {
        const data = doc.data();
        const level = data.type.match(/level(\d)_bonus/)[1];
        const points = data.points || 0;

        stats.totalBonusPoints += points;
        stats[`level${level}`].points += points;
        stats[`level${level}`].count += 1;
      });

      return stats;
    } catch (error) {
      console.error("Error getting referral bonus stats:", error);
      throw error;
    }
  }

  /**
   * Synchronizes a user's display name across all ancestors' referral hierarchy documents.
   * Ensures the name is retained even after account deletion.
   *
   * @param {string} userId - UID of the user whose name is changing.
   * @param {string} newDisplayName - The new display name.
   * @param {string[]} referralPath - Ancestor array of the user.
   * @returns {Promise<void>}
   */
  async updateDisplayNameInHierarchy(userId, newDisplayName, referralPath) {
    if (!referralPath || referralPath.length === 0) return;

    const batch = this.db.batch();

    // Update the name map for each ancestor in the hierarchy
    for (const ancestorId of referralPath) {
      if (!ancestorId) continue;

      const hierarchyRef = this.db.collection("referralHierarchy").doc(ancestorId);
      batch.set(hierarchyRef, {
        [`userNames.${userId}`]: newDisplayName,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });

      // Keep scalable network entries in sync too (if present).
      const networkEntryRef = hierarchyRef.collection("network").doc(userId);
      batch.set(networkEntryRef, {
        displayName: newDisplayName,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    }

    await batch.commit();
    console.log(`[SYNC] Synchronized display name for user ${userId} across ${referralPath.length} ancestors`);
  }
}


module.exports = ReferralService;
