const axios = require('axios');
const admin = require('firebase-admin');

class ApiFootballService {
  constructor() {
    this.apiKey = process.env.API_FOOTBALL_KEY || 'your-api-key-here';
    this.baseUrl = 'https://v3.football.api-sports.io';
    this.db = admin.firestore();
    this.requestCount = 0;
    this.dailyLimit = 100; // Free plan limit
    this.lastResetDate = new Date().toDateString();

    // Cache TTL configuration (in milliseconds)
    // Different data types have different freshness requirements
    this.cacheTTL = {
      teams: 24 * 60 * 60 * 1000,        // 24 hours - teams don't change often
      players: 12 * 60 * 60 * 1000,     // 12 hours - player rosters change occasionally
      standings: 1 * 60 * 60 * 1000,     // 1 hour - standings update after matches
      fixtures: 30 * 60 * 1000,          // 30 minutes - fixtures can change (postponements, etc.)
      playerStats: 6 * 60 * 60 * 1000    // 6 hours - player stats update after matches
    };

    // Initialize axios instance with default headers
    this.apiClient = axios.create({
      baseURL: this.baseUrl,
      headers: {
        'X-RapidAPI-Key': this.apiKey,
        'X-RapidAPI-Host': 'v3.football.api-sports.io'
      },
      timeout: 60000 // Increased to 60 seconds for large data requests
    });
  }

  /**
   * Check if we can make API requests today
   */
  canMakeRequest() {
    const today = new Date().toDateString();

    // Reset counter if it's a new day
    if (today !== this.lastResetDate) {
      this.requestCount = 0;
      this.lastResetDate = today;
    }

    return this.requestCount < this.dailyLimit;
  }

  /**
   * Generate cache key from endpoint and params
   * @param {string} endpoint - API endpoint
   * @param {Object} params - Request parameters
   * @returns {string} Cache key
   */
  _generateCacheKey(endpoint, params) {
    const paramStr = Object.keys(params)
      .sort()
      .map(key => `${key}_${params[key]}`)
      .join('_');
    return `${endpoint.replace(/\//g, '_')}_${paramStr || 'default'}`;
  }

