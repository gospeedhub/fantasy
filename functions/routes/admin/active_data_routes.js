const express = require("express");
const router = express.Router();
const MasterDataService = require("../../services/MasterDataService");
const { authenticateUser, requireAdmin } = require("../../middleware/auth");

/**
 * @route GET /api/admin/active-data/teams
 * @desc Get all teams currently in the active season
 * @access Private (Admin)
 */
router.get("/teams", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const teams = await MasterDataService.getActiveSeasonTeams();
    res.json({ success: true, data: teams });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/active-data/teams
 * @desc Assign a team from the Master Pool to the current season
 * @access Private (Admin)
 */
router.post("/teams", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { teamId } = req.body;
    if (!teamId) {
      return res.status(400).json({ success: false, error: "teamId is required" });
    }

    const result = await MasterDataService.assignTeamToSeason(teamId);
    res.json(result);
  } catch (error) {
    console.error("[ACTIVE-DATA] Error assigning team:", error.message);
    const status = error.message.includes("LIMIT_REACHED") ? 400 : 500;
    res.status(status).json({ success: false, error: error.message });
  }
});

/**
 * @route PATCH /api/admin/active-data/teams/:id
 * @desc Update fields for an active team (Manual Overlay)
 * @access Private (Admin)
 */
router.patch("/teams/:id", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await MasterDataService.updateActiveTeam(id, req.body);
    res.json(result);
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route DELETE /api/admin/active-data/teams/:id
 * @desc Remove a team from the active season
 * @access Private (Admin)
 */
router.delete("/teams/:id", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await MasterDataService.deleteTeamFromSeason(id);
    res.json(result);
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/active-data/teams/replace
 * @desc Swap an old team with a new one (Atomic)
 * @access Private (Admin)
 */
router.post("/teams/replace", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { oldTeamId, newTeamId } = req.body;
    if (!oldTeamId || !newTeamId) {
      return res.status(400).json({ success: false, error: "Both oldTeamId and newTeamId are required" });
    }

    const result = await MasterDataService.replaceTeamInSeason(oldTeamId, newTeamId);
    
    // Automatically Seed Players for the new team in the active season
    console.log(`[ACTIVE-DATA] Team swap successful. Triggering squad seed for ${newTeamId}...`);
    try {
      const syncResult = await MasterDataService.syncActiveTeamPlayers(newTeamId);
      result.newPlayersCount = syncResult.count;
    } catch (syncError) {
      console.error("[ACTIVE-DATA] Background squad seed failed:", syncError.message);
      // We don't fail the whole request since the team swap did succeed
      result.syncError = syncError.message;
    }

    res.json(result);
  } catch (error) {
    console.error("[ACTIVE-DATA] Error replacing team:", error.message);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route POST /api/admin/active-data/players
 * @desc Assign a player from the Master Pool to a team
 * @access Private (Admin)
 */
router.post("/players", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { playerId, teamId, manualData } = req.body;
    if (!playerId || !teamId) {
      return res.status(400).json({ success: false, error: "playerId and teamId are required" });
    }

    const result = await MasterDataService.assignPlayerToTeam(playerId, teamId, manualData);
    res.json(result);
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route PATCH /api/admin/active-data/players/:id
 * @desc Update fields for an active player (Manual Overlay)
 * @access Private (Admin)
 */
router.patch("/players/:id", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await MasterDataService.updateActivePlayer(id, req.body);
    res.json(result);
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route DELETE /api/admin/active-data/players/:id
 * @desc Remove a player from the active season
 * @access Private (Admin)
 */
router.delete("/players/:id", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await MasterDataService.deletePlayerFromSeason(id);
    res.json(result);
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route GET /api/admin/active-data/fixtures/gameweek/:week
 * @desc Get all fixtures for a specific gameweek
 * @access Private (Admin)
 */
router.get("/fixtures/gameweek/:week", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { week } = req.params;
    const FixtureProcessingService = require("../../services/FixtureProcessingService");
    const fixtureService = new FixtureProcessingService();
    const fixtures = await fixtureService.getFixturesByGameweek(week);
    res.json({ success: true, data: fixtures });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route GET /api/admin/active-data/fixtures/schema-path
 * @desc Get the correct Firestore path for the current season's fixtures
 * @access Private (Admin)
 */
router.get("/fixtures/schema-path", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const path = await MasterDataService.getFixturesPath();
    res.json({ success: true, path: path });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route GET /api/admin/active-data/:collection/schema
 * @desc Discovery: Learn the doc schema from existing records
 * @access Private (Admin)
 */
router.get("/:collection(*)/schema", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { collection } = req.params;
    const skeleton = await MasterDataService.getCollectionSkeleton(collection);
    res.json({ success: true, schema: skeleton });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route PATCH /api/admin/active-data/:collection/:id/generic
 * @desc Generic document editor route (add/edit/delete fields)
 * @access Private (Admin)
 */
router.patch("/:collection(*)/:id/generic", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { collection, id } = req.params;
    const { updates, deletions } = req.body;
    
    const result = await MasterDataService.patchDocumentFields(collection, id, { 
      updates: updates || {}, 
      deletions: deletions || [] 
    });
    
    res.json(result);
  } catch (error) {
    console.error("[ACTIVE-DATA] Generic patch failed:", error.message);
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route DELETE /api/admin/active-data/:collection/:id/generic
 * @desc Generic document deletion route
 * @access Private (Admin)
 */
router.delete("/:collection(*)/:id/generic", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { collection, id } = req.params;
    const result = await MasterDataService.deleteDocument(collection, id);
    res.json(result);
  } catch (error) {
    console.error("[ACTIVE-DATA] Generic delete failed:", error.message);
    res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;
