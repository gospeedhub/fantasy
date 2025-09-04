const fs = require('fs').promises;
const path = require('path');

class MockDataService {
  constructor() {
    this.dataPath = path.join(__dirname, '../../epl_mock_api/data');
    this.imagesPath = path.join(__dirname, '../../epl_mock_api/images');
    this.cache = new Map();
    this.cacheExpiry = 5 * 60 * 1000; // 5 minutes
  }

  // Helper function to load JSON data with caching
  async loadJsonData(filename) {
    const cacheKey = filename;
    const now = Date.now();
    
    // Check cache first
    if (this.cache.has(cacheKey)) {
      const cached = this.cache.get(cacheKey);
      if (now - cached.timestamp < this.cacheExpiry) {
        return cached.data;
      }
    }

    try {
      const dataPath = path.join(this.dataPath, filename);
      const data = await fs.readFile(dataPath, 'utf8');
      const parsedData = JSON.parse(data);
      
      // Cache the data
      this.cache.set(cacheKey, {
        data: parsedData,
        timestamp: now
      });
      
      return parsedData;
    } catch (error) {
      console.error(`Error loading ${filename}:`, error.message);
      return [];
    }
  }

  // Helper function to save JSON data
  async saveJsonData(filename, data) {
    try {
      const dataPath = path.join(this.dataPath, filename);
      await fs.writeFile(dataPath, JSON.stringify(data, null, 2));
      
      // Update cache
      this.cache.set(filename, {
        data: data,
        timestamp: Date.now()
      });
      
      return true;
    } catch (error) {
      console.error(`Error saving ${filename}:`, error.message);
      return false;
    }
  }

  // Players methods
  async getPlayers(filters = {}) {
    const { teamId, position, q } = filters;
    let data = await this.loadJsonData('players.json');
    
    if (teamId) {
      data = data.filter(p => p.teamId === parseInt(teamId));
    }
    
    if (position) {
      data = data.filter(p => p.position.toUpperCase() === position.toUpperCase());
    }
    
    if (q) {
      const query = q.toLowerCase();
      data = data.filter(p => p.name.toLowerCase().includes(query));
    }
    
    return data;
  }

  async getPlayer(playerId) {
    const data = await this.loadJsonData('players.json');
    // Handle both string and integer IDs
    const numericId = parseInt(playerId);
    return data.find(p => p.id === numericId);
  }

  async getPlayerStatistics(playerId = null) {
    const data = await this.loadJsonData('player_stats.json');
    if (playerId) {
      // Handle both string and integer IDs
      const numericId = parseInt(playerId);
      return data[playerId] || data[numericId] || data[numericId.toString()];
    }
    return data;
  }

  // Teams methods
  async getTeams() {
    return await this.loadJsonData('teams.json');
  }

  async getTeam(teamId) {
    const data = await this.loadJsonData('teams.json');
    return data.find(t => t.id === parseInt(teamId));
  }

  async createTeam(teamData) {
    const teams = await this.loadJsonData('teams.json');
    const newTeam = { ...teamData, id: Math.max(...teams.map(t => t.id)) + 1 };
    teams.push(newTeam);
    await this.saveJsonData('teams.json', teams);
    return newTeam;
  }

  async updateTeam(teamData) {
    const teams = await this.loadJsonData('teams.json');
    const teamIndex = teams.findIndex(t => t.id === teamData.id);
    
    if (teamIndex === -1) {
      throw new Error('Team not found');
    }
    
    teams[teamIndex] = teamData;
    await this.saveJsonData('teams.json', teams);
    return teamData;
  }

  // Fixtures methods
  async getFixtures() {
    return await this.loadJsonData('fixtures.json');
  }

  async getFixture(fixtureId) {
    const data = await this.loadJsonData('fixtures.json');
    return data.find(f => f.id === parseInt(fixtureId));
  }

  // Matches methods
  async getCompletedMatches() {
    return await this.loadJsonData('matches_completed.json');
  }

  async getUpcomingMatches() {
    return await this.loadJsonData('matches_upcoming.json');
  }

  // Standings methods
  async getStandings() {
    return await this.loadJsonData('standings.json');
  }

