const logger = require("firebase-functions/logger");

/**
 * PlayersDailyUpdateService
 * Dedicated service for synchronizing player rosters and statistics.
 * This service ensures the player list in Firestore stays accurate with API-Football data.
 */
class PlayersDailyUpdateService {
  constructor() {
    this._admin = null;
    this._db = null;
  }

  get admin() {
    if (!this._admin) {
      this._admin = require("firebase-admin");
    }
    return this._admin;
  }

  get db() {
    if (!this._db) {
      this._db = this.admin.firestore();
    }
    return this._db;
  }

  /**
   * Main sync entry point for the daily cron job.
   * Refreshes rosters for all teams in the Premier League.
   * 
   * @return {Promise<Object>} Sync results summary
   */
  async syncAllPlayersRosters() {
    try {
      logger.info("[PLAYERS-DAILY] Starting daily player roster synchronization...");

      const PremierLeagueService = require("./PremierLeagueService");
      const service = new PremierLeagueService();

      // Execute full league sync
      const result = await service.syncLeagueStatistics();

      if (result && result.syncedTeams > 0) {
        logger.info(`[PLAYERS-DAILY] Successfully synced ${result.syncedTeams} teams.`);
      }

      return result;
    } catch (error) {
      logger.error("[PLAYERS-DAILY] Daily player roster sync failed:", error);
      throw error;
    }
  }
}

module.exports = PlayersDailyUpdateService;