  /**
   * Get TTL for endpoint based on data type
   * @param {string} endpoint - API endpoint
   * @returns {number} TTL in milliseconds
   */
  _getTTLForEndpoint(endpoint) {
    if (endpoint.includes('/teams')) return this.cacheTTL.teams;
    if (endpoint.includes('/players')) return this.cacheTTL.players;
    if (endpoint.includes('/standings')) return this.cacheTTL.standings;
    if (endpoint.includes('/fixtures')) return this.cacheTTL.fixtures;
    // Default TTL for unknown endpoints
    return 1 * 60 * 60 * 1000; // 1 hour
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
    if (cachedData) {
      console.log(`[CACHE] Returning cached data for ${endpoint} (key: ${cacheKey})`);
      return cachedData;
    }

    // Cache miss or expired - proceed with API call
    if (!this.canMakeRequest()) {
      throw new Error(`Daily API limit reached (${this.dailyLimit} requests)`);
    }

    const startTime = Date.now();
    let responseTime = 0;
    let statusCode = 200;
    let method = 'GET';

    for (let attempt = 1; attempt <= retries; attempt++) {
      try {
        console.log(`[API-FOOTBALL] Making request to ${endpoint} (attempt ${attempt}/${retries}) (${this.requestCount + 1}/${this.dailyLimit} today)`);
        const response = await this.apiClient.get(endpoint, { params });
        this.requestCount++;
        responseTime = Date.now() - startTime;
        statusCode = response.status || 200;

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
        const isNetworkError = error.code === 'ECONNRESET' || error.code === 'ETIMEDOUT' || error.message.includes('timeout');

        if (isNetworkError && !isLastAttempt) {
          const delay = attempt * 2000; // Exponential backoff: 2s, 4s, 6s
          console.warn(`[WARNING] API-Football: Network error (attempt ${attempt}/${retries}), retrying in ${delay}ms...`);
          await new Promise(resolve => setTimeout(resolve, delay));
          continue;
        }

        // Log failed request
        responseTime = Date.now() - startTime;
        statusCode = error.response?.status || 500;
        const cost = this._calculateCost();
        await this.logApiUsage(endpoint, params, method, responseTime, statusCode, false, error.message, cost);
        console.error(`[ERROR] API-Football: Request failed:`, error.message);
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
        logId: this.db.collection('apiUsage').doc().id,
        endpoint,
        method,
        requestTime: admin.firestore.FieldValue.serverTimestamp(),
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

      await this.db.collection('apiUsage').add(usageData);
    } catch (error) {
      console.error('Error logging API usage:', error);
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
      canMakeRequest: this.canMakeRequest()
    };
  }

  /**
   * Check if cached data exists and is still fresh
   * @param {string} cacheKey - Unique cache key (e.g., 'teams_39_2023')
   * @param {number} ttl - Time-to-live in milliseconds
   * @returns {Promise<Object|null>} Cached data if fresh, null otherwise
   */
  async getCachedData(cacheKey, ttl) {
    try {
      const cacheDoc = await this.db.collection('apiFootballCache').doc(cacheKey).get();

      if (!cacheDoc.exists) {
        return null;
      }

      const cacheData = cacheDoc.data();
      const cachedAt = cacheData.cachedAt?.toDate?.() || new Date(cacheData.cachedAt);
      const now = new Date();
      const age = now - cachedAt;

      if (age > ttl) {
        // Cache expired
        console.log(`[CACHE] Cache expired for ${cacheKey} (age: ${Math.round(age / 1000 / 60)} minutes, TTL: ${Math.round(ttl / 1000 / 60)} minutes)`);
        return null;
      }

      // Cache is fresh
      console.log(`[CACHE] Using cached data for ${cacheKey} (age: ${Math.round(age / 1000 / 60)} minutes)`);
      return cacheData.data;
    } catch (error) {
      console.error(`[CACHE ERROR] Error checking cache for ${cacheKey}:`, error.message);
      return null; // On error, return null to fetch from API
    }
  }

  /**
   * Save data to Firestore cache
   * @param {string} cacheKey - Unique cache key
   * @param {any} data - Data to cache
   * @returns {Promise<void>}
   */
  async saveToCache(cacheKey, data) {
    try {
      await this.db.collection('apiFootballCache').doc(cacheKey).set({
        data: data,
        cachedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      }, { merge: true });
      console.log(`[CACHE] Saved data to cache: ${cacheKey}`);
    } catch (error) {
      console.error(`[CACHE ERROR] Error saving cache for ${cacheKey}:`, error.message);
      // Don't throw - caching failure shouldn't break the request
    }
  }

  /**
   * Get Premier League teams
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getPremierLeagueTeams(season = 2023) {
    try {
      // makeRequest() handles caching automatically
      const data = await this.makeRequest('/teams', {
        league: 39, // Premier League ID
        season: season
      });

      const teams = data.response.map(team => ({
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
        primaryColor: '#1e40af', // Default blue
        secondaryColor: '#ffffff', // Default white
        leaguePosition: 0, // Will be updated from standings
        points: 0,
        gamesPlayed: 0,
        wins: 0,
        draws: 0,
        losses: 0,
        goalsFor: 0,
        goalsAgainst: 0,
        goalDifference: 0,
        manager: 'Unknown', // Not available in teams endpoint
        website: team.team.website || ''
      }));

      // Note: makeRequest() already saved raw data to cache
      // We return processed teams here
      return teams;
    } catch (error) {
      console.error('Error fetching Premier League teams:', error);
      throw error;
    }
  }

  /**
   * Get players from a specific team
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getTeamPlayers(teamId, season = 2023) {
    try {
      // makeRequest() handles caching automatically
      const data = await this.makeRequest('/players', {
        team: teamId,
        season: season
      });

      const players = data.response.map(player => {
        const stats = player.statistics[0];
        return {
          id: player.player.id,
          name: player.player.name,
          teamId: teamId,
          teamShortName: 'TBD', // Will be updated from team data
          position: this.mapPosition(stats?.games.position),
          age: player.player.age,
          nationality: player.player.nationality,
          overallRating: this.calculateOverallRating(stats),
          marketValue: this.estimateMarketValue(stats),
          photoUrl: player.player.photo,
          imageUrl: player.player.photo,
          pointsColor: '#008000',
          teamName: 'TBD', // Will be updated from team data
          points: 0,
          // Flutter compatibility fields
          isInjured: player.player.injured || false,
          injuryStatus: player.player.injured ? 'Injured' : null,
          form: this.calculateOverallRating(stats) || 5, // Use overall rating as form
          totalPoints: 0 // Will be calculated from fantasy points
        };
      });

      // Note: makeRequest() already saved raw data to cache
      // We return processed players here
      return players;
    } catch (error) {
      console.error(`Error fetching players for team ${teamId}:`, error);
      throw error;
    }
  }

  /**
   * Get player statistics for a specific player
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getPlayerStatistics(playerId, season = 2023) {
    try {
      // makeRequest() handles caching automatically
      const data = await this.makeRequest('/players', {
        id: playerId,
        season: season
      });

      if (data.response.length === 0) {
        return null;
      }

      const player = data.response[0];
      const stats = player.statistics[0];

      const playerStats = {
        season: `${season}/${season + 1}`,
        appearances: stats.games.appearences || 0,
        goals: stats.goals.total || 0,
        assists: stats.goals.assists || 0,
        shotsOnTarget: stats.shots.on || 0,
        keyPasses: stats.passes.key || 0,
        cleanSheets: stats.goals.conceded === 0 ? 1 : 0,
        tackles: stats.tackles.total || 0,
        blocks: stats.tackles.blocks || 0,
        interceptions: stats.tackles.interceptions || 0,
        clearances: stats.tackles.clearances || 0,
        saves: stats.goals.saves || 0,
        penaltySaves: stats.penalty.saved || 0,
        goalsAgainst: stats.goals.conceded || 0,
        yellowCards: stats.cards.yellow || 0,
        redCards: stats.cards.red || 0,
        minutesPlayed: stats.games.minutes || 0
      };

      // Note: makeRequest() already saved raw data to cache
      // We return processed player stats here
      return playerStats;
    } catch (error) {
      console.error(`Error fetching statistics for player ${playerId}:`, error);
      throw error;
    }
  }

  /**
   * Get Premier League standings
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getPremierLeagueStandings(season = 2023) {
    try {
      // makeRequest() handles caching automatically
      const data = await this.makeRequest('/standings', {
        league: 39, // Premier League ID
        season: season
      });

      // Log the actual response structure for debugging
      console.log('[DEBUG] API-Football Standings Response Structure:', {
        hasData: !!data,
        hasResponse: !!(data && data.response),
        responseLength: data?.response?.length || 0,
        responseType: Array.isArray(data?.response) ? 'array' : typeof data?.response
      });

      // Validate response structure
      if (!data || !data.response) {
        console.warn('[WARNING] API-Football: No response data for standings. Season 2023 may not have data available.');
        console.log('[DEBUG] Full response:', JSON.stringify(data, null, 2));
        return []; // Return empty array instead of throwing error
      }

      if (!Array.isArray(data.response) || data.response.length === 0) {
        console.warn('[WARNING] API-Football: Empty response array for standings. Season 2023 may not have data available.');
        return []; // Return empty array instead of throwing error
      }

      const responseItem = data.response[0];

      // Check if responseItem has league property
      if (!responseItem) {
        console.warn('[WARNING] API-Football: Response item is null or undefined');
        return [];
      }

      // The standings endpoint returns: response[0].league.standings[0]
      // But check if league exists first
      if (!responseItem.league) {
        console.warn('[WARNING] API-Football: No league data in response. Response structure may be different.');
        console.log('[DEBUG] Response item keys:', Object.keys(responseItem));
        console.log('[DEBUG] Response item:', JSON.stringify(responseItem, null, 2));
        return []; // Return empty array - season may not have data yet
      }

      if (!responseItem.league.standings || !Array.isArray(responseItem.league.standings) || responseItem.league.standings.length === 0) {
        console.warn('[WARNING] API-Football: No standings array in league data. Season may not have started.');
        return []; // Return empty array - season may not have data yet
      }

      const standings = responseItem.league.standings[0];
      if (!standings || !Array.isArray(standings)) {
        console.warn('[WARNING] API-Football: Standings is not an array');
        return [];
      }

      if (standings.length === 0) {
        console.warn('[WARNING] API-Football: Standings array is empty');
        // Note: makeRequest() already cached the response (even if empty)
        return [];
      }

      const standingsData = standings.map(team => ({
        teamId: team.team.id,
        teamName: team.team.name, // Add team name for Flutter compatibility
        teamShortName: team.team.code || team.team.name.substring(0, 3).toUpperCase(), // Add short name
        teamLogoUrl: team.team.logo || '', // Add logo URL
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
        form: team.form || '', // API-Football provides form string (e.g., "WWDLW")
        gameweek: 0, // Will be calculated from fixtures
        positionChanged: false, // Will be calculated on sync
        pointsChanged: false, // Will be calculated on sync
        goalsChanged: false // Will be calculated on sync
      }));

      // Note: makeRequest() already saved raw data to cache
      // We return processed standings here
      return standingsData;
    } catch (error) {
      console.error('[ERROR] API-Football: Error fetching Premier League standings:', error.message);
      // Return empty array instead of throwing - allows sync to continue
      console.warn('[WARNING] Returning empty standings array due to error');
      return [];
    }
  }

  /**
   * Get Premier League fixtures
   * Note: Caching is handled by makeRequest() - no need to check cache here
   */
  async getPremierLeagueFixtures(season = 2023) {
    try {
      // makeRequest() handles caching automatically
      const data = await this.makeRequest('/fixtures', {
        league: 39, // Premier League ID
        season: season
      });

      const fixtures = data.response.map(fixture => {
        const dateValue = fixture.fixture.date || '';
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
          venue: fixture.fixture.venue?.name || '',
          referee: fixture.fixture.referee || '',
          // Additional fields from API-Football
          round: fixture.league.round || '', // Gameweek/round info (e.g., "Regular Season - 1")
          gameweek: gameweekValue, // Extract gameweek number
          week: gameweekValue, // Flutter compatibility: also store as 'week'
          season: fixture.league.season || null,
          leagueId: fixture.league.id || 39
        };
      });

      // Note: makeRequest() already saved raw data to cache
      // We return processed fixtures here
      return fixtures;
    } catch (error) {
      console.error('Error fetching Premier League fixtures:', error);
      throw error;
    }
  }

