const axios = require('axios');

const BASE_URL = 'http://localhost:5000';

async function testTeamCreationWithStandings() {
  console.log('[INFO] Testing Team Creation with Standings Addition\n');
  
  try {
    // Test data
    const testUserId = 'test-user-' + Date.now();
    const testTeamData = {
      userId: testUserId,
      teamName: 'Test Team ' + Date.now(),
      players: [
        { playerId: 'player1', position: 'GK', isCaptain: false, isViceCaptain: false },
        { playerId: 'player2', position: 'DEF', isCaptain: true, isViceCaptain: false },
        { playerId: 'player3', position: 'MID', isCaptain: false, isViceCaptain: true }
      ]
    };
    
    console.log('1. Testing add team to all gameweek standings...');
    const addToAllStandingsResponse = await axios.post(`${BASE_URL}/api/automation-test/test/add-to-all-gameweek-standings`, {
      userId: testUserId,
      teamData: testTeamData,
      currentGameweek: 5,
      season: '2025/26'
    });
    
    console.log('[SUCCESS] Add to all gameweek standings test completed:');
    console.log(`   - User ID: ${testUserId}`);
    console.log(`   - Standings Updated: ${addToAllStandingsResponse.data.data.standingsUpdated}`);
    console.log(`   - Current Gameweek: ${addToAllStandingsResponse.data.data.currentGameweek}`);
    console.log(`   - Season: ${addToAllStandingsResponse.data.data.season}`);
    
    console.log('\n2. Testing team deletion cleanup...');
    const cleanupResponse = await axios.post(`${BASE_URL}/api/automation-test/test/cleanup-standings`, {
      userId: testUserId
    });
    
    console.log('[SUCCESS] Cleanup test completed:');
    console.log(`   - Standings Cleanup: ${cleanupResponse.data.data.standingsCleanup}`);
    console.log(`   - Total Cleanup: ${JSON.stringify(cleanupResponse.data.data.totalCleanup)}`);
    
    console.log('\n[SUCCESS] All tests completed successfully!');
    
  } catch (error) {
    console.error('[ERROR] Test failed:', error.response?.data || error.message);
  }
}

// Run the test
testTeamCreationWithStandings();
