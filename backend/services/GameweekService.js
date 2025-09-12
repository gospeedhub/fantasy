const admin = require('firebase-admin');

class GameweekService {
  constructor() {
    this.db = admin.firestore();
  }

  /**
   * Get current gameweek
   * @returns {Promise<number>} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      // For now, return a mock current gameweek
      // In production, this would be calculated based on current date and season schedule
      const currentDate = new Date();
      const seasonStart = new Date('2024-08-17'); // Premier League 2024/25 start date
      
      // Calculate weeks since season start
      const weeksSinceStart = Math.floor((currentDate - seasonStart) / (7 * 24 * 60 * 60 * 1000));
      const currentGameweek = Math.max(1, Math.min(38, weeksSinceStart + 1)); // Premier League has 38 gameweeks
      
      console.log(`📅 Current gameweek: ${currentGameweek}`);
      return currentGameweek;
    } catch (error) {
      console.error('❌ Error getting current gameweek:', error);
      return 1; // Default to gameweek 1
    }
  }

  /**
   * Get next gameweek
   * @returns {Promise<number>} Next gameweek number
   */
  async getNextGameweek() {
    try {
      const currentGameweek = await this.getCurrentGameweek();
      return Math.min(38, currentGameweek + 1); // Premier League has 38 gameweeks
    } catch (error) {
      console.error('❌ Error getting next gameweek:', error);
      return 2; // Default to gameweek 2
    }
  }

  /**
   * Get gameweek fixtures
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Array of fixtures
   */
  async getGameweekFixtures(gameweek, season = '2025/26') {
    try {
      console.log(`📋 Getting fixtures for Gameweek ${gameweek}`);

      const snapshot = await this.db
        .collection('matches')
        .where('gameweek', '==', gameweek)
        .where('season', '==', season)
        .orderBy('kickoff', 'asc')
        .get();

      const fixtures = [];
      snapshot.forEach(doc => {
        const data = doc.data();
        fixtures.push({
          matchId: data.matchId,
          homeTeamId: data.homeTeamId,
          awayTeamId: data.awayTeamId,
          kickoff: data.kickoff,
          status: data.status,
          homeScore: data.homeScore || 0,
          awayScore: data.awayScore || 0
        });
      });

      console.log(`📋 Found ${fixtures.length} fixtures for Gameweek ${gameweek}`);
      return fixtures;
    } catch (error) {
      console.error('❌ Error getting gameweek fixtures:', error);
      return [];
    }
  }

  /**
   * Check if gameweek is complete
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<boolean>} True if gameweek is complete
   */
  async isGameweekComplete(gameweek, season = '2025/26') {
    try {
      const fixtures = await this.getGameweekFixtures(gameweek, season);
      
      if (fixtures.length === 0) {
        return false; // No fixtures found
      }

      // Check if all fixtures are finished
      const allFinished = fixtures.every(fixture => fixture.status === 'FT');
      
      console.log(`🏁 Gameweek ${gameweek} complete: ${allFinished}`);
      return allFinished;
    } catch (error) {
      console.error('❌ Error checking if gameweek is complete:', error);
      return false;
    }
  }

  /**
   * Trigger weekly points calculation
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Calculation result
   */
  async triggerWeeklyCalculation(gameweek, season = '2025/26') {
    try {
      console.log(`🚀 Triggering weekly calculation for Gameweek ${gameweek}`);

      // Check if gameweek is complete
      const isComplete = await this.isGameweekComplete(gameweek, season);
      if (!isComplete) {
        return {
          success: false,
          error: 'Gameweek is not complete yet'
        };
      }

      // Import WeeklyPointsService to avoid circular dependency
      const WeeklyPointsService = require('./WeeklyPointsService');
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
      console.error('❌ Error triggering weekly calculation:', error);
      throw error;
    }
  }

  /**
   * Get gameweek status
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Gameweek status information
   */
  async getGameweekStatus(gameweek, season = '2025/26') {
    try {
      const fixtures = await this.getGameweekFixtures(gameweek, season);
      const isComplete = await this.isGameweekComplete(gameweek, season);
      
      const status = {
        gameweek,
        season,
        totalFixtures: fixtures.length,
        completedFixtures: fixtures.filter(f => f.status === 'FT').length,
        isComplete,
        fixtures: fixtures.map(f => ({
          matchId: f.matchId,
          homeTeamId: f.homeTeamId,
          awayTeamId: f.awayTeamId,
          kickoff: f.kickoff,
          status: f.status,
          homeScore: f.homeScore,
          awayScore: f.awayScore
        }))
      };

      return status;
    } catch (error) {
      console.error('❌ Error getting gameweek status:', error);
      throw error;
    }
  }

