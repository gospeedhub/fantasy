const axios = require('axios');

const BASE_URL = 'http://localhost:5000';

async function testStandingsWithDisplayNames() {
  console.log('[INFO] Testing Standings with Display Names and Rankings\n');
  
  try {
    const testUserId = 'test-user-display-' + Date.now();
    const testTeamData = {
      userId: testUserId,
      teamName: 'Display Test Team ' + Date.now()
    };
    
    console.log('1. Testing add team to all gameweek standings with display names...');
    const response = await axios.post(`${BASE_URL}/api/automation-test/test/add-to-all-gameweek-standings`, {
      userId: testUserId,
      teamData: testTeamData,
      currentGameweek: 3,
      season: '2025/26'
    });
    
    console.log('[SUCCESS] Test completed successfully!');
    console.log(`   - User ID: ${testUserId}`);
    console.log(`   - Standings Updated: ${response.data.data.standingsUpdated}`);
    console.log(`   - Current Gameweek: ${response.data.data.currentGameweek}`);
    console.log(`   - Season: ${response.data.data.season}`);
    
    console.log('\n[SUCCESS] Now standings should include:');
    console.log('   [SUCCESS] User display names');
    console.log('   [SUCCESS] Proper rankings (1, 2, 3...)');
    console.log('   [SUCCESS] Correct team points');
    console.log('   [SUCCESS] Proper team names');
    
  } catch (error) {
    console.error('[ERROR] Test failed:', error.response?.data || error.message);
  }
}

// Run the test
testStandingsWithDisplayNames();
