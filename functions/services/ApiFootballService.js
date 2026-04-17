const axios = require("axios");
const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const LocalCacheService = require("./LocalCacheService");

class ApiFootballService {
  constructor() {
    const appConfig = require("../config/app_config");
    this.apiKey = process.env.API_FOOTBALL_KEY || "your-api-key-here";
    this.baseUrl = "https://v3.football.api-sports.io";
    this.db = admin.firestore();
    this.requestCount = 0;
    this.dailyLimit = appConfig.apiDefaultDailyLimit; // Default safe fallback
    this.lastResetDate = new Date().toISOString().split("T")[0];
    this.quotaCollection = "api_quota";
    this.quotaDocId = "daily_usage";

    // Rate Limiting Throttling (Sequential Pattern)
    this._lastRequestPromise = Promise.resolve();
    this.MIN_REQUEST_INTERVAL = appConfig.apiRateLimitDelay;
    this.PLAN_NAME = "Unknown"; // Discovered dynamically

    // Cache for API status to prevent rate limiting
    this._cachedStatus = null;
    this._cachedStatusTime = 0;
    this._statusCacheTtl = appConfig.apiStatusCacheTtl;

    // Cache for global quota stats (reduce Firestore reads)
    this._cachedQuota = null;
    this._lastQuotaFetch = 0;
    this.QUOTA_CACHE_TTL = 5 * 60 * 1000; // 5 minutes in ms

    // Get current season and league from central config
    this.currentSeason = appConfig.getCurrentSeasonYear();
    this.leagueId = appConfig.getLeagueId();

    // Cache TTL configuration (in milliseconds)
    // Different data types have different freshness requirements
    this.cacheTTL = {
      teams: 24 * 60 * 60, // 24 hours (in seconds)
      players: 12 * 60 * 60, // 12 hours
      standings: 1 * 60 * 60, // 1 hour
      fixtures: 30 * 60, // 30 minutes
      playerStats: 6 * 60 * 60, // 6 hours
    };

    // Initialize axios instance with default headers
    this.apiClient = axios.create({
      baseURL: this.baseUrl,
      headers: {
        "x-apisports-key": this.apiKey,
        "Content-Type": "application/json",
      },
      timeout: 60000, // Increased to 60 seconds for large data requests
    });
  }

  /**
   * Check if we can make API requests today
   */
  async canMakeRequest() {
    const today = new Date().toISOString().split("T")[0];

    // 1. Initial local check (fast)
    if (today !== this.lastResetDate) {
      this.requestCount = 0;
      this.lastResetDate = today;
    }

    if (this.requestCount >= this.dailyLimit) {
      console.warn(`[QUOTA] Local limit reached for ${today}: ${this.requestCount}/${this.dailyLimit}`);
      return false;
    }

    // 2. Global check from Firestore (authoritative)
    try {
      const now = Date.now();
      let globalCount;

      if (this._cachedQuota !== null && (now - this._lastQuotaFetch < this.QUOTA_CACHE_TTL)) {
        globalCount = this._cachedQuota;
      } else {
        globalCount = await this._getGlobalRequestCount();
        this._cachedQuota = globalCount;
        this._lastQuotaFetch = now;
      }

      // Sync local count with global count if global is higher
      if (globalCount > this.requestCount) {
        this.requestCount = globalCount;
      }

      if (globalCount >= this.dailyLimit) {
        console.warn(`[QUOTA] Global limit reached for ${today}: ${globalCount}/${this.dailyLimit}`);
        return false;
      }
    } catch (error) {
      console.error("[QUOTA] Error checking global count, falling back to local:", error.message);
    }

    return true;
  }

  /**
   * Get quota count from Firestore for today
   */
  async _getGlobalRequestCount() {
    try {
      const today = new Date().toISOString().split("T")[0];
      const doc = await this.db.collection(this.quotaCollection).doc(this.quotaDocId).get();

      if (doc.exists) {
        const data = doc.data();
        if (data.date === today) {
          return data.count || 0;
        }
      }
      return 0;
    } catch (error) {
      console.error("[ERROR] Failed to get global request count:", error);
      return this.requestCount; // Fallback to local
    }
  }

  /**
   * Increment quota count in Firestore
   */
  async _incrementGlobalRequestCount() {
    try {
      const today = new Date().toISOString().split("T")[0];
      const ref = this.db.collection(this.quotaCollection).doc(this.quotaDocId);

      await ref.set({
        date: today,
        count: FieldValue.increment(1),
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });

      this.requestCount++;
      // Invalidate quota cache to force fresh fetch on next check
      this._cachedQuota = null;
      this._lastQuotaFetch = 0;
    } catch (error) {
      console.error("[ERROR] Failed to increment global count:", error);
      this.requestCount++; // Still increment local
    }
  }

  /**
   * Generate cache key from endpoint and params
   * @param {string} endpoint - API endpoint
   * @param {Object} params - Request parameters
   * @return {string} Cache key
   */
  _generateCacheKey(endpoint, params) {
    const paramStr = Object.keys(params)
      .sort()
      .map((key) => `${key}_${params[key]}`)
      .join("_");
    return `${endpoint.replace(/\//g, "_")}_${paramStr || "default"}`;
  }

  /**
   * Get TTL for endpoint based on data type
   * @param {string} endpoint - API endpoint
   * @return {number} TTL in milliseconds
   */
  _getTTLForEndpoint(endpoint) {
    if (endpoint.includes("/teams")) return this.cacheTTL.teams;
    if (endpoint.includes("/players")) return this.cacheTTL.players;
    if (endpoint.includes("/standings")) return this.cacheTTL.standings;
    if (endpoint.includes("/fixtures")) return this.cacheTTL.fixtures;
    // Default TTL for unknown endpoints
    return 1 * 60 * 60; // 1 hour
  }

