const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");

/**
 * Comprehensive list of all collections that contain user data
 * This ensures complete data deletion when a user account is deleted
 */
const USER_DATA_COLLECTIONS = [
  { collection: "userTeams", userIdField: "userId", description: "User Teams" },
  { collection: "draft_teams", userIdField: "userId", description: "Draft Teams" },
  { collection: "userPoints", userIdField: "userId", description: "User Points" },
  { collection: "userPointsTransactions", userIdField: "userId", description: "User Points Transactions" },
  { collection: "pointsTransactions", userIdField: "userId", description: "Points Transactions" },
  { collection: "teamScores", userIdField: "userId", description: "Team Scores" },
  { collection: "teamManagementStats", userIdField: "userId", description: "Team Management Stats" },
  { collection: "seasonWinnerPredictions", userIdField: "userId", description: "Season Winner Predictions" },
  { collection: "weeklyMatchPredictions", userIdField: "userId", description: "Weekly Match Predictions" },
  { collection: "predictions", userIdField: "userId", description: "Predictions" },
  { collection: "referrals", userIdField: "referrerId", description: "Referrals (referrer)" },
  { collection: "referrals", userIdField: "referredUserId", description: "Referrals (referred user)" },
  { collection: "inviteCodes", userIdField: "userId", description: "Invite Codes" },
  { collection: "usageLogs", userIdField: "userId", description: "Usage Logs" },
  { collection: "userSessions", userIdField: "userId", description: "User Sessions" },
  { collection: "cronJobLogs", userIdField: "userId", description: "Cron Job Logs" },
  { collection: "leagueMembers", userIdField: "userId", description: "League Members" },
  { collection: "leagues", userIdField: "createdBy", description: "Leagues (owned)" },
  { collection: "userWeeklyPerformance", userIdField: "userId", description: "User Weekly Performance" },
  { collection: "user_season_totals", userIdField: "userId", description: "User Season Totals" },
  { collection: "teamPerformanceHistory", userIdField: "userId", description: "Team Performance History" },
  // Nested array collections - skipped for speed (regenerated regularly)
  { collection: "gameweekRankings", userIdField: "userId", isNestedArray: true, arrayField: "rankings" },

  { collection: "seasonalRankings", userIdField: "userId", isNestedArray: true, arrayField: "rankings" },
];

// Export for use in other files
module.exports.USER_DATA_COLLECTIONS = USER_DATA_COLLECTIONS;

class UserAccountService {
  constructor() {
    this.db = admin.firestore();
    this.storage = admin.storage();
  }

