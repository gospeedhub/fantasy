const ApiFootballService = require("./ApiFootballService");
const FirestoreSyncService = require("./FirestoreSyncService");

class DataSyncService {
  constructor() {
    this.apiService = new ApiFootballService();
    this.dbService = new FirestoreSyncService();
    this.isSyncing = false;
  }

  /**
   * Sync all data from API-Football to Firestore
   */
  async syncAllData() {
    if (this.isSyncing) {
      console.log("[WARNING] DataSync: Sync already in progress");
      return { status: "already_syncing" };
    }

    this.isSyncing = true;
    const syncResults = {
      teams: { success: false, records: 0, error: null },
      players: { success: false, records: 0, error: null },
      standings: { success: false, records: 0, error: null },
      fixtures: { success: false, records: 0, error: null },
    };

    try {
      console.log("[STARTUP] DataSync: Starting full data synchronization...");

      // Check API usage before starting
      const apiUsage = await this.apiService.getApiUsageStats();
      console.log(`[INFO] DataSync: API Usage - ${apiUsage.requestsUsed}/${apiUsage.dailyLimit} requests used today`);

      if (!apiUsage.canMakeRequest) {
        throw new Error("Daily API limit reached. Cannot sync data.");
      }

      // Sync teams first
      console.log("📋 DataSync: Syncing teams...");
      await this.updateSyncStatus("teams", "syncing");

      // Production: Use dynamic season data
      const appConfig = require("../config/app_config");
      const season = appConfig.getCurrentSeasonString(); // Firestore format (e.g., '2025/26')
      const seasonYear = appConfig.getCurrentSeasonYear(); // API-Football numeric year (e.g., 2025)

      try {
        const teams = await this.apiService.getPremierLeagueTeams();
        await this.dbService.upsertTeams(teams);
        await this.updateSyncStatus("teams", "completed", teams.length);
        syncResults.teams = { success: true, records: teams.length, error: null };
        console.log(`[SUCCESS] DataSync: Synced ${teams.length} teams`);
      } catch (error) {
        await this.updateSyncStatus("teams", "failed", 0, error.message);
        syncResults.teams = { success: false, records: 0, error: error.message };
        console.error("[ERROR] DataSync: Failed to sync teams:", error.message);
      }

      // Sync league standings
      console.log("[DATA] DataSync: Syncing league standings...");
      await this.updateSyncStatus("standings", "syncing");

      try {
        const standings = await this.apiService.getPremierLeagueStandings(seasonYear);
        await this.dbService.upsertLeagueStandings(standings, season);
        await this.updateSyncStatus("standings", "completed", standings.length);
        syncResults.standings = { success: true, records: standings.length, error: null };
        console.log(`[SUCCESS] DataSync: Synced ${standings.length} standings`);
      } catch (error) {
        await this.updateSyncStatus("standings", "failed", 0, error.message);
        syncResults.standings = { success: false, records: 0, error: error.message };
        console.error("[ERROR] DataSync: Failed to sync standings:", error.message);
      }

      // Sync fixtures
      console.log("📅 DataSync: Syncing fixtures...");
      await this.updateSyncStatus("fixtures", "syncing");

      try {
        const fixtures = await this.apiService.getPremierLeagueFixtures(seasonYear);
        await this.dbService.upsertFixtures(fixtures, season);
        await this.updateSyncStatus("fixtures", "completed", fixtures.length);
        syncResults.fixtures = { success: true, records: fixtures.length, error: null };
        console.log(`[SUCCESS] DataSync: Synced ${fixtures.length} fixtures`);
      } catch (error) {
        await this.updateSyncStatus("fixtures", "failed", 0, error.message);
        syncResults.fixtures = { success: false, records: 0, error: error.message };
        console.error("[ERROR] DataSync: Failed to sync fixtures:", error.message);
      }

      // Sync players (this will use most API calls)
      console.log("👥 DataSync: Syncing players...");
      await this.updateSyncStatus("players", "syncing");

      try {
        const playersResult = await this.syncPlayers();
        await this.updateSyncStatus("players", "completed", playersResult.totalPlayers);
        syncResults.players = { success: true, records: playersResult.totalPlayers, error: null };
        console.log(`[SUCCESS] DataSync: Synced ${playersResult.totalPlayers} players`);
      } catch (error) {
        await this.updateSyncStatus("players", "failed", 0, error.message);
        syncResults.players = { success: false, records: 0, error: error.message };
        console.error("[ERROR] DataSync: Failed to sync players:", error.message);
      }

      // Final API usage check
      const finalApiUsage = await this.apiService.getApiUsageStats();
      console.log(`[INFO] DataSync: Final API Usage - ${finalApiUsage.requestsUsed}/${finalApiUsage.dailyLimit} requests used today`);

      console.log("[SUCCESS] DataSync: Full synchronization completed!");
      return { status: "completed", results: syncResults };
    } catch (error) {
      console.error("[ERROR] DataSync: Full synchronization failed:", error.message);
      return { status: "failed", error: error.message, results: syncResults };
    } finally {
      this.isSyncing = false;
    }
  }

