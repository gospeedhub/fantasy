const DataSyncService = require('./DataSyncService');
const MockDataService = require('./MockDataService');

class UnifiedDataService {
  constructor() {
    this.dataSyncService = new DataSyncService();
    this.mockDataService = new MockDataService();
    this.useRealData = process.env.USE_REAL_DATA === 'true';

    // Initialize Firebase admin if available
    try {
      const admin = require('firebase-admin');
      this.db = admin.firestore();
      this.firebaseAvailable = true;
    } catch (error) {
      console.warn('[WARNING] Firebase Admin not available, running without Firebase features');
      this.firebaseAvailable = false;
    }
  }

  /**
   * Get teams data (from API-Football or mock data)
   */
  async getTeams() {
    try {
      if (this.useRealData) {
        console.log('[REFRESHING] UnifiedDataService: Fetching teams from API-Football...');
        return await this.dataSyncService.getData('teams');
      } else {
        console.log('[REFRESHING] UnifiedDataService: Fetching teams from mock data...');
        return await this.mockDataService.getTeams();
      }
    } catch (error) {
      console.error('[ERROR] UnifiedDataService: Error getting teams:', error.message);
      // Fallback to mock data
      console.log('[FALLBACK] UnifiedDataService: Falling back to mock data...');
      return await this.mockDataService.getTeams();
    }
  }

  /**
   * Get players data (from API-Football or mock data)
   */
  async getPlayers(filters = {}) {
    try {
      if (this.useRealData) {
        console.log('[REFRESHING] UnifiedDataService: Fetching players from API-Football...');
        return await this.dataSyncService.getData('players', filters);
      } else {
        console.log('[REFRESHING] UnifiedDataService: Fetching players from mock data...');
        return await this.mockDataService.getPlayers(filters);
      }
    } catch (error) {
      console.error('[ERROR] UnifiedDataService: Error getting players:', error.message);
      // Fallback to mock data
      console.log('[FALLBACK] UnifiedDataService: Falling back to mock data...');
      return await this.mockDataService.getPlayers(filters);
    }
  }

  /**
   * Get player data (from API-Football or mock data)
   */
  async getPlayer(playerId) {
    try {
      if (this.useRealData) {
        console.log(`[REFRESHING] UnifiedDataService: Fetching player ${playerId} from API-Football...`);
        const players = await this.dataSyncService.getData('players');
        return players.find(p => p.id === parseInt(playerId));
      } else {
        console.log(`[REFRESHING] UnifiedDataService: Fetching player ${playerId} from mock data...`);
        return await this.mockDataService.getPlayer(playerId);
      }
    } catch (error) {
      console.error(`[ERROR] UnifiedDataService: Error getting player ${playerId}:`, error.message);
      // Fallback to mock data
      console.log('[FALLBACK] UnifiedDataService: Falling back to mock data...');
      return await this.mockDataService.getPlayer(playerId);
    }
  }

  /**
   * Get player statistics (from API-Football or mock data)
   */
  async getPlayerStatistics(playerId = null) {
    try {
      if (this.useRealData) {
        console.log(`[REFRESHING] UnifiedDataService: Fetching player statistics from API-Football...`);
        return await this.dataSyncService.getData('player_stats', { playerId });
      } else {
        console.log(`[REFRESHING] UnifiedDataService: Fetching player statistics from mock data...`);
        return await this.mockDataService.getPlayerStatistics(playerId);
      }
    } catch (error) {
      console.error('[ERROR] UnifiedDataService: Error getting player statistics:', error.message);
      // Fallback to mock data
      console.log('[FALLBACK] UnifiedDataService: Falling back to mock data...');
      return await this.mockDataService.getPlayerStatistics(playerId);
    }
  }

  /**
   * Get league standings (from API-Football or mock data)
   */
  async getStandings() {
    try {
      if (this.useRealData) {
        console.log('[REFRESHING] UnifiedDataService: Fetching standings from API-Football...');
        return await this.dataSyncService.getData('standings');
      } else {
        console.log('[REFRESHING] UnifiedDataService: Fetching standings from mock data...');
        return await this.mockDataService.getStandings();
      }
    } catch (error) {
      console.error('[ERROR] UnifiedDataService: Error getting standings:', error.message);
      // Fallback to mock data
      console.log('[FALLBACK] UnifiedDataService: Falling back to mock data...');
      return await this.mockDataService.getStandings();
    }
  }

  /**
   * Get fixtures (from API-Football or mock data)
   */
  async getFixtures() {
    try {
      if (this.useRealData) {
        console.log('[REFRESHING] UnifiedDataService: Fetching fixtures from API-Football...');
        return await this.dataSyncService.getData('fixtures');
      } else {
        console.log('[REFRESHING] UnifiedDataService: Fetching fixtures from mock data...');
        return await this.mockDataService.getFixtures();
      }
    } catch (error) {
      console.error('[ERROR] UnifiedDataService: Error getting fixtures:', error.message);
      // Fallback to mock data
      console.log('[FALLBACK] UnifiedDataService: Falling back to mock data...');
      return await this.mockDataService.getFixtures();
    }
  }

