const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Initialize Firebase Admin
if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

class MockDataLoader {
  constructor() {
    this.dataPath = path.join(__dirname, 'epl_mock_api', 'data');
    this.loadedCounts = {};
  }

  /**
   * Load all mock data into Firestore
   */
  async loadAllData() {
    console.log('🚀 Starting to load all EPL mock data into Firestore...\n');

    try {
      // Load data in order of dependencies
      await this.loadTeams();
      await this.loadPlayers();
      await this.loadCoaches();
      await this.loadFormations();
      await this.loadUsers();
      await this.loadFixtures();
      await this.loadMatches();
      await this.loadPlayerStats();
      await this.loadPlayerMatchStats();
      await this.loadPoints();
      await this.loadStandings();
      await this.loadLeaderboard();
      await this.loadUserTeams();
      await this.loadTransfers();
      await this.loadTrades();
      await this.loadNotifications();
      await this.loadHowToPlay();
      await this.loadHistoricalStats();

      console.log('\n[SUCCESS] All mock data loaded successfully!');
      this.printSummary();
    } catch (error) {
      console.error('[ERROR] Error loading mock data:', error);
    }
  }

  /**
   * Load teams data
   */
  async loadTeams() {
    console.log('[STATUS] Loading teams...');
    const teams = await this.loadJsonData('teams.json');
    
    const batch = db.batch();
    teams.forEach(team => {
      const docRef = db.collection('teams').doc(team.id.toString());
      batch.set(docRef, {
        ...team,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.teams = teams.length;
    console.log(`[SUCCESS] Loaded ${teams.length} teams`);
  }

  /**
   * Load players data
   */
  async loadPlayers() {
    console.log('⚽ Loading players...');
    const players = await this.loadJsonData('players.json');
    
    const batch = db.batch();
    players.forEach(player => {
      const docRef = db.collection('players').doc(player.id.toString());
      batch.set(docRef, {
        ...player,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.players = players.length;
    console.log(`[SUCCESS] Loaded ${players.length} players`);
  }

  /**
   * Load coaches data
   */
  async loadCoaches() {
    console.log('👨‍💼 Loading coaches...');
    const coaches = await this.loadJsonData('coaches.json');
    
    const batch = db.batch();
    coaches.forEach(coach => {
      const docRef = db.collection('coaches').doc(coach.id.toString());
      batch.set(docRef, {
        ...coach,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.coaches = coaches.length;
    console.log(`[SUCCESS] Loaded ${coaches.length} coaches`);
  }

  /**
   * Load formations data
   */
  async loadFormations() {
    console.log('📐 Loading formations...');
    const formations = await this.loadJsonData('formations.json');
    
    const batch = db.batch();
    formations.forEach(formation => {
      const docRef = db.collection('formations').doc(formation.id.toString());
      batch.set(docRef, {
        ...formation,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.formations = formations.length;
    console.log(`[SUCCESS] Loaded ${formations.length} formations`);
  }

  /**
   * Load users data
   */
  async loadUsers() {
    console.log('👤 Loading users...');
    const users = await this.loadJsonData('users.json');
    
    const batch = db.batch();
    users.forEach(user => {
      const docRef = db.collection('users').doc(user.id.toString());
      batch.set(docRef, {
        ...user,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.users = users.length;
    console.log(`[SUCCESS] Loaded ${users.length} users`);
  }

  /**
   * Load fixtures data
   */
  async loadFixtures() {
    console.log('📅 Loading fixtures...');
    const fixtures = await this.loadJsonData('fixtures.json');
    
    const batch = db.batch();
    fixtures.forEach(fixture => {
      const docRef = db.collection('fixtures').doc(fixture.id.toString());
      batch.set(docRef, {
        ...fixture,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.fixtures = fixtures.length;
    console.log(`[SUCCESS] Loaded ${fixtures.length} fixtures`);
  }

  /**
   * Load matches data (both completed and upcoming)
   */
  async loadMatches() {
    console.log('⚽ Loading matches...');
    
    // Load completed matches
    const completedMatches = await this.loadJsonData('matches_completed.json');
    const upcomingMatches = await this.loadJsonData('matches_upcoming.json');
    
    const batch = db.batch();
    
    // Add completed matches
    completedMatches.forEach(match => {
      const docRef = db.collection('matches').doc(match.id.toString());
      batch.set(docRef, {
        ...match,
        status: 'FT', // Full Time
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    // Add upcoming matches
    upcomingMatches.forEach(match => {
      const docRef = db.collection('matches').doc(match.id.toString());
      batch.set(docRef, {
        ...match,
        status: 'NS', // Not Started
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.matches = completedMatches.length + upcomingMatches.length;
    console.log(`[SUCCESS] Loaded ${completedMatches.length} completed matches and ${upcomingMatches.length} upcoming matches`);
  }

  /**
   * Load player stats data
   */
  async loadPlayerStats() {
    console.log('📈 Loading player stats...');
    const playerStats = await this.loadJsonData('player_stats.json');
    
    const batch = db.batch();
    playerStats.forEach(stat => {
      const docRef = db.collection('player_stats').doc(stat.id.toString());
      batch.set(docRef, {
        ...stat,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.playerStats = playerStats.length;
    console.log(`[SUCCESS] Loaded ${playerStats.length} player stats`);
  }

  /**
   * Load player match stats data
   */
  async loadPlayerMatchStats() {
    console.log('⚽ Loading player match stats...');
    const playerMatchStats = await this.loadJsonData('player_match_stats.json');
    
    const batch = db.batch();
    playerMatchStats.forEach(stat => {
      const docRef = db.collection('player_match_stats').doc(stat.id.toString());
      batch.set(docRef, {
        ...stat,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.playerMatchStats = playerMatchStats.length;
    console.log(`[SUCCESS] Loaded ${playerMatchStats.length} player match stats`);
  }

  /**
   * Load points data
   */
  async loadPoints() {
    console.log('🏆 Loading points data...');
    const points = await this.loadJsonData('points.json');
    
    const batch = db.batch();
    points.forEach(point => {
      const docRef = db.collection('points').doc(point.id.toString());
      batch.set(docRef, {
        ...point,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.points = points.length;
    console.log(`[SUCCESS] Loaded ${points.length} points records`);
  }

  /**
   * Load standings data
   */
  async loadStandings() {
    console.log('[STATUS] Loading standings...');
    const standings = await this.loadJsonData('standings.json');
    
    const batch = db.batch();
    standings.forEach(standing => {
      const docRef = db.collection('standings').doc(standing.id.toString());
      batch.set(docRef, {
        ...standing,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.standings = standings.length;
    console.log(`[SUCCESS] Loaded ${standings.length} standings records`);
  }

  /**
   * Load leaderboard data
   */
  async loadLeaderboard() {
    console.log('🏅 Loading leaderboard...');
    const leaderboard = await this.loadJsonData('leaderboard.json');
    
    const batch = db.batch();
    leaderboard.forEach(entry => {
      const docRef = db.collection('leaderboard').doc(entry.id.toString());
      batch.set(docRef, {
        ...entry,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.leaderboard = leaderboard.length;
    console.log(`[SUCCESS] Loaded ${leaderboard.length} leaderboard entries`);
  }

  /**
   * Load user teams data
   */
  async loadUserTeams() {
    console.log('👥 Loading user teams...');
    const userTeams = await this.loadJsonData('user_teams.json');
    
    const batch = db.batch();
    userTeams.forEach(team => {
      const docRef = db.collection('userTeams').doc(team.userId.toString());
      batch.set(docRef, {
        ...team,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.userTeams = userTeams.length;
    console.log(`[SUCCESS] Loaded ${userTeams.length} user teams`);
  }

  /**
   * Load transfers data
   */
  async loadTransfers() {
    console.log('[REFRESHING] Loading transfers...');
    const transfers = await this.loadJsonData('transfers.json');
    
    const batch = db.batch();
    transfers.forEach(transfer => {
      const docRef = db.collection('transfers').doc(transfer.id.toString());
      batch.set(docRef, {
        ...transfer,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.transfers = transfers.length;
    console.log(`[SUCCESS] Loaded ${transfers.length} transfers`);
  }

  /**
   * Load trades data
   */
  async loadTrades() {
    console.log('🤝 Loading trades...');
    const trades = await this.loadJsonData('trades.json');
    
    const batch = db.batch();
    trades.forEach(trade => {
      const docRef = db.collection('trades').doc(trade.id.toString());
      batch.set(docRef, {
        ...trade,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.trades = trades.length;
    console.log(`[SUCCESS] Loaded ${trades.length} trades`);
  }

  /**
   * Load notifications data
   */
  async loadNotifications() {
    console.log('🔔 Loading notifications...');
    const notifications = await this.loadJsonData('notifications.json');
    
    const batch = db.batch();
    notifications.forEach(notification => {
      const docRef = db.collection('notifications').doc(notification.id.toString());
      batch.set(docRef, {
        ...notification,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.notifications = notifications.length;
    console.log(`[SUCCESS] Loaded ${notifications.length} notifications`);
  }

  /**
   * Load how to play data
   */
  async loadHowToPlay() {
    console.log('📖 Loading how to play data...');
    const howToPlay = await this.loadJsonData('how_to_play.json');
    
    const batch = db.batch();
    howToPlay.forEach(item => {
      const docRef = db.collection('how_to_play').doc(item.id.toString());
      batch.set(docRef, {
        ...item,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.howToPlay = howToPlay.length;
    console.log(`[SUCCESS] Loaded ${howToPlay.length} how to play items`);
  }

  /**
   * Load historical stats data
   */
  async loadHistoricalStats() {
    console.log('📚 Loading historical stats...');
    const historicalStats = await this.loadJsonData('historical_stats.json');
    
    const batch = db.batch();
    historicalStats.forEach(stat => {
      const docRef = db.collection('historical_stats').doc(stat.id.toString());
      batch.set(docRef, {
        ...stat,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    });
    
    await batch.commit();
    this.loadedCounts.historicalStats = historicalStats.length;
    console.log(`[SUCCESS] Loaded ${historicalStats.length} historical stats`);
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
   * Print loading summary
   */
  printSummary() {
    console.log('\n[STATUS] Loading Summary:');
    console.log('==================');
    Object.entries(this.loadedCounts).forEach(([collection, count]) => {
      console.log(`📁 ${collection}: ${count} documents`);
    });
    console.log('==================');
    console.log(`🎉 Total documents loaded: ${Object.values(this.loadedCounts).reduce((sum, count) => sum + count, 0)}`);
  }

  /**
   * Clear all collections (optional - use with caution)
   */
  async clearAllCollections() {
    console.log('🗑️ Clearing all collections...');
    
    const collections = [
      'teams', 'players', 'coaches', 'formations', 'users', 'fixtures', 'matches',
      'player_stats', 'player_match_stats', 'points', 'standings', 'leaderboard',
      'userTeams', 'transfers', 'trades', 'notifications', 'how_to_play', 'historical_stats'
    ];

    for (const collectionName of collections) {
      try {
        const snapshot = await db.collection(collectionName).get();
        const batch = db.batch();
        
        snapshot.docs.forEach(doc => {
          batch.delete(doc.ref);
        });
        
        await batch.commit();
        console.log(`🗑️ Cleared ${snapshot.docs.length} documents from ${collectionName}`);
      } catch (error) {
        console.error(`[ERROR] Error clearing ${collectionName}:`, error.message);
      }
    }
    
    console.log('[SUCCESS] All collections cleared');
  }
}

// Main execution
async function main() {
  const loader = new MockDataLoader();
  
  // Check command line arguments
  const args = process.argv.slice(2);
  
  if (args.includes('--clear')) {
    await loader.clearAllCollections();
  }
  
  await loader.loadAllData();
  
  console.log('\n🎉 Mock data loading completed!');
  console.log('📱 Frontend can now fetch data directly from Firestore collections:');
  console.log('   - teams, players, coaches, formations');
  console.log('   - users, fixtures, matches');
  console.log('   - player_stats, player_match_stats');
  console.log('   - points, standings, leaderboard');
  console.log('   - userTeams, transfers, trades');
  console.log('   - notifications, how_to_play, historical_stats');
}

// Run the script
if (require.main === module) {
  main().catch(console.error);
}

module.exports = MockDataLoader;
