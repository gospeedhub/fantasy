const axios = require('axios');

const BASE_URL = 'http://localhost:5000';

async function testRealBackendWithMockData() {
  console.log('[INFO] Testing Real Backend with Mock Data...\n');

  try {
    // Test main backend health
    console.log('1. Testing main backend health...');
    const mainHealthResponse = await axios.get(`${BASE_URL}/health`);
    console.log('[SUCCESS] Main backend health:', mainHealthResponse.data);

    // Test mock data health
    console.log('\n2. Testing mock data service health...');
    const mockHealthResponse = await axios.get(`${BASE_URL}/api/mock/health`);
    console.log('[SUCCESS] Mock data service health:', mockHealthResponse.data);

    // Test players endpoint
    console.log('\n3. Testing players endpoint...');
    const playersResponse = await axios.get(`${BASE_URL}/api/mock/players`);
    console.log(`[SUCCESS] Players loaded: ${playersResponse.data.length} players`);

    // Test players with filters
    console.log('\n4. Testing players with filters...');
    const arsenalPlayers = await axios.get(`${BASE_URL}/api/mock/players?teamId=1`);
    console.log(`[SUCCESS] Arsenal players: ${arsenalPlayers.data.length} players`);

    const goalkeepers = await axios.get(`${BASE_URL}/api/mock/players?position=GK`);
    console.log(`[SUCCESS] Goalkeepers: ${goalkeepers.data.length} players`);

    // Test teams endpoint
    console.log('\n5. Testing teams endpoint...');
    const teamsResponse = await axios.get(`${BASE_URL}/api/mock/teams`);
    console.log(`[SUCCESS] Teams loaded: ${teamsResponse.data.length} teams`);

    // Test specific team
    const arsenalTeam = await axios.get(`${BASE_URL}/api/mock/teams/1`);
    console.log(`[SUCCESS] Arsenal team: ${arsenalTeam.data.name}`);

    // Test fixtures endpoint
    console.log('\n6. Testing fixtures endpoint...');
    const fixturesResponse = await axios.get(`${BASE_URL}/api/mock/fixtures`);
    console.log(`[SUCCESS] Fixtures loaded: ${fixturesResponse.data.length} fixtures`);

    // Test matches endpoints
    console.log('\n7. Testing matches endpoints...');
    const completedMatches = await axios.get(`${BASE_URL}/api/mock/matches/completed`);
    console.log(`[SUCCESS] Completed matches: ${completedMatches.data.length} matches`);

    const upcomingMatches = await axios.get(`${BASE_URL}/api/mock/matches/upcoming`);
    console.log(`[SUCCESS] Upcoming matches: ${upcomingMatches.data.length} matches`);

    // Test standings endpoint
    console.log('\n8. Testing standings endpoint...');
    const standingsResponse = await axios.get(`${BASE_URL}/api/mock/standings`);
    console.log(`[SUCCESS] Standings loaded: ${standingsResponse.data.length} teams`);

    // Test points endpoint
    console.log('\n9. Testing points endpoint...');
    const pointsResponse = await axios.get(`${BASE_URL}/api/mock/points`);
    console.log(`[SUCCESS] Points data loaded: ${Object.keys(pointsResponse.data).length} players`);

    // Test leaderboard endpoint
    console.log('\n10. Testing leaderboard endpoint...');
    const leaderboardResponse = await axios.get(`${BASE_URL}/api/mock/leaderboard`);
    console.log(`[SUCCESS] Leaderboard loaded: ${leaderboardResponse.data.length} users`);

    // Test notifications endpoint
    console.log('\n11. Testing notifications endpoint...');
    const notificationsResponse = await axios.get(`${BASE_URL}/api/mock/notifications`);
    console.log(`[SUCCESS] Notifications loaded: ${notificationsResponse.data.length} notifications`);

    // Test how-to-play endpoint
    console.log('\n12. Testing how-to-play endpoint...');
    const howToPlayResponse = await axios.get(`${BASE_URL}/api/mock/how-to-play`);
    console.log(`[SUCCESS] How-to-play loaded: ${Object.keys(howToPlayResponse.data).length} sections`);

    // Test historical stats endpoint
    console.log('\n13. Testing historical stats endpoint...');
    const historicalStatsResponse = await axios.get(`${BASE_URL}/api/mock/historical-stats`);
    console.log(`[SUCCESS] Historical stats loaded: ${historicalStatsResponse.data.length} records`);

    // Test transfers endpoint
    console.log('\n14. Testing transfers endpoint...');
    const transfersResponse = await axios.get(`${BASE_URL}/api/mock/transfers`);
    console.log(`[SUCCESS] Transfers loaded: ${transfersResponse.data.length} transfers`);

    // Test trades endpoint
    console.log('\n15. Testing trades endpoint...');
    const tradesResponse = await axios.get(`${BASE_URL}/api/mock/trades`);
    console.log(`[SUCCESS] Trades loaded: ${tradesResponse.data.length} trades`);

    // Test user teams endpoint
    console.log('\n16. Testing user teams endpoint...');
    const userTeamsResponse = await axios.get(`${BASE_URL}/api/mock/users/1/teams`);
    console.log(`[SUCCESS] User teams loaded: ${Object.keys(userTeamsResponse.data).length} teams`);

    // Test cache status
    console.log('\n17. Testing cache status...');
    const cacheStatusResponse = await axios.get(`${BASE_URL}/api/mock/cache/status`);
    console.log(`[SUCCESS] Cache status: ${cacheStatusResponse.data.size} cached files`);

    // Test POST endpoints (create operations)
    console.log('\n18. Testing POST endpoints...');
    
    // Test user registration
    const newUser = {
      name: 'Test User',
      email: 'test@example.com',
      password: 'password123'
    };
    const userResponse = await axios.post(`${BASE_URL}/api/mock/users`, newUser);
    console.log(`[SUCCESS] User created: ${userResponse.data.name}`);

    // Test user login
    const loginResponse = await axios.post(`${BASE_URL}/api/mock/users/login`, newUser);
    console.log(`[SUCCESS] User login: ${loginResponse.data.token ? 'Success' : 'Failed'}`);

    // Test transfer creation
    const newTransfer = {
      playerId: 1000,
      fromTeam: 1,
      toTeam: 2,
      amount: 50000000,
      date: new Date().toISOString()
    };
    const transferResponse = await axios.post(`${BASE_URL}/api/mock/transfers`, newTransfer);
    console.log(`[SUCCESS] Transfer created: ID ${transferResponse.data.id}`);

    // Test trade creation
    const newTrade = {
      fromUser: 1,
      toUser: 2,
      offeredPlayers: [1000, 1001],
      requestedPlayers: [2000, 2001],
      status: 'pending'
    };
    const tradeResponse = await axios.post(`${BASE_URL}/api/mock/trades`, newTrade);
    console.log(`[SUCCESS] Trade created: ID ${tradeResponse.data.id}`);

    console.log('\n[SUCCESS] All mock data endpoints are working correctly!');
    console.log('\n📋 Summary:');
    console.log(`   - Players: ${playersResponse.data.length}`);
    console.log(`   - Teams: ${teamsResponse.data.length}`);
    console.log(`   - Fixtures: ${fixturesResponse.data.length}`);
    console.log(`   - Completed Matches: ${completedMatches.data.length}`);
    console.log(`   - Upcoming Matches: ${upcomingMatches.data.length}`);
    console.log(`   - Standings: ${standingsResponse.data.length} teams`);
    console.log(`   - Points: ${Object.keys(pointsResponse.data).length} players`);
    console.log(`   - Leaderboard: ${leaderboardResponse.data.length} users`);
    console.log(`   - Notifications: ${notificationsResponse.data.length}`);
    console.log(`   - Transfers: ${transfersResponse.data.length}`);
    console.log(`   - Trades: ${tradesResponse.data.length}`);
    console.log(`   - Cache: ${cacheStatusResponse.data.size} files cached`);

    console.log('\n[INFO] Real Backend with Mock Data is ready for Flutter integration!');
    console.log('\n💡 Benefits:');
    console.log('   - Real backend authentication and security');
    console.log('   - Rich mock data for testing');
    console.log('   - Firebase integration available');
    console.log('   - Rate limiting and CORS protection');
    console.log('   - Error handling and logging');

  } catch (error) {
    if (error.code === 'ECONNREFUSED') {
      console.log('[ERROR] Real backend server is not running. Please start it with:');
      console.log('   npm start');
      console.log('   or');
      console.log('   node index.js');
    } else {
      console.log('[ERROR] Test failed:', error.message);
      if (error.response) {
        console.log('   Status:', error.response.status);
        console.log('   Data:', error.response.data);
      }
    }
  }
}

// Run tests
testRealBackendWithMockData();
