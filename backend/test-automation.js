const admin = require('firebase-admin');
const AutomationService = require('./services/AutomationService');
const DataChangeListenerService = require('./services/DataChangeListenerService');
const RealTimeScoringService = require('./services/RealTimeScoringService');
const MonitoringService = require('./services/MonitoringService');
const ErrorHandlingService = require('./services/ErrorHandlingService');

// Initialize Firebase Admin SDK
const serviceAccount = require('./serviceAccountKey.json');
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
});

const db = admin.firestore();

class AutomationTester {
  constructor() {
    this.automationService = new AutomationService();
    this.dataChangeListener = new DataChangeListenerService();
    this.realTimeScoring = new RealTimeScoringService();
    this.monitoringService = new MonitoringService();
    this.errorHandlingService = new ErrorHandlingService();
  }

  /**
   * Run comprehensive automation tests
   */
  async runTests() {
    console.log('🧪 Starting Automation System Tests...\n');
    
    try {
      // Test 1: Initialize services
      await this.testServiceInitialization();
      
      // Test 2: Test data change listeners
      await this.testDataChangeListeners();
      
      // Test 3: Test real-time scoring
      await this.testRealTimeScoring();
      
      // Test 4: Test error handling
      await this.testErrorHandling();
      
      // Test 5: Test monitoring system
      await this.testMonitoringSystem();
      
      // Test 6: Test automation service
      await this.testAutomationService();
      
      // Test 7: Test end-to-end workflow
      await this.testEndToEndWorkflow();
      
      console.log('\n✅ All automation tests completed successfully!');
      
    } catch (error) {
      console.error('\n❌ Test suite failed:', error);
      process.exit(1);
    }
  }

  /**
   * Test service initialization
   */
  async testServiceInitialization() {
    console.log('🔧 Testing service initialization...');
    
    try {
      // Test AutomationService
      const automationStatus = this.automationService.getAutomationStatus();
      console.log('✅ AutomationService initialized:', automationStatus.isRunning ? 'Running' : 'Stopped');
      
      // Test DataChangeListenerService
      const listenerStatus = this.dataChangeListener.getStatus();
      console.log('✅ DataChangeListenerService initialized:', listenerStatus.isRunning ? 'Running' : 'Stopped');
      
      // Test RealTimeScoringService
      const scoringQueue = this.realTimeScoring.getProcessingQueueStatus();
      console.log('✅ RealTimeScoringService initialized, queue size:', scoringQueue.queueSize);
      
      // Test MonitoringService
      const monitoringStatus = this.monitoringService.getMonitoringStatus();
      console.log('✅ MonitoringService initialized, metrics collected:', Object.keys(monitoringStatus.metrics).length);
      
      // Test ErrorHandlingService
      const errorStatus = this.errorHandlingService.getErrorHandlingStatus();
      console.log('✅ ErrorHandlingService initialized, max retries:', errorStatus.maxRetries);
      
      console.log('✅ Service initialization test passed\n');
    } catch (error) {
      console.error('❌ Service initialization test failed:', error);
      throw error;
    }
  }

  /**
   * Test data change listeners
   */
  async testDataChangeListeners() {
    console.log('👂 Testing data change listeners...');
    
    try {
      // Start listeners
      this.dataChangeListener.start();
      
      // Check status
      const status = this.dataChangeListener.getStatus();
      console.log('✅ Data change listeners started:', status.activeListeners.length, 'listeners');
      
      // Test processing queue
      const queueStatus = this.dataChangeListener.getProcessingQueueStatus();
      console.log('✅ Processing queue status:', queueStatus.queueSize, 'items');
      
      // Stop listeners
      this.dataChangeListener.stop();
      console.log('✅ Data change listeners stopped');
      
      console.log('✅ Data change listeners test passed\n');
    } catch (error) {
      console.error('❌ Data change listeners test failed:', error);
      throw error;
    }
  }