  /**
   * Map API position to our position format
   */
  mapPosition(apiPosition) {
    const positionMap = {
      'Goalkeeper': 'GK',
      'Defender': 'DEF',
      'Midfielder': 'MID',
      'Attacker': 'FWD',
      'Forward': 'FWD'
    };
    return positionMap[apiPosition] || 'MID';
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
      console.log('[API-FOOTBALL] Fetching account status and usage...');
      // Status endpoint usually doesn't count towards quota, but we should be careful to not spam it
      const response = await this.apiClient.get('/status');

      if (response.data && response.data.response) {
        return response.data.response;
      }
      return null;
    } catch (error) {
      console.error('[ERROR] Error fetching API status:', error.message);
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
        plan: remoteStatus.subscription?.plan || 'Unknown',
        isRealData: true
      };
    }

    // Fallback to local counters if API fails
    console.warn('[WARNING] Could not fetch remote API status, utilizing local counters');
    return {
      requestsUsed: this.requestCount,
      requestsRemaining: this.getRemainingRequests(),
      dailyLimit: this.dailyLimit,
      lastResetDate: this.lastResetDate,
      canMakeRequest: this.canMakeRequest(),
      plan: 'Local-Fallback',
      isRealData: false
    };
  }
}

module.exports = ApiFootballService;
