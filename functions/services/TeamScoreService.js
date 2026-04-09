const { FieldValue } = require("firebase-admin/firestore");
const admin = require("firebase-admin");
const appConfig = require("../config/app_config");

class TeamScoreService {
  constructor() {
    this.db = admin.firestore();
    this.scoringEngine = null; // Lazy load to avoid circular dependencies
    this.weeklyPointsService = null; // Lazy load to avoid circular dependencies
  }

  /**
   * Get scoring engine instance (lazy loading)
   */
  getScoringEngine() {
    if (!this.scoringEngine) {
      const ScoringEngineService = require("./ScoringEngineService");
      this.scoringEngine = new ScoringEngineService();
    }
    return this.scoringEngine;
  }

  /**
   * Get weekly points service instance (lazy loading)
   */
  getWeeklyPointsService() {
    if (!this.weeklyPointsService) {
      const WeeklyPointsService = require("./WeeklyPointsService");
      this.weeklyPointsService = new WeeklyPointsService();
    }
    return this.weeklyPointsService;
  }

  /**
   * Calculate team score for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Object} Team score calculation result
   */
  async calculateTeamScore(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[CALCULATE] Calculating team score for user ${userId}, gameweek ${gameweek}, season ${season}`);

      // 1. Get user team data
      const teamData = await this.getUserTeam(userId);
      if (!teamData) {
        throw new Error("User team not found");
      }

      // 2. Get player points for the gameweek
      const playerPoints = await this.getPlayerPointsForGameweek(gameweek, season);

      // 3. Calculate team score based on formation and player points
      const teamScore = await this.computeTeamScore(teamData, playerPoints, gameweek, season);

      // 4. Store team score
      await this.storeTeamScore(userId, gameweek, season, teamScore);

      // CRITICAL FIX: Update UserPoints collection to sync with team score changes
      try {
        const UserPointsService = require("./UserPointsService");
        const userPointsService = new UserPointsService();
        await userPointsService.updateUserPoints(userId, "teamPerformance", teamScore.totalScore, {
          gameweek: gameweek,
          season: season,
          source: "team_score_calculation",
          teamName: teamScore.teamName || "My Team",
        });
        console.log(`[UNIFIED] Updated UserPoints for user ${userId}: +${teamScore.totalScore} team performance points`);
      } catch (userPointsError) {
        console.error(`[ERROR] Failed to update UserPoints for user ${userId}:`, userPointsError);
        // Don't fail the entire operation if UserPoints update fails
      }

      try {
        const TeamStatisticsService = require("./TeamStatisticsService");
        const teamStatisticsService = new TeamStatisticsService();
        await teamStatisticsService.upsertTeamManagementHistorySnapshot(
          userId,
          {
            userId,
            gameweek,
            season,
            totalPoints: teamScore.totalScore,
            totalScore: teamScore.totalScore,
            rank: teamScore.rank || 0,
            captainPoints: teamScore.captainPoints,
            benchPoints: teamScore.benchPoints,
            source: "team_score_calculation",
          },
          season,
          {
            source: "team_score_calculation",
            finalised: false,
          },
        );
      } catch (historyError) {
        console.error(`[ERROR] Failed to update team management history for user ${userId}:`, historyError);
      }

      console.log(`[SUCCESS] Team score calculated: ${teamScore.totalScore} points`);

      return {
        success: true,
        data: {
          userId,
          gameweek,
          season,
          teamScore,
          calculatedAt: new Date(),
        },
      };
    } catch (error) {
      console.error("[ERROR] Error calculating team score:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Get user team data from Firestore
   * @param {String} userId - User ID
   * @return {Object} User team data
   */
  async getUserTeam(userId) {
    try {
      const teamDoc = await this.db
        .collection("userTeams")
        .doc(userId)
        .get();

      if (!teamDoc.exists) {
        return null;
      }

      return teamDoc.data();
    } catch (error) {
      console.error("[ERROR] Error getting user team:", error);
      throw error;
    }
  }

  /**
   * Get player points for a specific gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Array} Array of player points
   */
  async getPlayerPointsForGameweek(gameweek, season) {
    try {
      const safeSeason = season.replace("/", "-");

      // First try to get from weekly_player_points collection
      const pointsSnapshot = await this.db
        .collection("weekly_player_points")
        .where("gameweek", "==", gameweek)
        .where("season", "==", safeSeason)
        .get();

      const playerPoints = {};

      if (!pointsSnapshot.empty) {
        // Use weekly_player_points data
        pointsSnapshot.forEach((doc) => {
          const data = doc.data();
          playerPoints[data.playerId] = {
            playerId: data.playerId,
            playerName: data.playerName || `Player ${data.playerId}`,
            position: data.position || "Unknown",
            points: data.pointsTotal || 0,
            breakdown: data.breakdown || {},
          };
        });
        console.log(`[DATA] Found ${Object.keys(playerPoints).length} player points in weekly_player_points for gameweek ${gameweek}`);
      } else {
        // Fallback: No points found
        console.log(`[WARNING] No weekly_player_points found for gameweek ${gameweek}. Pending real data sync.`);
      }

      return playerPoints;
    } catch (error) {
      console.error("[ERROR] Error getting player points:", error);
      throw error;
    }
  }

  /**
   * Compute team score based on formation and player points
   * @param {Object} teamData - User team data
   * @param {Object} playerPoints - Player points data
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Object} Calculated team score
   */
  async computeTeamScore(teamData, playerPoints, gameweek, season) {
    try {
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];
      const captain = teamData.captain;
      const viceCaptain = teamData.viceCaptain;
      const formation = teamData.formation || {};

      let startingXIPoints = 0;
      let benchPoints = 0;
      let captainPoints = 0;
      let viceCaptainPoints = 0;
      const playerBreakdown = [];

      // Breakdown totals for the team for this week
      let totalGoals = 0;
      let totalAssists = 0;
      let totalRedCards = 0;
      let totalYellowCards = 0;

      // Calculate points for starting XI
      selectedPlayers.forEach((playerId) => {
        const playerData = playerPoints[playerId];
        if (playerData) {
          let points = playerData.points;

          // Apply captain multiplier (2x)
          if (playerId === captain) {
            points *= 2;
            captainPoints = points;
          }
          // Apply vice-captain multiplier (1.5x) if captain didn't play
          else if (playerId === viceCaptain && captainPoints === 0) {
            points *= 1.5;
            viceCaptainPoints = points;
          }

          startingXIPoints += points;

          // Add to weekly totals for tie-breakers
          if (playerData.breakdown) {
            totalGoals += playerData.breakdown.goals || 0;
            totalAssists += playerData.breakdown.assists || 0;
            totalRedCards += playerData.breakdown.redCards || 0;
            totalYellowCards += playerData.breakdown.yellowCards || 0;
          }

          // Debug logging
          if (playerData.playerName === undefined) {
            console.log(`[WARNING] Starting XI - Undefined playerName for player ${playerId}:`, playerData);
          }
          if (playerData.position === undefined) {
            console.log(`[WARNING] Starting XI - Undefined position for player ${playerId}:`, playerData);
          }

          playerBreakdown.push({
            playerId,
            playerName: playerData.playerName || `Player ${playerId}`,
            position: playerData.position || "Unknown",
            points,
            isStarter: true,
            isCaptain: playerId === captain,
            isViceCaptain: playerId === viceCaptain,
          });
        } else {
          console.log(`[WARNING] Starting XI - No player data found for player ${playerId}`);
        }
      });

      // Calculate points for substitutes
      substitutes.forEach((playerId) => {
        const playerData = playerPoints[playerId];
        if (playerData) {
          // Apply 50% weight for substitute players
          const basePoints = playerData.points || 0;
          const points = Math.floor(basePoints * 0.5);
          benchPoints += points;

          // Debug logging
          if (playerData.playerName === undefined) {
            console.log(`[WARNING] Substitutes - Undefined playerName for player ${playerId}:`, playerData);
          }
          if (playerData.position === undefined) {
            console.log(`[WARNING] Substitutes - Undefined position for player ${playerId}:`, playerData);
          }

          playerBreakdown.push({
            playerId,
            playerName: playerData.playerName || `Player ${playerId}`,
            position: playerData.position || "Unknown",
            points: points,
            basePoints: basePoints,
            isStarter: false,
            isCaptain: false,
            isViceCaptain: false,
          });
        } else {
          console.log(`[WARNING] Substitutes - No player data found for player ${playerId}`);
        }
      });

      const totalScore = startingXIPoints + benchPoints;

      return {
        totalScore,
        startingXIPoints,
        benchPoints,
        captainPoints,
        viceCaptainPoints,
        formation: formation.name || "Unknown",
        playerBreakdown,
        totalGoals,
        totalAssists,
        totalRedCards,
        totalYellowCards,
        teamName: teamData.teamName || `Team ${teamData.userId?.substring(0, 8) || "Unknown"}`, // Add team name
        gameweek,
        season,
        calculatedAt: new Date(),
      };
    } catch (error) {
      console.error("[ERROR] Error computing team score:", error);
      throw error;
    }
  }

  /**
   * Store team score in Firestore
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @param {Object} teamScore - Team score data
   */
  async storeTeamScore(userId, gameweek, season, teamScore) {
    try {
      const safeSeason = season.replace("/", "-");
      const docId = `${userId}_${gameweek}_${safeSeason}`;

      // Clean playerBreakdown to ensure no undefined values
      const cleanPlayerBreakdown = teamScore.playerBreakdown.map((player, index) => {
        // Debug logging for undefined values
        if (player.playerName === undefined) {
          console.log(`[WARNING] Undefined playerName for player ${index}:`, player);
        }
        if (player.position === undefined) {
          console.log(`[WARNING] Undefined position for player ${index}:`, player);
        }

        return {
          playerId: player.playerId || "",
          playerName: player.playerName || `Player ${player.playerId || "Unknown"}`,
          position: player.position || "Unknown",
          points: player.points || 0,
          isStarter: Boolean(player.isStarter),
          isCaptain: Boolean(player.isCaptain),
          isViceCaptain: Boolean(player.isViceCaptain),
        };
      });

      const scoreData = {
        userId,
        gameweek,
        season: safeSeason,
        teamName: teamScore.teamName || "My Team",
        totalScore: teamScore.totalScore || 0,
        startingXIPoints: teamScore.startingXIPoints || 0,
        benchPoints: teamScore.benchPoints || 0,
        captainPoints: teamScore.captainPoints || 0,
        viceCaptainPoints: teamScore.viceCaptainPoints || 0,
        totalGoals: teamScore.totalGoals || 0,
        totalAssists: teamScore.totalAssists || 0,
        totalRedCards: teamScore.totalRedCards || 0,
        totalYellowCards: teamScore.totalYellowCards || 0,
        formation: teamScore.formation || "Unknown",
        playerBreakdown: cleanPlayerBreakdown,
        calculatedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      };

      await this.db
        .collection("teamScores")
        .doc(docId)
        .set(scoreData);

      console.log(`💾 Team score stored: ${docId}`);
    } catch (error) {
      console.error("[ERROR] Error storing team score:", error);
      throw error;
    }
  }

  /**
   * Get team score for a specific gameweek
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Object} Team score data
   */
  async getTeamScore(userId, gameweek, season = "2025-26") {
    try {
      const safeSeason = season.replace("/", "-");
      const docId = `${userId}_${gameweek}_${safeSeason}`;

      const scoreDoc = await this.db
        .collection("teamScores")
        .doc(docId)
        .get();

      if (!scoreDoc.exists) {
        return null;
      }

      return scoreDoc.data();
    } catch (error) {
      console.error("[ERROR] Error getting team score:", error);
      throw error;
    }
  }

  /**
   * Get all team scores for a user
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Array} Array of team scores
   */
  async getAllTeamScores(userId, season = "2025-26") {
    try {
      const safeSeason = season.replace("/", "-");
      const scoresSnapshot = await this.db
        .collection("teamScores")
        .where("userId", "==", userId)
        .where("season", "==", safeSeason)
        .orderBy("gameweek", "asc")
        .get();

      const scores = [];
      scoresSnapshot.forEach((doc) => {
        scores.push({
          id: doc.id,
          ...doc.data(),
        });
      });

      return scores;
    } catch (error) {
      console.error("[ERROR] Error getting all team scores:", error);
      throw error;
    }
  }

  /**
   * Calculate seasonal team statistics
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @return {Object} Seasonal team statistics
   */
  async calculateSeasonalStats(userId, season = "2025-26") {
    try {
      const scores = await this.getAllTeamScores(userId, season);

      if (scores.length === 0) {
        return {
          totalPoints: 0,
          averagePoints: 0,
          bestWeek: null,
          worstWeek: null,
          totalGameweeks: 0,
          consistency: 0,
        };
      }

      const totalPoints = scores.reduce((sum, score) => sum + score.totalScore, 0);
      const averagePoints = totalPoints / scores.length;

      const bestWeek = scores.reduce((best, current) =>
        current.totalScore > best.totalScore ? current : best,
      );

      const worstWeek = scores.reduce((worst, current) =>
        current.totalScore < worst.totalScore ? current : worst,
      );

      // Calculate consistency (standard deviation)
      const variance = scores.reduce((sum, score) =>
        sum + Math.pow(score.totalScore - averagePoints, 2), 0,
      ) / scores.length;
      const consistency = Math.sqrt(variance);

      return {
        totalPoints,
        averagePoints: Math.round(averagePoints * 100) / 100,
        bestWeek: {
          gameweek: bestWeek.gameweek,
          points: bestWeek.totalScore,
        },
        worstWeek: {
          gameweek: worstWeek.gameweek,
          points: worstWeek.totalScore,
        },
        totalGameweeks: scores.length,
        consistency: Math.round(consistency * 100) / 100,
        scores: scores.map((score) => ({
          gameweek: score.gameweek,
          totalScore: score.totalScore,
          startingXIPoints: score.startingXIPoints,
          benchPoints: score.benchPoints,
        })),
      };
    } catch (error) {
      console.error("[ERROR] Error calculating seasonal stats:", error);
      throw error;
    }
  }

  /**
   * Calculate team scores for all users in a gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Object} Batch calculation result
   */
  async calculateAllTeamScores(gameweek, season = "2025-26") {
    try {
      console.log(`[CALCULATE] Calculating team scores for all users, gameweek ${gameweek}`);

      // Get all user teams
      const teamsSnapshot = await this.db
        .collection("userTeams")
        .get();

      const results = [];
      let successCount = 0;
      let errorCount = 0;

      for (const teamDoc of teamsSnapshot.docs) {
        try {
          const userId = teamDoc.id;
          const result = await this.calculateTeamScore(userId, gameweek, season);

          if (result.success) {
            successCount++;
            results.push({
              userId,
              success: true,
              totalScore: result.data.teamScore.totalScore,
            });
          } else {
            errorCount++;
            results.push({
              userId,
              success: false,
              error: result.error,
            });
          }
        } catch (error) {
          errorCount++;
          results.push({
            userId: teamDoc.id,
            success: false,
            error: error.message,
          });
        }
      }

      console.log(`[SUCCESS] Team scores calculated: ${successCount} successful, ${errorCount} errors`);

      return {
        success: true,
        data: {
          gameweek,
          season,
          results,
          summary: {
            totalTeams: teamsSnapshot.size,
            successful: successCount,
            errors: errorCount,
          },
        },
      };
    } catch (error) {
      console.error("[ERROR] Error calculating all team scores:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Get team leaderboard for a season
   * @param {String} season - Season identifier
   * @return {Array} Team leaderboard
   */
  async getTeamLeaderboard(season = "2025-26") {
    try {
      const safeSeason = season.replace("/", "-");
      const scoresSnapshot = await this.db
        .collection("teamScores")
        .where("season", "==", safeSeason)
        .get();

      // Fetch Unified userPoints (app-wide true total points including bonuses)
      const userPointsSnapshot = await this.db.collection("userPoints").get();
      const truePointsMap = new Map();

      userPointsSnapshot.forEach((doc) => {
        const data = doc.data();
        const trueSeasonPoints = data.totalPoints || 0;
        truePointsMap.set(data.userId || doc.id, trueSeasonPoints);
      });

      // Group scores by user
      const userScores = {};
      scoresSnapshot.forEach((doc) => {
        const data = doc.data();
        if (!userScores[data.userId]) {
          userScores[data.userId] = {
            userId: data.userId,
            teamName: data.teamName,
            totalPoints: 0,
            trueTotalPoints: truePointsMap.has(data.userId) ? truePointsMap.get(data.userId) : 0,
            totalGoals: 0,
            totalAssists: 0,
            totalRedCards: 0,
            totalYellowCards: 0,
            gameweeks: 0,
            scores: [],
          };
        }
        userScores[data.userId].totalPoints += data.totalScore;
        // trueTotalPoints is pre-accumulated in userPoints, we just map it.
        userScores[data.userId].totalGoals += data.totalGoals || 0;
        userScores[data.userId].totalAssists += data.totalAssists || 0;
        userScores[data.userId].totalRedCards += data.totalRedCards || 0;
        userScores[data.userId].totalYellowCards += data.totalYellowCards || 0;
        userScores[data.userId].gameweeks++;
        userScores[data.userId].scores.push({
          gameweek: data.gameweek,
          points: data.totalScore,
        });
      });

      // Convert to array and sort by total points and tie-breakers
      const leaderboard = Object.values(userScores)
        .map((user) => ({
          ...user,
          averagePoints: user.totalPoints / user.gameweeks,
        }))
        .sort((a, b) => {
          // Priority 1: True Total Gameweek Points (App-wide points including predictions, signups etc) (Descending)
          if (b.trueTotalPoints !== a.trueTotalPoints) return b.trueTotalPoints - a.trueTotalPoints;

          // Priority 2: Fantasy Team Points (Descending)
          if (b.totalPoints !== a.totalPoints) return b.totalPoints - a.totalPoints;

          if (b.totalGoals !== a.totalGoals) return b.totalGoals - a.totalGoals;
          if (b.totalAssists !== a.totalAssists) return b.totalAssists - a.totalAssists;
          if (a.totalRedCards !== b.totalRedCards) return a.totalRedCards - b.totalRedCards;
          if (a.totalYellowCards !== b.totalYellowCards) return a.totalYellowCards - b.totalYellowCards;
          return a.userId.localeCompare(b.userId); // Final tiebreaker
        });

      // Add rankings
      leaderboard.forEach((user, index) => {
        user.rank = index + 1;
      });

      return leaderboard;
    } catch (error) {
      console.error("[ERROR] Error getting team leaderboard:", error);
      throw error;
    }
  }

  /**
   * Calculate team score for a specific gameweek with real-time updates
   * @param {String} userId - User ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Object} Team score calculation result
   */
  async calculateTeamScoreRealtime(userId, gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[REFRESHING] Calculating real-time team score for user ${userId} in Gameweek ${gameweek}`);

