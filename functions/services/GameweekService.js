const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const GameweekFirestoreService = require("./GameweekFirestoreService");
const appConfig = require("../config/app_config");

class GameweekService {
  /**
   * @param {admin.firestore.Firestore} db - Firestore database instance.
   */
  constructor(db) {
    this.db = db || admin.firestore();
    this.gameweekFirestoreService = new GameweekFirestoreService(this.db);

    // Season configuration from appConfig
    this.seasonConfig = {
      season: appConfig.getCurrentSeasonString(),
      seasonStart: new Date(`${appConfig.getCurrentSeasonYear()}-08-15`), // Approx start date
      totalGameweeks: 38,
      gameweekDuration: 7 * 24 * 60 * 60 * 1000, // 7 days in milliseconds
    };
    this.premierLeagueService = null;
  }

  /**
   * Internal helper to get PremierLeagueService
   */
  getPremierLeagueService() {
    if (!this.premierLeagueService) {
      const PremierLeagueService = require("./PremierLeagueService");
      this.premierLeagueService = new PremierLeagueService();
    }
    return this.premierLeagueService;
  }

  /**
   * Get current gameweek from Firestore (updated daily by cron job)
   * @return {Promise<number>} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      console.log("[INFO] GameweekService: Loading current gameweek from Firestore...");

      // Get gameweek from centralized Firestore service
      const gameweek = await this.gameweekFirestoreService.getCurrentGameweek();

      console.log(`[SUCCESS] GameweekService: Current gameweek loaded from Firestore: ${gameweek}`);
      return gameweek;
    } catch (error) {
      console.error("[ERROR] GameweekService: Error getting current gameweek from Firestore:", error);

      // Fallback: Safe default
      console.log("[WARNING] GameweekService: Using safe fallback gameweek: 1");
      return 1; // Safe fallback for current season
    }
  }

  /**
   * Discover available gameweeks from Firebase data (based on user points)
   * @return {Promise<Array<number>>} Array of available gameweek numbers
   */
  async discoverAvailableGameweeks() {
    try {
      console.log("[INFO] GameweekService: Discovering available gameweeks from Firebase...");

      // Check userPoints collection for gameweek breakdown data
      const userPointsSnapshot = await this.db.collection("userPoints").limit(5).get();
      const availableGameweeks = new Set();

      userPointsSnapshot.forEach((doc) => {
        const data = doc.data();
        if (data.gameweekBreakdown) {
          Object.keys(data.gameweekBreakdown).forEach((gameweek) => {
            const gameweekNum = parseInt(gameweek);
            if (!isNaN(gameweekNum) && gameweekNum > 0) {
              availableGameweeks.add(gameweekNum);
            }
          });
        }
      });

      const gameweekArray = Array.from(availableGameweeks).sort((a, b) => a - b);
      console.log(`[INFO] GameweekService: Found ${gameweekArray.length} available gameweeks: ${gameweekArray.join(", ")}`);

      return gameweekArray;
    } catch (error) {
      console.error("[ERROR] GameweekService: Error discovering available gameweeks:", error);
      return [];
    }
  }


  /**
   * Get next gameweek
   * @return {Promise<number>} Next gameweek number
   */
  async getNextGameweek() {
    try {
      const currentGameweek = await this.getCurrentGameweek();
      return Math.min(this.seasonConfig.totalGameweeks, currentGameweek + 1);
    } catch (error) {
      console.error("[ERROR] Error getting next gameweek:", error);
      return 2; // Default to gameweek 2
    }
  }

  /**
   * Get previous gameweek
   * @return {Promise<number>} Previous gameweek number
   */
  async getPreviousGameweek() {
    try {
      const currentGameweek = await this.getCurrentGameweek();
      return Math.max(1, currentGameweek - 1);
    } catch (error) {
      console.error("[ERROR] Error getting previous gameweek:", error);
      return 1; // Default to gameweek 1
    }
  }

