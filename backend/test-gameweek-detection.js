const admin = require('firebase-admin');
const GameweekService = require('./services/GameweekService');

// Initialize Firebase Admin SDK
const serviceAccount = require('./serviceAccountKey.json');
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
});

class GameweekDetectionTester {
  constructor() {
    this.gameweekService = new GameweekService();
  }

  /**
   * Test gameweek detection logic
   */
  async testGameweekDetection() {
    console.log('[INFO] Testing Gameweek Detection Logic for 2025/26 Season...\n');
    
    try {
      // Test 1: Get current gameweek
      await this.testCurrentGameweek();
      
      // Test 2: Test season configuration
      await this.testSeasonConfiguration();
      
      // Test 3: Test gameweek date ranges
      await this.testGameweekDateRanges();
      
      // Test 4: Test gameweek validation
      await this.testGameweekValidation();
      
      // Test 5: Test season progress
      await this.testSeasonProgress();
      
      // Test 6: Test mock fixture creation
      await this.testMockFixtureCreation();
      
      console.log('\n[SUCCESS] All gameweek detection tests completed successfully!');
      
    } catch (error) {
      console.error('\n[ERROR] Gameweek detection test failed:', error);
      process.exit(1);
    }
  }

  /**
   * Test current gameweek calculation
   */
  async testCurrentGameweek() {
    console.log('📅 Testing current gameweek calculation...');
    
    try {
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      const nextGameweek = await this.gameweekService.getNextGameweek();
      const previousGameweek = await this.gameweekService.getPreviousGameweek();
      
      console.log(`[SUCCESS] Current gameweek: ${currentGameweek}`);
      console.log(`[SUCCESS] Next gameweek: ${nextGameweek}`);
      console.log(`[SUCCESS] Previous gameweek: ${previousGameweek}`);
      
      // Validate gameweek range
      if (currentGameweek >= 1 && currentGameweek <= 38) {
        console.log('[SUCCESS] Gameweek is within valid range (1-38)');
      } else {
        throw new Error(`Invalid gameweek: ${currentGameweek}`);
      }
      
      console.log('[SUCCESS] Current gameweek test passed\n');
    } catch (error) {
      console.error('[ERROR] Current gameweek test failed:', error);
      throw error;
    }
  }

  /**
   * Test season configuration
   */
  async testSeasonConfiguration() {
    console.log('[SETTINGS] Testing season configuration...');
    
    try {
      const config = this.gameweekService.getSeasonConfig();
      
      console.log('[SUCCESS] Season configuration:');
      console.log(`   Season: ${config.season}`);
      console.log(`   Start Date: ${config.seasonStart.toISOString().split('T')[0]}`);
      console.log(`   End Date: ${config.seasonEnd.toISOString().split('T')[0]}`);
      console.log(`   Total Gameweeks: ${config.totalGameweeks}`);
      
      // Validate season start date
      const expectedStartDate = new Date('2025-08-15');
      if (config.seasonStart.getTime() === expectedStartDate.getTime()) {
        console.log('[SUCCESS] Season start date is correct (2025-08-15)');
      } else {
        throw new Error(`Incorrect season start date: ${config.seasonStart.toISOString().split('T')[0]}`);
      }
      
      // Validate season
      if (config.season === '2025/26') {
        console.log('[SUCCESS] Season identifier is correct (2025/26)');
      } else {
        throw new Error(`Incorrect season: ${config.season}`);
      }
      
      console.log('[SUCCESS] Season configuration test passed\n');
    } catch (error) {
      console.error('[ERROR] Season configuration test failed:', error);
      throw error;
    }
  }

  /**
   * Test gameweek date ranges
   */
  async testGameweekDateRanges() {
    console.log('📆 Testing gameweek date ranges...');
    
    try {
      // Test first few gameweeks
      for (let gameweek = 1; gameweek <= 5; gameweek++) {
        const dateRange = this.gameweekService.getGameweekDateRange(gameweek);
        
        console.log(`[SUCCESS] Gameweek ${gameweek}:`);
        console.log(`   Start: ${dateRange.startFormatted}`);
        console.log(`   End: ${dateRange.endFormatted}`);
        
        // Validate date range
        if (dateRange.start < dateRange.end) {
          console.log(`   [SUCCESS] Valid date range`);
        } else {
          throw new Error(`Invalid date range for gameweek ${gameweek}`);
        }
      }
      
      console.log('[SUCCESS] Gameweek date ranges test passed\n');
    } catch (error) {
      console.error('[ERROR] Gameweek date ranges test failed:', error);
      throw error;
    }
  }

  /**
   * Test gameweek validation
   */
  async testGameweekValidation() {
    console.log('[SUCCESS] Testing gameweek validation...');
    
    try {
      // Test valid gameweeks
      const validGameweeks = [1, 10, 20, 30, 38];
      for (const gameweek of validGameweeks) {
        if (this.gameweekService.validateGameweek(gameweek)) {
          console.log(`[SUCCESS] Gameweek ${gameweek} is valid`);
        } else {
          throw new Error(`Gameweek ${gameweek} should be valid`);
        }
      }
      
      // Test invalid gameweeks
      const invalidGameweeks = [0, -1, 39, 50];
      for (const gameweek of invalidGameweeks) {
        if (!this.gameweekService.validateGameweek(gameweek)) {
          console.log(`[SUCCESS] Gameweek ${gameweek} is correctly invalid`);
        } else {
          throw new Error(`Gameweek ${gameweek} should be invalid`);
        }
      }
      
      console.log('[SUCCESS] Gameweek validation test passed\n');
    } catch (error) {
      console.error('[ERROR] Gameweek validation test failed:', error);
      throw error;
    }
  }

