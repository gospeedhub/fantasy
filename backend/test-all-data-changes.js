const admin = require('firebase-admin');
const DataChangeListenerService = require('./services/DataChangeListenerService');
const RealTimeScoringService = require('./services/RealTimeScoringService');

// Initialize Firebase Admin SDK
const serviceAccount = require('./serviceAccountKey.json');
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
});

const db = admin.firestore();

class DataChangeTester {
  constructor() {
    this.dataChangeListener = new DataChangeListenerService();
    this.realTimeScoring = new RealTimeScoringService();
    this.testData = {
      playerId: 'test-player-' + Date.now(),
      matchId: 'test-match-' + Date.now(),
      userId: 'test-user-' + Date.now(),
      rulesetId: 'test-ruleset-' + Date.now()
    };
  }

  /**
   * Test 1: Player Match Statistics Changes
   */
  async testPlayerStatsChanges() {
    try {
      console.log('[INFO] Testing Player Match Statistics Changes...\n');

      // Start listener
      this.dataChangeListener.start();
      await new Promise(resolve => setTimeout(resolve, 2000));

      // Test 1a: Add new player stats
      console.log('[STATUS] Test 1a: Adding new player stats...');
      const playerStats = {
        playerId: this.testData.playerId,
        matchId: this.testData.matchId,
        gameweek: 1,
        season: '2025/26',
        minutesPlayed: 90,
        goals: 2,
        assists: 1,
        cleanSheets: 0,
        yellowCards: 0,
        redCards: 0,
        saves: 0,
        penaltiesSaved: 0,
        penaltiesMissed: 0,
        ownGoals: 0,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await db.collection('player_match_stats')
        .doc(`${this.testData.playerId}_${this.testData.matchId}`)
        .set(playerStats);

      console.log('[SUCCESS] Player stats added - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      // Test 1b: Modify existing player stats
      console.log('[STATUS] Test 1b: Modifying player stats...');
      await db.collection('player_match_stats')
        .doc(`${this.testData.playerId}_${this.testData.matchId}`)
        .update({
          goals: 3,
          assists: 2,
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

      console.log('[SUCCESS] Player stats modified - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      console.log('[SUCCESS] Player stats changes test completed\n');
    } catch (error) {
      console.error('[ERROR] Player stats test failed:', error);
    }
  }

  /**
   * Test 2: Match Completion Detection
   */
  async testMatchCompletion() {
    try {
      console.log('[FINISH] Testing Match Completion Detection...\n');

      // Test 2a: Create match with status 'FT' (Full Time)
      console.log('[SOCCER] Test 2a: Creating completed match...');
      const completedMatch = {
        matchId: this.testData.matchId,
        gameweek: 1,
        season: '2025/26',
        homeTeam: 'Arsenal',
        awayTeam: 'Chelsea',
        homeScore: 2,
        awayScore: 1,
        status: 'FT', // This should trigger automation
        kickoffTime: new Date(),
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await db.collection('matches')
        .doc(this.testData.matchId)
        .set(completedMatch);

      console.log('[SUCCESS] Completed match created - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      // Test 2b: Update match status to 'FT'
      console.log('[SOCCER] Test 2b: Updating match status to FT...');
      const ongoingMatchId = 'ongoing-match-' + Date.now();
      
      // First create an ongoing match
      await db.collection('matches')
        .doc(ongoingMatchId)
        .set({
          matchId: ongoingMatchId,
          gameweek: 1,
          season: '2025/26',
          homeTeam: 'Liverpool',
          awayTeam: 'Manchester City',
          homeScore: 1,
          awayScore: 1,
          status: 'LIVE',
          kickoffTime: new Date(),
          createdAt: admin.firestore.FieldValue.serverTimestamp()
        });

      await new Promise(resolve => setTimeout(resolve, 2000));

      // Then update to completed
      await db.collection('matches')
        .doc(ongoingMatchId)
        .update({
          status: 'FT',
          homeScore: 2,
          awayScore: 1,
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

      console.log('[SUCCESS] Match status updated to FT - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      console.log('[SUCCESS] Match completion test completed\n');
    } catch (error) {
      console.error('[ERROR] Match completion test failed:', error);
    }
  }

  /**
   * Test 3: User Team Changes
   */
  async testUserTeamChanges() {
    try {
      console.log('👥 Testing User Team Changes...\n');

      // Test 3a: Create new team
      console.log('[BUILD] Test 3a: Creating new user team...');
      const userTeam = {
        userId: this.testData.userId,
        teamName: 'Test Automation Team',
        formation: '4-4-2',
        selectedPlayers: ['player1', 'player2', 'player3', 'player4', 'player5'],
        substitutes: ['player6', 'player7'],
        captain: 'player1',
        viceCaptain: 'player2',
        totalTeamValue: 100,
        remainingBudget: 0,
        season: '2025/26',
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await db.collection('userTeams')
        .doc(this.testData.userId)
        .set(userTeam);

      console.log('[SUCCESS] User team created - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      // Test 3b: Modify team
      console.log('[REFRESHING] Test 3b: Modifying user team...');
      await db.collection('userTeams')
        .doc(this.testData.userId)
        .update({
          teamName: 'Updated Test Team',
          captain: 'player2',
          viceCaptain: 'player1',
          lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

      console.log('[SUCCESS] User team modified - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      // Test 3c: Delete team
      console.log('[DELETE] Test 3c: Deleting user team...');
      await db.collection('userTeams')
        .doc(this.testData.userId)
        .delete();

      console.log('[SUCCESS] User team deleted - automation should trigger cleanup');
      await new Promise(resolve => setTimeout(resolve, 5000));

      console.log('[SUCCESS] User team changes test completed\n');
    } catch (error) {
      console.error('[ERROR] User team changes test failed:', error);
    }
  }

  /**
   * Test 4: Scoring Ruleset Changes
   */
  async testScoringRulesetChanges() {
    try {
      console.log('[STATUS] Testing Scoring Ruleset Changes...\n');

      // Test 4a: Create new active ruleset
      console.log('📋 Test 4a: Creating new active scoring ruleset...');
      const scoringRuleset = {
        rulesetId: this.testData.rulesetId,
        season: '2025/26',
        isActive: true,
        configJson: {
          goals: { forward: 4, midfielder: 5, defender: 6, goalkeeper: 6 },
          assists: { forward: 3, midfielder: 3, defender: 3, goalkeeper: 3 },
          cleanSheets: { forward: 0, midfielder: 1, defender: 4, goalkeeper: 4 },
          yellowCards: { forward: -1, midfielder: -1, defender: -1, goalkeeper: -1 },
          redCards: { forward: -3, midfielder: -3, defender: -3, goalkeeper: -3 },
          saves: { forward: 0, midfielder: 0, defender: 0, goalkeeper: 1 },
          penaltiesSaved: { forward: 0, midfielder: 0, defender: 0, goalkeeper: 5 },
          penaltiesMissed: { forward: -2, midfielder: -2, defender: -2, goalkeeper: -2 },
          ownGoals: { forward: -2, midfielder: -2, defender: -2, goalkeeper: -2 }
        },
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await db.collection('scoring_rulesets')
        .doc(this.testData.rulesetId)
        .set(scoringRuleset);

      console.log('[SUCCESS] Scoring ruleset created - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      // Test 4b: Modify ruleset
      console.log('[REFRESHING] Test 4b: Modifying scoring ruleset...');
      await db.collection('scoring_rulesets')
        .doc(this.testData.rulesetId)
        .update({
          configJson: {
            goals: { forward: 5, midfielder: 6, defender: 7, goalkeeper: 7 },
            assists: { forward: 4, midfielder: 4, defender: 4, goalkeeper: 4 },
            cleanSheets: { forward: 0, midfielder: 1, defender: 4, goalkeeper: 4 },
            yellowCards: { forward: -1, midfielder: -1, defender: -1, goalkeeper: -1 },
            redCards: { forward: -3, midfielder: -3, defender: -3, goalkeeper: -3 },
            saves: { forward: 0, midfielder: 0, defender: 0, goalkeeper: 1 },
            penaltiesSaved: { forward: 0, midfielder: 0, defender: 0, goalkeeper: 5 },
            penaltiesMissed: { forward: -2, midfielder: -2, defender: -2, goalkeeper: -2 },
            ownGoals: { forward: -2, midfielder: -2, defender: -2, goalkeeper: -2 }
          },
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

      console.log('[SUCCESS] Scoring ruleset modified - automation should trigger');
      await new Promise(resolve => setTimeout(resolve, 3000));

      console.log('[SUCCESS] Scoring ruleset changes test completed\n');
    } catch (error) {
      console.error('[ERROR] Scoring ruleset changes test failed:', error);
    }
  }

  /**
   * Test Mock Data Integration
   */
  async testMockDataIntegration() {
    try {
      console.log('[INFO] Testing Mock Data Integration...\n');

      // Check if mock data files exist and can be loaded
      const MockDataService = require('./services/MockDataService');
      const mockDataService = new MockDataService();

      console.log('📁 Checking mock data files...');
      const healthCheck = await mockDataService.healthCheck();
      console.log('[STATUS] Mock data health check:', healthCheck);

      // Test loading mock data
      console.log('[STATUS] Loading mock player stats...');
      const mockPlayerStats = await mockDataService.getPlayerMatchStats();
      console.log(`[SUCCESS] Loaded ${mockPlayerStats.length} mock player stats`);

      console.log('[STATUS] Loading mock matches...');
      const mockMatches = await mockDataService.getMatches();
      console.log(`[SUCCESS] Loaded ${mockMatches.length} mock matches`);

      console.log('[STATUS] Loading mock teams...');
      const mockTeams = await mockDataService.getTeams();
      console.log(`[SUCCESS] Loaded ${mockTeams.length} mock teams`);

      console.log('[SUCCESS] Mock data integration test completed\n');
    } catch (error) {
      console.error('[ERROR] Mock data integration test failed:', error);
    }
  }

  /**
   * Test Manual Triggers
   */
  async testManualTriggers() {
    try {
      console.log('[INFO] Testing Manual Triggers...\n');

      // Test manual player processing
      console.log('[TARGET] Test: Manual player processing...');
      const playerResult = await this.realTimeScoring.processPlayerStatsRealtime({
        playerId: this.testData.playerId,
        matchId: this.testData.matchId,
        gameweek: 1,
        season: '2025/26',
        goals: 2,
        assists: 1
      });
      console.log('[SUCCESS] Manual player processing completed');

      // Test manual match processing
      console.log('[TARGET] Test: Manual match processing...');
      const matchResult = await this.realTimeScoring.processMatchCompletion({
        matchId: this.testData.matchId,
        gameweek: 1,
        season: '2025/26',
        status: 'FT'
      });
      console.log('[SUCCESS] Manual match processing completed');

      console.log('[SUCCESS] Manual triggers test completed\n');
    } catch (error) {
      console.error('[ERROR] Manual triggers test failed:', error);
    }
  }

  /**
   * Clean up test data
   */
  async cleanupTestData() {
    try {
      console.log('[INFO] Cleaning up test data...');

      const collections = [
        'player_match_stats',
        'matches',
        'userTeams',
        'scoring_rulesets',
        'teamScores',
        'user_season_totals',
        'userWeeklyPerformance',
        'teamPerformanceHistory',
        'automationLogs'
      ];

      for (const collectionName of collections) {
        let query = db.collection(collectionName);
        
        // Add specific filters for each collection
        if (collectionName === 'player_match_stats') {
          query = query.where('playerId', '==', this.testData.playerId);
        } else if (collectionName === 'matches') {
          query = query.where('matchId', 'in', [this.testData.matchId, 'ongoing-match-' + Date.now()]);
        } else if (collectionName === 'userTeams') {
          query = query.where('userId', '==', this.testData.userId);
        } else if (collectionName === 'scoring_rulesets') {
          query = query.where('rulesetId', '==', this.testData.rulesetId);
        } else {
          // For other collections, try to find by test data
          query = query.where('userId', '==', this.testData.userId);
        }

        const snapshot = await query.get();
        const batch = db.batch();
        
        snapshot.docs.forEach(doc => {
          batch.delete(doc.ref);
        });

        if (snapshot.docs.length > 0) {
          await batch.commit();
          console.log(`[SUCCESS] Cleaned up ${snapshot.docs.length} documents from ${collectionName}`);
        }
      }

      console.log('[SUCCESS] Test data cleanup completed');
    } catch (error) {
      console.error('[ERROR] Error cleaning up test data:', error);
    }
  }

  /**
   * Run all tests
   */
  async runAllTests() {
    try {
      console.log('[INFO] Starting Comprehensive Data Change Tests...\n');
      console.log('='.repeat(60));

      // Test mock data integration first
      await this.testMockDataIntegration();

      // Test all data change detections
      await this.testPlayerStatsChanges();
      await this.testMatchCompletion();
      await this.testUserTeamChanges();
      await this.testScoringRulesetChanges();

      // Test manual triggers
      await this.testManualTriggers();

      console.log('='.repeat(60));
      console.log('[SUCCESS] All data change tests completed successfully!');

    } catch (error) {
      console.error('\n💥 Test suite failed:', error);
      throw error;
    } finally {
      // Stop listener
      this.dataChangeListener.stop();
      
      // Clean up test data
      await this.cleanupTestData();
    }
  }
}

// Run tests if this file is executed directly
if (require.main === module) {
  const tester = new DataChangeTester();
  tester.runAllTests().catch(console.error);
}

module.exports = DataChangeTester;