  /**
   * Get gameweek start and end dates
   * @param {number} gameweek - Gameweek number
   * @return {Object} Gameweek date range
   */
  getGameweekDateRange(gameweek) {
    const { seasonStart, gameweekDuration } = this.seasonConfig;

    // Validate required configuration
    if (!seasonStart || !gameweekDuration) {
      throw new Error("Season configuration is missing seasonStart or gameweekDuration. Please check GameweekService initialization.");
    }

    // Validate seasonStart is a Date object
    if (!(seasonStart instanceof Date) || isNaN(seasonStart.getTime())) {
      throw new Error(`Invalid seasonStart date in season configuration: ${seasonStart}`);
    }

    const gameweekStart = new Date(seasonStart.getTime() + ((gameweek - 1) * gameweekDuration));
    const gameweekEnd = new Date(gameweekStart.getTime() + gameweekDuration);

    return {
      gameweek,
      start: gameweekStart,
      end: gameweekEnd,
      startFormatted: gameweekStart.toISOString().split("T")[0],
      endFormatted: gameweekEnd.toISOString().split("T")[0],
    };
  }

  /**
   * Check if a specific date falls within a gameweek
   * @param {Date} date - Date to check
   * @param {number} gameweek - Gameweek number
   * @return {boolean} True if date is within gameweek
   */
  isDateInGameweek(date, gameweek) {
    const { start, end } = this.getGameweekDateRange(gameweek);
    return date >= start && date < end;
  }

  /**
   * Get gameweek fixtures
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Array>} Array of fixtures
   */
  async getGameweekFixtures(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`📋 Getting fixtures for Gameweek ${gameweek} (Season: ${season})`);

      // Validate gameweek
      if (gameweek < 1 || gameweek > this.seasonConfig.totalGameweeks) {
        throw new Error(`Invalid gameweek: ${gameweek}. Must be between 1 and ${this.seasonConfig.totalGameweeks}`);
      }

      // Validate season
      if (season !== this.seasonConfig.season) {
        console.warn(`[WARNING] Season mismatch: requested ${season}, but system is configured for ${this.seasonConfig.season}`);
      }

      const seasonId = this.getPremierLeagueService()._sanitizeSeasonId(season);
      const snapshot = await this.db
        .collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .where("gameweek", "==", gameweek)
        .orderBy("kickoff", "asc")
        .get();

      const fixtures = [];
      snapshot.forEach((doc) => {
        const data = doc.data();
        fixtures.push({
          matchId: data.matchId,
          homeTeamId: data.homeTeamId,
          awayTeamId: data.awayTeamId,
          kickoff: data.kickoff,
          status: data.status,
          homeScore: data.homeTeamScore !== undefined ? data.homeTeamScore : (data.homeScore || 0),
          awayScore: data.awayTeamScore !== undefined ? data.awayTeamScore : (data.awayScore || 0),
          gameweek: data.gameweek,
          season: data.season,
        });
      });