  /**
   * Make API request with rate limiting, retry logic, usage tracking, and caching
   */
  async makeRequest(endpoint, params = {}, retries = 3) {
    // Generate cache key
    const cacheKey = this._generateCacheKey(endpoint, params);
    const ttl = this._getTTLForEndpoint(endpoint);

    // Check cache first
    const cachedData = await this.getCachedData(cacheKey, ttl);
    if (cachedData && cachedData.response && Array.isArray(cachedData.response) && cachedData.response.length > 0) {
      console.log(`[CACHE] Returning cached data for ${endpoint} (key: ${cacheKey})`);
      return cachedData;
    }

    // 1. Throttling: Ensure sequential processing with minimum interval
    await this._lastRequestPromise;
    this._lastRequestPromise = (async () => {
      const waitTime = this.MIN_REQUEST_INTERVAL;
      await new Promise((resolve) => setTimeout(resolve, waitTime));
    })();

    // 2. Authoritative Quota Discovery: periodically refresh stats from provider
    // This ensures we always have the correct plan-based limit
    const now = Date.now();
    if (!this._cachedStatus || (now - this._cachedStatusTime > this._statusCacheTtl)) {
      console.log("[API-FOOTBALL] Refreshing authoritative plan and quota details...");
      await this.getApiUsageStats().catch(err => console.error("Quota refresh failed", err));
    }

    // 3. Quota Check
    if (!(await this.canMakeRequest())) {
      throw new Error(`Daily API limit reached (${this.dailyLimit} requests). Current usage: ${this.requestCount}/${this.dailyLimit}`);
    }

    const startTime = Date.now();
    let responseTime = 0;
    let statusCode = 200;
    const method = "GET";

    for (let attempt = 1; attempt <= retries; attempt++) {
      try {
        console.log(`[API-FOOTBALL] Making request to ${endpoint} (attempt ${attempt}/${retries}) (${this.requestCount + 1}/${this.dailyLimit} today)`);
        const response = await this.apiClient.get(endpoint, { params });

        // Handle API-Football specific errors that return 200 but contain error messages
        if (response.data && response.data.errors) {
          // Check for rate limit specifically
          if (response.data.errors.rateLimit) {
            const waitTime = 60000; // Wait 60 seconds for Free plan limit (10 req/min)
            console.warn(`[RATE-LIMIT] API-Football: Hit rate limit. Waiting ${waitTime}ms before retry...`);
            await new Promise((resolve) => setTimeout(resolve, waitTime));
            attempt--; // Don't count this as a failed retry attempt for the limit
            continue;
          }

          // Check for other API errors
          if (Object.keys(response.data.errors).length > 0) {
            console.error(`[DEBUG_API] API returned errors: ${JSON.stringify(response.data.errors)}`);
            // Some "errors" might just be warnings, but if it has no response data, it's a real failure
            if (!response.data.response || (Array.isArray(response.data.response) && response.data.response.length === 0)) {
              throw new Error(`API-Football error: ${JSON.stringify(response.data.errors)}`);
            }
          }
        }

        await this._incrementGlobalRequestCount();
        responseTime = Date.now() - startTime;
        statusCode = response.status || 200;

        // DEBUG: Log key details
        console.log(`[DEBUG_API] Response Status: ${statusCode}`);
        if (response.data && response.data.results !== undefined) {
          console.log(`[DEBUG_API] Results count: ${response.data.results}`);
        }
        if (response.data && response.data.response) {
          console.log(`[DEBUG_API] Response items: ${Array.isArray(response.data.response) ? response.data.response.length : "Not an array"}`);
        }

        // Calculate cost based on API plan
        const cost = this._calculateCost();

        // Log usage statistics with complete details
        await this.logApiUsage(endpoint, params, method, responseTime, statusCode, true, null, cost);

        // Save to cache
        await this.saveToCache(cacheKey, response.data);

        console.log(`[SUCCESS] API-Football: Request successful (${this.requestCount}/${this.dailyLimit} today) in ${responseTime}ms`);
        return response.data;
      } catch (error) {
        const isLastAttempt = attempt === retries;
        const isNetworkError = error.code === "ECONNRESET" || error.code === "ETIMEDOUT" || error.message.includes("timeout");

        // Check for 429 status code explicitly
        if (error.response?.status === 429) {
          const waitTime = 60000;
          console.warn(`[RATE-LIMIT] API-Football: Hit HTTP 429 rate limit. Waiting ${waitTime}ms before retry...`);
          await new Promise((resolve) => setTimeout(resolve, waitTime));
          attempt--;
          continue;
        }

        if (isNetworkError && !isLastAttempt) {
          const delay = attempt * 2000; // Exponential backoff: 2s, 4s, 6s
          console.warn(`[WARNING] API-Football: Network error (attempt ${attempt}/${retries}), retrying in ${delay}ms...`);
          await new Promise((resolve) => setTimeout(resolve, delay));
          continue;
        }

        // Log failed request
        responseTime = Date.now() - startTime;
        statusCode = error.response?.status || 500;
        console.error("[ERROR] API-Football: Request failed:", error.message);
        throw error;
      }
    }
  }

  /**
   * Calculate cost based on API plan
   */
  _calculateCost() {
    if (this.dailyLimit <= 100) {
      return 0.0; // Free plan
    } else if (this.dailyLimit <= 7500) {
      return 0.000084; // Pro plan: $19/month = ~$0.000084 per request
    } else if (this.dailyLimit <= 75000) {
      return 0.000013; // Ultra plan: $29/month = ~$0.000013 per request
    } else {
      return 0.000009; // Mega plan: $39/month = ~$0.000009 per request
    }
  }

