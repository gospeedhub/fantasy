const admin = require('firebase-admin');
const GameweekFirestoreService = require('./GameweekFirestoreService');

class GameweekService {
  constructor() {
    this.db = admin.firestore();
    this.gameweekFirestoreService = new GameweekFirestoreService();
    
    // Season configuration for 2025/26 Premier League season
    this.seasonConfig = {
      season: '2025/26',
      seasonStart: new Date('2025-08-15'), // Premier League 2025/26 start date
      totalGameweeks: 38,
      gameweekDuration: 7 * 24 * 60 * 60 * 1000, // 7 days in milliseconds
    };
  }

  /**
   * Get current gameweek from Firestore (updated daily by cron job)
   * @returns {Promise<number>} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      console.log('[INFO] GameweekService: Loading current gameweek from Firestore...');
      
      // Get gameweek from centralized Firestore service
      const gameweek = await this.gameweekFirestoreService.getCurrentGameweek();
      
      console.log(`[SUCCESS] GameweekService: Current gameweek loaded from Firestore: ${gameweek}`);
      return gameweek;
      
    } catch (error) {
      console.error('[ERROR] GameweekService: Error getting current gameweek from Firestore:', error);
      
      // Fallback: Safe default (do not use availableGameweeks as it includes future gameweeks)
      console.log(`[WARNING] GameweekService: Using safe fallback gameweek: 6`);
      return 6; // Safe fallback for current season (current is 6, upcoming is 7)
    }
  }

  /**
   * Discover available gameweeks from Firebase data
   * @returns {Promise<Array<number>>} Array of available gameweek numbers
   */
  async discoverAvailableGameweeks() {
    try {
      console.log('[INFO] GameweekService: Discovering available gameweeks from Firebase...');
      
      // Check userPoints collection for gameweek breakdown data
      const userPointsSnapshot = await this.db.collection('userPoints').limit(5).get();
      const availableGameweeks = new Set();
      
      userPointsSnapshot.forEach(doc => {
        const data = doc.data();
        if (data.gameweekBreakdown) {
          Object.keys(data.gameweekBreakdown).forEach(gameweek => {
            const gameweekNum = parseInt(gameweek);
            if (!isNaN(gameweekNum) && gameweekNum > 0) {
              availableGameweeks.add(gameweekNum);
            }
          });
        }
      });
      
      const gameweekArray = Array.from(availableGameweeks).sort((a, b) => a - b);
      console.log(`[INFO] GameweekService: Found ${gameweekArray.length} available gameweeks: ${gameweekArray.join(', ')}`);
      
      return gameweekArray;
      
    } catch (error) {
      console.error('[ERROR] GameweekService: Error discovering available gameweeks:', error);
      return [];
    }
  }


  /**
   * Get next gameweek
   * @returns {Promise<number>} Next gameweek number
   */
  async getNextGameweek() {
    try {
      const currentGameweek = await this.getCurrentGameweek();
      return Math.min(this.seasonConfig.totalGameweeks, currentGameweek + 1);
    } catch (error) {
      console.error('[ERROR] Error getting next gameweek:', error);
      return 2; // Default to gameweek 2
    }
  }

  /**
   * Get previous gameweek
   * @returns {Promise<number>} Previous gameweek number
   */
  async getPreviousGameweek() {
    try {
      const currentGameweek = await this.getCurrentGameweek();
      return Math.max(1, currentGameweek - 1);
    } catch (error) {
      console.error('[ERROR] Error getting previous gameweek:', error);
      return 1; // Default to gameweek 1
    }
  }

  /**
   * Get gameweek start and end dates
   * @param {number} gameweek - Gameweek number
   * @returns {Object} Gameweek date range
   */
  getGameweekDateRange(gameweek) {
    const { seasonStart, gameweekDuration } = this.seasonConfig;
    
    // Validate required configuration
    if (!seasonStart || !gameweekDuration) {
      throw new Error('Season configuration is missing seasonStart or gameweekDuration. Please check GameweekService initialization.');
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
      startFormatted: gameweekStart.toISOString().split('T')[0],
      endFormatted: gameweekEnd.toISOString().split('T')[0]
    };
  }

  /**
   * Check if a specific date falls within a gameweek
   * @param {Date} date - Date to check
   * @param {number} gameweek - Gameweek number
   * @returns {boolean} True if date is within gameweek
   */
  isDateInGameweek(date, gameweek) {
    const { start, end } = this.getGameweekDateRange(gameweek);
    return date >= start && date < end;
  }