  /**
   * Sync players from all teams
   */
  async syncPlayers() {
    const teams = await this.dbService.getTeams();
    let totalPlayers = 0;
    let totalStats = 0;

    // Production: Use dynamic season data
    const appConfig = require("../config/app_config");
    const season = appConfig.getCurrentSeasonString(); // Firestore format
    const seasonYear = appConfig.getCurrentSeasonYear(); // API-Football numeric year

    console.log(`👥 DataSync: Syncing players from ${teams.length} teams...`);

    for (const team of teams) {
      try {
        console.log(`📋 DataSync: Syncing players for ${team.name}...`);

        // Get players from API (using configured season)
        // Note: apiService.getTeamPlayers already includes essential statistics for each player!
        const players = await this.apiService.getTeamPlayers(team.id, seasonYear);

        // Update team information in player data
        const updatedPlayers = players.map((player) => ({
          ...player,
          teamShortName: team.shortName,
          teamName: team.name,
        }));

        // 1. Save players to database
        await this.dbService.upsertPlayers(updatedPlayers);
        totalPlayers += players.length;

        // 2. Extract and save player statistics from the team response
        // This eliminates the need for 25-30 individual API calls PER TEAM.
        const playerStats = {};
        for (const player of players) {
          if (player.statistics) {
            playerStats[player.id] = player.statistics;
            totalStats++;
          }
        }

        // Save player statistics (using configured season format)
        if (Object.keys(playerStats).length > 0) {
          await this.dbService.upsertPlayerStatistics(playerStats, season);
        }

        console.log(`[SUCCESS] DataSync: Synced ${players.length} players and ${Object.keys(playerStats).length} stats for ${team.name} in 1-2 API calls.`);
      } catch (error) {
        console.error(`[ERROR] DataSync: Failed to sync players for team ${team.name}:`, error.message);
      }
    }

    return { totalPlayers, totalStats };
  }

  /**
   * Sync specific data type
   */
  async syncDataType(dataType) {
    if (this.isSyncing) {
      throw new Error("Sync already in progress");
    }

    this.isSyncing = true;

    try {
      switch (dataType) {
        case "teams":
          await this.updateSyncStatus("teams", "syncing");
          const teams = await this.apiService.getPremierLeagueTeams();
          await this.dbService.upsertTeams(teams);
          await this.updateSyncStatus("teams", "completed", teams.length);
          return { success: true, records: teams.length };

        case "standings":
          await this.updateSyncStatus("standings", "syncing");
          const standings = await this.apiService.getPremierLeagueStandings();
          await this.dbService.upsertLeagueStandings(standings);
          await this.updateSyncStatus("standings", "completed", standings.length);
          return { success: true, records: standings.length };

        case "fixtures":
          await this.updateSyncStatus("fixtures", "syncing");
          const fixtures = await this.apiService.getPremierLeagueFixtures();
          await this.dbService.upsertFixtures(fixtures);
          await this.updateSyncStatus("fixtures", "completed", fixtures.length);
          return { success: true, records: fixtures.length };

        case "players":
          await this.updateSyncStatus("players", "syncing");
          const playersResult = await this.syncPlayers();
          await this.updateSyncStatus("players", "completed", playersResult.totalPlayers);
          return { success: true, records: playersResult.totalPlayers };

        default:
          throw new Error(`Unknown data type: ${dataType}`);
      }
    } catch (error) {
      await this.updateSyncStatus(dataType, "failed", 0, error.message);
      throw error;
    } finally {
      this.isSyncing = false;
    }
  }

  /**
   * Get data from Firestore
   */
  async getDataFromFirestore(dataType, filters = {}) {
    try {
      switch (dataType) {
        case "teams":
          return await this.dbService.getTeams();

        case "players":
          return await this.dbService.getPlayers(filters);

        case "player_stats":
          return await this.dbService.getPlayerStatistics(filters.playerId);

        case "standings":
          return await this.dbService.getLeagueStandings();

        case "fixtures":
          return await this.dbService.getFixtures();

        default:
          throw new Error(`Unknown data type: ${dataType}`);
      }
    } catch (error) {
      console.error(`[ERROR] DataSync: Error getting ${dataType} from Firestore:`, error.message);
      throw error;
    }
  }

  /**
   * Update sync status
   */
  async updateSyncStatus(dataType, status, recordsSynced = 0, errorMessage = null) {
    await this.dbService.updateSyncStatus(dataType, status, recordsSynced, errorMessage);
  }