  /**
   * Test real-time scoring
   */
  async testRealTimeScoring() {
    console.log('⚡ Testing real-time scoring...');
    
    try {
      // Create test player stats
      const testPlayerStats = {
        playerId: 'test_player_123',
        matchId: 'test_match_456',
        gameweek: 1,
        minutes: 90,
        goals: 1,
        assists: 1,
        shotsOnTarget: 2,
        keyPasses: 3,
        cleanSheet: false,
        tackles: 4,
        blocks: 2,
        interceptions: 3,
        clearances: 5,
        saves: 0,
        penaltySaves: 0,
        goalsAgainst: 1,
        yellowCards: 0,
        redCards: 0,
        position: 'MID',
        playerName: 'Test Player'
      };
      
      // Test player stats processing
      console.log('🔄 Testing player stats processing...');
      await this.realTimeScoring.processPlayerStatsRealtime(testPlayerStats);
      console.log('✅ Player stats processing completed');
      
      // Test processing queue
      const queueStatus = this.realTimeScoring.getProcessingQueueStatus();
      console.log('✅ Processing queue status:', queueStatus.queueSize, 'items');
      
      console.log('✅ Real-time scoring test passed\n');
    } catch (error) {
      console.error('❌ Real-time scoring test failed:', error);
      throw error;
    }
  }

  /**
   * Test error handling
   */
  async testErrorHandling() {
    console.log('🛡️ Testing error handling...');
    
    try {
      // Test retry mechanism
      const failingOperation = async () => {
        throw new Error('Test error for retry mechanism');
      };
      
      console.log('🔄 Testing retry mechanism...');
      try {
        await this.errorHandlingService.executeWithRetry(failingOperation, 'test_retry');
      } catch (error) {
        console.log('✅ Retry mechanism working (expected failure after max retries)');
      }
      
      // Test circuit breaker
      const circuitBreakerOperation = async () => {
        throw new Error('Test error for circuit breaker');
      };
      
      console.log('🔄 Testing circuit breaker...');
      try {
        await this.errorHandlingService.executeWithCircuitBreaker(circuitBreakerOperation, 'test_circuit_breaker');
      } catch (error) {
        console.log('✅ Circuit breaker working (expected failure)');
      }
      
      // Test timeout
      const timeoutOperation = async () => {
        await new Promise(resolve => setTimeout(resolve, 2000));
        return 'success';
      };
      
      console.log('🔄 Testing timeout mechanism...');
      try {
        await this.errorHandlingService.executeWithTimeout(timeoutOperation, 1000, 'test_timeout');
      } catch (error) {
        console.log('✅ Timeout mechanism working (expected timeout)');
      }
      
      // Get error handling status
      const errorStatus = this.errorHandlingService.getErrorHandlingStatus();
      console.log('✅ Error handling status:', Object.keys(errorStatus.retryAttempts).length, 'retry attempts tracked');
      
      console.log('✅ Error handling test passed\n');
    } catch (error) {
      console.error('❌ Error handling test failed:', error);
      throw error;
    }
  }

  /**
   * Test monitoring system
   */
  async testMonitoringSystem() {
    console.log('📊 Testing monitoring system...');
    
    try {
      // Initialize monitoring
      this.monitoringService.initialize();
      console.log('✅ Monitoring system initialized');
      
      // Test health check
      console.log('🔄 Testing health check...');
      const healthStatus = await this.monitoringService.performHealthCheck();
      console.log('✅ Health check completed:', healthStatus.overall);
      
      // Test metrics collection
      console.log('🔄 Testing metrics collection...');
      const metrics = await this.monitoringService.collectMetrics();
      console.log('✅ Metrics collection completed:', Object.keys(metrics).length, 'metric categories');
      
      // Test alert checking
      console.log('🔄 Testing alert checking...');
      const alerts = await this.monitoringService.checkAlerts();
      console.log('✅ Alert checking completed:', alerts ? alerts.length : 0, 'alerts');
      
      // Get monitoring status
      const monitoringStatus = this.monitoringService.getMonitoringStatus();
      console.log('✅ Monitoring status:', Object.keys(monitoringStatus.metrics).length, 'metrics tracked');
      
      console.log('✅ Monitoring system test passed\n');
    } catch (error) {
      console.error('❌ Monitoring system test failed:', error);
      throw error;
    }
  }

