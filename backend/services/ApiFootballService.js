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
    
    // Initialize axios instance with default headers
    this.apiClient = axios.create({
      baseURL: this.baseUrl,
      headers: {
        'X-RapidAPI-Key': this.apiKey,
        'X-RapidAPI-Host': 'v3.football.api-sports.io'
      },
      timeout: 10000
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
   * Make API request with rate limiting and usage tracking
   */
  async makeRequest(endpoint, params = {}) {
    if (!this.canMakeRequest()) {
      throw new Error(`Daily API limit reached (${this.dailyLimit} requests)`);
    }

    try {
      console.log(`[API-FOOTBALL] Making request to ${endpoint} (${this.requestCount + 1}/${this.dailyLimit} today)`);
      const response = await this.apiClient.get(endpoint, { params });
      this.requestCount++;
      
      // Log usage statistics
      await this.logApiUsage(endpoint, params, true);
      
      console.log(`[SUCCESS] API-Football: Request successful (${this.requestCount}/${this.dailyLimit} today)`);
      return response.data;
    } catch (error) {
      // Log failed request
      await this.logApiUsage(endpoint, params, false, error.message);
      console.error(`[ERROR] API-Football: Request failed:`, error.message);
      throw error;
    }
  }

  /**
   * Log API usage to Firestore for monitoring
   */
  async logApiUsage(endpoint, params, success, errorMessage = null) {
    try {
      const usageData = {
        endpoint,
        params: JSON.stringify(params),
        success,
        errorMessage,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        requestCount: this.requestCount,
        dailyLimit: this.dailyLimit,
        remainingRequests: this.dailyLimit - this.requestCount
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
   * Get Premier League teams
   */
  async getPremierLeagueTeams() {
    try {
      const data = await this.makeRequest('/teams', {
        league: 39, // Premier League ID
        season: 2023 // Free plan limited to 2023 data
      });

      return data.response.map(team => ({
        id: team.team.id,
        name: team.team.name,
        shortName: team.team.code || team.team.name.substring(0, 3).toUpperCase(),
        fullName: team.team.name,
        city: team.venue.city,
        stadium: team.venue.name,
        capacity: team.venue.capacity,
        founded: team.team.founded,
        logoUrl: team.team.logo,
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
    } catch (error) {
      console.error('Error fetching Premier League teams:', error);
      throw error;
    }
  }

  /**
   * Get players from a specific team
   */
  async getTeamPlayers(teamId, season = 2023) {
    try {
      const data = await this.makeRequest('/players', {
        team: teamId,
        season: season
      });

      return data.response.map(player => ({
        id: player.player.id,
        name: player.player.name,
        teamId: teamId,
        teamShortName: 'TBD', // Will be updated from team data
        position: this.mapPosition(player.statistics[0]?.games.position),
        age: player.player.age,
        nationality: player.player.nationality,
        overallRating: this.calculateOverallRating(player.statistics[0]),
        marketValue: this.estimateMarketValue(player.statistics[0]),
        photoUrl: player.player.photo,
        pointsColor: '#008000',
        teamName: 'TBD', // Will be updated from team data
        imageUrl: player.player.photo,
        points: 0
      }));
    } catch (error) {
      console.error(`Error fetching players for team ${teamId}:`, error);
      throw error;
    }
  }

  /**
   * Get player statistics for a specific player
   */
  async getPlayerStatistics(playerId, season = 2023) {
    try {
      const data = await this.makeRequest('/players', {
        id: playerId,
        season: season
      });

      if (data.response.length === 0) {
        return null;
      }

      const player = data.response[0];
      const stats = player.statistics[0];

      return {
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
    } catch (error) {
      console.error(`Error fetching statistics for player ${playerId}:`, error);
      throw error;
    }
  }

  /**
   * Get Premier League standings
   */
  async getPremierLeagueStandings(season = 2023) {
    try {
      const data = await this.makeRequest('/standings', {
        league: 39, // Premier League ID
        season: season
      });

      return data.response[0].league.standings[0].map(team => ({
        teamId: team.team.id,
        position: team.rank,
        points: team.points,
        gamesPlayed: team.all.played,
        wins: team.all.win,
        draws: team.all.draw,
        losses: team.all.lose,
        goalsFor: team.all.goals.for,
        goalsAgainst: team.all.goals.against,
        goalDifference: team.goalsDiff
      }));
    } catch (error) {
      console.error('Error fetching Premier League standings:', error);
      throw error;
    }
  }

  /**
   * Get Premier League fixtures
   */
  async getPremierLeagueFixtures(season = 2023) {
    try {
      const data = await this.makeRequest('/fixtures', {
        league: 39, // Premier League ID
        season: season
      });

      return data.response.map(fixture => ({
        id: fixture.fixture.id,
        homeTeamId: fixture.teams.home.id,
        awayTeamId: fixture.teams.away.id,
        homeTeamName: fixture.teams.home.name,
        awayTeamName: fixture.teams.away.name,
        homeTeamScore: fixture.goals.home,
        awayTeamScore: fixture.goals.away,
        date: fixture.fixture.date,
        status: fixture.fixture.status.short,
        venue: fixture.fixture.venue.name,
        referee: fixture.fixture.referee
      }));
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
    if (stats.goals.total > 0) value += stats.goals.total * 5000000;
    if (stats.goals.assists > 0) value += stats.goals.assists * 3000000;
    if (stats.games.appearences > 10) value += 2000000;
    
    return Math.min(value, 200000000); // Cap at 200M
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
   * Get API usage statistics
   */
  getApiUsageStats() {
    return {
      requestsUsed: this.requestCount,
      requestsRemaining: this.getRemainingRequests(),
      dailyLimit: this.dailyLimit,
      lastResetDate: this.lastResetDate,
      canMakeRequest: this.canMakeRequest()
    };
  }
}

module.exports = ApiFootballService;
