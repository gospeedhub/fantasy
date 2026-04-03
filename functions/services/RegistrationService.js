const admin = require("firebase-admin");
const appConfig = require("../config/app_config");
const { FieldValue } = require("firebase-admin/firestore");
const { v4: uuidv4 } = require("uuid");
const GameweekService = require("./GameweekService");

/**
 * Service for handling user registration and onboarding.
 * Coordinates user creation, invite code generation, and referral processing.
 */
class RegistrationService {
  /**
   * @param {admin.firestore.Firestore} db - Firestore database instance.
   * @param {Object} referralService - ReferralService instance.
   * @param {Object} userPointsService - UserPointsService instance.
   * @param {Object} fcmService - FCMService instance.
   */
  constructor(db, referralService, userPointsService, fcmService) {
    this.db = db || admin.firestore();
    this.referralService = referralService;
    this.userPointsService = userPointsService;
    this.fcmService = fcmService;
    this.gameweekService = new GameweekService();
  }

  /**
   * Generates a unique 8-character invite code.
   * @returns {Promise<string>}
   */
  async generateUniqueInviteCode() {
    let inviteCode;
    let isUnique = false;
    let attempts = 0;

    while (!isUnique && attempts < 10) {
      inviteCode = uuidv4().replace(/-/g, "").substring(0, 8).toUpperCase();
      const doc = await this.db.collection("inviteCodes").doc(inviteCode).get();
      if (!doc.exists) {
        isUnique = true;
      }
      attempts++;
    }

    if (!isUnique) throw new Error("Failed to generate unique invite code");
    return inviteCode;
  }

  /**
   * Registers or updates a user in the referral system.
   */
  async registerUser(userId, data) {
    const { displayName, email, referralCode } = data;
    const batch = this.db.batch();

    try {
      // 0. Fetch current gameweek context
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      const season = appConfig.getCurrentSeasonString();

      // 1. Check if user already exists
      const userRef = this.db.collection("users").doc(userId);
      const userDoc = await userRef.get();
      const userExists = userDoc.exists;
      const userData = userExists ? userDoc.data() : {};

      // 2. Handle existing user case (idempotency)
      if (userExists && userData.inviteCode && userData.referralPath) {
        return {
          success: true,
          message: "User already registered",
          user: userData,
          isNewUser: false,
          inviteCode: userData.inviteCode,
        };
      }

      // 3. Referral Validation
      let referredBy = userData.referredBy || null;
      let referralPath = userData.referralPath || [];

      if (referralCode && !referredBy) {
        const inviteCodeDoc = await this.db.collection("inviteCodes").doc(referralCode).get();
        if (inviteCodeDoc.exists && inviteCodeDoc.data().isActive) {
            const referrerUserId = inviteCodeDoc.data().userId;
            if (referrerUserId !== userId) {
                const referrerDoc = await this.db.collection("users").doc(referrerUserId).get();
                if (referrerDoc.exists) {
                    referredBy = referrerUserId;
                    referralPath = this.referralService.calculateReferralPath(
                        referrerUserId,
                        referrerDoc.data().referralPath || []
                    );
                }
            }
        }
      }

      // 4. Generate/Assign invite code
      const inviteCode = userData.inviteCode || await this.generateUniqueInviteCode();

      // 5. Calculate Points
      let pointsToAward = 0;
      let signupBonusAwarded = false;

      if (!userData.hasReceivedSignupBonus) {
        pointsToAward += 30;
        signupBonusAwarded = true;
      }

      // 6. Build User Document
      const userUpdate = {
        uid: userId,
        email: email || userData.email,
        displayName: displayName || userData.displayName,
        inviteCode,
        totalPoints: FieldValue.increment(pointsToAward),
        totalReferrals: userData.totalReferrals || 0,
        referredBy,
        referralPath,
        referralLevel: 0, 
        hasReceivedSignupBonus: true,
        signupBonus: FieldValue.increment(signupBonusAwarded ? 30 : 0),
        updatedAt: FieldValue.serverTimestamp(),
      };

      if (!userExists) {
        userUpdate.createdAt = FieldValue.serverTimestamp();
        batch.set(userRef, userUpdate);
      } else {
        batch.update(userRef, userUpdate);
      }

      // 7. Initialize referral hierarchy for the new user
      const hierarchyRef = this.db.collection("referralHierarchy").doc(userId);
      batch.set(hierarchyRef, {
          userId,
          level1: [],
          level2: [],
          level3: [],
          userNames: {},
          totalNetwork: 0,
          updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });

      // 8. Invite Code Record
      batch.set(this.db.collection("inviteCodes").doc(inviteCode), {
        code: inviteCode,
        userId: userId,
        isActive: true,
        usageCount: userData.totalReferrals || 0,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });

      // 9. Distribute Referral Rewards
      let unifiedUpdates = [];
      if (referredBy && referralCode) {
        // New user's bonus for being referred
        batch.update(userRef, {
            totalPoints: FieldValue.increment(5),
        });

        const rewardsUpdates = await this.referralService.distributeReferralRewards(
          batch,
          userId,
          displayName,
          referralPath,
          currentGameweek,
          season
        );
        unifiedUpdates = [...rewardsUpdates];

        unifiedUpdates.push({
          userId,
          points: 5,
          source: "referral_signup",
          metadata: { 
              referredBy,
              gameweek: currentGameweek,
              season: season
          }
        });

        const referralId = this.db.collection("referrals").doc().id;
        batch.set(this.db.collection("referrals").doc(referralId), {
          id: referralId,
          referrerId: referredBy,
          referredUserId: userId,
          inviteCode: referralCode,
          pointsAwarded: 5,
          level: 1,
          status: "completed",
          createdAt: FieldValue.serverTimestamp(),
        });
        
        batch.update(this.db.collection("inviteCodes").doc(referralCode), {
          usageCount: FieldValue.increment(1),
        });
      }

      // 10. Signup bonus unified update
      if (signupBonusAwarded) {
        unifiedUpdates.push({
          userId,
          points: 30,
          source: "signup_bonus",
          metadata: { 
              description: "Signup bonus",
              gameweek: currentGameweek,
              season: season
          }
        });
      }

      // 11. Record registration log
      const logId = this.db.collection("registrationLogs").doc().id;
      batch.set(this.db.collection("registrationLogs").doc(logId), {
        id: logId,
        userId,
        email: email || userData.email,
        displayName,
        referralCode: referralCode || null,
        timestamp: FieldValue.serverTimestamp(),
      });

      // 12. Commit
      await batch.commit();

      // 13. Sync with Unified Points
      if (this.userPointsService && unifiedUpdates.length > 0) {
        try {
            await Promise.all(unifiedUpdates.map(update => 
                this.userPointsService.updateUserPoints(
                    update.userId, 
                    update.source, 
                    update.points, 
                    update.metadata
                )
            ));
        } catch (syncError) {
            console.error("Points sync failure:", syncError);
        }
      }

      // 14. Welcome Notification
      if (this.fcmService && signupBonusAwarded) {
        this.fcmService.sendNotificationToUserId(
            userId,
            "🎉 Welcome Bonus Earned!",
            "Congratulations! You've earned 30 points for joining GoSpeed Hub!",
            { type: "signup_bonus", points: "30" }
        ).catch(err => console.error("Welcome notification failed:", err));
      }

      return {
        success: true,
        isNewUser: !userExists,
        userId,
        inviteCode,
        user: (await userRef.get()).data() // Return updated data
      };

    } catch (error) {
      console.error("RegistrationService.registerUser error:", error);
      throw error;
    }
  }
}

module.exports = RegistrationService;