      // Get user team
      const teamData = await this.getUserTeam(userId, season);
      if (!teamData) {
        throw new Error(`No team found for user ${userId} in season ${season}`);
      }

      // Get selected players
      const selectedPlayers = teamData.selectedPlayers || [];
      const substitutes = teamData.substitutes || [];
      const captain = teamData.captain;
      const viceCaptain = teamData.viceCaptain;

      // Calculate real-time player points
      const allPlayerIds = [...selectedPlayers, ...substitutes];
      const playerPoints = await this.calculatePlayerPointsRealtime(allPlayerIds, gameweek, season);

      // Calculate team score
      const teamScore = await this.computeTeamScore(teamData, playerPoints, gameweek, season);

      // Store team score
      await this.storeTeamScore(userId, gameweek, season, teamScore);

      // Update user season totals
      await this.updateUserSeasonTotalsRealtime(userId, season, teamScore.totalScore, gameweek, {
        totalGoals: teamScore.totalGoals || 0,
        totalAssists: teamScore.totalAssists || 0,
        totalRedCards: teamScore.totalRedCards || 0,
        totalYellowCards: teamScore.totalYellowCards || 0,
      });

      // CRITICAL FIX: Update UserPoints collection to sync with team score changes
      try {
        const UserPointsService = require("./UserPointsService");
        const userPointsService = new UserPointsService();
        await userPointsService.updateUserPoints(userId, "teamPerformance", teamScore.totalScore, {
          gameweek: gameweek,
          season: season,
          source: "team_score_calculation",
          teamName: teamScore.teamName || "My Team",
        });
        console.log(`[UNIFIED] Updated UserPoints for user ${userId}: +${teamScore.totalScore} team performance points`);
      } catch (userPointsError) {
        console.error(`[ERROR] Failed to update UserPoints for user ${userId}:`, userPointsError);
        // Don't fail the entire operation if UserPoints update fails
      }

