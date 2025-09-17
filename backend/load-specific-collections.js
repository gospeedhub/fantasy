const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Initialize Firebase Admin SDK
let db = null;
try {
  // Check if service account key exists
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

class SelectiveDataLoader {
  constructor() {
    this.dataPath = path.join(__dirname, 'epl_mock_api', 'data');
  }

  /**
   * Load specific collections
   */
  async loadCollections(collections) {
    console.log(`🚀 Loading specific collections: ${collections.join(', ')}\n`);

    for (const collectionName of collections) {
      try {
        await this.loadCollection(collectionName);
      } catch (error) {
        console.error(`[ERROR] Error loading ${collectionName}:`, error.message);
      }
    }

    console.log('\n[SUCCESS] Selected collections loaded successfully!');
  }

  /**
   * Load a specific collection
   */
  async loadCollection(collectionName) {
    const filename = this.getFilenameForCollection(collectionName);
    if (!filename) {
      console.log(`⚠️ No data file found for collection: ${collectionName}`);
      return;
    }

    console.log(`[STATUS] Loading ${collectionName} from ${filename}...`);
    const data = await this.loadJsonData(filename);
    
    if (data.length === 0) {
      console.log(`⚠️ No data found in ${filename}`);
      return;
    }

    console.log(`📋 Processing ${data.length} documents in batches...`);
    
    // Process in batches of 400 (under Firestore's 500 limit for safety)
    const batchSize = 400;
    let processedCount = 0;
    
    for (let i = 0; i < data.length; i += batchSize) {
      const batch = db.batch();
      const batchData = data.slice(i, i + batchSize);
      
      batchData.forEach((item, index) => {
        const docId = item.id || item.userId || `${collectionName}_${i + index}`;
        const docRef = db.collection(collectionName).doc(docId.toString());
        batch.set(docRef, {
          ...item,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });
      });
      
      try {
        await batch.commit();
        processedCount += batchData.length;
        console.log(`[SUCCESS] Processed batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(data.length / batchSize)} (${processedCount}/${data.length} documents)`);
        
        // Add a small delay between batches to avoid overwhelming Firestore
        if (i + batchSize < data.length) {
          await new Promise(resolve => setTimeout(resolve, 100));
        }
      } catch (error) {
        console.error(`[ERROR] Error processing batch ${Math.floor(i / batchSize) + 1}:`, error.message);
        throw error;
      }
    }
    
    console.log(`[SUCCESS] Successfully loaded ${processedCount} documents to ${collectionName}`);
  }

  /**
   * Get filename for collection
   */
  getFilenameForCollection(collectionName) {
    const mapping = {
      'teams': 'teams.json',
      'players': 'players.json',
      'coaches': 'coaches.json',
      'formations': 'formations.json',
      'users': 'users.json',
      'fixtures': 'fixtures.json',
      'matches': 'matches_completed.json', // or matches_upcoming.json
      'player_stats': 'player_stats.json',
      'player_match_stats': 'player_match_stats.json',
      'points': 'points.json',
      'standings': 'standings.json',
      'leaderboard': 'leaderboard.json',
      'userTeams': 'user_teams.json',
      'transfers': 'transfers.json',
      'trades': 'trades.json',
      'notifications': 'notifications.json',
      'how_to_play': 'how_to_play.json',
      'historical_stats': 'historical_stats.json'
    };

    return mapping[collectionName];
  }

  /**
   * Load JSON data from file
   */
  async loadJsonData(filename) {
    try {
      const filePath = path.join(this.dataPath, filename);
      const data = fs.readFileSync(filePath, 'utf8');
      return JSON.parse(data);
    } catch (error) {
      console.error(`[ERROR] Error loading ${filename}:`, error.message);
      return [];
    }
  }

  /**
   * Load player match stats for a specific gameweek
   */
  async loadPlayerMatchStatsForGameweek(gameweek) {
    console.log(`[STATUS] Loading player match stats for gameweek ${gameweek}...`);
    
    const filename = 'player_match_stats.json';
    const allData = await this.loadJsonData(filename);
    
    if (allData.length === 0) {
      console.log(`⚠️ No data found in ${filename}`);
      return;
    }
    
    // Filter data for specific gameweek
    const gameweekData = allData.filter(item => item.gameweek === gameweek);
    
    if (gameweekData.length === 0) {
      console.log(`⚠️ No data found for gameweek ${gameweek}`);
      return;
    }
    
    console.log(`📋 Processing ${gameweekData.length} documents for gameweek ${gameweek}...`);
    
    // Process in batches
    const batchSize = 400;
    let processedCount = 0;
    
    for (let i = 0; i < gameweekData.length; i += batchSize) {
      const batch = db.batch();
      const batchData = gameweekData.slice(i, i + batchSize);
      
      batchData.forEach((item, index) => {
        // Use composite key: playerId_matchId
        const docId = `${item.playerId}_${item.matchId}`;
        const docRef = db.collection('player_match_stats').doc(docId);
        batch.set(docRef, {
          ...item,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });
      });
      
      try {
        await batch.commit();
        processedCount += batchData.length;
        console.log(`[SUCCESS] Processed batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(gameweekData.length / batchSize)} (${processedCount}/${gameweekData.length} documents)`);
        
        if (i + batchSize < gameweekData.length) {
          await new Promise(resolve => setTimeout(resolve, 100));
        }
      } catch (error) {
        console.error(`[ERROR] Error processing batch ${Math.floor(i / batchSize) + 1}:`, error.message);
        throw error;
      }
    }
    
    console.log(`[SUCCESS] Successfully loaded ${processedCount} player match stats for gameweek ${gameweek}`);
  }

  /**
   * Clear player match stats for a specific gameweek
   */
  async clearPlayerMatchStatsForGameweek(gameweek) {
    console.log(`🗑️ Clearing player match stats for gameweek ${gameweek}...`);
    
    const snapshot = await db.collection('player_match_stats')
      .where('gameweek', '==', gameweek)
      .get();
    
    if (snapshot.docs.length === 0) {
      console.log(`ℹ️ No player match stats found for gameweek ${gameweek}`);
      return;
    }
    
    console.log(`📋 Deleting ${snapshot.docs.length} documents for gameweek ${gameweek}...`);
    
    const batchSize = 400;
    let deletedCount = 0;
    
    for (let i = 0; i < snapshot.docs.length; i += batchSize) {
      const batch = db.batch();
      const batchDocs = snapshot.docs.slice(i, i + batchSize);
      
      batchDocs.forEach(doc => {
        batch.delete(doc.ref);
      });
      
      await batch.commit();
      deletedCount += batchDocs.length;
      console.log(`🗑️ Deleted batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(snapshot.docs.length / batchSize)} (${deletedCount}/${snapshot.docs.length} documents)`);
      
      if (i + batchSize < snapshot.docs.length) {
        await new Promise(resolve => setTimeout(resolve, 100));
      }
    }
    
    console.log(`[SUCCESS] Cleared ${deletedCount} player match stats for gameweek ${gameweek}`);
  }

  /**
   * Clear specific collections
   */
  async clearCollections(collections) {
    console.log(`🗑️ Clearing collections: ${collections.join(', ')}\n`);

    for (const collectionName of collections) {
      try {
        console.log(`🗑️ Clearing ${collectionName}...`);
        const snapshot = await db.collection(collectionName).get();
        
        if (snapshot.docs.length === 0) {
          console.log(`ℹ️ Collection ${collectionName} is already empty`);
          continue;
        }

        console.log(`📋 Deleting ${snapshot.docs.length} documents in batches...`);
        
        // Process deletions in batches of 400
        const batchSize = 400;
        let deletedCount = 0;
        
        for (let i = 0; i < snapshot.docs.length; i += batchSize) {
          const batch = db.batch();
          const batchDocs = snapshot.docs.slice(i, i + batchSize);
          
          batchDocs.forEach(doc => {
            batch.delete(doc.ref);
          });
          
          await batch.commit();
          deletedCount += batchDocs.length;
          console.log(`🗑️ Deleted batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(snapshot.docs.length / batchSize)} (${deletedCount}/${snapshot.docs.length} documents)`);
          
          // Add a small delay between batches
          if (i + batchSize < snapshot.docs.length) {
            await new Promise(resolve => setTimeout(resolve, 100));
          }
        }
        
        console.log(`[SUCCESS] Cleared ${deletedCount} documents from ${collectionName}`);
      } catch (error) {
        console.error(`[ERROR] Error clearing ${collectionName}:`, error.message);
      }
    }
    
    console.log('[SUCCESS] Selected collections cleared');
  }
}

// Main execution
async function main() {
  const loader = new SelectiveDataLoader();
  const args = process.argv.slice(2);
  
  if (args.length === 0) {
    console.log('Usage:');
    console.log('  node load-specific-collections.js teams players users');
    console.log('  node load-specific-collections.js --clear teams players');
    console.log('  node load-specific-collections.js --all');
    console.log('  node load-specific-collections.js --gameweek 6');
    console.log('  node load-specific-collections.js --clear-gameweek 6');
    console.log('\nAvailable collections:');
    console.log('  teams, players, coaches, formations, users, fixtures, matches');
    console.log('  player_stats, player_match_stats, points, standings, leaderboard');
    console.log('  userTeams, transfers, trades, notifications, how_to_play, historical_stats');
    console.log('\nSpecial commands:');
    console.log('  --gameweek <number>      Load player match stats for specific gameweek');
    console.log('  --clear-gameweek <number> Clear player match stats for specific gameweek');
    return;
  }

  if (args.includes('--gameweek')) {
    const gameweekIndex = args.indexOf('--gameweek');
    const gameweek = parseInt(args[gameweekIndex + 1]);
    
    if (isNaN(gameweek) || gameweek < 1 || gameweek > 38) {
      console.error('[ERROR] Invalid gameweek number. Please provide a valid gameweek (1-38)');
      return;
    }
    
    await loader.loadPlayerMatchStatsForGameweek(gameweek);
  } else if (args.includes('--clear-gameweek')) {
    const gameweekIndex = args.indexOf('--clear-gameweek');
    const gameweek = parseInt(args[gameweekIndex + 1]);
    
    if (isNaN(gameweek) || gameweek < 1 || gameweek > 38) {
      console.error('[ERROR] Invalid gameweek number. Please provide a valid gameweek (1-38)');
      return;
    }
    
    await loader.clearPlayerMatchStatsForGameweek(gameweek);
  } else if (args.includes('--clear')) {
    const collectionsToClear = args.filter(arg => arg !== '--clear');
    await loader.clearCollections(collectionsToClear);
  } else if (args.includes('--all')) {
    const allCollections = [
      'teams', 'players', 'coaches', 'formations', 'users', 'fixtures', 'matches',
      'player_stats', 'player_match_stats', 'points', 'standings', 'leaderboard',
      'userTeams', 'transfers', 'trades', 'notifications', 'how_to_play', 'historical_stats'
    ];
    await loader.loadCollections(allCollections);
  } else {
    await loader.loadCollections(args);
  }
}

// Run the script
if (require.main === module) {
  main().catch(console.error);
}

module.exports = SelectiveDataLoader;