  /**
   * Log API usage to Firestore for monitoring
   */
  async logApiUsage(endpoint, params, method, responseTime, statusCode, success, errorMessage = null, cost = 0) {
    try {
      const usageData = {
        logId: this.db.collection("apiUsage").doc().id,
        endpoint,
        method,
        requestTime: FieldValue.serverTimestamp(),
        responseTime,
        statusCode,
        success,
        errorMessage,
        quotaUsed: 1,
        cost,
        metadata: {
          params: JSON.stringify(params),
          requestCount: this.requestCount,
          dailyLimit: this.dailyLimit,
          remainingRequests: this.dailyLimit - this.requestCount,
        },
      };

      await this.db.collection("apiUsage").add(usageData);
    } catch (error) {
      console.error("Error logging API usage:", error);
    }
  }

  /**
   * Get current API usage statistics
   */
  getUsageStats() {
    return {
      requestCount: this.requestCount,
      dailyLimit: this.dailyLimit,
      remainingRequests: this.dailyLimit - this.requestCount,
      lastResetDate: this.lastResetDate,
      canMakeRequest: this.canMakeRequest(),
    };
  }

  /**
   * Check if cached data exists and is still fresh
   * @param {string} cacheKey - Unique cache key (e.g., 'teams_39_2024')
   * @param {number} ttl - Time-to-live in milliseconds
   * @return {Promise<Object|null>} Cached data if fresh, null otherwise
   */
  async getCachedData(cacheKey, ttl) {
    // Check if caching is enabled
    if (process.env.ENABLE_CACHING !== "true") {
      return null;
    }

    try {
      // Use LocalCacheService
      const cachedData = LocalCacheService.get(cacheKey);

      if (cachedData) {
        return cachedData;
      }

      return null;
    } catch (error) {
      console.error(`[CACHE ERROR] Error checking cache for ${cacheKey}:`, error.message);
      return null; // On error, return null to fetch from API
    }
  }

  /**
   * Save data to Firestore cache
   * @param {string} cacheKey - Unique cache key
   * @param {any} data - Data to cache
   * @return {Promise<void>}
   */
  async saveToCache(cacheKey, data) {
    // Check if caching is enabled
    if (process.env.ENABLE_CACHING !== "true") {
      return;
    }

    try {
      // Get TTL for this endpoint type (default to 1 hour if not found)
      let ttl = 3600;
      if (cacheKey.includes("/teams")) ttl = this.cacheTTL.teams;
      else if (cacheKey.includes("/players")) ttl = this.cacheTTL.players;
      else if (cacheKey.includes("/standings")) ttl = this.cacheTTL.standings;
      else if (cacheKey.includes("/fixtures")) ttl = this.cacheTTL.fixtures;

      // Save to LocalCacheService
      LocalCacheService.set(cacheKey, data, ttl);

      if (process.env.ENABLE_API_LOGGING === "true") {
        console.log(`[CACHE] Saved data to local cache: ${cacheKey} (TTL: ${ttl}s)`);
      }
    } catch (error) {
      console.error(`[CACHE ERROR] Error saving cache for ${cacheKey}:`, error.message);
      // Don't throw - caching failure shouldn't break the request
    }
  }