      try {
        const TeamStatisticsService = require("./TeamStatisticsService");
        const teamStatisticsService = new TeamStatisticsService();
        await teamStatisticsService.upsertTeamManagementHistorySnapshot(
          userId,
          {
            userId,
            gameweek,
            season,
            totalPoints: teamScore.totalScore,
            totalScore: teamScore.totalScore,
            rank: teamScore.rank || 0,
            captainPoints: teamScore.captainPoints,
            benchPoints: teamScore.benchPoints,
            source: "team_score_realtime",
          },
          season,
          {
            source: "team_score_realtime",
            finalised: false,
          },
        );
      } catch (historyError) {
        console.error(`[ERROR] Failed to update team management history for user ${userId}:`, historyError);
      }

      // Log the calculation
      await this.logTeamScoreCalculation("realtime_calculation", {
        userId,
        gameweek,
        season,
        totalScore: teamScore.totalScore,
        timestamp: new Date(),
      });

      console.log(`[SUCCESS] Real-time team score calculated: ${teamScore.totalScore} points`);

      return {
        success: true,
        data: {
          userId,
          gameweek,
          season,
          teamScore,
          calculatedAt: new Date(),
        },
      };
    } catch (error) {
      console.error("[ERROR] Error calculating real-time team score:", error);
      return {
        success: false,
        error: error.message,
      };
    }
  }

  /**
   * Calculate player points in real-time
   * @param {Array} playerIds - Array of player IDs
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Object} Player points data
   */
  async calculatePlayerPointsRealtime(playerIds, gameweek, season) {
    try {
      const playerPoints = {};

      for (const playerId of playerIds) {
        const points = await this.calculatePlayerMatchPoints(playerId, gameweek, season);
        playerPoints[playerId] = points;
      }

      return playerPoints;
    } catch (error) {
      console.error("[ERROR] Error calculating player points in real-time:", error);
      throw error;
    }
  }

  /**
   * Calculate player match points
   * @param {String} playerId - Player ID
   * @param {Number} gameweek - Gameweek number
   * @param {String} season - Season identifier
   * @return {Object} Player points data
   */
  async calculatePlayerMatchPoints(playerId, gameweek, season) {
    try {
      // Get player match stats for the gameweek
      const safeSeason = season.replace("/", "-");
      const statsSnapshot = await this.db
        .collection("player_match_stats")
        .where("playerId", "==", playerId)
        .where("gameweek", "==", gameweek)
        .where("season", "==", safeSeason)
        .get();

      if (statsSnapshot.empty) {
        return {
          playerId,
          playerName: `Player ${playerId}`,
          position: "Unknown",
          points: 0,
          breakdown: {},
        };
      }

      const stats = statsSnapshot.docs[0].data();

      // Get active scoring ruleset
      const scoringEngine = this.getScoringEngine();
      const ruleset = await scoringEngine.getActiveRuleset(season);

      // Calculate points
      const pointsResult = scoringEngine.scorePlayer(stats, stats.position, ruleset);

      return {
        playerId,
        playerName: stats.playerName || `Player ${playerId}`,
        position: stats.position || "Unknown",
        points: pointsResult.pointsTotal,
        breakdown: pointsResult.breakdown,
      };
    } catch (error) {
      console.error("[ERROR] Error calculating player match points:", error);
      return {
        playerId,
        playerName: `Player ${playerId}`,
        position: "Unknown",
        points: 0,
        breakdown: {},
      };
    }
  }

  /**
   * Update user season totals in real-time
   * @param {String} userId - User ID
   * @param {String} season - Season identifier
   * @param {Number} gameweekPoints - Points earned in the gameweek
   * @param {Number} gameweek - Gameweek number
   * @param {Object} tieBreakerStats - Match stats for tie-breaking
   */
  async updateUserSeasonTotalsRealtime(userId, season, gameweekPoints, gameweek, tieBreakerStats = {}) {
    try {
      const safeSeason = season.replace("/", "-");
      const docRef = this.db.collection("user_season_totals").doc(`${userId}_${safeSeason}`);

      const {
        totalGoals = 0,
        totalAssists = 0,
        totalRedCards = 0,
        totalYellowCards = 0,
      } = tieBreakerStats;

      await this.db.runTransaction(async (transaction) => {
        const doc = await transaction.get(docRef);

        if (doc.exists) {
          const data = doc.data();
          const newTotal = (data.totalPoints || 0) + gameweekPoints;
          const gameweeksPlayed = (data.gameweeksPlayed || 0) + 1;

          transaction.update(docRef, {
            totalPoints: newTotal,
            totalGoals: (data.totalGoals || 0) + totalGoals,
            totalAssists: (data.totalAssists || 0) + totalAssists,
            totalRedCards: (data.totalRedCards || 0) + totalRedCards,
            totalYellowCards: (data.totalYellowCards || 0) + totalYellowCards,
            gameweeksPlayed,
            averagePoints: newTotal / gameweeksPlayed,
            lastUpdated: FieldValue.serverTimestamp(),
            [`gameweek_${gameweek}_points`]: gameweekPoints,
          });
        } else {
          transaction.set(docRef, {
            userId,
            season: safeSeason,
            totalPoints: gameweekPoints,
            totalGoals,
            totalAssists,
            totalRedCards,
            totalYellowCards,
            gameweeksPlayed: 1,
            averagePoints: gameweekPoints,
            createdAt: FieldValue.serverTimestamp(),
            lastUpdated: FieldValue.serverTimestamp(),
            [`gameweek_${gameweek}_points`]: gameweekPoints,
          });
        }
      });

      console.log(`[UPDATE] Updated season totals for user ${userId}: +${gameweekPoints} points`);
    } catch (error) {
      console.error("[ERROR] Error updating user season totals:", error);
    }
  }

  /**
   * Log team score calculation event
   * @param {String} eventType - Type of event
   * @param {Object} data - Event data
   */
  async logTeamScoreCalculation(eventType, data) {
    try {
      await this.db.collection("team_score_logs").add({
        eventType,
        data,
        timestamp: FieldValue.serverTimestamp(),
        source: "TeamScoreService",
      });
    } catch (error) {
      console.error("[ERROR] Error logging team score calculation:", error);
    }
  }
}

module.exports = TeamScoreService;
