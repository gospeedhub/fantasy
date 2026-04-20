const express = require("express");
const router = express.Router();
const masterDataService = require("../../services/MasterDataService");
const { authenticateUser, requireAdmin } = require("../../middleware/auth");

/**
 * @route   POST /api/admin/master/sync/teams
 * @desc    Sync all English teams (PL down to L2) into Master Reference Pool
 * @access  Admin
 */
router.post("/sync/teams", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const result = await masterDataService.syncTeamsFromAPI();
    res.json(result);
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route   GET /api/admin/master/teams
 * @desc    Get all teams from the Master Reference Pool
 * @access  Admin
 */
router.get("/teams", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const teams = await masterDataService.getAllMasterTeams();
    res.json({ success: true, count: teams.length, data: teams });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route   GET /api/admin/master/teams/search
 * @desc    Search the Master Reference Pool for teams
 * @access  Admin
 */
router.get("/teams/search", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { q } = req.query;
    const teams = await masterDataService.searchTeams(q);
    res.json({ success: true, count: teams.length, data: teams });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

/**
 * @route   GET /api/admin/master/players/search
 * @desc    Search the Master Reference Pool (and API) for players
 * @access  Admin
 */
router.get("/players/search", authenticateUser, requireAdmin, async (req, res) => {
  try {
    const { q, teamId } = req.query;
    const players = await masterDataService.searchPlayers(q, teamId);
    res.json({ success: true, count: players.length, data: players });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;