  /**
   * Get Premier League teams
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getPremierLeagueTeams(season = this.currentSeason) {
    try {
      // Ensure season is an integer (e.g., "2024/25" -> 2024)
      if (typeof season === "string" && season.includes("/")) {
        season = parseInt(season.split("/")[0]);
      }

      // makeRequest() handles caching automatically
      const data = await this.makeRequest("/teams", {
        league: this.leagueId, // Configured League ID
        season: season,
      });

      const teams = data.response.map((team) => ({
        id: team.team.id,
        name: team.team.name,
        shortName: team.team.code || team.team.name.substring(0, 3).toUpperCase(),
        fullName: team.team.name,
        city: team.venue.city,
        stadium: team.venue.name,
        capacity: team.venue.capacity,
        founded: team.team.founded,
        logoUrl: team.team.logo,
        crestUrl: team.team.logo, // Use logo as crestUrl for Flutter compatibility
        primaryColor: this._getTeamColors(team.team.name).primary,
        secondaryColor: this._getTeamColors(team.team.name).secondary,
        leaguePosition: 0, // Will be updated from standings
        points: 0,
        gamesPlayed: 0,
        wins: 0,
        draws: 0,
        losses: 0,
        goalsFor: 0,
        goalsAgainst: 0,
        goalDifference: 0,
        manager: "Unknown", // Not available in teams endpoint
        website: team.team.website || "",
      }));

      // Note: makeRequest() already saved raw data to cache
      // We return processed teams here
      return teams;
    } catch (error) {
      console.error("Error fetching Premier League teams:", error);
      throw error;
    }
  }

  /**
   * Get players from a specific team
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getTeamPlayers(teamId, season = this.currentSeason) {
    try {
      console.log(`[API-FOOTBALL] Fetching all players for team ${teamId}, season ${season}...`);

      let allPlayers = [];
      let currentPage = 1;
      let totalPages = 1;

      do {
        // makeRequest() handles caching automatically
        const data = await this.makeRequest("/players", {
          team: teamId,
          season: season,
          page: currentPage,
        });

        if (!data || !data.response) break;

        const players = data.response.map((player) => {
          // Find Premier League statistics specifically (League ID 39)
          let stats = player.statistics.find((s) => s.league && s.league.id === this.leagueId);
          if (!stats && player.statistics.length > 0) {
            stats = player.statistics[0];
          }
          return {
            id: player.player.id,
            name: player.player.name,
            teamId: teamId,
            teamShortName: stats?.team?.code || "TBD",
            teamName: stats?.team?.name || "TBD",
            position: this.mapPosition(stats?.games?.position),
            age: player.player.age,
            nationality: player.player.nationality,
            overallRating: this.calculateOverallRating(stats),
            marketValue: this.estimateMarketValue(stats),
            photoUrl: player.player.photo,
            imageUrl: player.player.photo,
            pointsColor: "#008000",
            points: 0,
            // Flutter compatibility fields
            isInjured: player.player.injured || false,
            injuryStatus: player.player.injured ? "Injured" : null,
            form: this.calculateOverallRating(stats) || 5,
            totalPoints: 0,
            // Add statistics for batch sync
            statistics: {
              season: season,
              appearances: stats?.games?.appearences || 0,
              minutesPlayed: stats?.games?.minutes || 0,
              goals: stats?.goals?.total || 0,
              assists: stats?.goals?.assists || 0,
              shotsOnTarget: stats?.shots?.on || 0,
              keyPasses: stats?.passes?.key || 0,
              cleanSheets: stats?.goals?.conceded === 0 && stats?.games?.minutes >= 60 ? 1 : 0,
              tackles: stats?.tackles?.total || 0,
              blocks: stats?.tackles?.blocks || 0,
              interceptions: stats?.tackles?.interceptions || 0,
              clearances: stats?.tackles?.clearances || stats?.duels?.total || 0,
              saves: stats?.goals?.saves || 0,
              penaltySaves: stats?.penalty?.saved || 0,
              goalsAgainst: stats?.goals?.conceded || 0,
              yellowCards: stats?.cards?.yellow || 0,
              redCards: stats?.cards?.red || 0,
            },
          };
        });

        allPlayers = allPlayers.concat(players);

        totalPages = data.paging?.total || 1;

        // Crtical: Free plans are limited to page <= 3
        if (this.dailyLimit <= 100 && currentPage >= 3) {
          console.warn(`[API-FOOTBALL] Reached page limit (3) for Free plan. Stopping fetch for team ${teamId}.`);
          break;
        }

        currentPage++;

        if (currentPage <= totalPages) {
          console.log(`[API-FOOTBALL] Fetched page ${currentPage - 1}/${totalPages} for team ${teamId} (${allPlayers.length} players so far)`);
        } else {
          console.log(`[API-FOOTBALL] Finished fetching all ${allPlayers.length} players for team ${teamId}`);
        }
      } while (currentPage <= totalPages);

      return allPlayers;
    } catch (error) {
      console.error(`Error fetching players for team ${teamId}:`, error);
      throw error;
    }
  }

  /**
   * Get statistics/details for an individual player
   * @param {string|number} playerId API-Football player ID
   * @param {number} season Season year
   * @return {Promise<Object|null>} Player data or null
   */
  async getPlayerStatistics(playerId, season = this.currentSeason) {
    try {
      console.log(`[API-FOOTBALL] Fetching individual statistics for player ${playerId}, season ${season}...`);

      const data = await this.makeRequest("/players", {
        id: playerId,
        season: season,
      });

      if (!data || !data.response || data.response.length === 0) {
        console.warn(`[WARNING] No statistics found for player ${playerId} in season ${season}`);
        return null;
      }

      const playerInfo = data.response[0].player;

      // Find Premier League statistics specifically (League ID 39)
      // If not found, fall back to the first available statistics entry
      let stats = data.response[0].statistics.find((s) => s.league && s.league.id === this.leagueId);
      if (!stats && data.response[0].statistics.length > 0) {
        console.log(`[API-FOOTBALL] PL stats not found for player ${playerId}, falling back to ${data.response[0].statistics[0]?.league?.name || "first available"}`);
        stats = data.response[0].statistics[0];
      }

      if (!stats) {
        console.warn(`[WARNING] No statistics entries found for player ${playerId}`);
        return null;
      }

      return {
        id: playerInfo.id,
        name: playerInfo.name,
        teamId: stats?.team?.id,
        teamName: stats?.team?.name,
        teamShortName: stats?.team?.code || "TBD",
        position: this.mapPosition(stats?.games?.position),
        age: playerInfo.age,
        nationality: playerInfo.nationality,
        overallRating: this.calculateOverallRating(stats),
        marketValue: this.estimateMarketValue(stats),
        photoUrl: playerInfo.photo,
        imageUrl: playerInfo.photo,
        pointsColor: "#008000",
        points: 0,
        appearances: stats?.games?.appearences || 0,
        minutesPlayed: stats?.games?.minutes || 0,
        goals: stats?.goals?.total || 0,
        assists: stats?.goals?.assists || 0,
        shotsOnTarget: stats?.shots?.on || 0,
        keyPasses: stats?.passes?.key || 0,
        cleanSheets: stats?.goals?.conceded === 0 ? 1 : 0, // Simplified clean sheet check
        tackles: stats?.tackles?.total || 0,
        blocks: stats?.tackles?.blocks || 0,
        interceptions: stats?.tackles?.interceptions || 0,
        clearances: stats?.duels?.total || 0, // Using total duels as a very loose proxy for clearances if not found
        saves: stats?.penalty?.saved || 0, // Using penalty saves as a proxy for saves if not found
        penaltySaves: stats?.penalty?.saved || 0,
        goalsAgainst: stats?.goals?.conceded || 0,
        yellowCards: stats?.cards?.yellow || 0,
        redCards: stats?.cards?.red || 0,
        isInjured: playerInfo.injured || false,
        injuryStatus: playerInfo.injured ? "Injured" : null,
      };
    } catch (error) {
      console.error(`Error fetching individual statistics for player ${playerId}:`, error);
      return null;
    }
  }

