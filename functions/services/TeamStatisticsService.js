const { FieldValue } = require("firebase-admin/firestore");
const admin = require("firebase-admin");
const appConfig = require("../config/app_config");
const ScoringEngineService = require("./ScoringEngineService");
const PremierLeagueService = require("./PremierLeagueService");

class TeamStatisticsService {
  constructor() {
    this.db = admin.firestore();
    // mockDataService removed
    this.scoringEngine = new ScoringEngineService();
    this.premierLeagueService = new PremierLeagueService();
  }

  /**
   * Compute and store team statistics for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Object} Computed statistics
   */
  async computeTeamStatistics(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[STATISTICS] Computing team statistics for user: ${userId}`);

      // Get user team data
      const teamDoc = await this.db.collection("userTeams").doc(userId).get();
      if (!teamDoc.exists) {
        throw new Error("User team not found");
      }

      const teamData = teamDoc.data();
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];
      const allPlayerIds = [...selectedPlayers, ...substitutes];

      if (allPlayerIds.length === 0) {
        return this.getEmptyStatistics();
      }

      // Get enriched player details (info + stats + points) in a single batch flow
      const playerDetails = await this.getPlayerDetailsBatch(allPlayerIds);

      // Calculate team statistics using the enriched details
      const statistics = await this.calculateTeamStatistics(playerDetails, selectedPlayers, substitutes);

      // Store comprehensive data in teamManagementStats collection
      await this.storeTeamManagementStats(userId, teamData, playerDetails, statistics, season);

      console.log(`[SUCCESS] Team statistics computed and stored for user: ${userId}`);
      return statistics;
    } catch (error) {
      console.error(`[ERROR] Error computing team statistics for user ${userId}:`, error);
      throw error;
    }
  }

  async getPlayerStatisticsBatch(playerIds) {
    if (!playerIds || playerIds.length === 0) return [];

    try {
      console.log(`[BATCH-OPT] Fetching statistics for ${playerIds.length} players using Unified Batch Flow`);

      // 1. Fetch player basic details in batch
      const players = await this.premierLeagueService.getPlayersBatch(playerIds);

      // 2. Fetch player statistics in batch
      const statsMap = await this.premierLeagueService.getPlayersStatisticsBatch(playerIds);

      // 3. Map to required structure for TeamStatisticsService
      const playerStats = players.map((player) => {
        const stats = statsMap.get(player.id) || {
          goals: 0, assists: 0, fantasyPoints: 0, totalPoints: 0, cleanSheets: 0, saves: 0, yellowCards: 0, redCards: 0,
        };

        return {
          playerId: player.id,
          name: player.name,
          position: player.position,
          marketValue: player.marketValue || 0,
          totalPoints: stats.totalPoints || stats.pointsTotal || 0,
          fantasyPoints: stats.fantasyPoints || stats.pointsTotal || 0,
          matchesPlayed: stats.appearances || 0,
          averagePoints: stats.averagePoints || 0,
          goals: stats.goals || 0,
          assists: stats.assists || 0,
          cleanSheets: stats.cleanSheets || 0,
          saves: stats.saves || 0,
          yellowCards: stats.yellowCards || 0,
          redCards: stats.redCards || 0,
          breakdown: stats.breakdown || {},
        };
      });

      console.log(`[SUCCESS] Retrieved optimized statistics for ${playerStats.length} players`);
      return playerStats;
    } catch (error) {
      console.error("[ERROR] Error getting player statistics batch:", error);
      return [];
    }
  }

  /**
   * Optimized method to get statistics for a single player
   * @param {String} playerId - Player ID
   * @return {Object} Player statistics
   */
  async getPlayerStatisticsOptimized(playerId) {
    try {
      // First priority: get from mock data or scoring engine fallback (fastest)
      const mockOrRealStats = await this.getPlayerStatisticsFromScoringEngine(playerId);
      if (mockOrRealStats) {
        return mockOrRealStats;
      }

      // Second priority: try to get pre-computed player statistics from Firestore
      const statsDoc = await this.db.collection("playerStatistics").doc(playerId).get();
      if (statsDoc.exists) {
        const statsData = statsDoc.data();
        return {
          playerId: playerId,
          totalPoints: statsData.totalPoints || 0,
          fantasyPoints: statsData.fantasyPoints || 0,
          matchesPlayed: statsData.matchesPlayed || 0,
          averagePoints: statsData.averagePoints || 0,
          position: statsData.position || "MID",
          goals: statsData.goals || 0,
          assists: statsData.assists || 0,
          cleanSheets: statsData.cleanSheets || 0,
          saves: statsData.saves || 0,
          yellowCards: statsData.yellowCards || 0,
          redCards: statsData.redCards || 0,
          breakdown: statsData.breakdown || {},
        };
      }

      // Fallback: return minimal stats
      return {
        playerId: playerId,
        totalPoints: 0,
        fantasyPoints: 0,
        matchesPlayed: 0,
        averagePoints: 0,
        position: "MID",
        goals: 0,
        assists: 0,
        cleanSheets: 0,
        saves: 0,
        yellowCards: 0,
        redCards: 0,
        breakdown: {},
      };
    } catch (error) {
      console.log(`[WARNING] Error getting optimized stats for player ${playerId}: ${error.message}`);
      return null;
    }
  }

  /**
   * Get statistics for a single player (legacy method)
   * @param {String} playerId - Player ID
   * @return {Object} Player statistics
   */
  async getPlayerStatistics(playerId) {
    try {
      // First priority: get from mock data service
      console.log(`[STATISTICS] Getting stats from scoring engine for player: ${playerId}`);
      const mockStats = await this.getPlayerStatisticsFromScoringEngine(playerId);

      if (mockStats) {
        return mockStats;
      }

      // Second priority: try to get pre-computed player statistics from Firestore
      const statsDoc = await this.db.collection("playerStatistics").doc(playerId).get();

      if (statsDoc.exists) {
        console.log(`[STATISTICS] Using pre-computed stats for player: ${playerId}`);
        return {
          playerId,
          ...statsDoc.data(),
        };
      }

      // Third priority: get from player_season_totals collection
      console.log(`[STATISTICS] Getting stats from season totals for player: ${playerId}`);
      const seasonStats = await this.getPlayerStatisticsFromSeasonTotals(playerId);

      if (seasonStats) {
        return seasonStats;
      }

      // Fallback: calculate from player_match_points collection
      console.log(`[STATISTICS] Calculating stats from player_match_points for player: ${playerId}`);
      return await this.calculatePlayerStatistics(playerId);
    } catch (error) {
      console.error(`[ERROR] Error getting player statistics for ${playerId}:`, error);
      return null;
    }
  }

  /**
   * Get player statistics from player_season_totals collection
   * @param {String} playerId - Player ID
   * @return {Object} Player statistics from season totals
   */
  async getPlayerStatisticsFromSeasonTotals(playerId) {
    try {
      console.log(`[SEASON TOTALS] Fetching player statistics for player: ${playerId}`);

      // Get player statistics from player_season_totals collection
      const season = appConfig.getCurrentSeasonString();
      const safeSeason = season.replace(/\//g, "-");
      const seasonTotalsDoc = await this.db
        .collection("player_season_totals")
        .doc(`${playerId}_${safeSeason}`)
        .get();

      if (seasonTotalsDoc.exists) {
        const stats = seasonTotalsDoc.data();

        // Get player position from players collection
        const playerDoc = await this.db.collection("players").doc(playerId).get();
        const playerData = playerDoc.exists ? playerDoc.data() : {};

        // Convert season totals format to our expected format
        const convertedStats = {
          playerId: playerId,
          totalPoints: stats.totalPoints || 0,
          matchesPlayed: stats.totalGameweeks || 0,
          averagePoints: stats.averagePoints || 0,
          position: playerData.position || "MID",
          // Additional stats from season totals
          season: season,
          lastUpdated: stats.lastUpdated,
          // Fantasy-specific stats
          fantasyPoints: stats.totalPoints || 0,
          breakdown: {},
        };

        console.log(`[SUCCESS] Retrieved season totals for player ${playerId}: ${convertedStats.totalPoints} points (${convertedStats.position})`);
        return convertedStats;
      }

      console.log(`[WARNING] No season totals found for player: ${playerId}`);
      return null;
    } catch (error) {
      console.error(`[ERROR] Error getting season totals for player ${playerId}:`, error);
      return null;
    }
  }

  /**
   * Get player statistics using the scoring engine (handles both mock and real data)
   * @param {String} playerId - Player ID
   * @return {Object} Player statistics with proper fantasy points
   */
  async getPlayerStatisticsFromScoringEngine(playerId) {
    try {
      console.log(`[STATISTICS] Fetching player statistics for player: ${playerId}`);

      // Use the scoring engine to get player statistics with proper fantasy points
      const scoringResult = await this.scoringEngine.getPlayerStatistics(playerId, appConfig.getCurrentSeasonString());

      if (scoringResult.success && scoringResult.data) {
        const playerData = scoringResult.data.player;
        const fantasyData = scoringResult.data.fantasy;

        // Convert scoring engine result to our expected format
        const convertedStats = {
          playerId: playerId,
          totalPoints: fantasyData.pointsTotal,
          matchesPlayed: playerData.stats?.minutes ? Math.ceil(playerData.stats.minutes / 90) : 5, // Estimate games from minutes
          averagePoints: fantasyData.pointsTotal / (playerData.stats?.minutes ? Math.ceil(playerData.stats.minutes / 90) : 5),
          position: playerData.position || "MID",
          // Include additional mock data fields
          goals: playerData.stats?.goals || 0,
          assists: playerData.stats?.assists || 0,
          cleanSheets: playerData.stats?.cleanSheet ? 1 : 0,
          saves: playerData.stats?.saves || 0,
          yellowCards: playerData.stats?.yellowCards || 0,
          redCards: playerData.stats?.redCards || 0,
          // Fantasy-specific stats
          fantasyPoints: fantasyData.pointsTotal,
          breakdown: fantasyData.breakdown || {},
        };

        console.log(`[SUCCESS] Retrieved stats for player ${playerId}: ${convertedStats.totalPoints} points (${convertedStats.position})`);
        return convertedStats;
      }

      console.log(`[WARNING] No statistics found for player: ${playerId}`);
      return null;
    } catch (error) {
      console.error(`[ERROR] Error getting mock data for player ${playerId}:`, error);
      return null;
    }
  }

  /**
   * Get player position
   * @param {String} playerId - Player ID
   * @return {String} Player position
   */
  async getPlayerPosition(playerId) {
    try {
      // First try Firestore directly (fastest)
      const playerDoc = await this.db.collection("players").doc(String(playerId)).get();
      if (playerDoc.exists) {
        return playerDoc.data().position || "MID";
      }

      // Try PremierLeagueService fallback (which checks API if needed)
      const realPlayer = await this.premierLeagueService.getPlayerDetails(playerId);
      if (realPlayer && realPlayer.position && realPlayer.position !== "UNK") {
        return realPlayer.position;
      }

      return "MID"; // Default fallback
    } catch (error) {
      console.error(`[ERROR] Error getting player position for ${playerId}:`, error);
      return "MID"; // Default fallback
    }
  }

  /**
   * Calculate player statistics from player_match_points collection
   * @param {String} playerId - Player ID
   * @return {Object} Calculated statistics
   */
  async calculatePlayerStatistics(playerId) {
    try {
      const pointsQuery = await this.db
        .collection("player_match_points")
        .where("playerId", "==", playerId)
        .get();

      let totalPoints = 0;
      const matchesPlayed = pointsQuery.docs.length;
      const breakdowns = [];

      for (const doc of pointsQuery.docs) {
        const data = doc.data();
        totalPoints += data.pointsTotal || 0;
        if (data.breakdownJson) {
          breakdowns.push(data.breakdownJson);
        }
      }

      const averagePoints = matchesPlayed > 0 ? totalPoints / matchesPlayed : 0;

      return {
        playerId,
        totalPoints,
        matchesPlayed,
        averagePoints,
        breakdowns,
      };
    } catch (error) {
      console.error(`[ERROR] Error calculating player statistics for ${playerId}:`, error);
      return {
        playerId,
        totalPoints: 0,
        matchesPlayed: 0,
        averagePoints: 0,
        breakdowns: [],
      };
    }
  }

  /**
   * Calculate team statistics from player statistics
   * @param {Array} playerStats - Array of player statistics
   * @param {Array} selectedPlayers - Array of selected player IDs
   * @param {Array} substitutes - Array of substitute player IDs
   * @return {Object} Team statistics
   */
  async calculateTeamStatistics(playerStats, selectedPlayers, substitutes) {
    const totalFantasyPoints = playerStats.reduce((sum, stats) => sum + (stats.totalPoints || 0), 0);
    const totalPlayers = playerStats.length;
    const averagePoints = totalPlayers > 0 ? totalFantasyPoints / totalPlayers : 0;

    // Sort players by total points for top performers
    const sortedPlayers = playerStats
      .sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0))
      .slice(0, 3);

    // Calculate position distribution with enhanced data
    const positionCount = {};
    const positionScores = {};
    const positionAverages = {};

    for (const stats of playerStats) {
      // Use position from stats (from mock data or pre-computed)
      const position = stats.position || "MID";

      positionCount[position] = (positionCount[position] || 0) + 1;
      positionScores[position] = (positionScores[position] || 0) + (stats.totalPoints || 0);
    }

    // Calculate position averages
    for (const position in positionCount) {
      positionAverages[position] = positionScores[position] / positionCount[position];
    }

    // Calculate additional team metrics
    const totalGoals = playerStats.reduce((sum, stats) => sum + (stats.goals || 0), 0);
    const totalAssists = playerStats.reduce((sum, stats) => sum + (stats.assists || 0), 0);
    const totalCleanSheets = playerStats.reduce((sum, stats) => sum + (stats.cleanSheets || 0), 0);
    const totalSaves = playerStats.reduce((sum, stats) => sum + (stats.saves || 0), 0);
    const totalYellowCards = playerStats.reduce((sum, stats) => sum + (stats.yellowCards || 0), 0);
    const totalRedCards = playerStats.reduce((sum, stats) => sum + (stats.redCards || 0), 0);

    return {
      totalFantasyPoints,
      averagePoints,
      topPerformers: sortedPlayers,
      totalPlayers,
      selectedPlayersCount: selectedPlayers.length,
      substitutesCount: substitutes.length,
      positionCount,
      positionScores,
      positionAverages,
      // Additional team metrics from mock data
      totalGoals,
      totalAssists,
      totalCleanSheets,
      totalSaves,
      totalYellowCards,
      totalRedCards,
      // Legacy fields for compatibility
      totalScore: totalFantasyPoints,
      playerCount: totalPlayers,
      averageScore: averagePoints,
      computedAt: FieldValue.serverTimestamp(),
    };
  }

  /**
   * Get empty statistics for teams with no players
   * @return {Object} Empty statistics
   */
  getEmptyStatistics() {
    return {
      totalFantasyPoints: 0,
      averagePoints: 0,
      topPerformers: [],
      totalPlayers: 0,
      selectedPlayersCount: 0,
      substitutesCount: 0,
      positionCount: {},
      positionScores: {},
      totalScore: 0,
      playerCount: 0,
      averageScore: 0,
      computedAt: FieldValue.serverTimestamp(),
    };
  }

  /**
   * Store comprehensive team management data in dedicated collection
   * @param {String} userId - User ID
   * @param {Object} teamData - Team data from userTeams
   * @param {Array} playerStats - Player statistics
   * @param {Object} statistics - Computed team statistics
   * @param {String} season - Season identifier
   */
  async storeTeamManagementStats(userId, teamData, playerDetails, statistics, season) {
    try {
      console.log(`[TEAM MANAGEMENT] Storing comprehensive data for user: ${userId}`);

      // 1. Fetch existing data to preserve personal totals
      const existingDoc = await this.db.collection("teamManagementStats").doc(userId).get();
      const existingData = existingDoc.exists ? existingDoc.data() : {};
      const existingPlayersMap = new Map();
      
      if (existingDoc.exists && Array.isArray(existingData.playersData)) {
        existingData.playersData.forEach(p => {
          existingPlayersMap.set(p.playerId, p.totalPoints || 0);
        });
      }

      // 2. Map players with PERSONAL totals (preserve what they earned for this user)
      const personalPlayersData = playerDetails.map(player => ({
        ...player,
        // If the player was already in the squad, keep their personal total. Otherwise, start at 0.
        totalPoints: existingPlayersMap.get(player.playerId) || 0,
        fantasyPoints: existingPlayersMap.get(player.playerId) || 0,
        gameweekPoints: 0 // Will be updated by the scoring job
      }));

      // 3. Calculate Personal Team Total (Sum of weekly scores)
      const weeklyScores = Array.isArray(existingData.weeklyScores) ? existingData.weeklyScores : [];
      const personalTotalScore = weeklyScores.reduce((sum, entry) => sum + Number(entry.points || 0), 0);

      const teamManagementData = {
        userId: userId,
        teamName: teamData.teamName || "My Team",
        managerName: teamData.managerName || "Unknown Manager",
        season: season,
        safeSeason: season.replace(/\//g, "-"),

        formation: teamData.formation || null,
        captain: teamData.captain || null,
        viceCaptain: teamData.viceCaptain || null,
        selectedPlayers: teamData.selectedPlayers || [],
        substitutes: teamData.substitutes || [],

        totalTeamValue: teamData.totalTeamValue || 0,
        remainingBudget: teamData.remainingBudget || 0,
        totalCost: teamData.totalTeamValue || 0,

        playersData: personalPlayersData,

        teamStatistics: {
          ...statistics,
          totalFantasyPoints: personalTotalScore,
          totalScore: personalTotalScore,
          computedAt: FieldValue.serverTimestamp(),
        },

        seasonStats: {
          totalFantasyPoints: personalTotalScore,
          totalWeeks: weeklyScores.length,
          averagePointsPerWeek: weeklyScores.length > 0 ? personalTotalScore / weeklyScores.length : 0
        },

        weeklyScores: weeklyScores,
        weeksPlayed: weeklyScores.length,

        isComplete: teamData.selectedPlayers?.length >= 11,
        createdAt: existingData.createdAt || teamData.lastUpdatedAt || FieldValue.serverTimestamp(),
        lastUpdatedAt: FieldValue.serverTimestamp(),
      };

      await this.db.collection("teamManagementStats").doc(userId).set(teamManagementData, { merge: true });
      console.log(`[SUCCESS] Personal team management data stored for user: ${userId} (Total: ${personalTotalScore})`);
    } catch (error) {
      console.error(`[ERROR] Error storing team management data for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Upsert a weekly team-management snapshot for live and historical views
   * @param {String} userId - User ID
   * @param {Object} weeklyData - Weekly performance payload
   * @param {String} season - Season identifier
   * @param {Object} options - Additional snapshot metadata
   */
  async upsertTeamManagementHistorySnapshot(userId, weeklyData, season = appConfig.getCurrentSeasonString(), options = {}) {
    try {
      if (!weeklyData || weeklyData.gameweek == null) {
        throw new Error("Weekly data with a gameweek is required to store team management history");
      }

      const gameweek = Number(weeklyData.gameweek);
      const safeSeason = season.replace(/\//g, "-");
      const historyDocId = `${userId}_${gameweek}_${safeSeason}`;

      // 1. Fetch current live data and previous history (for idempotency)
      const [liveDoc, teamDoc, historySnapshot] = await Promise.all([
        this.db.collection("teamManagementStats").doc(userId).get(),
        this.db.collection("userTeams").doc(userId).get(),
        this.db.collection("teamManagementStatsHistory").doc(historyDocId).get(),
      ]);

      if (!teamDoc.exists) {
        console.warn(`[WARNING] Cannot sync team stats for ${userId}: userTeam doc missing.`);
        return null;
      }

      const liveData = liveDoc.exists ? liveDoc.data() : {};
      const teamData = teamDoc.data();
      const prevHistoryData = historySnapshot.exists ? historySnapshot.data() : null;

      // 2. Identify points for this week and calculate delta (Idempotency)
      const currentWeeklyPoints = Number(weeklyData.totalPoints ?? weeklyData.totalScore ?? 0);
      const prevWeeklyPoints = prevHistoryData ? Number(prevHistoryData.totalScore || 0) : 0;
      const pointsDelta = currentWeeklyPoints - prevWeeklyPoints;

      // 3. Update Player Statistics (Personal Running Totals)
      const playerPointsMap = options.playerPointsMap || new Map();
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];
      const allPlayerIds = [...selectedPlayers, ...substitutes];

      // Fetch global seasonal stats as base reference info (names, positions, matches)
      const seasonalPlayerStats = await this.getPlayerStatisticsBatch(allPlayerIds);

      // Map previously stored personal totals for comparison
      const prevPersonalTotalsMap = new Map();
      if (liveData.playersData) {
        liveData.playersData.forEach(p => prevPersonalTotalsMap.set(p.playerId, p.totalPoints || 0));
      }

      // Map points recorded for this week specifically in the PREVIOUS history snapshot
      const prevWeekPlayerPointsMap = new Map();
      if (prevHistoryData && prevHistoryData.playersData) {
        prevHistoryData.playersData.forEach(p => prevWeekPlayerPointsMap.set(p.playerId, p.gameweekPoints || 0));
      }

      // Construct Personal Data for LIVE and HISTORY
      const livePlayersData = [];
      const historicalPlayersData = [];

      seasonalPlayerStats.forEach(player => {
        const currentPointsThisWeek = playerPointsMap.get(player.playerId) || 0;
        const previousPointsThisWeek = prevWeekPlayerPointsMap.get(player.playerId) || 0;
        const playerDelta = currentPointsThisWeek - previousPointsThisWeek;

        const currentPersonalTotal = (prevPersonalTotalsMap.get(player.playerId) || 0) + playerDelta;

        // For Live view: Personal Total
        livePlayersData.push({
          ...player,
          totalPoints: currentPersonalTotal, // Personal total
          fantasyPoints: currentPersonalTotal,
          gameweekPoints: currentPointsThisWeek // Current GW points
        });

        // For History view: Just this week's points
        historicalPlayersData.push({
          ...player,
          totalPoints: currentPointsThisWeek,
          fantasyPoints: currentPointsThisWeek,
          gameweekPoints: currentPointsThisWeek
        });
      });

      // 4. Update Weekly Scores Array (Idempotency)
      const liveWeeklyScores = Array.isArray(liveData.weeklyScores) ? [...liveData.weeklyScores] : [];
      const weeklyScoreEntry = {
        gameweek,
        points: currentWeeklyPoints,
        rank: Number(weeklyData.rank ?? weeklyData.currentRank ?? 0),
        updatedAt: Date.now(),
        source: options.source || weeklyData.source || "sync",
      };

      const existingIndex = liveWeeklyScores.findIndex((entry) => Number(entry.gameweek) === gameweek);
      if (existingIndex >= 0) {
        liveWeeklyScores[existingIndex] = { ...liveWeeklyScores[existingIndex], ...weeklyScoreEntry };
      } else {
        liveWeeklyScores.push(weeklyScoreEntry);
      }
      liveWeeklyScores.sort((a, b) => Number(a.gameweek) - Number(b.gameweek));

      // 5. Finalize Snapshot Data
      const totalPersonalSeasonPoints = liveWeeklyScores.reduce((sum, entry) => sum + Number(entry.points || 0), 0);

      const baseUpdate = {
        userId,
        teamName: teamData.teamName || liveData.teamName || "My Team",
        managerName: teamData.managerName || liveData.managerName || "",
        season,
        safeSeason,
        gameweek,
        formation: teamData.formation || liveData.formation || null,
        captain: teamData.captain || liveData.captain || null,
        substitutes,
        selectedPlayers,
        lastUpdatedAt: FieldValue.serverTimestamp(),
      };

      const liveDocUpdate = {
        ...baseUpdate,
        playersData: livePlayersData,
        totalScore: totalPersonalSeasonPoints,
        totalFantasyPoints: totalPersonalSeasonPoints,
        currentGameweekPoints: currentWeeklyPoints,
        weeklyScores: liveWeeklyScores,
        weeksPlayed: liveWeeklyScores.length,
        teamStatistics: {
          totalScore: totalPersonalSeasonPoints,
          totalFantasyPoints: totalPersonalSeasonPoints,
          currentGameweekPoints: currentWeeklyPoints,
          playerCount: allPlayerIds.length
        }
      };

      const historyDocUpdate = {
        ...baseUpdate,
        snapshotType: "teamManagementHistory",
        playersData: historicalPlayersData,
        totalScore: currentWeeklyPoints,
        totalFantasyPoints: currentWeeklyPoints,
        teamStatistics: {
          totalScore: currentWeeklyPoints,
          currentGameweekPoints: currentWeeklyPoints,
          averagePoints: allPlayerIds.length > 0 ? currentWeeklyPoints / allPlayerIds.length : 0
        }
      };

      // 6. Write to Firestore
      await Promise.all([
        this.db.collection("teamManagementStats").doc(userId).set(liveDocUpdate, { merge: true }),
        this.db.collection("teamManagementStatsHistory").doc(historyDocId).set(historyDocUpdate, { merge: true }),
      ]);

      console.log(`[SYNC] Idempotent personal total update for ${userId} GW${gameweek}. Delta applied: ${pointsDelta}. New Total: ${totalPersonalSeasonPoints}`);
      return liveDocUpdate;
    } catch (error) {
      console.error(`[ERROR] Failed upsertTeamManagementHistorySnapshot for ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Ensure team-management history exists from the team's creation gameweek onward
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   */
  async ensureTeamManagementHistory(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      const [liveDoc, teamDoc] = await Promise.all([
        this.db.collection("teamManagementStats").doc(userId).get(),
        this.db.collection("userTeams").doc(userId).get(),
      ]);

      const liveData = liveDoc.exists ? liveDoc.data() : {};
      const teamData = teamDoc.exists ? teamDoc.data() : {};
      const creationGameweek =
        liveData.creationGameweek ||
        teamData.creationGameweek ||
        1;

      const weeklySnapshot = await this.db
        .collection("userWeeklyPerformance")
        .where("userId", "==", userId)
        .get();

      const weeklyDocs = [...weeklySnapshot.docs].sort(
        (a, b) => Number(a.data().gameweek || 0) - Number(b.data().gameweek || 0),
      );

      for (const doc of weeklyDocs) {
        const data = doc.data();
        const docSeason = data.season || season;
        if (docSeason !== season) continue;

        const gameweek = Number(data.gameweek || 0);
        if (gameweek < creationGameweek || gameweek <= 0) continue;

        const historyDocId = `${userId}_${gameweek}_${safeSeason}`;
        const historyRef = this.db.collection("teamManagementStatsHistory").doc(historyDocId);
        const existing = await historyRef.get();
        if (!existing.exists) {
          await this.upsertTeamManagementHistorySnapshot(userId, data, season, {
            source: "backfill",
            finalised: true,
          });
        }
      }

      console.log(
        `[SUCCESS] Ensured team management history for user ${userId} from GW${creationGameweek}`,
      );
    } catch (error) {
      console.error(
        `[ERROR] Error ensuring team management history for user ${userId}:`,
        error,
      );
      throw error;
    }
  }

  /**
   * Get available team-management history gameweeks
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @returns {Promise<Array<number>>}
   */
  async getTeamManagementHistoryWeeks(userId, season = appConfig.getCurrentSeasonString()) {
    try {
      await this.ensureTeamManagementHistory(userId, season);

      const snapshot = await this.db
        .collection("teamManagementStatsHistory")
        .where("userId", "==", userId)
        .get();

      const safeSeason = season.replace(/\//g, "-");
      const gameweeks = new Set();

      snapshot.forEach((doc) => {
        const data = doc.data();
        const docSeason = data.safeSeason || data.season || safeSeason;
        if (docSeason !== safeSeason && docSeason !== season) {
          return;
        }

        const gameweek = Number(data.gameweek || 0);
        if (gameweek > 0) {
          gameweeks.add(gameweek);
        }
      });

      return Array.from(gameweeks).sort((a, b) => a - b);
    } catch (error) {
      console.error(
        `[ERROR] Error getting team management history weeks for user ${userId}:`,
        error,
      );
      return [];
    }
  }

  /**
   * Get historical team-management stats for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @returns {Promise<Object|null>}
   */
  async getTeamManagementHistorySnapshot(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const safeSeason = season.replace(/\//g, "-");
      const historyDocId = `${userId}_${gameweek}_${safeSeason}`;
      const historyRef = this.db.collection("teamManagementStatsHistory").doc(historyDocId);

      let snapshot = await historyRef.get();
      if (snapshot.exists) {
        return snapshot.data();
      }

      await this.ensureTeamManagementHistory(userId, season);

      snapshot = await historyRef.get();
      if (snapshot.exists) {
        return snapshot.data();
      }

      const weeklyPerformanceDoc = await this.db
        .collection("userWeeklyPerformance")
        .doc(`${userId}_${gameweek}_${safeSeason}`)
        .get();

      if (weeklyPerformanceDoc.exists) {
        await this.upsertTeamManagementHistorySnapshot(
          userId,
          weeklyPerformanceDoc.data(),
          season,
          {
            source: "on_demand_backfill",
            finalised: true,
          },
        );

        snapshot = await historyRef.get();
        if (snapshot.exists) {
          return snapshot.data();
        }
      }

      const liveDoc = await this.db.collection("teamManagementStats").doc(userId).get();
      if (!liveDoc.exists) {
        return null;
      }

      const liveData = liveDoc.data();
      const derivedWeeklyData = {
        userId,
        gameweek,
        season,
        totalPoints:
          liveData.teamStatistics?.currentGameweekPoints ??
          liveData.teamStatistics?.totalScore ??
          liveData.teamStatistics?.totalFantasyPoints ??
          0,
        rank: liveData.teamStatistics?.currentGameweekRank ?? 0,
        source: "fallback_live_snapshot",
      };

      await this.upsertTeamManagementHistorySnapshot(
        userId,
        derivedWeeklyData,
        season,
        {
          source: "fallback_live_snapshot",
          finalised: false,
        },
      );

      snapshot = await historyRef.get();
      return snapshot.exists ? snapshot.data() : null;
    } catch (error) {
      console.error(
        `[ERROR] Error getting team management history snapshot for user ${userId}, GW${gameweek}:`,
        error,
      );
      return null;
    }
  }

  async getPlayerDetailsBatch(playerIds) {
    if (!playerIds || playerIds.length === 0) return [];

    try {
      console.log(`[BATCH-DETAILS] Fetching comprehensive details for ${playerIds.length} players using Unified Batch Flow`);

      // Use the optimized batch methods in PremierLeagueService
      const players = await this.premierLeagueService.getPlayersBatch(playerIds);
      const statsMap = await this.premierLeagueService.getPlayersStatisticsBatch(playerIds);

      // Get active ruleset once for scoring
      const ruleset = await this.scoringEngine.getActiveRuleset(appConfig.getCurrentSeasonString());

      // Combine basic info and stats, mapping to names expected by Flutter TeamManagementController
      const playerDetails = players.map((player) => {
        const stats = statsMap.get(player.id.toString()) || {
          minutesPlayed: 0, goals: 0, assists: 0, cleanSheets: 0,
        };

        // Calculate points on the fly using ScoringEngine
        const scoring = this.scoringEngine.scorePlayer(
          stats,
          player.position || "MID",
          ruleset,
        );

        return {
          playerId: player.id.toString(),
          name: player.name || "Unknown Player",
          position: player.position || "MID",
          teamId: player.teamId ? player.teamId.toString() : "",
          team: player.teamName || "Unknown Team",
          teamShortName: player.teamShortName || "UNK",
          nationality: player.nationality || "Unknown",
          age: player.age || 25,
          marketValue: player.marketValue || 0,
          imageUrl: player.imageUrl || player.photoUrl || "",
          photoUrl: player.photoUrl || player.imageUrl || "",
          breakdown: scoring.breakdown || {},
          totalPoints: scoring.pointsTotal || 0,
          isInjured: player.isInjured || false,
          injuryStatus: player.injuryStatus || "",
          form: player.form || (player.overallRating ? Math.round(player.overallRating / 10) : 5),
        };
      });

      console.log(`[SUCCESS] Retrieved comprehensive details and computed points for ${playerDetails.length} players`);
      return playerDetails;
    } catch (error) {
      console.error("[ERROR] Error getting player details batch:", error);
      return [];
    }
  }

  /**
   * Get single player with comprehensive details using scoring engine
   * @param {String} playerId - Player ID
   * @return {Object} Player details with stats
   */
  async getPlayerWithDetails(playerId) {
    try {
      // Use the scoring engine to get comprehensive player data
      const scoringResult = await this.scoringEngine.getPlayerStatistics(playerId, appConfig.getCurrentSeasonString());

      if (scoringResult.success && scoringResult.data) {
        const playerData = scoringResult.data.player;
        const fantasyData = scoringResult.data.fantasy;

        // Combine player data with statistics from scoring engine
        return {
          playerId: playerId,
          name: playerData.name || "Unknown Player",
          position: playerData.position || "MID",
          team: playerData.team || "Unknown Team",
          teamShortName: playerData.teamShortName || "UNK",
          age: playerData.age || 25,
          marketValue: playerData.marketValue || 0,
          photoUrl: playerData.photoUrl || "",

          // Statistics from scoring engine
          totalPoints: fantasyData.pointsTotal,
          fantasyPoints: fantasyData.pointsTotal,
          matchesPlayed: playerData.stats?.minutes ? Math.ceil(playerData.stats.minutes / 90) : 5,
          averagePoints: fantasyData.pointsTotal / (playerData.stats?.minutes ? Math.ceil(playerData.stats.minutes / 90) : 5),

          // Additional stats from mock data
          goals: playerData.stats?.goals || 0,
          assists: playerData.stats?.assists || 0,
          cleanSheets: playerData.stats?.cleanSheet ? 1 : 0,
          saves: playerData.stats?.saves || 0,
          yellowCards: playerData.stats?.yellowCards || 0,
          redCards: playerData.stats?.redCards || 0,

          // Breakdown from scoring engine
          breakdown: fantasyData.breakdown || {},
        };
      }

      console.log(`[WARNING] Player ${playerId} not found in scoring engine`);
      return null;
    } catch (error) {
      console.error(`[ERROR] Error getting player details for ${playerId}:`, error);
      return null;
    }
  }

  /**
   * Calculate budget efficiency (points per cost)
   * @param {Number} totalPoints - Total fantasy points
   * @param {Number} totalCost - Total team cost
   * @return {Number} Budget efficiency ratio
   */
  calculateBudgetEfficiency(totalPoints, totalCost) {
    if (totalCost === 0) return 0;
    return Math.round((totalPoints / totalCost) * 100) / 100;
  }

  /**
   * Calculate formation balance score
   * @param {Object} positionCount - Position count object
   * @return {Number} Formation balance score (0-100)
   */
  calculateFormationBalance(positionCount) {
    const idealDistribution = { GK: 1, DEF: 4, MID: 4, FWD: 2 };
    let balanceScore = 0;

    for (const [position, ideal] of Object.entries(idealDistribution)) {
      const actual = positionCount[position] || 0;
      const deviation = Math.abs(actual - ideal);
      balanceScore += Math.max(0, 100 - (deviation * 20));
    }

    return Math.round(balanceScore / 4);
  }

  /**
   * Calculate team strength based on player stats
   * @param {Array} playerStats - Array of player statistics
   * @return {Number} Team strength score (0-100)
   */
  calculateTeamStrength(playerStats) {
    if (playerStats.length === 0) return 0;

    const totalPoints = playerStats.reduce((sum, stats) => sum + (stats.totalPoints || 0), 0);
    const averagePoints = totalPoints / playerStats.length;

    // Convert to 0-100 scale (assuming max average points is around 20)
    return Math.min(100, Math.round((averagePoints / 20) * 100));
  }

  /**
   * Calculate team potential based on player stats
   * @param {Array} playerStats - Array of player statistics
   * @return {Number} Team potential score (0-100)
   */
  calculateTeamPotential(playerStats) {
    if (playerStats.length === 0) return 0;

    // Calculate potential based on consistency and high performers
    const sortedStats = playerStats.sort((a, b) => (b.totalPoints || 0) - (a.totalPoints || 0));
    const topPerformers = sortedStats.slice(0, 3);
    const topPerformerPoints = topPerformers.reduce((sum, stats) => sum + (stats.totalPoints || 0), 0);

    // Convert to 0-100 scale
    return Math.min(100, Math.round((topPerformerPoints / 60) * 100));
  }

  /**
   * Update team statistics for all users (batch operation)
   * @param {String} season - Season identifier
   * @return {Object} Batch operation results
   */
  async updateAllTeamStatistics(season = appConfig.getCurrentSeasonString()) {
    try {
      console.log("[STATISTICS] Starting batch update of team statistics");

      const usersSnapshot = await this.db.collection("userTeams").get();
      const results = [];

      for (const doc of usersSnapshot.docs) {
        try {
          const statistics = await this.computeTeamStatistics(doc.id, season);
          results.push({
            userId: doc.id,
            success: true,
            statistics,
          });
        } catch (error) {
          results.push({
            userId: doc.id,
            success: false,
            error: error.message,
          });
        }
      }

      const successCount = results.filter((r) => r.success).length;
      const errorCount = results.filter((r) => !r.success).length;

      console.log(`[SUCCESS] Batch update completed: ${successCount} successful, ${errorCount} errors`);

      return {
        success: true,
        totalUsers: usersSnapshot.size,
        successCount,
        errorCount,
        results,
      };
    } catch (error) {
      console.error("[ERROR] Error in batch update of team statistics:", error);
      throw error;
    }
  }
}

module.exports = TeamStatisticsService;