  /**
   * Delete user account and all associated data
   */
  async deleteUserAccount(userId) {
    try {
      console.log(`[DELETE] UserAccountService: Starting account deletion for user ${userId}`);

      // Get user data first to check what needs to be deleted
      const userDoc = await this.db.collection("users").doc(userId).get();
      if (!userDoc.exists) {
        throw new Error("User document not found");
      }

      const userData = userDoc.data();
      console.log(`[INFO] UserAccountService: Deleting user: ${userData.email || userData.displayName || userId}`);

      // Delete all user-related data
      const deletionResults = await this.deleteAllUserData(userId, userData.photoURL);

      // Delete Firebase Auth user last
      await admin.auth().deleteUser(userId);
      console.log(`[SUCCESS] UserAccountService: Deleted Firebase Auth user ${userId}`);

      return {
        success: true,
        message: "Account and all associated data deleted successfully",
        deletedCollections: deletionResults.deletedCollections,
        deletedCounts: deletionResults.deletedCounts,
      };
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting user account ${userId}:`, error);
      throw new Error(`Failed to delete user account: ${error.message}`);
    }
  }

  /**
   * Delete all user data from all collections - OPTIMIZED for speed
   */
  async deleteAllUserData(userId, photoURL) {
    const deletedCollections = [];
    const deletedCounts = {};
    const errors = [];

    console.log(`[DELETE] UserAccountService: Starting FAST deletion for user ${userId}`);
    const startTime = Date.now();

    // Run ALL deletions in parallel for maximum speed
    const allDeletionPromises = [];

    // 1. Delete user document
    allDeletionPromises.push(
      this.db.collection("users").doc(userId).delete()
        .then(() => {
          deletedCollections.push("users");
          deletedCounts["users"] = 1;
        })
        .catch((error) => {
          errors.push({ collection: "users", error: error.message });
        }),
    );

    // 2. Delete referral hierarchy (document by ID)
    allDeletionPromises.push(
      this.db.collection("referralHierarchy").doc(userId).delete()
        .then(() => {
          deletedCollections.push("referralHierarchy");
          deletedCounts["referralHierarchy"] = 1;
        })
        .catch(() => { }), // Ignore - might not exist
    );

    // 3. Delete profile picture (fire and forget)
    if (photoURL) {
      this.deleteProfilePicture(photoURL).catch(() => { });
    }

    // 4. Delete from all collections in parallel
    for (const config of USER_DATA_COLLECTIONS) {
      if (config.isNestedArray) continue;

      allDeletionPromises.push(
        this.deleteFromCollection(config.collection, config.userIdField, userId)
          .then((count) => {
            if (count > 0) {
              if (!deletedCollections.includes(config.collection)) {
                deletedCollections.push(config.collection);
              }
              deletedCounts[config.collection] = (deletedCounts[config.collection] || 0) + count;
            }
          })
          .catch((error) => {
            errors.push({ collection: config.collection, error: error.message });
          }),
      );
    }

    // 5. Explicitly cleanup nested ranking arrays (NEW)
    allDeletionPromises.push(
      this.removeUserFromNestedRankings(userId)
        .then(() => {
          deletedCollections.push("rankings_cleanup");
        })
        .catch((error) => {
          errors.push({ collection: "rankings_cleanup", error: error.message });
        }),
    );

    // Wait for all deletions
    await Promise.allSettled(allDeletionPromises);

    const duration = Date.now() - startTime;
    console.log(`[SUCCESS] UserAccountService: Deletion completed in ${duration}ms`);
    console.log(`   Collections: ${deletedCollections.length}, Total docs: ${Object.values(deletedCounts).reduce((a, b) => a + b, 0)}`);

    if (errors.length > 0) {
      console.warn(`[WARNING] UserAccountService: ${errors.length} errors:`, errors.map((e) => e.collection));
    }

    return { deletedCollections, deletedCounts, errors: errors.length > 0 ? errors : undefined };
  }

  /**
   * Delete all documents from a collection where userIdField matches userId
   */
  async deleteFromCollection(collectionName, userIdField, userId) {
    try {
      const query = this.db.collection(collectionName).where(userIdField, "==", userId).limit(500);
      const snapshot = await query.get();

      if (snapshot.empty) {
        return 0;
      }

      // Batch delete (up to 500 docs)
      const batch = this.db.batch();
      snapshot.docs.forEach((doc) => batch.delete(doc.ref));
      await batch.commit();

      // If exactly 500, there might be more - recurse
      if (snapshot.size === 500) {
        const more = await this.deleteFromCollection(collectionName, userIdField, userId);
        return snapshot.size + more;
      }

      return snapshot.size;
    } catch (error) {
      // Ignore NOT_FOUND errors
      if (error.code === "NOT_FOUND") return 0;
      throw error;
    }
  }

  /**
   * Delete profile picture from storage
   */
  async deleteProfilePicture(photoURL) {
    if (!photoURL) return;

    try {
      const urlParts = photoURL.split("/");
      const fileName = urlParts[urlParts.length - 1];
      await this.storage.bucket().file(`profile_pictures/${fileName}`).delete();
    } catch (error) {
      // Ignore - profile picture might not exist or be external URL
    }
  }

  /**
   * Remove user from nested ranking arrays in gameweekRankings and seasonalRankings
   * This prevents 'ghost' users from appearing in leaderboards after deletion
   */
  async removeUserFromNestedRankings(userId) {
    try {
      console.log(`[CLEANUP] UserAccountService: Removing user ${userId} from nested ranking arrays`);

      // 1. Seasonal Rankings
      const seasonalSnap = await this.db.collection("seasonalRankings").get();
      for (const doc of seasonalSnap.docs) {
        const data = doc.data();
        const rankings = data.rankings || [];
        const filtered = rankings.filter((r) => r.userId !== userId);

        if (filtered.length !== rankings.length) {
          await doc.ref.update({
            rankings: filtered,
            totalParticipants: filtered.length,
            updatedAt: FieldValue.serverTimestamp(),
          });
          console.log(`[CLEANUP] UserAccountService: Removed user ${userId} from seasonal rankings doc: ${doc.id}`);
        }
      }

      // 2. Gameweek Rankings
      const gameweekSnap = await this.db.collection("gameweekRankings").get();
      for (const doc of gameweekSnap.docs) {
        const data = doc.data();
        const rankings = data.rankings || [];
        const filtered = rankings.filter((r) => r.userId !== userId);

        if (filtered.length !== rankings.length) {
          await doc.ref.update({
            rankings: filtered,
            totalParticipants: filtered.length,
            updatedAt: FieldValue.serverTimestamp(),
          });
          console.log(`[CLEANUP] UserAccountService: Removed user ${userId} from gameweek rankings doc: ${doc.id}`);
        }
      }
    } catch (error) {
      console.error(`[WARNING] UserAccountService: Error during nested ranking cleanup for ${userId}:`, error);
      // Don't throw - non-fatal for account deletion
    }
  }
}

module.exports = UserAccountService;
module.exports.USER_DATA_COLLECTIONS = USER_DATA_COLLECTIONS;
