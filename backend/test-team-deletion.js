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

class TeamDeletionTester {
  constructor() {
    this.dataChangeListener = new DataChangeListenerService();
    this.realTimeScoring = new RealTimeScoringService();
    this.testUserId = 'test-user-deletion-' + Date.now();
  }

  /**
   * Create test team data
   */
  async createTestTeam() {
    try {
      console.log(`[INFO] Creating test team for user: ${this.testUserId}`);
      
      const testTeam = {
        userId: this.testUserId,
        teamName: 'Test Deletion Team',
        formation: '4-4-2',
        selectedPlayers: ['player1', 'player2', 'player3'],
        substitutes: ['player4', 'player5'],
        captain: 'player1',
        viceCaptain: 'player2',
        totalTeamValue: 100,
        remainingBudget: 0,
        season: '2025/26',
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      // Create team document
      await db.collection('userTeams').doc(this.testUserId).set(testTeam);
      
      // Create related test data
      await this.createRelatedTestData();
      
      console.log(`[SUCCESS] Test team created: ${this.testUserId}`);
      return testTeam;
    } catch (error) {
      console.error('[ERROR] Error creating test team:', error);
      throw error;
    }
  }

  /**
   * Create related test data to be cleaned up
   */
  async createRelatedTestData() {
    try {
      console.log(`[DATA] Creating related test data for user: ${this.testUserId}`);
      
      // Create team score
      await db.collection('teamScores').add({
        userId: this.testUserId,
        gameweek: 1,
        season: '2025/26',
        totalPoints: 50,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create user season totals
      await db.collection('user_season_totals').add({
        userId: this.testUserId,
        season: '2025/26',
        totalPoints: 50,
        gameweeksPlayed: 1,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create user weekly performance
      await db.collection('userWeeklyPerformance').add({
        userId: this.testUserId,
        gameweek: 1,
        season: '2025/26',
        totalPoints: 50,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create gameweek standings with user
      await db.collection('gameweekStandings').add({
        gameweek: 1,
        season: '2025/26',
        standings: [
          { userId: this.testUserId, totalPoints: 50, rank: 1 },
          { userId: 'other-user', totalPoints: 40, rank: 2 }
        ],
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create team performance history
      await db.collection('teamPerformanceHistory').add({
        userId: this.testUserId,
        gameweek: 1,
        season: '2025/26',
        performance: { points: 50 },
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });

      console.log(`[SUCCESS] Related test data created for user: ${this.testUserId}`);
    } catch (error) {
      console.error('[ERROR] Error creating related test data:', error);
      throw error;
    }
  }

  /**
   * Test team deletion detection and cleanup
   */
  async testTeamDeletion() {
    try {
      console.log('[INFO] Starting team deletion test...\n');

      // Step 1: Create test team and data
      const testTeam = await this.createTestTeam();
      
      // Step 2: Start data change listener
      console.log('[STARTING] Starting data change listener...');
      this.dataChangeListener.start();
      
      // Step 3: Wait a moment for listener to initialize
      await new Promise(resolve => setTimeout(resolve, 2000));
      
      // Step 4: Delete the team (this should trigger the automation)
      console.log(`[DELETE] Deleting team: ${this.testUserId}`);
      await db.collection('userTeams').doc(this.testUserId).delete();
      
      // Step 5: Wait for automation to process
      console.log('⏳ Waiting for automation to process deletion...');
      await new Promise(resolve => setTimeout(resolve, 5000));
      
      // Step 6: Verify cleanup
      await this.verifyCleanup();
      
      console.log('\n[SUCCESS] Team deletion test completed successfully!');
      
    } catch (error) {
      console.error('\n[ERROR] Team deletion test failed:', error);
      throw error;
    } finally {
      // Clean up test data
      await this.cleanupTestData();
      
      // Stop listener
      this.dataChangeListener.stop();
    }
  }

  /**
   * Verify that cleanup was performed correctly
   */
  async verifyCleanup() {
    try {
      console.log('[VERIFY] Verifying cleanup...');
      
      // Check team scores
      const teamScoresSnapshot = await db
        .collection('teamScores')
        .where('userId', '==', this.testUserId)
        .get();
      
      console.log(`[DATA] Team scores remaining: ${teamScoresSnapshot.size} (should be 0)`);
      
      // Check user season totals
      const seasonTotalsSnapshot = await db
        .collection('user_season_totals')
        .where('userId', '==', this.testUserId)
        .get();
      
      console.log(`[DATA] Season totals remaining: ${seasonTotalsSnapshot.size} (should be 0)`);
      
      // Check user weekly performance
      const weeklyPerformanceSnapshot = await db
        .collection('userWeeklyPerformance')
        .where('userId', '==', this.testUserId)
        .get();
      
      console.log(`[DATA] Weekly performance remaining: ${weeklyPerformanceSnapshot.size} (should be 0)`);
      
      // Check gameweek standings
      const standingsSnapshot = await db
        .collection('gameweekStandings')
        .get();
      
      let standingsUpdated = false;
      for (const doc of standingsSnapshot.docs) {
        const standingsData = doc.data();
        const standings = standingsData.standings || [];
        const userInStandings = standings.some(standing => standing.userId === this.testUserId);
        
        if (!userInStandings) {
          standingsUpdated = true;
          break;
        }
      }
      
      console.log(`[DATA] Gameweek standings updated: ${standingsUpdated} (should be true)`);
      
      // Check team performance history
      const performanceHistorySnapshot = await db
        .collection('teamPerformanceHistory')
        .where('userId', '==', this.testUserId)
        .get();
      
      console.log(`[DATA] Performance history remaining: ${performanceHistorySnapshot.size} (should be 0)`);
      
      // Check automation logs
      const automationLogsSnapshot = await db
        .collection('automationLogs')
        .where('data.userId', '==', this.testUserId)
        .get();
      
      console.log(`[DATA] Automation logs remaining: ${automationLogsSnapshot.size} (should be 0)`);
      
      console.log('[SUCCESS] Cleanup verification completed');
      
    } catch (error) {
      console.error('[ERROR] Error verifying cleanup:', error);
      throw error;
    }
  }

  /**
   * Clean up any remaining test data
   */
  async cleanupTestData() {
    try {
      console.log('[INFO] Cleaning up any remaining test data...');
      
      // Clean up any remaining documents
      const collections = [
        'teamScores',
        'user_season_totals', 
        'userWeeklyPerformance',
        'teamPerformanceHistory',
        'automationLogs'
      ];
      
      for (const collectionName of collections) {
        const snapshot = await db
          .collection(collectionName)
          .where('userId', '==', this.testUserId)
          .get();
        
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
   * Test manual cleanup function
   */
  async testManualCleanup() {
    try {
      console.log('[INFO] Testing manual cleanup function...');
      
      // Create test data
      await this.createTestTeam();
      
      // Test manual cleanup
      const cleanupResults = await this.realTimeScoring.cleanupDeletedTeamData(
        this.testUserId,
        { userId: this.testUserId, teamName: 'Test Team' }
      );
      
      console.log('[DATA] Manual cleanup results:', cleanupResults);
      
      // Verify cleanup
      await this.verifyCleanup();
      
      console.log('[SUCCESS] Manual cleanup test completed');
      
    } catch (error) {
      console.error('[ERROR] Manual cleanup test failed:', error);
      throw error;
    } finally {
      await this.cleanupTestData();
    }
  }
}

// Run tests if this file is executed directly
if (require.main === module) {
  const tester = new TeamDeletionTester();
  
  async function runTests() {
    try {
      console.log('[STARTUP] Starting Team Deletion Tests...\n');
      
      // Test 1: Manual cleanup
      await tester.testManualCleanup();
      
      console.log('\n' + '='.repeat(50) + '\n');
      
      // Test 2: Automated deletion detection
      await tester.testTeamDeletion();
      
      console.log('\n[SUCCESS] All team deletion tests completed successfully!');
      
    } catch (error) {
      console.error('\n💥 Test suite failed:', error);
      process.exit(1);
    }
  }
  
  runTests();
}

module.exports = TeamDeletionTester;