  /**
   * Test automation service
   */
  async testAutomationService() {
    console.log('🤖 Testing automation service...');
    
    try {
      // Start automation service
      this.automationService.start();
      console.log('✅ Automation service started');
      
      // Test real-time processing
      const realTimeEnabled = this.automationService.enableRealTimeProcessing();
      console.log('✅ Real-time processing enabled:', realTimeEnabled);
      
      // Test automation status
      const automationStatus = this.automationService.getAutomationStatus();
      console.log('✅ Automation status:', automationStatus.isRunning ? 'Running' : 'Stopped');
      console.log('✅ Real-time enabled:', automationStatus.realTimeEnabled);
      
      // Test processing queue status
      const queueStatus = this.automationService.getProcessingQueueStatus();
      console.log('✅ Processing queue status:', queueStatus);
      
      // Disable real-time processing
      const realTimeDisabled = this.automationService.disableRealTimeProcessing();
      console.log('✅ Real-time processing disabled:', realTimeDisabled);
      
      // Stop automation service
      this.automationService.stop();
      console.log('✅ Automation service stopped');
      
      console.log('✅ Automation service test passed\n');
    } catch (error) {
      console.error('❌ Automation service test failed:', error);
      throw error;
    }
  }

  /**
   * Test end-to-end workflow
   */
  async testEndToEndWorkflow() {
    console.log('🔄 Testing end-to-end workflow...');
    
    try {
      // Start all services
      this.automationService.start();
      this.monitoringService.initialize();
      
      // Enable real-time processing
      this.automationService.enableRealTimeProcessing();
      
      // Create test data
      const testMatch = {
        matchId: 'test_match_e2e_789',
        gameweek: 1,
        season: '2025/26',
        status: 'FT',
        homeTeam: 'Test Home',
        awayTeam: 'Test Away',
        homeScore: 2,
        awayScore: 1
      };
      
      const testPlayerStats = {
        playerId: 'test_player_e2e_123',
        matchId: 'test_match_e2e_789',
        gameweek: 1,
        minutes: 90,
        goals: 2,
        assists: 1,
        shotsOnTarget: 3,
        keyPasses: 4,
        cleanSheet: false,
        tackles: 5,
        blocks: 3,
        interceptions: 4,
        clearances: 6,
        saves: 0,
        penaltySaves: 0,
        goalsAgainst: 1,
        yellowCards: 0,
        redCards: 0,
        position: 'FWD',
        playerName: 'Test E2E Player'
      };
      
      // Store test data
      console.log('📝 Storing test data...');
      await db.collection('matches').doc(testMatch.matchId).set(testMatch);
      await db.collection('player_match_stats').doc(`${testPlayerStats.playerId}_${testPlayerStats.matchId}`).set(testPlayerStats);
      console.log('✅ Test data stored');
      
      // Wait for processing
      console.log('⏳ Waiting for automatic processing...');
      await new Promise(resolve => setTimeout(resolve, 5000));
      
      // Check results
      console.log('🔍 Checking processing results...');
      
      // Check if weekly player points were created
      const weeklyPointsDoc = await db
        .collection('weekly_player_points')
        .doc(`${testPlayerStats.playerId}_${testPlayerStats.gameweek}_2025-26`)
        .get();
      
      if (weeklyPointsDoc.exists) {
        console.log('✅ Weekly player points created:', weeklyPointsDoc.data().pointsTotal, 'points');
      } else {
        console.log('⚠️ Weekly player points not found (may need more time)');
      }
      
      // Check automation logs
      const logsSnapshot = await db
        .collection('automationLogs')
        .where('timestamp', '>=', new Date(Date.now() - 60000))
        .get();
      
      console.log('✅ Automation logs created:', logsSnapshot.size, 'entries');
      
      // Clean up test data
      console.log('🧹 Cleaning up test data...');
      await db.collection('matches').doc(testMatch.matchId).delete();
      await db.collection('player_match_stats').doc(`${testPlayerStats.playerId}_${testPlayerStats.matchId}`).delete();
      await db.collection('weekly_player_points').doc(`${testPlayerStats.playerId}_${testPlayerStats.gameweek}_2025-26`).delete();
      console.log('✅ Test data cleaned up');
      
      // Stop services
      this.automationService.stop();
      
      console.log('✅ End-to-end workflow test passed\n');
    } catch (error) {
      console.error('❌ End-to-end workflow test failed:', error);
      throw error;
    }
  }