  /**
   * Test season progress
   */
  async testSeasonProgress() {
    console.log('[STATUS] Testing season progress...');
    
    try {
      const progress = await this.gameweekService.getSeasonProgress();
      
      console.log('[SUCCESS] Season progress:');
      console.log(`   Season: ${progress.season}`);
      console.log(`   Current Gameweek: ${progress.currentGameweek}`);
      console.log(`   Total Gameweeks: ${progress.totalGameweeks}`);
      console.log(`   Gameweeks Remaining: ${progress.gameweeksRemaining}`);
      console.log(`   Progress: ${progress.progressPercentage}%`);
      console.log(`   Days Elapsed: ${progress.daysElapsed}`);
      console.log(`   Total Days: ${progress.totalDays}`);
      
      // Validate progress
      if (progress.progressPercentage >= 0 && progress.progressPercentage <= 100) {
        console.log('[SUCCESS] Progress percentage is valid');
      } else {
        throw new Error(`Invalid progress percentage: ${progress.progressPercentage}%`);
      }
      
      if (progress.gameweeksRemaining >= 0 && progress.gameweeksRemaining <= 38) {
        console.log('[SUCCESS] Gameweeks remaining is valid');
      } else {
        throw new Error(`Invalid gameweeks remaining: ${progress.gameweeksRemaining}`);
      }
      
      console.log('[SUCCESS] Season progress test passed\n');
    } catch (error) {
      console.error('[ERROR] Season progress test failed:', error);
      throw error;
    }
  }

  /**
   * Test mock fixture creation
   */
  async testMockFixtureCreation() {
    console.log('[INFO] Testing mock fixture creation...');
    
    try {
      // Test creating mock fixtures for gameweek 1
      const gameweek = 1;
      const season = '2025/26';
      
      console.log(`Creating mock fixtures for Gameweek ${gameweek}...`);
      const fixtures = await this.gameweekService.createRealisticMockFixtures(gameweek, season);
      
      console.log(`[SUCCESS] Created ${fixtures.length} mock fixtures`);
      
      // Validate fixtures
      for (const fixture of fixtures) {
        if (fixture.gameweek === gameweek && fixture.season === season) {
          console.log(`[SUCCESS] Fixture ${fixture.matchId} is valid`);
        } else {
          throw new Error(`Invalid fixture: ${fixture.matchId}`);
        }
      }
      
      // Test getting fixtures
      const retrievedFixtures = await this.gameweekService.getGameweekFixtures(gameweek, season);
      console.log(`[SUCCESS] Retrieved ${retrievedFixtures.length} fixtures from database`);
      
      if (retrievedFixtures.length === fixtures.length) {
        console.log('[SUCCESS] Fixture count matches');
      } else {
        throw new Error(`Fixture count mismatch: created ${fixtures.length}, retrieved ${retrievedFixtures.length}`);
      }
      
      console.log('[SUCCESS] Mock fixture creation test passed\n');
    } catch (error) {
      console.error('[ERROR] Mock fixture creation test failed:', error);
      throw error;
    }
  }

  /**
   * Clean up test data
   */
  async cleanup() {
    console.log('[INFO] Cleaning up test data...');
    
    try {
      const db = admin.firestore();
      
      // Clean up mock fixtures
      const fixturesSnapshot = await db
        .collection('matches')
        .where('matchId', '>=', 'GW1_')
        .where('matchId', '<=', 'GW1_~')
        .get();
      
      const batch = db.batch();
      fixturesSnapshot.docs.forEach(doc => {
        batch.delete(doc.ref);
      });
      
      if (fixturesSnapshot.docs.length > 0) {
        await batch.commit();
        console.log(`[SUCCESS] Cleaned up ${fixturesSnapshot.docs.length} test fixtures`);
      }
      
      console.log('[SUCCESS] Cleanup completed');
    } catch (error) {
      console.error('[ERROR] Cleanup failed:', error);
    }
  }
}

// Run tests if this file is executed directly
if (require.main === module) {
  const tester = new GameweekDetectionTester();
  
  // Handle cleanup on exit
  process.on('SIGINT', async () => {
    console.log('\n[STOP] Test interrupted, cleaning up...');
    await tester.cleanup();
    process.exit(0);
  });
  
  process.on('SIGTERM', async () => {
    console.log('\n[STOP] Test terminated, cleaning up...');
    await tester.cleanup();
    process.exit(0);
  });
  
  // Run tests
  tester.testGameweekDetection()
    .then(async () => {
      await tester.cleanup();
      process.exit(0);
    })
    .catch(async (error) => {
      console.error('[ERROR] Test suite failed:', error);
      await tester.cleanup();
      process.exit(1);
    });
}

module.exports = GameweekDetectionTester;
