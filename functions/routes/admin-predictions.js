const express = require("express");
const router = express.Router();
const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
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
          status: "scheduled",
          currentGameweek: 7,
          updatedAt: null,
        }
      });
    }
    
    const data = doc.data();
    // Default to scheduled if status is missing or using old names
    if (!data.status || data.status === "auto") data.status = "scheduled";
    if (data.status === "open") data.status = "forced_open";
    if (data.status === "closed") data.status = "forced_closed";
    
    res.json({
      success: true,
      data: data
    });
  } catch (error) {
    console.error("[ADMIN PREDICTIONS] Error getting settings:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/predictions/toggle
 * @desc Set global prediction status (scheduled, forced_open, forced_closed)
 */
router.post("/toggle", async (req, res) => {
  try {
    const { status, gameweek, reason } = req.body;
    const db = admin.firestore();
    const adminId = req.user.uid;
    
    // Validate status (support both old and new names for transition)
    const statusMap = {
      "auto": "scheduled",
      "open": "forced_open",
      "closed": "forced_closed",
      "scheduled": "scheduled",
      "forced_open": "forced_open",
      "forced_closed": "forced_closed"
    };
    
    const targetStatus = statusMap[status] || "scheduled";
    
    // Require reason for manual overrides (forced_open or forced_closed)
    if (targetStatus !== "scheduled" && !reason) {
      return res.status(400).json({ 
        success: false, 
        error: "A reason is required for manual overrides." 
      });
    }
    
    const updateData = {
      status: targetStatus,
      updatedBy: adminId,
      reason: reason || "System Default",
      updatedAt: FieldValue.serverTimestamp(),
    };
    
    if (gameweek) updateData.currentGameweek = parseInt(gameweek);
    if (targetStatus === "forced_open") updateData.lastOpenedAt = FieldValue.serverTimestamp();
    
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
 * @desc Toggle prediction for specific matches
 */
router.post("/matches/toggle", async (req, res) => {
  try {
    const { matchId, enabled, isHidden } = req.body;
    const db = admin.firestore();
    
    const updateData = {};
    if (enabled !== undefined) updateData.predictionEnabled = enabled;
    if (isHidden !== undefined) updateData.isHidden = isHidden;
    
    const appConfig = require("../config/app_config");
    const seasonId = appConfig.getCurrentSeasonString().replace(/\//g, "_");
    
    await db.collection("fixtures")
      .doc(seasonId)
      .collection("matches")
      .doc(matchId.toString())
      .update(updateData);
    
    // Broadcast "pulse" to all users to refresh their fixture list
    await db.collection("systemConfig").doc("predictions").update({
      fixturesUpdatedAt: FieldValue.serverTimestamp()
    });
    
    res.json({
      success: true,
      message: "Match prediction status updated successfully"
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



module.exports = router;
