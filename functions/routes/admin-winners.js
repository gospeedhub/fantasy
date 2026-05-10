const express = require("express");
const router = express.Router();
const appConfig = require("../config/app_config");
const admin = require("firebase-admin");
const WinnerSelectionService = require("../services/WinnerSelectionService");
const BracketSelectionService = require("../services/BracketSelectionService");
const { authenticateUser, requireAdmin, requirePermission } = require("../middleware/auth");

const winnerService = new WinnerSelectionService();
const bracketService = new BracketSelectionService();

/**
 * GET /api/admin/winners/weekly - List all weekly winners
 */
router.get("/weekly", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { season } = req.query;
    let query = admin.firestore().collection("weekly_winners").orderBy("gameweek", "desc");
    if (season) {
      const safe = season.replace("/", "-");
      query = query.where("season", "==", safe);
    }
    const snap = await query.limit(50).get();
    const winners = snap.docs.map((doc) => {
      const d = doc.data();
      return {
        id: doc.id,
        ...d,
        processedAt: d.processedAt?.toDate?.()?.toISOString() || d.processedAt,
      };
    });
    res.json({ success: true, data: winners, count: winners.length });
  } catch (error) {
    console.error("[ADMIN WINNERS] Error fetching weekly winners:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * GET /api/admin/winners/season - List all season winners
 */
router.get("/season", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const snap = await admin.firestore().collection("season_winners").get();
    const winners = snap.docs.map((doc) => {
      const d = doc.data();
      return {
        id: doc.id,
        ...d,
        processedAt: d.processedAt?.toDate?.()?.toISOString() || d.processedAt,
      };
    });
    res.json({ success: true, data: winners, count: winners.length });
  } catch (error) {
    console.error("[ADMIN WINNERS] Error fetching season winners:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * POST /api/admin/winners/weekly/:gameweek - Trigger weekly winner selection
 */
router.post("/weekly/:gameweek", authenticateUser, requireAdmin, requirePermission("manage_awards"), async (req, res) => {
  try {
    const { gameweek } = req.params;
    const { season = appConfig.getCurrentSeasonString() } = req.body;
    console.log(`[ADMIN] Manual Weekly Winner triggered for GW${gameweek}, Season ${season}`);
    const result = await winnerService.processWeeklyWinner(parseInt(gameweek), season);
    res.json(result);
  } catch (error) {
    console.error("[ADMIN] Error processing weekly winner:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * POST /api/admin/winners/season - Trigger season winner selection
 */
router.post("/season", authenticateUser, requireAdmin, requirePermission("manage_awards"), async (req, res) => {
  try {
    const { season = appConfig.getCurrentSeasonString() } = req.body;
    console.log(`[ADMIN] Manual Season Winner triggered for Season ${season}`);
    const result = await winnerService.processSeasonWinner(season);
    res.json(result);
  } catch (error) {
    console.error("[ADMIN] Error processing season winner:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * DELETE /api/admin/winners/weekly/:docId - Remove a weekly winner record
 */
router.delete("/weekly/:docId", authenticateUser, requireAdmin, requirePermission("manage_awards"), async (req, res) => {
  try {
    await admin.firestore().collection("weekly_winners").doc(req.params.docId).delete();
    res.json({ success: true, message: "Weekly winner record deleted." });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * DELETE /api/admin/winners/season/:docId - Remove a season winner record
 */
router.delete("/season/:docId", authenticateUser, requireAdmin, requirePermission("manage_awards"), async (req, res) => {
  try {
    await admin.firestore().collection("season_winners").doc(req.params.docId).delete();
    res.json({ success: true, message: "Season winner record deleted." });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ============================================================================
// PREDICTION WINNER ROUTES
// ============================================================================

/**
 * GET /api/admin/winners/season-prediction - Get the finalized prediction winner
 */
router.get("/season-prediction", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { season = appConfig.getCurrentSeasonString() } = req.query;
    const safeSeason = season.replace("/", "-");
    const docId = `pred_${safeSeason}`;

    const doc = await admin.firestore()
      .collection("season_prediction_winners")
      .doc(docId)
      .get();

    if (!doc.exists) {
      return res.json({ success: true, data: null, message: `No prediction winner recorded for ${season} yet.` });
    }

    const d = doc.data();
    res.json({
      success: true,
      data: {
        id: doc.id,
        ...d,
        winnerPredictedAt: d.winnerPredictedAt?.toDate?.()?.toISOString() || d.winnerPredictedAt,
        processedAt: d.processedAt?.toDate?.()?.toISOString() || d.processedAt,
      },
    });
  } catch (error) {
    console.error("[ADMIN] Error fetching prediction winner:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * POST /api/admin/winners/season-prediction - Trigger prediction winner selection
 * Body: { season }  (champion auto-detected from standings/{season}/teams)
 */
router.post("/season-prediction", authenticateUser, requireAdmin, requirePermission("manage_awards"), async (req, res) => {
  try {
    const { season = appConfig.getCurrentSeasonString() } = req.body;
    console.log(`[ADMIN] Manual Prediction Winner triggered — season: ${season}`);
    const result = await winnerService.processPredictionWinner(season);
    res.json(result);
  } catch (error) {
    console.error("[ADMIN] Error processing prediction winner:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * DELETE /api/admin/winners/season-prediction/:docId - Remove prediction winner record
 */
router.delete("/season-prediction/:docId", authenticateUser, requireAdmin, requirePermission("manage_awards"), async (req, res) => {
  try {
    await admin.firestore().collection("season_prediction_winners").doc(req.params.docId).delete();
    res.json({ success: true, message: "Prediction winner record deleted." });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ============================================================================
// BRACKET/TOURNAMENT WINNER ROUTE
// ============================================================================

/**
 * POST /api/admin/winners/bracket - Trigger bracket winner selection
 * Body: { season, dryRun }
 */
router.post("/bracket", authenticateUser, requireAdmin, requirePermission("manage_awards"), async (req, res) => {
  try {
    const { season = "2026", dryRun = false } = req.body;
    console.log(`[ADMIN] Manual Bracket Winner triggered — season: ${season}, dryRun: ${dryRun}`);
    
    // Call the selection service directly
    const result = await bracketService.runSelection({ season, dryRun });
    res.json(result);
  } catch (error) {
    console.error("[ADMIN] Error processing bracket winner:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;

