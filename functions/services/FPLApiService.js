const https = require("https");
const appConfig = require("../config/app_config");

/**
 * FPL API Service for Backend
 * Provides official Fantasy Premier League data including current gameweek
 */
class FPLApiService {
  constructor() {
    this.baseUrl = "https://fantasy.premierleague.com/api";
    this.bootstrapStaticEndpoint = "/bootstrap-static/";
    this.cache = {
      data: null,
      lastFetch: null,
      duration: 60 * 60 * 1000, // 1 hour cache
    };
  }

  /**
   * Get current gameweek from FPL API
   * @return {Promise<number>} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      console.log("[INFO] FPLApiService: Fetching current gameweek from FPL API...");

      // Check cache first
      if (this.isCacheValid()) {
        const gameweek = this.extractCurrentGameweek(this.cache.data);
        console.log(`[INFO] FPLApiService: Using cached gameweek: ${gameweek}`);
        return gameweek;
      }

      // Fetch fresh data from FPL API
      const data = await this.fetchBootstrapStatic();

      // Update cache
      this.cache.data = data;
      this.cache.lastFetch = new Date();

      // Extract current gameweek
      const gameweek = this.extractCurrentGameweek(data);
      console.log(`[SUCCESS] FPLApiService: Current gameweek loaded from FPL API: ${gameweek}`);

      return gameweek;
    } catch (error) {
      console.error("[ERROR] FPLApiService: Failed to get current gameweek:", error);

      // Return cached value if available
      if (this.cache.data) {
        const gameweek = this.extractCurrentGameweek(this.cache.data);
        console.log(`[WARNING] FPLApiService: Using cached gameweek due to API error: ${gameweek}`);
        return gameweek;
      }

      // Ultimate fallback
      console.log("[WARNING] FPLApiService: Using fallback gameweek calculation");
      return this.calculateFallbackGameweek();
    }
  }

  /**
   * Get current season from FPL API
   * @return {Promise<string>} Current season
   */
  async getCurrentSeason() {
    try {
      const data = await this.getBootstrapData();

      // Determine season based on current date
      const now = new Date();
      const year = now.getFullYear();
      const month = now.getMonth() + 1; // 0-based to 1-based

      // Premier League seasons typically run from August to May
      if (month >= 8) {
        // August onwards: current year / next year
        return `${year}/${(year + 1).toString().slice(2)}`;
      } else {
        // January to July: previous year / current year
        return `${year - 1}/${year.toString().slice(2)}`;
      }
    } catch (error) {
      console.error("[ERROR] FPLApiService: Failed to get current season:", error);
      return appConfig.getCurrentSeasonString(); // Default fallback
    }
  }

  /**
   * Get detailed gameweek information
   * @param {number} gameweek - Gameweek number
   * @return {Promise<Object|null>} Gameweek details or null if not found
   */
  async getGameweekDetails(gameweek) {
    try {
      const data = await this.getBootstrapData();
      const events = data.events || [];

      for (const event of events) {
        if (event.id === gameweek) {
          return event;
        }
      }

      return null;
    } catch (error) {
      console.error("[ERROR] FPLApiService: Failed to get gameweek details:", error);
      return null;
    }
  }

  /**
   * Get all teams from FPL API
   * @return {Promise<Array>} Array of team objects
   */
  async getAllTeams() {
    try {
      const data = await this.getBootstrapData();
      return data.teams || [];
    } catch (error) {
      console.error("[ERROR] FPLApiService: Failed to get all teams:", error);
      return [];
    }
  }

  /**
   * Get all fixtures from FPL API
   * @param {number} gameweek - Optional gameweek filter
   * @return {Promise<Array>} Array of fixture objects
   */
  async getFixtures(gameweek = null) {
    return new Promise((resolve, reject) => {
      let url = `${this.baseUrl}/fixtures/`;
      if (gameweek) {
        url += `?event=${gameweek}`;
      }

      https.get(url, (res) => {
        let data = "";

        res.on("data", (chunk) => {
          data += chunk;
        });

        res.on("end", () => {
          try {
            const jsonData = JSON.parse(data);
            resolve(Array.isArray(jsonData) ? jsonData : []);
          } catch (error) {
            reject(new Error(`Failed to parse FPL fixtures response: ${error.message}`));
          }
        });
      }).on("error", (error) => {
        reject(new Error(`FPL fixtures request failed: ${error.message}`));
      });
    });
  }

  /**
   * Get exhaustive player summary including history
   * @param {number} fplPlayerId - FPL element ID
   * @return {Promise<Object>} Player summary data
   */
  async getPlayerSummary(fplPlayerId) {
    return new Promise((resolve, reject) => {
      const url = `${this.baseUrl}/element-summary/${fplPlayerId}/`;

      https.get(url, (res) => {
        let data = "";
        res.on("data", (chunk) => { data += chunk; });
        res.on("end", () => {
          try {
            resolve(JSON.parse(data));
          } catch (error) {
            reject(new Error(`Failed to parse FPL element-summary: ${error.message}`));
          }
        });
      }).on("error", (error) => {
        reject(new Error(`FPL element-summary request failed: ${error.message}`));
      });
    });
  }

