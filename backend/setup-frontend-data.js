const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Initialize Firebase Admin
if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

async function setupFrontendData() {
  console.log('[INFO] Setting up essential frontend data in Firestore...\n');

  const dataPath = path.join(__dirname, 'epl_mock_api', 'data');

  // Essential collections for frontend
  const essentialCollections = [
    { file: 'teams.json', collection: 'teams' },
    { file: 'players.json', collection: 'players' },
    { file: 'users.json', collection: 'users' },
    { file: 'formations.json', collection: 'formations' },
    { file: 'fixtures.json', collection: 'fixtures' },
    { file: 'matches_completed.json', collection: 'matches' },
    { file: 'matches_upcoming.json', collection: 'matches' },
    { file: 'standings.json', collection: 'standings' },
    { file: 'leaderboard.json', collection: 'leaderboard' },
    { file: 'user_teams.json', collection: 'userTeams' },
    { file: 'notifications.json', collection: 'notifications' },
    { file: 'how_to_play.json', collection: 'how_to_play' }
  ];

  let totalLoaded = 0;

  for (const { file, collection } of essentialCollections) {
    try {
      console.log(`[STATUS] Loading ${collection} from ${file}...`);
      
      const filePath = path.join(dataPath, file);
      const data = JSON.parse(fs.readFileSync(filePath, 'utf8'));
      
      if (data.length === 0) {
        console.log(`[WARNING] No data in ${file}`);
        continue;
      }

      const batch = db.batch();
      data.forEach((item, index) => {
        const docId = item.id || item.userId || `${collection}_${index}`;
        const docRef = db.collection(collection).doc(docId.toString());
        
        // Add metadata
        const docData = {
          ...item,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        };

        // Special handling for matches
        if (collection === 'matches') {
          if (file === 'matches_completed.json') {
            docData.status = 'FT'; // Full Time
          } else if (file === 'matches_upcoming.json') {
            docData.status = 'NS'; // Not Started
          }
        }

        batch.set(docRef, docData);
      });
      
      await batch.commit();
      console.log(`[SUCCESS] Loaded ${data.length} documents to ${collection}`);
      totalLoaded += data.length;
      
    } catch (error) {
      console.error(`[ERROR] Error loading ${collection}:`, error.message);
    }
  }

  console.log(`\n[SUCCESS] Setup completed! Loaded ${totalLoaded} documents total.`);
  console.log('\n[INFO] Frontend can now fetch data directly from these Firestore collections:');
  console.log('   [SUCCESS] teams - Team information');
  console.log('   [SUCCESS] players - Player data');
  console.log('   [SUCCESS] users - User profiles');
  console.log('   [SUCCESS] formations - Available formations');
  console.log('   [SUCCESS] fixtures - Match fixtures');
  console.log('   [SUCCESS] matches - Match results and upcoming games');
  console.log('   [SUCCESS] standings - League standings');
  console.log('   [SUCCESS] leaderboard - Fantasy leaderboard');
  console.log('   [SUCCESS] userTeams - User fantasy teams');
  console.log('   [SUCCESS] notifications - User notifications');
  console.log('   [SUCCESS] how_to_play - Game instructions');
  
  console.log('\n🔧 Next steps:');
  console.log('   1. Update frontend to fetch from Firestore instead of backend API');
  console.log('   2. Use Firestore SDK in Flutter/Dart');
  console.log('   3. Set up real-time listeners for live updates');
  console.log('   4. Configure Firestore security rules');
}

// Run the setup
if (require.main === module) {
  setupFrontendData().catch(console.error);
}

module.exports = setupFrontendData;
