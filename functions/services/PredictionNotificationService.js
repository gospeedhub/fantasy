const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const admin = require("firebase-admin");
const appConfig = require("../config/app_config");
const FCMService = require("./FCMService");
const PredictionService = require("./PredictionService");

/**
 * PredictionNotificationService
 * Sends push notifications to ALL users when predictions window opens
 * (within 24 hours before first match kickoff, sent only once per gameweek)
 *
 * Detection logic matches the prediction banner in the frontend:
 * - Window opens when: hoursUntilKickoff > 0 && hoursUntilKickoff <= 24
 * - Notification sent once when window opens (triggered by cron job check)
 *
 * NOTE: This service is currently in the backend but could be moved to Cloud Functions
 * for better cost efficiency and scalability. Cloud Functions would be triggered by
 * Cloud Scheduler and only run when needed (pay-per-use).
 */
class PredictionNotificationService {
  constructor() {
    this.db = admin.firestore();
    this.fcmService = new FCMService();
  }

  /**
   * Get the first upcoming match from Firestore
   * Handles both Timestamp and String kickoff formats
   * @return {Promise<Object|null>} Match document data or null
   */
  async getFirstUpcomingMatch() {
    const now = new Date();
    const nowISO = now.toISOString();

    // Prioritize fixtures collection with safe season format (2025_26)
    const seasonId = appConfig.getCurrentSeasonString().replace(/\//g, "_");

    let matchesSnapshot = await this.db
      .collection("fixtures")
      .doc(seasonId)
      .collection("matches")
      .where("kickoff", ">", nowISO)
      .orderBy("kickoff", "asc")
      .limit(1)
      .get();

    // Fallback: Try with Timestamp if ISO string yielded nothing (handles mixed data)
    if (matchesSnapshot.empty) {
      matchesSnapshot = await this.db
        .collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .where("kickoff", ">", Timestamp.now())
        .orderBy("kickoff", "asc")
        .limit(1)
        .get();
    }

    // Secondary Fallback: Try alternative season formats
    if (matchesSnapshot.empty) {
      const altSeasonId = appConfig.getCurrentSeasonString().replace(/\//g, "-");
      matchesSnapshot = await this.db
        .collection("fixtures")
        .doc(altSeasonId)
        .collection("matches")
        .where("kickoff", ">", nowISO)
        .orderBy("kickoff", "asc")
        .limit(1)
        .get();
    }

    // Tertiary Fallback: Try direct matches collection
    if (matchesSnapshot.empty) {
      matchesSnapshot = await this.db
        .collection("matches")
        .where("kickoff", ">", nowISO)
        .orderBy("kickoff", "asc")
        .limit(1)
        .get();
    }

    if (matchesSnapshot.empty) {
      return null;
    }

    return matchesSnapshot.docs[0].data();
  }

  /**
   * Parse kickoff time from match data
   * Handles multiple date formats (Timestamp, ISO string, date field)
   * @param {Object} matchData - Match document data
   * @return {Date|null} Parsed kickoff time or null
   */
  parseKickoffTime(matchData) {
    if (matchData.kickoff && matchData.kickoff.toDate) {
      return matchData.kickoff.toDate();
    }
    if (matchData.kickoff && typeof matchData.kickoff === "string") {
      return new Date(matchData.kickoff);
    }
    if (matchData.date && typeof matchData.date === "string") {
      return new Date(matchData.date);
    }
    return null;
  }

  /**
   * Check if predictions window is open (within 3 days of first match kickoff)
   * and send notifications to ALL users (only once per gameweek)
   */
  async checkAndNotifyPredictionsOpen() {
    try {
      console.log("[PREDICTION NOTIFICATION] Checking if predictions window is open...");

      // Get first upcoming match
      const firstMatch = await this.getFirstUpcomingMatch();

      if (!firstMatch) {
        console.log("[PREDICTION NOTIFICATION] No upcoming matches found");
        return {
          success: true,
          message: "No upcoming matches found - nothing to notify",
          notified: false,
        };
      }

      // Parse kickoff time
      const kickoffTime = this.parseKickoffTime(firstMatch);

      if (!kickoffTime) {
        console.error("[PREDICTION NOTIFICATION] Invalid kickoff format:", firstMatch.kickoff);
        return {
          success: false,
          message: "Invalid kickoff time format",
        };
      }

      const now = new Date();
      const timeUntilKickoff = kickoffTime.getTime() - now.getTime();
      const hoursUntilKickoff = timeUntilKickoff / (1000 * 60 * 60);
      const daysUntilKickoff = hoursUntilKickoff / 24;

      console.log(`[PREDICTION NOTIFICATION] First match kickoff: ${kickoffTime.toISOString()}`);
      console.log(`[PREDICTION NOTIFICATION] Days until kickoff: ${daysUntilKickoff.toFixed(2)}`);

      if (firstMatch.isHidden === true) {
        console.log("[PREDICTION NOTIFICATION] First match is hidden. Skipping.");
        return {
          success: true,
          message: "First match is hidden - no notification needed",
          notified: false,
        };
      }

      // Check if the prediction window is OPEN according to the centralized rules
      const predictionService = new PredictionService();
      const statusEval = await predictionService.evaluatePredictionStatus(firstMatch);

      if (!statusEval.isOpen) {
        console.log(`[PREDICTION NOTIFICATION] Prediction window not open yet. Status: ${statusEval.status}, Message: ${statusEval.message}`);
        return {
          success: true,
          message: `Prediction window not open yet: ${statusEval.message}`,
          notified: false,
          hoursUntilKickoff: hoursUntilKickoff,
          daysUntilKickoff: daysUntilKickoff,
        };
      }

      // Get gameweek to check if we've already sent notification
      const gameweek = firstMatch.gameweek || 1;
      const season = firstMatch.season || appConfig.getCurrentSeasonString();
      const safeSeason = season.toString().replace(/\//g, "-");
      const notificationDocId = `gw${gameweek}_${safeSeason}`;

      // Check in Firestore if we've already sent notification for this gameweek
      const notificationDoc = await this.db
        .collection("predictionNotifications")
        .doc(notificationDocId)
        .get();

      if (notificationDoc.exists && !isManual) {
        const notificationData = notificationDoc.data();
        const sentAt = notificationData.sentAt?.toDate?.() || new Date(notificationData.sentAt);
        const hoursSinceSent = (now.getTime() - sentAt.getTime()) / (1000 * 60 * 60);

        console.log(`[PREDICTION NOTIFICATION] Notification already sent for Gameweek ${gameweek} at ${sentAt.toISOString()} (${hoursSinceSent.toFixed(2)} hours ago)`);
        return {
          success: true,
          message: "Notification already sent for this gameweek",
          notified: false,
          sentAt: sentAt.toISOString(),
          hoursSinceSent: hoursSinceSent,
        };
      }

      // Format time remaining for notification message
      const days = Math.floor(daysUntilKickoff);
      const hours = Math.floor(hoursUntilKickoff % 24);
      let timeRemaining;
      if (days > 0) {
        timeRemaining = days === 1 ? "1 day" : `${days} days`;
        if (hours > 0) {
          timeRemaining += ` and ${hours} hour${hours > 1 ? "s" : ""}`;
        }
      } else {
        const hoursOnly = Math.floor(hoursUntilKickoff);
        const minutes = Math.floor((hoursUntilKickoff - hoursOnly) * 60);
        timeRemaining = hoursOnly > 0 ?
          `${hoursOnly}h ${minutes}m` :
          `${minutes}m`;
      }

      console.log("[PREDICTION NOTIFICATION] Predictions window is open! Sending notifications to ALL users...");
      console.log(`[PREDICTION NOTIFICATION] First match starts in: ${timeRemaining}`);

      // Get ALL users (not just those with predictions) - use pagination for large user bases
      const batchSize = 1000; // Process in batches to avoid memory issues
      const allFcmTokens = [];
      let lastDoc = null;
      let totalUsers = 0;

      do {
        let usersQuery = this.db
          .collection("users")
          .where("fcmToken", "!=", null)
          .orderBy("fcmToken")
          .limit(batchSize);

        if (lastDoc) {
          usersQuery = usersQuery.startAfter(lastDoc);
        }

        const usersSnapshot = await usersQuery.get();

        if (usersSnapshot.empty) {
          break;
        }

        usersSnapshot.forEach((doc) => {
          const userData = doc.data();
          if (userData.fcmToken && userData.fcmToken.trim() !== "") {
            allFcmTokens.push(userData.fcmToken);
          }
        });

        totalUsers += usersSnapshot.size;
        lastDoc = usersSnapshot.docs[usersSnapshot.docs.length - 1];

        console.log(`[PREDICTION NOTIFICATION] Fetched ${allFcmTokens.length} FCM tokens from ${totalUsers} users...`);
      } while (lastDoc);

      if (allFcmTokens.length === 0) {
        console.log("[PREDICTION NOTIFICATION] No users with FCM tokens found");
        return {
          success: false,
          message: "No users with FCM tokens found",
        };
      }

      // Fetch current prediction settings to check status
      const settingsDoc = await this.db.collection("systemConfig").doc("predictions").get();
      const settings = settingsDoc.exists ? settingsDoc.data() : { status: "scheduled" };

      // If predictions are explicitly closed by admin, skip notifications
      if (settings.status === "forced_closed") {
        console.log("[PREDICTION NOTIFICATION] Predictions are forcefully CLOSED. Skipping notification.");
        return {
          success: false,
          message: "Predictions are closed by administrator",
        };
      }

      console.log(`[PREDICTION NOTIFICATION] Sending notifications to ${allFcmTokens.length} users`);

      // Prepare notification data
      const title = "Predictions Open!";
      const body = `Match predictions are now open! First match starts in ${timeRemaining}. Make your predictions now!`;
      const notificationData = {
        type: "prediction_open",
        gameweek: gameweek.toString(),
        season: season,
        kickoff: kickoffTime.toISOString(),
        timestamp: now.toISOString(),
      };

      // Send batch notification to all users
      // FCM allows max 500 tokens per multicast request
      const maxFcmBatchSize = 500;
      let successCount = 0;
      let failureCount = 0;

      for (let i = 0; i < allFcmTokens.length; i += maxFcmBatchSize) {
        const tokenBatch = allFcmTokens.slice(i, i + maxFcmBatchSize);
        console.log(`[PREDICTION NOTIFICATION] Sending batch ${Math.floor(i / maxFcmBatchSize) + 1} of ${Math.ceil(allFcmTokens.length / maxFcmBatchSize)} (${tokenBatch.length} tokens)...`);
        
        const result = await this.fcmService.sendNotificationToMultipleUsers(
          tokenBatch,
          title,
          body,
          notificationData,
        );
        
        if (result.success) {
          successCount += result.successCount || tokenBatch.length;
          failureCount += result.failureCount || 0;
        }
      }

      // Store notification sent record in Firestore
      await this.db
        .collection("predictionNotifications")
        .doc(notificationDocId)
        .set({
          gameweek: gameweek,
          season: season,
          sentAt: FieldValue.serverTimestamp(),
          firstMatchKickoff: Timestamp.fromDate(kickoffTime),
          usersNotified: successCount,
          failures: failureCount,
          fcmTokensCount: allFcmTokens.length,
          timeRemaining: timeRemaining,
          createdAt: FieldValue.serverTimestamp(),
        });

      console.log(`[PREDICTION NOTIFICATION] ✅ Notifications sent successfully to ${successCount} users`);
      console.log(`[PREDICTION NOTIFICATION] Notification record saved for Gameweek ${gameweek}`);

      return {
        success: true,
        message: "Predictions open notifications sent to all users",
        gameweek: gameweek,
        usersNotified: successCount,
        failures: failureCount,
        timeRemaining: timeRemaining,
        daysUntilKickoff: daysUntilKickoff,
      };
    } catch (error) {
      console.error("[ERROR] PredictionNotificationService: Error checking and notifying:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }
}

module.exports = PredictionNotificationService;