  /**
   * Get gameweek fixtures
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Array>} Array of fixtures
   */
  async getGameweekFixtures(gameweek, season = '2025/26') {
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
          awayScore: data.awayScore || 0,
          gameweek: data.gameweek,
          season: data.season
        });
      });

      console.log(`📋 Found ${fixtures.length} fixtures for Gameweek ${gameweek}`);
      return fixtures;
    } catch (error) {
      console.error('[ERROR] Error getting gameweek fixtures:', error);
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
      // Only check fixtures
      const fixtures = await this.getGameweekFixtures(gameweek, season);

      if (fixtures.length > 0) {
        // Check if all fixtures are finished
        const completedFixtures = fixtures.filter(f => f.status === 'FT').length;
        const allFinished = completedFixtures === fixtures.length;

        console.log(`[FINISH] Gameweek ${gameweek} status: ${completedFixtures}/${fixtures.length} fixtures completed`);
        return allFinished;
      }

      // No fixtures found, so gameweek is not complete
      console.log(`[ERROR] No fixtures found for Gameweek ${gameweek}`);
      return false;
    } catch (error) {
      console.error('[ERROR] Error checking if gameweek is complete:', error);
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
      console.log(`[INFO] Triggering weekly calculation for Gameweek ${gameweek}`);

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
      console.error('[ERROR] Error triggering weekly calculation:', error);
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
      console.error('[ERROR] Error getting gameweek status:', error);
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
      console.error('[ERROR] Error getting season schedule:', error);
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
      console.log(`[INFO] Creating mock fixtures for Gameweek ${gameweek}`);

      const mockFixtures = [
        {
          matchId: `GW${gameweek}_M1`,
          homeTeamId: '1',
          awayTeamId: '2',
          kickoff: new Date(`2025-08-${15 + (gameweek - 1) * 7}T15:00:00Z`),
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
          kickoff: new Date(`2025-08-${15 + (gameweek - 1) * 7}T17:30:00Z`),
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
          kickoff: new Date(`2025-08-${16 + (gameweek - 1) * 7}T14:00:00Z`),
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

      console.log(`[SUCCESS] Created ${mockFixtures.length} mock fixtures for Gameweek ${gameweek}`);
    } catch (error) {
      console.error('[ERROR] Error creating mock fixtures:', error);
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
        console.error('[ERROR] Error loading mock fixtures:', mockError);
        return [];
      }
    } catch (error) {
      console.error('[ERROR] Error getting available gameweeks:', error);
      return [];
    }
  }

  /**
   * Get gameweek status with detailed information
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Detailed gameweek status
   */
  async getGameweekStatus(gameweek, season = '2025/26') {
    try {
      const fixtures = await this.getGameweekFixtures(gameweek, season);
      const isComplete = await this.isGameweekComplete(gameweek, season);
      const dateRange = this.getGameweekDateRange(gameweek);
      
      const status = {
        gameweek,
        season,
        dateRange,
        totalFixtures: fixtures.length,
        completedFixtures: fixtures.filter(f => f.status === 'FT').length,
        liveFixtures: fixtures.filter(f => f.status === 'LIVE').length,
        upcomingFixtures: fixtures.filter(f => f.status === 'NS' || f.status === 'SCHEDULED').length,
        isComplete,
        completionPercentage: fixtures.length > 0 ? (fixtures.filter(f => f.status === 'FT').length / fixtures.length) * 100 : 0,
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
      console.error('[ERROR] Error getting gameweek status:', error);
      throw error;
    }
  }

  /**
   * Get season configuration
   * @returns {Object} Season configuration
   */
  getSeasonConfig() {
    return {
      ...this.seasonConfig,
      currentDate: new Date(),
      currentGameweek: this.getCurrentGameweek()
    };
  }

  /**
   * Update season configuration
   * @param {Object} config - New season configuration
   */
  updateSeasonConfig(config) {
    this.seasonConfig = { ...this.seasonConfig, ...config };
    console.log('[SETTINGS] Season configuration updated:', this.seasonConfig);
  }

  /**
   * Create realistic mock fixtures for 2025/26 season
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<void>}
   */
  async createRealisticMockFixtures(gameweek, season = '2025/26') {
    try {
      console.log(`[INFO] Creating realistic mock fixtures for Gameweek ${gameweek} (Season: ${season})`);

      // Validate gameweek
      if (gameweek < 1 || gameweek > this.seasonConfig.totalGameweeks) {
        throw new Error(`Invalid gameweek: ${gameweek}. Must be between 1 and ${this.seasonConfig.totalGameweeks}`);
      }

      const dateRange = this.getGameweekDateRange(gameweek);
      
      // Premier League teams (simplified)
      const teams = [
        { id: '1', name: 'Arsenal' },
        { id: '2', name: 'Aston Villa' },
        { id: '3', name: 'Bournemouth' },
        { id: '4', name: 'Brentford' },
        { id: '5', name: 'Brighton' },
        { id: '6', name: 'Chelsea' },
        { id: '7', name: 'Crystal Palace' },
        { id: '8', name: 'Everton' },
        { id: '9', name: 'Fulham' },
        { id: '10', name: 'Ipswich' },
        { id: '11', name: 'Leicester' },
        { id: '12', name: 'Liverpool' },
        { id: '13', name: 'Man City' },
        { id: '14', name: 'Man United' },
        { id: '15', name: 'Newcastle' },
        { id: '16', name: 'Nottingham Forest' },
        { id: '17', name: 'Southampton' },
        { id: '18', name: 'Tottenham' },
        { id: '19', name: 'West Ham' },
        { id: '20', name: 'Wolves' }
      ];

      // Create realistic fixture schedule
      const mockFixtures = [];
      const kickoffTimes = [
        '12:30:00Z', '15:00:00Z', '17:30:00Z', '19:45:00Z'
      ];

      // Generate 10 matches per gameweek (typical Premier League gameweek)
      for (let i = 0; i < 10; i++) {
        const homeTeam = teams[i * 2];
        const awayTeam = teams[i * 2 + 1];
        const kickoffTime = kickoffTimes[i % kickoffTimes.length];
        
        // Calculate kickoff date within the gameweek
        const kickoffDate = new Date(dateRange.start.getTime() + (i * 24 * 60 * 60 * 1000));
        kickoffDate.setUTCHours(parseInt(kickoffTime.split(':')[0]));
        kickoffDate.setUTCMinutes(parseInt(kickoffTime.split(':')[1]));
        kickoffDate.setUTCSeconds(parseInt(kickoffTime.split(':')[2]));

        mockFixtures.push({
          matchId: `GW${gameweek}_M${i + 1}`,
          homeTeamId: homeTeam.id,
          awayTeamId: awayTeam.id,
          homeTeamName: homeTeam.name,
          awayTeamName: awayTeam.name,
          kickoff: kickoffDate,
          status: 'FT', // All mock fixtures are completed
          homeScore: Math.floor(Math.random() * 4),
          awayScore: Math.floor(Math.random() * 4),
          gameweek,
          season,
          createdAt: admin.firestore.FieldValue.serverTimestamp()
        });
      }

      // Store fixtures in Firebase
      const batch = this.db.batch();
      mockFixtures.forEach(fixture => {
        const docRef = this.db.collection('matches').doc(fixture.matchId);
        batch.set(docRef, fixture);
      });

      await batch.commit();

      console.log(`[SUCCESS] Created ${mockFixtures.length} realistic mock fixtures for Gameweek ${gameweek}`);
      return mockFixtures;
    } catch (error) {
      console.error('[ERROR] Error creating realistic mock fixtures:', error);
      throw error;
    }
  }

  /**
   * Validate gameweek against season configuration
   * @param {number} gameweek - Gameweek to validate
   * @returns {boolean} True if gameweek is valid
   */
  validateGameweek(gameweek) {
    return gameweek >= 1 && gameweek <= this.seasonConfig.totalGameweeks;
  }

  /**
   * Get season progress information
   * @returns {Promise<Object>} Season progress information
   */
  async getSeasonProgress() {
    try {
      const currentGameweek = await this.getCurrentGameweek();
      const currentDate = new Date();
      const { seasonStart, seasonEnd, totalGameweeks } = this.seasonConfig;
      
      const totalDays = Math.floor((seasonEnd - seasonStart) / (24 * 60 * 60 * 1000));
      const daysElapsed = Math.floor((currentDate - seasonStart) / (24 * 60 * 60 * 1000));
      const progressPercentage = Math.min(100, Math.max(0, (daysElapsed / totalDays) * 100));
      
      return {
        season: this.seasonConfig.season,
        currentGameweek,
        totalGameweeks,
        seasonStart: seasonStart.toISOString().split('T')[0],
        seasonEnd: seasonEnd.toISOString().split('T')[0],
        currentDate: currentDate.toISOString().split('T')[0],
        daysElapsed,
        totalDays,
        progressPercentage: Math.round(progressPercentage * 100) / 100,
        gameweeksRemaining: totalGameweeks - currentGameweek
      };
    } catch (error) {
      console.error('[ERROR] Error getting season progress:', error);
      throw error;
    }
  }
}

module.exports = GameweekService;