  /**
   * Get all gameweeks for current season
   * @return {Promise<Array>} Array of gameweek objects
   */
  async getAllGameweeks() {
    try {
      const data = await this.getBootstrapData();
      return data.events || [];
    } catch (error) {
      console.error("[ERROR] FPLApiService: Failed to get all gameweeks:", error);
      return [];
    }
  }

  /**
   * Get bootstrap static data (cached)
   * @return {Promise<Object>} Bootstrap static data
   */
  async getBootstrapData() {
    // Check cache first
    if (this.isCacheValid()) {
      return this.cache.data;
    }

    // Fetch fresh data
    const data = await this.fetchBootstrapStatic();

    // Update cache
    this.cache.data = data;
    this.cache.lastFetch = new Date();

    return data;
  }

  /**
   * Fetch bootstrap static data from FPL API
   * @return {Promise<Object>} Raw bootstrap static data
   */
  async fetchBootstrapStatic() {
    return new Promise((resolve, reject) => {
      const url = `${this.baseUrl}${this.bootstrapStaticEndpoint}`;

      https.get(url, (res) => {
        let data = "";

        res.on("data", (chunk) => {
          data += chunk;
        });

        res.on("end", () => {
          try {
            const jsonData = JSON.parse(data);
            resolve(jsonData);
          } catch (error) {
            reject(new Error(`Failed to parse FPL API response: ${error.message}`));
          }
        });
      }).on("error", (error) => {
        reject(new Error(`FPL API request failed: ${error.message}`));
      });
    });
  }

  /**
   * Extract current gameweek from bootstrap data
   * @param {Object} data - Bootstrap static data
   * @return {number} Current gameweek number
   */
  extractCurrentGameweek(data) {
    try {
      const events = data.events || [];

      // Find current gameweek
      for (const event of events) {
        if (event.is_current === true) {
          return event.id;
        }
      }

      // If no current gameweek found, use the next one
      for (const event of events) {
        if (event.is_next === true) {
          console.log(`[INFO] FPLApiService: No current gameweek found, using next: ${event.id}`);
          return event.id;
        }
      }

      // Fallback to last gameweek
      if (events.length > 0) {
        const lastGameweek = events[events.length - 1];
        console.log(`[WARNING] FPLApiService: No current/next gameweek found, using last: ${lastGameweek.id}`);
        return lastGameweek.id;
      }

      throw new Error("No gameweeks found in FPL API data");
    } catch (error) {
      console.error("[ERROR] FPLApiService: Failed to extract current gameweek:", error);
      return this.calculateFallbackGameweek();
    }
  }

  /**
   * Check if cache is still valid
   * @return {boolean} True if cache is valid
   */
  isCacheValid() {
    if (!this.cache.data || !this.cache.lastFetch) {
      return false;
    }

    const now = new Date();
    const cacheAge = now - this.cache.lastFetch;

    return cacheAge < this.cache.duration;
  }

  /**
   * Calculate fallback gameweek when API fails
   * @return {number} Fallback gameweek number
   */
  calculateFallbackGameweek() {
    try {
      // Premier League Season Configuration from appConfig
      const seasonStart = new Date(`${appConfig.getCurrentSeasonYear()}-08-16`);
      const now = new Date();

      const daysSinceStart = Math.floor((now - seasonStart) / (24 * 60 * 60 * 1000));
      const weeksSinceStart = Math.floor(daysSinceStart / 7);
      const currentWeek = Math.max(1, Math.min(38, weeksSinceStart + 1));

      console.log(`[INFO] FPLApiService: Fallback calculation - gameweek: ${currentWeek}`);
      return currentWeek;
    } catch (error) {
      console.error("[ERROR] FPLApiService: Fallback calculation failed:", error);
      return 1; // Ultimate fallback
    }
  }

  /**
   * Force refresh cache
   * @return {Promise<Object>} Fresh bootstrap data
   */
  async forceRefresh() {
    console.log("[INFO] FPLApiService: Force refreshing cache...");
    this.cache.lastFetch = null; // Invalidate cache
    return await this.getBootstrapData();
  }

  /**
   * Get service status for debugging
   * @return {Object} Service status information
   */
  getServiceStatus() {
    return {
      hasCachedData: !!this.cache.data,
      lastFetchTime: this.cache.lastFetch?.toISOString(),
      cacheValid: this.isCacheValid(),
      cacheDuration: this.cache.duration,
    };
  }
}

module.exports = FPLApiService;
