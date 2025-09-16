const axios = require('axios');

const BASE_URL = 'http://localhost:5000';

async function testTeamPointsFix() {
  console.log('🧪 Testing Team Points and Team Name Fixes\n');
  
  try {
    const testUserId = 'test-user-points-' + Date.now();
    const testTeamData = {
      userId: testUserId,
      teamName: 'Arsenal FC Test Team'
    };
    
    console.log('1. Testing add team to all gameweek standings with proper points...');
    const response = await axios.post(`${BASE_URL}/api/automation-test/test/add-to-all-gameweek-standings`, {
      userId: testUserId,
      teamData: testTeamData,
      currentGameweek: 3,
      season: '2025/26'
    });
    
    console.log('✅ Test completed successfully!');
    console.log(`   - User ID: ${testUserId}`);
    console.log(`   - Standings Updated: ${response.data.data.standingsUpdated}`);
    console.log(`   - Current Gameweek: ${response.data.data.currentGameweek}`);
    console.log(`   - Season: ${response.data.data.season}`);
    
    console.log('\n🎉 Now standings should include:');
    console.log('   ✅ User display names');
    console.log('   ✅ Proper rankings (1, 2, 3...)');
    console.log('   ✅ Actual team points (not 0)');
    console.log('   ✅ Correct team names (not "My Team")');
    
    console.log('\n📊 Check the console logs for:');
    console.log('   - "📊 Team score for [userId] in gameweek [X]: [Y] points"');
    console.log('   - "🎭 Generated mock points for [X] players"');
    console.log('   - "📊 Found [X] player points in weekly_player_points"');
    
  } catch (error) {
    console.error('❌ Test failed:', error.response?.data || error.message);
  }
}

// Run the test
testTeamPointsFix();