  /**
   * Get player statistics for a specific fixture
   * Returns stats for all players involved in the match
   */
  async getFixturePlayerStatistics(fixtureId) {
    try {
      console.log(`[API-FOOTBALL] Fetching player statistics for fixture ${fixtureId}...`);

      const data = await this.makeRequest("/fixtures/players", {
        fixture: fixtureId,
      });

      if (!data || !data.response) {
        return [];
      }

      return this._processRawPlayerStats(data.response, fixtureId);
    } catch (error) {
      console.error(`[ERROR] API-Football: Error fetching fixture player statistics for ${fixtureId}:`, error.message);
      throw error;
    }
  }

  /**
   * Internal helper to process raw player statistics from API-Football
   * @private
   */
  _processRawPlayerStats(response, fixtureId) {
    if (!Array.isArray(response)) return [];

    const allPlayerStats = [];

    response.forEach((teamData) => {
      const teamId = teamData.team.id;
      const teamName = teamData.team.name;

      teamData.players.forEach((playerData) => {
        const player = playerData.player;
        const stats = playerData.statistics[0]; // Take first statistics object

        if (!stats) return;

        allPlayerStats.push({
          playerId: player.id,
          name: player.name,
          teamId: teamId,
          teamName: teamName,
          matchId: fixtureId,
          minutes: stats.games.minutes || 0,
          goals: stats.goals.total || 0,
          assists: stats.goals.assists || 0,
          shotsOnTarget: stats.shots.on || 0,
          keyPasses: stats.passes.key || 0,
          cleanSheet: stats.goals.conceded === 0 && stats.games.minutes >= 60, // Basic clean sheet logic
          tackles: stats.tackles.total || 0,
          blocks: stats.tackles.blocks || 0,
          interceptions: stats.tackles.interceptions || 0,
          clearances: stats.tackles.clearances || 0,
          saves: stats.goals.saves || 0,
          penaltySaves: stats.penalty.saved || 0,
          goalsAgainst: stats.goals.conceded || 0,
          yellowCards: stats.cards.yellow || 0,
          redCards: stats.cards.red || 0,
          ownGoals: stats.goals.owngoals || 0,
          penaltyMissed: stats.penalty.missed || 0,
          rating: stats.games.rating || "0.0",
        });
      });
    });

    console.log(`[PROCESS-STATS] Processed ${allPlayerStats.length} player stats for fixture ${fixtureId}`);
    return allPlayerStats;
  }

  /**
   * Get specific fixture details by ID
   */
  async getFixtureDetails(fixtureId) {
    try {
      const data = await this.makeRequest("/fixtures", {
        id: fixtureId,
      });

      if (!data || !data.response || data.response.length === 0) {
        return null;
      }

      const fixtureData = data.response[0];
      const dateValue = fixtureData.fixture.date || "";
      const gameweekValue = this.extractGameweek(fixtureData.league.round);

      // Extract statistics and players if present in the unified response
      const matchStats = fixtureData.statistics ? this._processRawTeamStats(fixtureData.statistics) : null;
      const playerStats = fixtureData.players ? this._processRawPlayerStats(fixtureData.players, fixtureId) : null;

      return {
        id: fixtureData.fixture.id,
        homeTeamId: fixtureData.teams.home.id,
        awayTeamId: fixtureData.teams.away.id,
        homeTeamName: fixtureData.teams.home.name,
        awayTeamName: fixtureData.teams.away.name,
        homeTeamScore: fixtureData.goals.home,
        awayTeamScore: fixtureData.goals.away,
        date: dateValue,
        kickoff: dateValue,
        status: fixtureData.fixture.status, // Object containing .short, .long, .elapsed
        venue: fixtureData.fixture.venue?.name || "",
        referee: fixtureData.fixture.referee || "",
        gameweek: gameweekValue,
        week: gameweekValue,
        season: fixtureData.league.season || null,
        leagueId: fixtureData.league.id || this.leagueId,
        // High-efficiency fields
        matchStats: matchStats,
        playerStats: playerStats,
      };
    } catch (error) {
      console.error(`[ERROR] API-Football: Error fetching fixture details for ${fixtureId}:`, error.message);
      throw error;
    }
  }

  /**
   * Get match statistics (Corners, Shots, etc.)
   * @param {number} fixtureId
   */
  async getFixtureStatistics(fixtureId) {
    try {
      const data = await this.makeRequest("/fixtures/statistics", {
        fixture: fixtureId,
      });

      if (!data || !data.response || data.response.length === 0) {
        return { homeCorners: 0, awayCorners: 0, totalCorners: 0 };
      }

      return this._processRawTeamStats(data.response);
    } catch (error) {
      console.error(`[ERROR] API-Football: Error fetching statistics for ${fixtureId}:`, error.message);
      return { homeCorners: 0, awayCorners: 0, totalCorners: 0 };
    }
  }

  /**
   * Internal helper to process raw team statistics from API-Football
   * @private
   */
  _processRawTeamStats(statistics) {
    if (!Array.isArray(statistics) || statistics.length === 0) {
      return { homeCorners: 0, awayCorners: 0, totalCorners: 0 };
    }

    // API-Football returns stats per team
    // statistics[0] is home, statistics[1] is away
    const homeStats = statistics[0]?.statistics || [];
    const awayStats = statistics[1]?.statistics || [];

    const homeCornersStat = homeStats.find((s) => s.type === "Corner Kicks");
    const awayCornersStat = awayStats.find((s) => s.type === "Corner Kicks");

    const homeCorners = homeCornersStat ? (homeCornersStat.value || 0) : 0;
    const awayCorners = awayCornersStat ? (awayCornersStat.value || 0) : 0;

    return {
      homeCorners,
      awayCorners,
      totalCorners: homeCorners + awayCorners,
    };
  }

