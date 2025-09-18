const admin = require('firebase-admin');
const path = require('path');
const fs = require('fs');
const RealTimeScoringService = require('./services/RealTimeScoringService');

let db = null;
try {
  const serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');
  if (fs.existsSync(serviceAccountPath)) {
    const serviceAccount = require('./serviceAccountKey.json');
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
      projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
    });
    console.log('[SUCCESS] Firebase Admin initialized successfully with service account');
    db = admin.firestore();
  } else {
    console.error('[ERROR] serviceAccountKey.json not found. Please ensure the file exists in the backend directory.');
    process.exit(1);
  }
} catch (error) {
  console.error('[ERROR] Firebase Admin initialization failed:', error);
  process.exit(1);
}

async function testSeasonalRankings() {
  try {
    console.log('[SUCCESS] Testing Seasonal Rankings Implementation\n');
    
    const realTimeScoringService = new RealTimeScoringService();
    
    // Test 1: Calculate seasonal rankings
    console.log('[STATUS] Test 1: Calculating seasonal rankings...');
    const result = await realTimeScoringService.calculateSeasonalRankings('2025/26');
    
    if (result.success) {
      console.log('[SUCCESS] Seasonal rankings calculated successfully!');
      console.log(`📈 Total participants: ${result.data.totalParticipants}`);
      console.log(`[STATUS] Average points: ${result.data.averagePoints}`);
      console.log(`[TARGET] Processed: ${result.data.processedCount}, Errors: ${result.data.errorCount}`);
      
      // Show top 5 rankings
      console.log('\n[SUCCESS] Top 5 Rankings:');
      result.data.rankings.slice(0, 5).forEach((ranking, index) => {
        console.log(`${index + 1}. ${ranking.userDisplayName} (${ranking.teamName}): ${ranking.totalSeasonPoints} points (avg: ${ranking.averagePoints})`);
      });
    } else {
      console.log('[ERROR] Failed to calculate seasonal rankings:', result.error);
    }
    
    // Test 2: Check if seasonal rankings are stored in Firestore
    console.log('\n[STATUS] Test 2: Checking Firestore storage...');
    const rankingsDoc = await db.collection('seasonalRankings').doc('2025-26').get();
    
    if (rankingsDoc.exists) {
      const rankingsData = rankingsDoc.data();
      console.log('[SUCCESS] Seasonal rankings found in Firestore!');
      console.log(`📈 Document ID: ${rankingsDoc.id}`);
      console.log(`[STATUS] Total participants: ${rankingsData.totalParticipants}`);
      console.log(`📅 Last updated: ${rankingsData.lastUpdated?.toDate()}`);
    } else {
      console.log('[ERROR] Seasonal rankings not found in Firestore');
    }
    
    // Test 3: Test 5-step process for a gameweek
    console.log('\n[TARGET] Test 3: Testing 5-step process for Gameweek 1...');
    const processResult = await realTimeScoringService.processAllPlayersForGameweek(1, '2025/26');
    
    if (processResult.success) {
      console.log('[SUCCESS] 5-step process completed successfully!');
      console.log(`[STATUS] Total players: ${processResult.data.totalPlayers}`);
      console.log(`[SUCCESS] Successful: ${processResult.data.successCount}`);
      console.log(`[ERROR] Errors: ${processResult.data.errorCount}`);
    } else {
      console.log('[ERROR] 5-step process failed:', processResult.error);
    }
    
    console.log('\n[SUCCESS] Seasonal Rankings Test Completed!');
    
  } catch (error) {
    console.error('[ERROR] Test failed:', error);
  } finally {
    process.exit(0);
  }
}

if (require.main === module) {
  testSeasonalRankings().catch(console.error);
}