      console.log(`📋 Found ${fixtures.length} fixtures for Gameweek ${gameweek}`);
      return fixtures;
    } catch (error) {
      console.error("[ERROR] Error getting gameweek fixtures:", error);
      return [];
    }
  }

  /**
   * Check if gameweek is complete
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<boolean>} True if gameweek is complete
   */
  async isGameweekComplete(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      // Only check fixtures
      const fixtures = await this.getGameweekFixtures(gameweek, season);

      if (fixtures.length > 0) {
        // Check if all fixtures are finished
        const completedFixtures = fixtures.filter((f) => f.status === "FT").length;
        const allFinished = completedFixtures === fixtures.length;

        console.log(`[FINISH] Gameweek ${gameweek} status: ${completedFixtures}/${fixtures.length} fixtures completed`);
        return allFinished;
      }

      // No fixtures found, so gameweek is not complete
      console.log(`[ERROR] No fixtures found for Gameweek ${gameweek}`);
      return false;
    } catch (error) {
      console.error("[ERROR] Error checking if gameweek is complete:", error);
      return false;
    }
  }

  /**
   * Trigger weekly points calculation
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Calculation result
   */
  async triggerWeeklyCalculation(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[INFO] Triggering weekly calculation for Gameweek ${gameweek}`);

      // Check if gameweek is complete
      const isComplete = await this.isGameweekComplete(gameweek, season);
      if (!isComplete) {
        return {
          success: false,
          error: "Gameweek is not complete yet",
        };
      }

      // Import WeeklyPointsService to avoid circular dependency
      const WeeklyPointsService = require("./WeeklyPointsService");
      const weeklyPointsService = new WeeklyPointsService();

      // Calculate weekly points
      const result = await weeklyPointsService.calculateWeeklyPoints(gameweek, season);

      // Update team performance histories for all users
      if (result.success) {
        for (const userResult of result.results) {
          if (userResult.success) {
            await weeklyPointsService.updateTeamPerformanceHistory(userResult.userId, season);
          }
        }
      }

      return result;
    } catch (error) {
      console.error("[ERROR] Error triggering weekly calculation:", error);
      throw error;
    }
  }

  /**
   * Get gameweek status
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Gameweek status information
   */
  async getGameweekStatus(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const fixtures = await this.getGameweekFixtures(gameweek, season);
      const isComplete = await this.isGameweekComplete(gameweek, season);

      const status = {
        gameweek,
        season,
        totalFixtures: fixtures.length,
        completedFixtures: fixtures.filter((f) => f.status === "FT").length,
        isComplete,
        fixtures: fixtures.map((f) => ({
          matchId: f.matchId,
          homeTeamId: f.homeTeamId,
          awayTeamId: f.awayTeamId,
          kickoff: f.kickoff,
          status: f.status,
          homeScore: f.homeTeamScore !== undefined ? f.homeTeamScore : f.homeScore,
          awayScore: f.awayTeamScore !== undefined ? f.awayTeamScore : f.awayScore,
        })),
      };

      return status;
    } catch (error) {
      console.error("[ERROR] Error getting gameweek status:", error);
      throw error;
    }
  }

  /**
   * Get season schedule
   * @param {string} season - Season identifier
   * @return {Promise<Array>} Array of all gameweeks with their fixtures
   */
  async getSeasonSchedule(season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`📅 Getting season schedule for ${season}`);

      const seasonId = this.getPremierLeagueService()._sanitizeSeasonId(season);
      const snapshot = await this.db
        .collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .orderBy("gameweek", "asc")
        .orderBy("kickoff", "asc")
        .get();

      const gameweeks = {};
      snapshot.forEach((doc) => {
        const data = doc.data();
        const gameweek = data.gameweek;

        if (!gameweeks[gameweek]) {
          gameweeks[gameweek] = {
            gameweek,
            fixtures: [],
          };
        }

        gameweeks[gameweek].fixtures.push({
          matchId: data.matchId,
          homeTeamId: data.homeTeamId,
          awayTeamId: data.awayTeamId,
          kickoff: data.kickoff,
          status: data.status,
          homeScore: data.homeTeamScore !== undefined ? data.homeTeamScore : (data.homeScore || 0),
          awayScore: data.awayTeamScore !== undefined ? data.awayTeamScore : (data.awayScore || 0),
        });
      });

      // Convert to array and sort by gameweek
      const schedule = Object.values(gameweeks).sort((a, b) => a.gameweek - b.gameweek);

      console.log(`📅 Found ${schedule.length} gameweeks in ${season} season`);
      return schedule;
    } catch (error) {
      console.error("[ERROR] Error getting season schedule:", error);
      return [];
    }
  }

  /**
   * Get available gameweeks populated in Firestore
   * @param {string} season - Season identifier
   * @return {Promise<Array>} Array of available gameweeks
   */
  async getAvailableGameweeks(season = appConfig.getCurrentSeasonString()) {
    try {
      const seasonId = this.getPremierLeagueService()._sanitizeSeasonId(season);
      const snapshot = await this.db
        .collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .get();

      const gameweeks = new Set();
      snapshot.forEach((doc) => {
        const data = doc.data();
        gameweeks.add(data.gameweek || data.week);
      });

      // If we have data in Firestore, return it
      if (gameweeks.size > 0) {
        console.log(`📅 Found ${gameweeks.size} gameweeks in Firestore for ${season}`);
        return Array.from(gameweeks).sort((a, b) => a - b);
      }

      // Fallback: Return empty array
      console.log(`📅 No gameweeks in Firestore for ${season}`);
      return [];
    } catch (error) {
      console.error("[ERROR] Error getting available gameweeks:", error);
      return [];
    }
  }

  /**
   * Get detailed gameweek status
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @return {Promise<Object>} Detailed gameweek status
   */
  async getDetailedGameweekStatus(gameweek, season = appConfig.getCurrentSeasonString()) {
    try {
      const fixtures = await this.getGameweekFixtures(gameweek, season);
      const isComplete = await this.isGameweekComplete(gameweek, season);
      const dateRange = this.getGameweekDateRange(gameweek);

      const status = {
        gameweek,
        season,
        dateRange,
        totalFixtures: fixtures.length,
        completedFixtures: fixtures.filter((f) => f.status === "FT").length,
        liveFixtures: fixtures.filter((f) => f.status === "LIVE").length,
        upcomingFixtures: fixtures.filter((f) => f.status === "NS" || f.status === "SCHEDULED").length,
        isComplete,
        completionPercentage: fixtures.length > 0 ? (fixtures.filter((f) => f.status === "FT").length / fixtures.length) * 100 : 0,
        fixtures: fixtures.map((f) => ({
          matchId: f.matchId,
          homeTeamId: f.homeTeamId,
          awayTeamId: f.awayTeamId,
          kickoff: f.kickoff,
          status: f.status,
          homeScore: f.homeTeamScore !== undefined ? f.homeTeamScore : f.homeScore,
          awayScore: f.awayTeamScore !== undefined ? f.awayTeamScore : f.awayScore,
        })),
      };

      return status;
    } catch (error) {
      console.error("[ERROR] Error getting detailed gameweek status:", error);
      throw error;
    }
  }

  /**
   * Get season configuration
   * @return {Object} Season configuration
   */
  getSeasonConfig() {
    return {
      ...this.seasonConfig,
      currentDate: new Date(),
    };
  }

  /**
   * Update season configuration
   * @param {Object} config - New season configuration
   */
  updateSeasonConfig(config) {
    this.seasonConfig = { ...this.seasonConfig, ...config };
    console.log("[SETTINGS] Season configuration updated:", this.seasonConfig);
  }

  /**
   * Validate gameweek against season configuration
   * @param {number} gameweek - Gameweek to validate
   * @return {boolean} True if gameweek is valid
   */
  validateGameweek(gameweek) {
    return gameweek >= 1 && gameweek <= this.seasonConfig.totalGameweeks;
  }

  /**
   * Get season progress information
   * @return {Promise<Object>} Season progress information
   */
  async getSeasonProgress() {
    try {
      const currentGameweek = await this.getCurrentGameweek();
      const currentDate = new Date();
      const { seasonStart, seasonEnd, totalGameweeks } = this.seasonConfig;

      // Ensure we have valid dates
      const start = seasonStart instanceof Date ? seasonStart : new Date(seasonStart);
      const end = totalGameweeks ? new Date(start.getTime() + (totalGameweeks * 7 * 24 * 60 * 60 * 1000)) : new Date();

      const totalDays = Math.floor((end - start) / (24 * 60 * 60 * 1000));
      const daysElapsed = Math.floor((currentDate - start) / (24 * 60 * 60 * 1000));
      const progressPercentage = Math.min(100, Math.max(0, (daysElapsed / totalDays) * 100));

      return {
        season: this.seasonConfig.season,
        currentGameweek,
        totalGameweeks,
        seasonStart: start.toISOString().split("T")[0],
        currentDate: currentDate.toISOString().split("T")[0],
        daysElapsed,
        totalDays,
        progressPercentage: Math.round(progressPercentage * 100) / 100,
        gameweeksRemaining: totalGameweeks - currentGameweek,
      };
    } catch (error) {
      console.error("[ERROR] Error getting season progress:", error);
      throw error;
    }
  }
}

module.exports = GameweekService;
