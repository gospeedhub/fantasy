const admin = require('firebase-admin');

// Initialize Firebase Admin
if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

async function checkFirestoreData() {
  console.log('🔍 Checking Firestore data...\n');

  const collections = [
    'teams', 'players', 'coaches', 'formations', 'users', 'fixtures', 'matches',
    'player_stats', 'player_match_stats', 'points', 'standings', 'leaderboard',
    'userTeams', 'transfers', 'trades', 'notifications', 'how_to_play', 'historical_stats',
    'gameweekStandings', 'teamScores', 'userWeeklyPerformance', 'weekly_player_points'
  ];

  const results = {};

  for (const collectionName of collections) {
    try {
      const snapshot = await db.collection(collectionName).get();
      results[collectionName] = snapshot.docs.length;
      console.log(`📁 ${collectionName}: ${snapshot.docs.length} documents`);
    } catch (error) {
      console.log(`[ERROR] ${collectionName}: Error - ${error.message}`);
      results[collectionName] = 'Error';
    }
  }

  console.log('\n[STATUS] Summary:');
  console.log('============');
  Object.entries(results).forEach(([collection, count]) => {
    const status = count === 'Error' ? '[ERROR]' : count > 0 ? '[SUCCESS]' : '⚠️';
    console.log(`${status} ${collection}: ${count}`);
  });

  const totalDocuments = Object.values(results)
    .filter(count => typeof count === 'number')
    .reduce((sum, count) => sum + count, 0);

  console.log(`\n🎉 Total documents: ${totalDocuments}`);
  
  return results;
}

// Run the check
if (require.main === module) {
  checkFirestoreData().catch(console.error);
}

module.exports = checkFirestoreData;