  /**
   * Get formations (always from mock data for now)
   */
  async getFormations() {
    return await this.mockDataService.getFormations();
  }

  /**
   * Get coaches (always from mock data for now)
   */
  async getCoaches() {
    return await this.mockDataService.getCoaches();
  }

  /**
   * Get points (always from mock data for now)
   */
  async getPoints(playerId = null) {
    return await this.mockDataService.getPoints(playerId);
  }

  /**
   * Update points (always to mock data for now)
   */
  async updatePoints(pointsData) {
    return await this.mockDataService.updatePoints(pointsData);
  }

  /**
   * Get leaderboard (always from mock data for now)
   */
  async getLeaderboard() {
    return await this.mockDataService.getLeaderboard();
  }

  /**
   * Get notifications (always from mock data for now)
   */
  async getNotifications() {
    return await this.mockDataService.getNotifications();
  }

  /**
   * Get how to play (always from mock data for now)
   */
  async getHowToPlay() {
    return await this.mockDataService.getHowToPlay();
  }

  /**
   * Get historical stats (always from mock data for now)
   */
  async getHistoricalStats() {
    return await this.mockDataService.getHistoricalStats();
  }

  /**
   * Get transfers (always from mock data for now)
   */
  async getTransfers() {
    return await this.mockDataService.getTransfers();
  }

  /**
   * Create transfer (always to mock data for now)
   */
  async createTransfer(transferData) {
    return await this.mockDataService.createTransfer(transferData);
  }

  /**
   * Get trades (always from mock data for now)
   */
  async getTrades() {
    return await this.mockDataService.getTrades();
  }

  /**
   * Create trade (always to mock data for now)
   */
  async createTrade(tradeData) {
    return await this.mockDataService.createTrade(tradeData);
  }

  /**
   * Create user (always to mock data for now)
   */
  async createUser(userData) {
    return await this.mockDataService.createUser(userData);
  }

  /**
   * Mock login (always from mock data for now)
   */
  async mockLogin(loginData) {
    return await this.mockDataService.mockLogin(loginData);
  }

  /**
   * Get user teams (always from mock data for now)
   */
  async getUserTeams(userId) {
    return await this.mockDataService.getUserTeams(userId);
  }

  /**
   * Get cache status (always from mock data for now)
   */
  async getCacheStatus() {
    return await this.mockDataService.getCacheStatus();
  }

  /**
   * Clear cache (always from mock data for now)
   */
  async clearCache() {
    return await this.mockDataService.clearCache();
  }

  /**
   * Sync all data from API-Football
   */
  async syncAllData() {
    if (!this.useRealData) {
      throw new Error('Real data mode is disabled. Set USE_REAL_DATA=true to enable syncing.');
    }
    return await this.dataSyncService.syncAllData();
  }

  /**
   * Sync specific data type from API-Football
   */
  async syncDataType(dataType) {
    if (!this.useRealData) {
      throw new Error('Real data mode is disabled. Set USE_REAL_DATA=true to enable syncing.');
    }
    return await this.dataSyncService.syncDataType(dataType);
  }

  /**
   * Get API usage statistics
   */
  async getApiUsageStats() {
    if (!this.useRealData) {
      return { message: 'Real data mode is disabled' };
    }
    return await this.dataSyncService.getApiUsageStats();
  }

  /**
   * Get sync status
   */
  async getSyncStatus() {
    if (!this.useRealData) {
      return { message: 'Real data mode is disabled' };
    }
    return await this.dataSyncService.getSyncStatus();
  }

  /**
   * Get data source information
   */
  async getDataSourceInfo() {
    return {
      useRealData: this.useRealData,
      dataSource: this.useRealData ? 'API-Football + Firestore' : 'Mock Data',
      apiUsage: this.useRealData ? await this.getApiUsageStats() : null
    };
  }

  /**
   * Toggle data source
   */
  async toggleDataSource() {
    this.useRealData = !this.useRealData;
    console.log(`[REFRESHING] UnifiedDataService: Switched to ${this.useRealData ? 'real data' : 'mock data'} mode`);
    return await this.getDataSourceInfo();
  }

  /**
   * Health check
   */
  async healthCheck() {
    try {
      const mockHealth = await this.mockDataService.healthCheck();
      const realDataHealth = this.useRealData ? {
        status: 'enabled',
        apiUsage: await this.getApiUsageStats(),
        syncStatus: await this.getSyncStatus()
      } : { status: 'disabled' };

      return {
        status: 'healthy',
        service: 'Unified Data Service',
        dataSource: this.getDataSourceInfo(),
        mockData: mockHealth,
        realData: realDataHealth,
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
}

module.exports = UnifiedDataService;
