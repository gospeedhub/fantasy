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
      const season = appConfig.getCurrentSeasonString(); // Firestore format (e.g., '2024/25')
      const seasonYear = appConfig.getCurrentSeasonYear(); // API-Football numeric year (e.g., 2024)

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

        // Get players from API (using 2024 season)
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

        // Save player statistics (using 2024/25 season format)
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
      const syncStatus = await this.getSyncStatus();
      const status = syncStatus.find((s) => s.data_type === dataType);
      return status && status.sync_status === "completed";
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

    // Special handling for single player stats smart sync (granular)
    if (dataType === "player_stats" && filters.playerId) {
      const stats = await this.getDataFromFirestore(dataType, filters);

      // If no stats in Firestore, sync from API
      if (!stats && apiUsage.canMakeRequest) {
        console.log(`[REFRESHING] DataSync: Missing stats for player ${filters.playerId}, syncing from API...`);
        await this.syncPlayerStatistics(filters.playerId);
        return await this.getDataFromFirestore(dataType, filters);
      }

      return stats;
    }

    const dataAvailable = await this.isDataAvailable(dataType);

    // If we have data in Firestore and API limit is reached, use Firestore
    if (dataAvailable && !apiUsage.canMakeRequest) {
      console.log(`[INFO] DataSync: Using Firestore data for ${dataType} (API limit reached)`);
      return await this.getDataFromFirestore(dataType, filters);
    }

    // If we don't have data in Firestore, try to sync
    if (!dataAvailable && apiUsage.canMakeRequest) {
      console.log(`[REFRESHING] DataSync: Syncing ${dataType} from API...`);
      try {
        await this.syncDataType(dataType);
        return await this.getDataFromFirestore(dataType, filters);
      } catch (error) {
        console.error(`[ERROR] DataSync: Failed to sync ${dataType}:`, error.message);
        // Fall back to Firestore as a last resort, even if it might not be fully synced
        // This is better than returning an empty list/throwing when the API is unreachable
        console.log(`[INFO] DataSync: Falling back to available Firestore data for ${dataType}`);
        return await this.getDataFromFirestore(dataType, filters);
      }
    }

    // Special handling for single player stats smart sync
    if (dataType === "player_stats" && filters.playerId) {
      const stats = await this.getDataFromFirestore(dataType, filters);

      // If no stats in Firestore, or explicit refresh requested (not implemented yet, but good practice), sync
      if (!stats && apiUsage.canMakeRequest) {
        console.log(`[REFRESHING] DataSync: Missing stats for player ${filters.playerId}, syncing from API...`);
        await this.syncPlayerStatistics(filters.playerId);
        return await this.getDataFromFirestore(dataType, filters);
      }

      if (stats) return stats;
    }

    // Use Firestore data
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
