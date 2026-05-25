const express = require("express");
const router = express.Router();
const admin = require("firebase-admin");
const { FieldValue,Timestamp } = require("firebase-admin/firestore");
const { authenticateUser, requireAdmin } = require("../middleware/auth");
const PredictionService = require("../services/PredictionService");
const FCMService = require("../services/FCMService");
const UnifiedDataService = require("../services/UnifiedDataService");

router.use(authenticateUser, requireAdmin);

/**
 * @route GET /api/admin/predictions/settings
 * @desc Get global prediction settings
 */
router.get("/settings", async (req, res) => {
  try {
    const db = admin.firestore();
    const doc = await db.collection("systemConfig").doc("predictions").get();
    
    if (!doc.exists) {
      return res.json({
        success: true,
        data: {
          status: "auto_24h",
          currentGameweek: 7,
          updatedAt: null,
        }
      });
    }
    
    const data = doc.data();
    // Default to auto_24h if status is missing or using old names
    if (!data.status || data.status === "auto") data.status = "auto_24h";
    if (data.status === "scheduled") data.status = "scheduled";
    if (data.status === "open") data.status = "forced_open";
    if (data.status === "closed") data.status = "forced_closed";
    
    // Ensure timestamps are formatted for frontend if they exist
    const responseData = { ...data };
    if (data.predictionOpeningTime) responseData.predictionOpeningTime = data.predictionOpeningTime.toDate().toISOString();
    if (data.predictionClosingTime) responseData.predictionClosingTime = data.predictionClosingTime.toDate().toISOString();

    res.json({
      success: true,
      data: responseData
    });
  } catch (error) {
    console.error("[ADMIN PREDICTIONS] Error getting settings:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/predictions/toggle
 * @desc Set global prediction status (auto_24h, scheduled, forced_open, forced_closed)
 */
router.post("/toggle", async (req, res) => {
  try {
    const { status, gameweek, reason, openingTime, closingTime } = req.body;
    const db = admin.firestore();
    const adminId = req.user.uid;
    
    // Validate status
    const statusMap = {
      "auto": "auto_24h",
      "auto_24h": "auto_24h",
      "scheduled": "scheduled",
      "forced_open": "forced_open",
      "forced_closed": "forced_closed"
    };
    
    const targetStatus = statusMap[status] || "auto_24h";
    
    // Require reason for manual overrides (forced_open or forced_closed)
    if ((targetStatus === "forced_open" || targetStatus === "forced_closed") && !reason) {
      return res.status(400).json({ 
        success: false, 
        error: "A reason is required for manual overrides." 
      });
    }
    
    const updateData = {
      status: targetStatus,
      updatedBy: adminId,
      reason: reason || (targetStatus === "auto_24h" ? "System Default (24h Window)" : "System Default"),
      updatedAt: FieldValue.serverTimestamp(),
    };
    
    if (gameweek) updateData.currentGameweek = parseInt(gameweek);
    if (targetStatus === "forced_open") updateData.lastOpenedAt = FieldValue.serverTimestamp();

    // Handle scheduled window timestamps
    if (targetStatus === "scheduled") {
      if (!openingTime || !closingTime) {
        return res.status(400).json({
          success: false,
          error: "Opening and closing times are required for scheduled mode."
        });
      }
     updateData.predictionOpeningTime = Timestamp.fromDate(new Date(openingTime));
     updateData.predictionClosingTime = Timestamp.fromDate(new Date(closingTime));
    }
    
    await db.collection("systemConfig").doc("predictions").set(updateData, { merge: true });
    
    const fcmService = new FCMService(db);
    
    // Notification Logic
    if (targetStatus === "forced_open") {
      await fcmService.sendNotificationToTopic("predictions_open", 
        "Predictions are OPEN! 🔮", 
        `Gameweek ${gameweek || 'next'} predictions are now live. Make your picks now!`
      );
    } else if (targetStatus === "forced_closed") {
      await fcmService.sendNotificationToTopic("predictions_closed", 
        "Predictions Closed 🔒", 
        "Predictions have been temporarily closed by administration." + (reason ? ` Reason: ${reason}` : "")
      );
    }
    
    res.json({
      success: true,
      message: `Predictions set to ${targetStatus} successfully`,
      data: updateData
    });
  } catch (error) {
    console.error("[ADMIN PREDICTIONS] Error toggling predictions:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/predictions/matches/toggle
 * @desc Toggle prediction for specific matches and set per-match status/scheduling
 */
router.post("/matches/toggle", async (req, res) => {
  try {
    const { matchId, enabled, isHidden, status, openingTime, closingTime } = req.body;
    const db = admin.firestore();
    
    const updateData = {};
    if (enabled !== undefined) updateData.predictionEnabled = enabled;
    if (isHidden !== undefined) updateData.isHidden = isHidden;
    
    // Per-match prediction status logic
    if (status) {
      const validStatuses = ["auto_24h", "scheduled", "forced_open", "forced_closed"];
      if (validStatuses.includes(status)) {
        updateData.predictionStatus = status;
      }
    }
    
    if (openingTime) {
      updateData.predictionOpeningTime = Timestamp.fromDate(new Date(openingTime));
    }
    
    if (closingTime) {
      updateData.predictionClosingTime = Timestamp.fromDate(new Date(closingTime));
    }

    const appConfig = require("../config/app_config");
    const seasonId = appConfig.getCurrentSeasonString().replace(/\//g, "_");
    const matchRef = db.collection("fixtures").doc(seasonId).collection("matches").doc(matchId.toString());
    const matchSnap = await matchRef.get();
    
    if (!matchSnap.exists) {
      return res.status(404).json({ success: false, error: "Match not found" });
    }
    
    const currentData = matchSnap.data();
    const currentStatus = currentData.predictionStatus || "auto_24h";
    const currentIsHidden = currentData.isHidden === true;

    // --- RULE ENFORCEMENT ---

    // 1. If trying to HIDE a match (isHidden: true)
    if (isHidden === true && !currentIsHidden) {
      // Must not be Open or Scheduled
      const predictionService = new PredictionService();
      const statusEval = await predictionService.evaluatePredictionStatus(currentData);
      
      if (statusEval.isOpen || currentStatus === "scheduled") {
        return res.status(400).json({ 
          success: false, 
          error: "You cannot hide a match that is currently OPEN or SCHEDULED for predictions." 
        });
      }
    }

    // 2. If trying to UPDATE STATUS (forced_open, scheduled, etc.)
    if (status && status !== currentStatus) {
      // Match must be visible (isHidden: false)
      if (currentIsHidden && isHidden !== false) {
        return res.status(400).json({ 
          success: false, 
          error: "This match is currently HIDDEN. You must SHOW the match before changing its prediction status." 
        });
      }
    }

    await matchRef.update(updateData);
    
    // Broadcast "pulse" to all users to refresh their fixture list
    await db.collection("systemConfig").doc("predictions").set({
      fixturesUpdatedAt: FieldValue.serverTimestamp()
    }, { merge: true });
    
    res.json({
      success: true,
      message: "Match prediction settings updated successfully",
      data: updateData
    });
  } catch (error) {
    console.error("[ADMIN PREDICTIONS] Error toggling match prediction:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/predictions/notify
 * @desc Manually send "Predictions Open" notification
 */
router.post("/notify", async (req, res) => {
  try {
    const { gameweek } = req.body;
    const db = admin.firestore();
    
    // Security check: Verify that predictions are actually forced_open
    const settingsDoc = await db.collection("systemConfig").doc("predictions").get();
    const settings = settingsDoc.exists ? settingsDoc.data() : {};
    
    if (settings.status !== "forced_open") {
      return res.status(403).json({ 
        success: false, 
        error: "Notifications can only be sent when predictions are manually opened." 
      });
    }

    const fcmService = new FCMService(db);
    const usersSnapshot = await db.collection("users").where("fcmToken", "!=", null).count().get();
    const recipientCount = usersSnapshot.data().count;

    await fcmService.sendNotificationToTopic("predictions_open", 
      "Predictions are OPEN! 🔮", 
      `Gameweek ${gameweek || 'current'} predictions are now live. Make your picks now!`
    );
    
    res.json({ 
      success: true, 
      message: "Notification sent successfully",
      recipientCount: recipientCount
    });
  } catch (error) {
    console.error("[ADMIN PREDICTIONS] Error sending notification:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/predictions/notify-bracket
 * @desc Manually send "Bracket Predictions Open" notification
 */
router.post("/notify-bracket", async (req, res) => {
  try {
    const db = admin.firestore();
    
    // Security check: Verify that bracket predictions are open
    const settingsDoc = await db.collection("systemConfig").doc("bracket").get();
    const settings = settingsDoc.exists ? settingsDoc.data() : {};
    
    if (settings.isPredictionOpen !== true) {
      return res.status(403).json({ 
        success: false, 
        error: "Notifications can only be sent when bracket predictions are marked as open." 
      });
    }

    const fcmService = new FCMService(db);
    const usersSnapshot = await db.collection("users").where("fcmToken", "!=", null).count().get();
    const recipientCount = usersSnapshot.data().count;

    await fcmService.sendNotificationToTopic("bracket_open", 
      "2026 Bracket Challenge Open! 🏆", 
      "The 2026 World Tournament Bracket prediction window is now LIVE! Make your picks before it closes."
    );
    
    res.json({ 
      success: true, 
      message: "Bracket Notification sent successfully",
      recipientCount: recipientCount
    });
  } catch (error) {
    console.error("[ADMIN PREDICTIONS] Error sending bracket notification:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;