  /**
   * Get Premier League standings
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getPremierLeagueStandings(season = this.currentSeason) {
    try {
      // Ensure season is an integer (e.g., "2024/25" -> 2024)
      if (typeof season === "string" && season.includes("/")) {
        season = parseInt(season.split("/")[0]);
      }

      // makeRequest() handles caching automatically
      const data = await this.makeRequest("/standings", {
        league: this.leagueId, // Configured League ID
        season: season,
      });

      // Log the actual response structure for debugging
      console.log("[DEBUG] API-Football Standings Response Structure:", {
        hasData: !!data,
        hasResponse: !!(data && data.response),
        responseLength: data?.response?.length || 0,
        responseType: Array.isArray(data?.response) ? "array" : typeof data?.response,
      });

      // Validate response structure
      if (!data || !data.response) {
        console.warn("[WARNING] API-Football: No response data for standings. Season 2024 may not have data available.");
        console.log("[DEBUG] Full response:", JSON.stringify(data, null, 2));
        return []; // Return empty array instead of throwing error
      }

      if (!Array.isArray(data.response) || data.response.length === 0) {
        console.warn("[WARNING] API-Football: Empty response array for standings. Season 2024 may not have data available.");
        return []; // Return empty array instead of throwing error
      }

      const responseItem = data.response[0];

      // Check if responseItem has league property
      if (!responseItem) {
        console.warn("[WARNING] API-Football: Response item is null or undefined");
        return [];
      }

      // The standings endpoint returns: response[0].league.standings[0]
      // But check if league exists first
      if (!responseItem.league) {
        console.warn("[WARNING] API-Football: No league data in response. Response structure may be different.");
        console.log("[DEBUG] Response item keys:", Object.keys(responseItem));
        console.log("[DEBUG] Response item:", JSON.stringify(responseItem, null, 2));
        return []; // Return empty array - season may not have data yet
      }

      if (!responseItem.league.standings || !Array.isArray(responseItem.league.standings) || responseItem.league.standings.length === 0) {
        console.warn("[WARNING] API-Football: No standings array in league data. Season may not have started.");
        return []; // Return empty array - season may not have data yet
      }

      const standings = responseItem.league.standings[0];
      if (!standings || !Array.isArray(standings)) {
        console.warn("[WARNING] API-Football: Standings is not an array");
        return [];
      }

      if (standings.length === 0) {
        console.warn("[WARNING] API-Football: Standings array is empty");
        // Note: makeRequest() already cached the response (even if empty)
        return [];
      }

      const standingsData = standings.map((team) => ({
        teamId: team.team.id,
        teamName: team.team.name, // Add team name for Flutter compatibility
        teamShortName: team.team.code || team.team.name.substring(0, 3).toUpperCase(), // Add short name
        teamLogoUrl: team.team.logo || "", // Add logo URL
        position: team.rank,
        points: team.points,
        gamesPlayed: team.all.played,
        played: team.all.played, // Flutter compatibility (alias)
        wins: team.all.win,
        win: team.all.win, // Flutter compatibility (alias)
        draws: team.all.draw,
        draw: team.all.draw, // Flutter compatibility (alias)
        losses: team.all.lose,
        lose: team.all.lose, // Flutter compatibility (alias)
        goalsFor: team.all.goals.for,
        goalsAgainst: team.all.goals.against,
        goalDifference: team.goalsDiff,
        // Flutter compatibility fields (will be calculated/updated)
        previousPosition: team.rank, // Will be updated on next sync
        form: team.form || "", // API-Football provides form string (e.g., "WWDLW")
        gameweek: 0, // Will be calculated from fixtures
        positionChanged: false, // Will be calculated on sync
        pointsChanged: false, // Will be calculated on sync
        goalsChanged: false, // Will be calculated on sync
      }));

      // Note: makeRequest() already saved raw data to cache
      // We return processed standings here
      return standingsData;
    } catch (error) {
      console.error("[ERROR] API-Football: Error fetching Premier League standings:", error.message);
      // Return empty array instead of throwing - allows sync to continue
      console.warn("[WARNING] Returning empty standings array due to error");
      return [];
    }
  }

  /**
   * Get Premier League fixtures
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getPremierLeagueFixtures(season = this.currentSeason) {
    try {
      // Ensure season is an integer (e.g., "2024/25" -> 2024)
      if (typeof season === "string" && season.includes("/")) {
        season = parseInt(season.split("/")[0]);
      }

      // makeRequest() handles caching automatically
      const data = await this.makeRequest("/fixtures", {
        league: this.leagueId, // Configured League ID
        season: season,
      });

      const fixtures = data.response.map((fixture) => {
        const dateValue = fixture.fixture.date || "";
        const gameweekValue = this.extractGameweek(fixture.league.round);

        return {
          id: fixture.fixture.id,
          homeTeamId: fixture.teams.home.id,
          awayTeamId: fixture.teams.away.id,
          homeTeamName: fixture.teams.home.name,
          awayTeamName: fixture.teams.away.name,
          homeTeamScore: fixture.goals.home,
          awayTeamScore: fixture.goals.away,
          date: dateValue, // Keep 'date' for backward compatibility
          kickoff: dateValue, // Flutter expects 'kickoff' field
          status: fixture.fixture.status.short,
          venue: fixture.fixture.venue?.name || "",
          referee: fixture.fixture.referee || "",
          // Additional fields from API-Football
          round: fixture.league.round || "", // Gameweek/round info (e.g., "Regular Season - 1")
          gameweek: gameweekValue, // Extract gameweek number
          week: gameweekValue, // Flutter compatibility: also store as 'week'
          season: fixture.league.season || null,
          leagueId: fixture.league.id || this.leagueId,
          leagueLogo: fixture.league.logo || null,
          // Use normalization to ensure 100% accuracy for the Flutter app
          status: this._normalizeStatus(fixture.fixture.status.short),
          rawStatus: fixture.fixture.status.short, // Keep raw status for debugging
        };
      });

      // Note: makeRequest() already saved raw data to cache
      // We return processed fixtures here
      return fixtures;
    } catch (error) {
      console.error("Error fetching Premier League fixtures:", error);
      throw error;
    }
  }

  /**
   * Get currently live Premier League fixtures
   * This is a direct call for real-time updates
   */
  async getLiveFixtures() {
    try {
      console.log(`[API-FOOTBALL] Fetching live fixtures for league ${this.leagueId}...`);

      // Using live=all filtered by leagueId is the most efficient way to get live scores
      const data = await this.makeRequest("/fixtures", {
        live: "all",
        league: this.leagueId,
      });

      if (!data || !data.response) {
        return [];
      }

      return this.extractLiveFixtures(data.response);
    } catch (error) {
      console.error("[ERROR] API-Football: Error fetching live fixtures:", error.message);
      return [];
    }
  }