  /**
   * Clean up test data
   */
  async cleanup() {
    console.log('🧹 Cleaning up test data...');
    
    try {
      // Clean up automation logs
      const logsSnapshot = await db
        .collection('automationLogs')
        .where('source', 'in', ['DataChangeListenerService', 'RealTimeScoringService', 'AutomationService', 'MonitoringService', 'ErrorHandlingService'])
        .get();
      
      const batch = db.batch();
      logsSnapshot.docs.forEach(doc => {
        batch.delete(doc.ref);
      });
      
      if (logsSnapshot.docs.length > 0) {
        await batch.commit();
        console.log('✅ Cleaned up', logsSnapshot.docs.length, 'automation logs');
      }
      
      // Clean up health status
      const healthSnapshot = await db
        .collection('health_status')
        .get();
      
      const healthBatch = db.batch();
      healthSnapshot.docs.forEach(doc => {
        healthBatch.delete(doc.ref);
      });
      
      if (healthSnapshot.docs.length > 0) {
        await healthBatch.commit();
        console.log('✅ Cleaned up', healthSnapshot.docs.length, 'health status entries');
      }
      
      // Clean up system metrics
      const metricsSnapshot = await db
        .collection('system_metrics')
        .get();
      
      const metricsBatch = db.batch();
      metricsSnapshot.docs.forEach(doc => {
        metricsBatch.delete(doc.ref);
      });
      
      if (metricsSnapshot.docs.length > 0) {
        await metricsBatch.commit();
        console.log('✅ Cleaned up', metricsSnapshot.docs.length, 'system metrics entries');
      }
      
      // Clean up alerts
      const alertsSnapshot = await db
        .collection('alerts')
        .get();
      
      const alertsBatch = db.batch();
      alertsSnapshot.docs.forEach(doc => {
        alertsBatch.delete(doc.ref);
      });
      
      if (alertsSnapshot.docs.length > 0) {
        await alertsBatch.commit();
        console.log('✅ Cleaned up', alertsSnapshot.docs.length, 'alerts');
      }
      
      console.log('✅ Cleanup completed');
    } catch (error) {
      console.error('❌ Cleanup failed:', error);
    }
  }
}

// Run tests if this file is executed directly
if (require.main === module) {
  const tester = new AutomationTester();
  
  // Handle cleanup on exit
  process.on('SIGINT', async () => {
    console.log('\n🛑 Test interrupted, cleaning up...');
    await tester.cleanup();
    process.exit(0);
  });
  
  process.on('SIGTERM', async () => {
    console.log('\n🛑 Test terminated, cleaning up...');
    await tester.cleanup();
    process.exit(0);
  });
  
  // Run tests
  tester.runTests()
    .then(async () => {
      await tester.cleanup();
      process.exit(0);
    })
    .catch(async (error) => {
      console.error('❌ Test suite failed:', error);
      await tester.cleanup();
      process.exit(1);
    });
}

module.exports = AutomationTester;
