const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Initialize Firebase Admin SDK
let db = null;
try {
  const serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');
  if (fs.existsSync(serviceAccountPath)) {
    const serviceAccount = require('./serviceAccountKey.json');
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
      projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
    });
    console.log('[SUCCESS] Firebase Admin initialized successfully');
    db = admin.firestore();
  } else {
    console.error('[ERROR] serviceAccountKey.json not found');
    process.exit(1);
  }
} catch (error) {
  console.error('[ERROR] Firebase Admin initialization failed:', error);
  process.exit(1);
}

async function debugGameweekStatus() {
  try {
    console.log('🔍 Debugging gameweek completion status...\n');
    
    // Import GameweekService
    const GameweekService = require('./services/GameweekService');
    const gameweekService = new GameweekService();
    
    // Check gameweeks 1-5
    for (let gameweek = 1; gameweek <= 5; gameweek++) {
      console.log(`\n[STATUS] Checking Gameweek ${gameweek}:`);
      
      try {
        // Get fixtures for this gameweek
        const fixtures = await gameweekService.getGameweekFixtures(gameweek, '2025/26');
        console.log(`   📋 Total fixtures: ${fixtures.length}`);
        
        if (fixtures.length > 0) {
          const completedFixtures = fixtures.filter(f => f.status === 'FT').length;
          const liveFixtures = fixtures.filter(f => f.status === 'LIVE').length;
          const scheduledFixtures = fixtures.filter(f => f.status === 'NS' || f.status === 'SCHEDULED').length;
          
          console.log(`   [SUCCESS] Completed (FT): ${completedFixtures}`);
          console.log(`   🔴 Live: ${liveFixtures}`);
          console.log(`   ⏰ Scheduled: ${scheduledFixtures}`);
          
          // Check if complete
          const isComplete = await gameweekService.isGameweekComplete(gameweek, '2025/26');
          console.log(`   🏁 Gameweek ${gameweek} is ${isComplete ? 'COMPLETE' : 'INCOMPLETE'}`);
          
          // Show fixture details
          if (fixtures.length <= 5) {
            console.log(`   📝 Fixtures:`);
            fixtures.forEach(f => {
              console.log(`      ${f.matchId}: ${f.homeTeamId} vs ${f.awayTeamId} - Status: ${f.status}`);
            });
          }
        } else {
          console.log(`   [ERROR] No fixtures found for Gameweek ${gameweek}`);
        }
        
      } catch (error) {
        console.log(`   [ERROR] Error checking Gameweek ${gameweek}: ${error.message}`);
      }
    }
    
    // Check what's in the matches collection
    console.log('\n🔍 Checking matches collection...\n');
    
    const matchesSnapshot = await db.collection('matches').limit(10).get();
    
    if (matchesSnapshot.empty) {
      console.log('[ERROR] No documents found in matches collection');
    } else {
      console.log(`[STATUS] Found ${matchesSnapshot.size} documents in matches collection:`);
      
      matchesSnapshot.forEach((doc, index) => {
        const data = doc.data();
        console.log(`   📄 Document ${index + 1}:`);
        console.log(`      ID: ${doc.id}`);
        console.log(`      Gameweek: ${data.gameweek || 'NOT SET'}`);
        console.log(`      Season: ${data.season || 'NOT SET'}`);
        console.log(`      Status: ${data.status || 'NOT SET'}`);
        console.log(`      Home Team: ${data.homeTeamId || 'NOT SET'}`);
        console.log(`      Away Team: ${data.awayTeamId || 'NOT SET'}`);
        console.log('');
      });
    }
    
    // Check current gameweek
    console.log('\n📅 Current gameweek info:');
    const currentGameweek = await gameweekService.getCurrentGameweek();
    console.log(`   Current gameweek: ${currentGameweek}`);
    
  } catch (error) {
    console.error('[ERROR] Error debugging gameweek status:', error);
  }
}

if (require.main === module) {
  debugGameweekStatus()
    .then(() => {
      console.log('\n🎉 Debug completed!');
      process.exit(0);
    })
    .catch(error => {
      console.error('💥 Debug failed:', error);
      process.exit(1);
    });
}

module.exports = { debugGameweekStatus };