  /**
   * Get sync status
   */
  async getSyncStatus() {
    return await this.dbService.getSyncStatus();
  }

  /**
   * Get API usage statistics
   */
  async getApiUsageStats() {
    return await this.apiService.getApiUsageStats();
  }

  /**
   * Check if data is available in database
   */
  async isDataAvailable(dataType) {
    try {
      // Instead of relying on syncStatus doc, check if we actually have data
      let hasData = false;
      const admin = require("firebase-admin");
      const db = admin.firestore();

      if (dataType === "teams") {
        const snapshot = await db.collection("teams").limit(1).get();
        hasData = !snapshot.empty;
      } else if (dataType === "players") {
        const snapshot = await db.collection("players").limit(1).get();
        hasData = !snapshot.empty;
      } else if (dataType === "standings") {
        const snapshot = await db.collection("standings").limit(1).get();
        hasData = !snapshot.empty;
      } else if (dataType === "fixtures") {
        const snapshot = await db.collection("fixtures").limit(1).get();
        hasData = !snapshot.empty;
      } else {
        const syncStatus = await this.getSyncStatus();
        const status = syncStatus.find((s) => s.data_type === dataType);
        hasData = status && status.sync_status === "completed";
      }

      return hasData;
    } catch (error) {
      console.error("[ERROR] DataSync: Error checking data availability:", error.message);
      return false;
    }
  }

  /**
   * Get data (from API if available, otherwise from Firestore)
   */
  async getData(dataType, filters = {}) {
    const apiUsage = await this.apiService.getApiUsageStats();

    // 1. Special handling for statistics (Granular, per-player)
    if (dataType === "player_stats" && filters.playerId) {
      // Always check Firestore first
      const stats = await this.getDataFromFirestore(dataType, filters);

      // Only sync if missing and API is allowed
      if (!stats && apiUsage.canMakeRequest) {
        console.log(`[REFRESHING] DataSync: Missing stats for player ${filters.playerId} in Firestore, syncing from API...`);
        await this.syncPlayerStatistics(filters.playerId);
        return await this.getDataFromFirestore(dataType, filters);
      }

      return stats;
    }

    // 2. Generic handling for other data types (Teams, Players, Standings, etc.)
    const dataAvailable = await this.isDataAvailable(dataType);

    // Prioritize Firestore: return if we have ANY data
    if (dataAvailable) {
      console.log(`[INFO] DataSync: Using existing Firestore data for ${dataType}`);
      return await this.getDataFromFirestore(dataType, filters);
    }

    // Only if no data in Firestore and we can make requests, sync
    if (apiUsage.canMakeRequest) {
      console.log(`[REFRESHING] DataSync: Missing ${dataType} in Firestore, syncing from API...`);
      try {
        await this.syncDataType(dataType);
        return await this.getDataFromFirestore(dataType, filters);
      } catch (error) {
        console.error(`[ERROR] DataSync: Sync failed for ${dataType}:`, error.message);
        // Last resort: return whatever Firestore has
        return await this.getDataFromFirestore(dataType, filters);
      }
    }

    // Final fallback: Return whatever is in Firestore if we can't sync
    return await this.getDataFromFirestore(dataType, filters);
  }

  /**
   * Sync statistics for a single player
   */
  async syncPlayerStatistics(playerId) {
    if (this.isSyncing) {
      console.log(`[WARNING] DataSync: Sync already in progress, skipping player ${playerId} sync`);
      return { success: false, reason: "sync_in_progress" };
    }

    this.isSyncing = true;

    // Production: Use dynamic season data
    const appConfig = require("../config/app_config");
    const season = appConfig.getCurrentSeasonString(); // Firestore format
    const seasonYear = appConfig.getCurrentSeasonYear(); // API-Football numeric year

    try {
      console.log(`[REFRESHING] DataSync: Syncing statistics for player ${playerId}...`);

      const stats = await this.apiService.getPlayerStatistics(playerId, seasonYear);

      if (stats) {
        const playerStats = {};
        playerStats[playerId] = stats;

        await this.dbService.upsertPlayerStatistics(playerStats, season);
        console.log(`[SUCCESS] DataSync: Synced statistics for player ${playerId}`);
        return { success: true };
      } else {
        console.warn(`[WARNING] DataSync: No statistics found for player ${playerId}`);
        return { success: false, reason: "no_data" };
      }
    } catch (error) {
      console.error(`[ERROR] DataSync: Failed to sync player ${playerId} statistics:`, error.message);
      return { success: false, error: error.message };
    } finally {
      this.isSyncing = false;
    }
  }
}

module.exports = DataSyncService;
