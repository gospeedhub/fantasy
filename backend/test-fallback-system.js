const PremierLeagueService = require('./services/PremierLeagueService');
const ApiFootballService = require('./services/ApiFootballService');

/**
 * Test script for API-Football fallback system
 * This script tests the complete fallback flow:
 * 1. Mock data (primary)
 * 2. Cache (secondary)
 * 3. API-Football (fallback)
 */

async function testFallbackSystem() {
  console.log('[INFO] Testing API-Football Fallback System...\n');
  
  const premierLeagueService = new PremierLeagueService();
  const apiFootballService = new ApiFootballService();
  
  // Test 1: Check API usage stats
  console.log('[INFO] Test 1: API Usage Statistics');
  try {
    const usageStats = apiFootballService.getUsageStats();
    console.log('[SUCCESS] API Usage Stats:', usageStats);
  } catch (error) {
    console.log('[ERROR] Error getting usage stats:', error.message);
  }
  
  // Test 2: Test player from mock data (should work)
  console.log('\n[INFO] Test 2: Player from Mock Data');
  try {
    const player = await premierLeagueService.getPlayerDetails('1'); // Assuming player ID 1 exists in mock data
    console.log('[SUCCESS] Mock Data Player:', {
      id: player.id,
      name: player.name,
      teamId: player.teamId,
      source: player.source || 'mock-data'
    });
  } catch (error) {
    console.log('[ERROR] Error getting mock player:', error.message);
  }
  
  // Test 3: Test non-existent player (should trigger API-Football fallback)
  console.log('\n[INFO] Test 3: Non-existent Player (API-Football Fallback)');
  try {
    const player = await premierLeagueService.getPlayerDetails('99999'); // Non-existent player
    console.log('[SUCCESS] API-Football Player:', {
      id: player.id,
      name: player.name,
      teamId: player.teamId,
      source: player.source || 'api-football'
    });
  } catch (error) {
    console.log('[ERROR] Error getting API-Football player:', error.message);
  }
  
  // Test 4: Test team-based bulk fetching
  console.log('\n[INFO] Test 4: Team-based Bulk Fetching');
  try {
    const teamPlayers = await premierLeagueService.fetchTeamPlayersFromApiFootball('1'); // Team ID 1
    console.log(`[SUCCESS] Team Players Fetched: ${teamPlayers.length} players`);
    if (teamPlayers.length > 0) {
      console.log('Sample player:', {
        id: teamPlayers[0].id,
        name: teamPlayers[0].name,
        teamId: teamPlayers[0].teamId
      });
    }
  } catch (error) {
    console.log('[ERROR] Error getting team players:', error.message);
  }
  
  // Test 5: Test caching system
  console.log('\n[INFO] Test 5: Caching System');
  try {
    // Try to get a cached player
    const cachedPlayer = await premierLeagueService.getCachedPlayer('99999');
    if (cachedPlayer) {
      console.log('[SUCCESS] Cached Player Found:', {
        id: cachedPlayer.id,
        name: cachedPlayer.name,
        cachedAt: cachedPlayer.cachedAt
      });
    } else {
      console.log('[INFO] No cached player found (expected for new players)');
    }
  } catch (error) {
    console.log('[ERROR] Error checking cache:', error.message);
  }
  
  // Test 6: Final API usage check
  console.log('\n[INFO] Test 6: Final API Usage Check');
  try {
    const finalUsageStats = apiFootballService.getUsageStats();
    console.log('[SUCCESS] Final API Usage Stats:', finalUsageStats);
  } catch (error) {
    console.log('[ERROR] Error getting final usage stats:', error.message);
  }
  
  console.log('\n[SUCCESS] Fallback System Test Complete!');
}

// Run the test
if (require.main === module) {
  testFallbackSystem().catch(console.error);
}

module.exports = { testFallbackSystem };