  /**
   * Get season schedule
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Array of all gameweeks with their fixtures
   */
  async getSeasonSchedule(season = '2025/26') {
    try {
      console.log(`📅 Getting season schedule for ${season}`);

      const snapshot = await this.db
        .collection('matches')
        .where('season', '==', season)
        .orderBy('gameweek', 'asc')
        .orderBy('kickoff', 'asc')
        .get();

      const gameweeks = {};
      snapshot.forEach(doc => {
        const data = doc.data();
        const gameweek = data.gameweek;
        
        if (!gameweeks[gameweek]) {
          gameweeks[gameweek] = {
            gameweek,
            fixtures: []
          };
        }

        gameweeks[gameweek].fixtures.push({
          matchId: data.matchId,
          homeTeamId: data.homeTeamId,
          awayTeamId: data.awayTeamId,
          kickoff: data.kickoff,
          status: data.status,
          homeScore: data.homeScore || 0,
          awayScore: data.awayScore || 0
        });
      });

      // Convert to array and sort by gameweek
      const schedule = Object.values(gameweeks).sort((a, b) => a.gameweek - b.gameweek);

      console.log(`📅 Found ${schedule.length} gameweeks in ${season} season`);
      return schedule;
    } catch (error) {
      console.error('❌ Error getting season schedule:', error);
      return [];
    }
  }

  /**
   * Create mock fixtures for testing
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<void>}
   */
  async createMockFixtures(gameweek, season = '2025/26') {
    try {
      console.log(`🎭 Creating mock fixtures for Gameweek ${gameweek}`);

      const mockFixtures = [
        {
          matchId: `GW${gameweek}_M1`,
          homeTeamId: '1',
          awayTeamId: '2',
          kickoff: new Date(`2024-08-${17 + (gameweek - 1) * 7}T15:00:00Z`),
          status: 'FT',
          homeScore: Math.floor(Math.random() * 4),
          awayScore: Math.floor(Math.random() * 4),
          gameweek,
          season
        },
        {
          matchId: `GW${gameweek}_M2`,
          homeTeamId: '3',
          awayTeamId: '4',
          kickoff: new Date(`2024-08-${17 + (gameweek - 1) * 7}T17:30:00Z`),
          status: 'FT',
          homeScore: Math.floor(Math.random() * 4),
          awayScore: Math.floor(Math.random() * 4),
          gameweek,
          season
        },
        {
          matchId: `GW${gameweek}_M3`,
          homeTeamId: '5',
          awayTeamId: '6',
          kickoff: new Date(`2024-08-${18 + (gameweek - 1) * 7}T14:00:00Z`),
          status: 'FT',
          homeScore: Math.floor(Math.random() * 4),
          awayScore: Math.floor(Math.random() * 4),
          gameweek,
          season
        }
      ];

      for (const fixture of mockFixtures) {
        await this.db
          .collection('matches')
          .doc(fixture.matchId)
          .set(fixture);
      }

      console.log(`✅ Created ${mockFixtures.length} mock fixtures for Gameweek ${gameweek}`);
    } catch (error) {
      console.error('❌ Error creating mock fixtures:', error);
      throw error;
    }
  }

  /**
   * Get available gameweeks
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Array of available gameweeks
   */
  async getAvailableGameweeks(season = '2025/26') {
    try {
      // First try to get from Firestore
      const snapshot = await this.db
        .collection('matches')
        .where('season', '==', season)
        .get();

      const gameweeks = new Set();
      snapshot.forEach(doc => {
        const data = doc.data();
        gameweeks.add(data.gameweek);
      });

      // If we have data in Firestore, return it
      if (gameweeks.size > 0) {
        console.log(`📅 Found ${gameweeks.size} gameweeks in Firestore for ${season}`);
        return Array.from(gameweeks).sort((a, b) => a - b);
      }

      // Fallback: Get from mock data
      console.log(`📅 No gameweeks in Firestore, checking mock data for ${season}`);
      const MockDataService = require('./MockDataService');
      const mockService = new MockDataService();
      
      try {
        const fixtures = await mockService.loadJsonData('fixtures.json');
        const mockGameweeks = new Set();
        
        fixtures.forEach(fixture => {
          mockGameweeks.add(fixture.week);
        });

        const availableGameweeks = Array.from(mockGameweeks).sort((a, b) => a - b);
        console.log(`📅 Found ${availableGameweeks.length} gameweeks in mock data: ${availableGameweeks.slice(0, 5).join(', ')}${availableGameweeks.length > 5 ? '...' : ''}`);
        
        return availableGameweeks;
      } catch (mockError) {
        console.error('❌ Error loading mock fixtures:', mockError);
        return [];
      }
    } catch (error) {
      console.error('❌ Error getting available gameweeks:', error);
      return [];
    }
  }
}

module.exports = GameweekService;