  // Points methods
  async getPoints(playerId = null) {
    const data = await this.loadJsonData('points.json');
    
    if (playerId) {
      return { [playerId]: data[playerId] || data[parseInt(playerId)] };
    }
    
    return data;
  }

  async updatePoints(pointsData) {
    const data = await this.loadJsonData('points.json');
    
    Object.keys(pointsData).forEach(key => {
      data[key] = pointsData[key];
    });
    
    await this.saveJsonData('points.json', data);
    return { updated: Object.keys(pointsData).length };
  }

  // Users methods
  async createUser(userData) {
    const users = await this.loadJsonData('users.json');
    const newUser = { ...userData, id: Math.max(...users.map(u => u.id)) + 1 };
    users.push(newUser);
    await this.saveJsonData('users.json', users);
    return newUser;
  }

  async getUserTeams(userId) {
    const data = await this.loadJsonData('user_teams.json');
    return data[userId] || {};
  }

  // Transfers methods
  async getTransfers() {
    return await this.loadJsonData('transfers.json');
  }

  async createTransfer(transferData) {
    const transfers = await this.loadJsonData('transfers.json');
    const newTransfer = { 
      ...transferData, 
      id: Math.max(...transfers.map(t => t.id), 0) + 1 
    };
    transfers.push(newTransfer);
    await this.saveJsonData('transfers.json', transfers);
    return newTransfer;
  }

  // Trades methods
  async getTrades() {
    return await this.loadJsonData('trades.json');
  }

  async createTrade(tradeData) {
    const trades = await this.loadJsonData('trades.json');
    const newTrade = { 
      ...tradeData, 
      id: Math.max(...trades.map(t => t.id), 0) + 1 
    };
    trades.push(newTrade);
    await this.saveJsonData('trades.json', trades);
    return newTrade;
  }

  // Formations methods
  async getFormations() {
    return await this.loadJsonData('formations.json');
  }

  // Coaches methods
  async getCoaches() {
    return await this.loadJsonData('coaches.json');
  }

  // Additional data methods
  async getHistoricalStats() {
    return await this.loadJsonData('historical_stats.json');
  }

  async getNotifications() {
    return await this.loadJsonData('notifications.json');
  }

  async getHowToPlay() {
    return await this.loadJsonData('how_to_play.json');
  }

  async getLeaderboard() {
    return await this.loadJsonData('leaderboard.json');
  }

  // Mock authentication (for testing)
  async mockLogin(userData) {
    return {
      token: 'mock-jwt-token',
      user: userData
    };
  }

  // Health check
  async healthCheck() {
    try {
      const files = [
        'players.json',
        'teams.json',
        'formations.json',
        'coaches.json',
        'fixtures.json',
        'matches_completed.json',
        'matches_upcoming.json',
        'standings.json',
        'points.json',
        'users.json',
        'user_teams.json',
        'transfers.json',
        'trades.json',
        'historical_stats.json',
        'notifications.json',
        'how_to_play.json',
        'leaderboard.json'
      ];

      const results = await Promise.allSettled(
        files.map(file => this.loadJsonData(file))
      );

      const loadedFiles = results.filter(r => r.status === 'fulfilled').length;
      const totalFiles = files.length;

      return {
        status: 'healthy',
        service: 'Mock Data Service',
        dataFiles: {
          total: totalFiles,
          loaded: loadedFiles,
          failed: totalFiles - loadedFiles
        },
        cache: {
          size: this.cache.size,
          entries: Array.from(this.cache.keys())
        },
        timestamp: new Date().toISOString()
      };
    } catch (error) {
      return {
        status: 'unhealthy',
        error: error.message,
        timestamp: new Date().toISOString()
      };
    }
  }

  // Clear cache
  clearCache() {
    this.cache.clear();
    return { message: 'Cache cleared', timestamp: new Date().toISOString() };
  }

  // Get cache status
  getCacheStatus() {
    return {
      size: this.cache.size,
      entries: Array.from(this.cache.keys()),
      timestamp: new Date().toISOString()
    };
  }
}

module.exports = MockDataService;