  /**
   * Extract and process live fixture data from API response
   */
  extractLiveFixtures(response) {
    if (!Array.isArray(response)) return [];

    return response.map((fixture) => {
      const dateValue = fixture.fixture.date || "";
      const gameweekValue = this.extractGameweek(fixture.league.round);

      // Extract corner statistics if available in the response
      let matchStats = null;
      if (fixture.statistics && Array.isArray(fixture.statistics) && fixture.statistics.length >= 2) {
        const homeStats = fixture.statistics[0]?.statistics || [];
        const awayStats = fixture.statistics[1]?.statistics || [];

        const hCorners = homeStats.find((s) => s.type === "Corner Kicks")?.value || 0;
        const aCorners = awayStats.find((s) => s.type === "Corner Kicks")?.value || 0;

        matchStats = {
          homeCorners: hCorners,
          awayCorners: aCorners,
          totalCorners: hCorners + aCorners,
        };
      }

      return {
        id: fixture.fixture.id,
        homeTeamId: fixture.teams.home.id,
        awayTeamId: fixture.teams.away.id,
        homeTeamName: fixture.teams.home.name,
        awayTeamName: fixture.teams.away.name,
        homeTeamScore: fixture.goals.home,
        awayTeamScore: fixture.goals.away,
        status: this._normalizeStatus(fixture.fixture.status.short), // Normalized: NS, LIVE, FT, CANCELLED
        rawStatus: fixture.fixture.status.short,
        elapsed: fixture.fixture.status.elapsed,
        kickoff: dateValue,
        gameweek: gameweekValue,
        season: fixture.league.season,
        leagueLogo: fixture.league.logo || null,
        matchStats: matchStats, // Include corner stats if present
        updatedAt: new Date().toISOString(),
      };
    });
  }

  /**
   * Robust Status Normalization Engine
   * Maps 15+ API-Football codes to a canonical set: NS, LIVE, FT, CANCELLED, SUSP
   */
  _normalizeStatus(apiStatus) {
    if (!apiStatus) return "NS";
    const status = apiStatus.toUpperCase();

    // 1. Live / In-Progress
    const liveStatuses = ["1H", "HT", "2H", "ET", "P", "BT", "LIVE"];
    if (liveStatuses.includes(status)) return "LIVE";

    // 2. Finished
    const finishedStatuses = ["FT", "AET", "PEN"];
    if (finishedStatuses.includes(status)) return "FT";

    // 3. Not Started
    const notStartedStatuses = ["TBD", "NS"];
    if (notStartedStatuses.includes(status)) return "NS";

    // 4. Cancelled / Postponed / Abandoned
    const cancelledStatuses = ["PST", "CANC", "ABD"];
    if (cancelledStatuses.includes(status)) return "CANCELLED";

    // 5. Suspended / Interrupted
    const suspendedStatuses = ["SUSP", "INT"];
    if (suspendedStatuses.includes(status)) return "SUSP";

    // 6. Technical / Awarded (Treat as Finished)
    const technicalStatuses = ["AWD", "WO"];
    if (technicalStatuses.includes(status)) return "FT";

    // Default Fallback
    return status;
  }

  /**
   * Map API position to our position format
   */
  mapPosition(apiPosition) {
    const positionMap = {
      "Goalkeeper": "GK",
      "Defender": "DEF",
      "Midfielder": "MID",
      "Attacker": "FWD",
      "Forward": "FWD",
    };
    return positionMap[apiPosition] || "MID";
  }

  /**
   * Calculate overall rating based on statistics
   */
  calculateOverallRating(stats) {
    if (!stats) return 70;

    let rating = 70; // Base rating

    // Add points based on performance
    if (stats.goals.total > 0) rating += Math.min(stats.goals.total * 2, 10);
    if (stats.goals.assists > 0) rating += Math.min(stats.goals.assists * 1.5, 8);
    if (stats.games.appearences > 10) rating += 5;

    return Math.min(Math.max(rating, 50), 99);
  }

  /**
   * Estimate market value based on performance
   */
  estimateMarketValue(stats) {
    if (!stats) return 1000000;

    let value = 1000000; // Base value

    // Add value based on performance
    if (stats.goals.total > 0) value += stats.goals.total * 5001000;
    if (stats.goals.assists > 0) value += stats.goals.assists * 3000000;
    if (stats.games.appearences > 10) value += 2000000;

    return Math.min(value, 200000000); // Cap at 200M
  }

  /**
   * Extract gameweek number from round string
   * Examples: "Regular Season - 1" -> 1, "Regular Season - 15" -> 15
   */
  extractGameweek(round) {
    if (!round) return 0;
    const match = round.match(/(\d+)/);
    return match ? parseInt(match[1]) : 0;
  }

  /**
   * Get coach/manager for a specific team
   * @param {string|number} teamId API-Football team ID
   * @return {Promise<Object|null>} Coach data or null
   */
  async getCoachByTeamId(teamId) {
    try {
      console.log(`[API-FOOTBALL] Fetching coach for team ${teamId}...`);

      const data = await this.makeRequest("/coachs", {
        team: teamId,
      });

      if (!data || !data.response || data.response.length === 0) {
        console.warn(`[WARNING] No coach found for team ${teamId}`);
        return null;
      }

      // Return the current coach (usually the first in the array from API-Football)
      const coach = data.response[0];
      return {
        id: coach.id,
        name: coach.name,
        firstname: coach.firstname,
        lastname: coach.lastname,
        age: coach.age,
        nationality: coach.nationality,
        photo: coach.photo,
        teamId: teamId,
      };
    } catch (error) {
      console.error(`Error fetching coach for team ${teamId}:`, error);
      return null;
    }
  }

  /**
   * Get remaining requests for today
   */
  getRemainingRequests() {
    const today = new Date().toDateString();
    if (today !== this.lastResetDate) {
      this.requestCount = 0;
      this.lastResetDate = today;
    }
    return this.dailyLimit - this.requestCount;
  }

  /**
   * Get real-time API account status directly from API-Football
   * This replaces local counting which can be inaccurate across restarts/instances
   */
  async getAccountStatus() {
    try {
      const now = Date.now();
      // Cache the status for 5 minutes (300,000 ms) to avoid rate limits
      if (this._cachedStatus && (now - this._cachedStatusTime < 300000)) {
        console.log("[API-FOOTBALL] Returning cached account status.");
        return this._cachedStatus;
      }

      console.log("[API-FOOTBALL] Fetching account status and usage...");
      // Status endpoint usually doesn't count towards quota, but we should be careful to not spam it
      const response = await this.apiClient.get("/status");

      if (response.data && response.data.response) {
        this._cachedStatus = response.data.response;
        this._cachedStatusTime = now;
        return response.data.response;
      }
      return null;
    } catch (error) {
      console.error("[ERROR] Error fetching API status:", error.message);
      return null;
    }
  }

  /**
   * Get API usage statistics (Hybrid: Prefer remote, fallback to local)
   */
  async getApiUsageStats() {
    // Try to get real data from API first
    const remoteStatus = await this.getAccountStatus();

    if (remoteStatus && remoteStatus.requests) {
      const current = remoteStatus.requests.current || 0;
      const limit = remoteStatus.requests.limit_day || this.dailyLimit;

      // Update local config to match reality
      this.dailyLimit = limit;
      // We don't update this.requestCount to avoid double counting if mixed,
      // but we return the authoritative numbers.

      return {
        requestsUsed: current,
        requestsRemaining: limit - current,
        dailyLimit: limit,
        lastResetDate: new Date().toDateString(), // Remote is always "today"
        canMakeRequest: current < limit,
        plan: remoteStatus.subscription?.plan || "Unknown",
        isRealData: true,
      };
    }

    // Fallback to local counters if API fails
    console.warn("[WARNING] Could not fetch remote API status, utilizing local/global counters");
    const globalCount = await this._getGlobalRequestCount();
    return {
      requestsUsed: Math.max(this.requestCount, globalCount),
      requestsRemaining: Math.max(0, this.dailyLimit - Math.max(this.requestCount, globalCount)),
      dailyLimit: this.dailyLimit,
      lastResetDate: this.lastResetDate,
      canMakeRequest: Math.max(this.requestCount, globalCount) < this.dailyLimit,
      plan: "Global-Fallback",
      isRealData: false,
    };
  }

  /**
   * Helper method to get authentic team colors based on team name
   */
  _getTeamColors(teamName) {
    if (!teamName) return { primary: "#1e40af", secondary: "#ffffff" };
    const name = teamName.toLowerCase();

    if (name.includes("arsenal")) return { primary: "#EF0107", secondary: "#063672" };
    if (name.includes("aston villa")) return { primary: "#95BFE5", secondary: "#670E36" };
    if (name.includes("bournemouth")) return { primary: "#DA291C", secondary: "#000000" };
    if (name.includes("brentford")) return { primary: "#E30613", secondary: "#ffffff" };
    if (name.includes("brighton")) return { primary: "#0057B8", secondary: "#FFD700" };
    if (name.includes("chelsea")) return { primary: "#034694", secondary: "#EE242C" };
    if (name.includes("crystal palace")) return { primary: "#1B458F", secondary: "#A7A5A6" };
    if (name.includes("everton")) return { primary: "#003399", secondary: "#ffffff" };
    if (name.includes("fulham")) return { primary: "#ffffff", secondary: "#000000" };
    if (name.includes("ipswich")) return { primary: "#001A9E", secondary: "#FFFFFF" };
    if (name.includes("leicester")) return { primary: "#003090", secondary: "#FDBA11" };
    if (name.includes("liverpool")) return { primary: "#C8102E", secondary: "#00B2A9" };
    if (name.includes("manchester city")) return { primary: "#6CABDD", secondary: "#1C2C5B" };
    if (name.includes("manchester united")) return { primary: "#DA291C", secondary: "#000000" };
    if (name.includes("newcastle")) return { primary: "#000000", secondary: "#ffffff" };
    if (name.includes("nottingham forest")) return { primary: "#DD0000", secondary: "#e5e7eb" };
    if (name.includes("southampton")) return { primary: "#D71920", secondary: "#130C0E" };
    if (name.includes("tottenham")) return { primary: "#ffffff", secondary: "#132257" };
    if (name.includes("west ham")) return { primary: "#7A263A", secondary: "#1BB1E7" };
    if (name.includes("wolves") || name.includes("wolverhampton")) return { primary: "#FDB913", secondary: "#231F20" };

    // Default fallback
    return { primary: "#1e40af", secondary: "#ffffff" };
  }
}

module.exports = ApiFootballService;
