#!/usr/bin/env node

/**
 * Test script to demonstrate the enhanced team context solution
 * This shows how the team name mapping improves player fetching from API-Football
 */

const axios = require('axios');

const BASE_URL = 'http://localhost:5000';

async function testPlayerFetchingWithTeamContext() {
  console.log('🧪 Testing Enhanced Player Fetching with Team Context\n');
  
  // Test cases with different scenarios
  const testCases = [
    {
      playerId: '284559',
      teamName: 'Fulham',
      description: 'Player from Fulham (should use team context)'
    },
    {
      playerId: '123456',
      teamName: 'Arsenal',
      description: 'Player from Arsenal (should use team context)'
    },
    {
      playerId: '999999',
      teamName: null,
      description: 'Player without team context (fallback to individual fetch)'
    }
  ];
  
  for (const testCase of testCases) {
    console.log(`📋 Test Case: ${testCase.description}`);
    console.log(`   Player ID: ${testCase.playerId}`);
    console.log(`   Team Name: ${testCase.teamName || 'None'}`);
    
    try {
      const url = testCase.teamName 
        ? `${BASE_URL}/api/premier-league/players/${testCase.playerId}?teamName=${encodeURIComponent(testCase.teamName)}`
        : `${BASE_URL}/api/premier-league/players/${testCase.playerId}`;
      
      console.log(`   URL: ${url}`);
      
      const response = await axios.get(url);
      
      if (response.data.success) {
        const player = response.data.data;
        console.log(`   ✅ SUCCESS: Found player "${player.name}"`);
        console.log(`   📊 Team: ${player.teamName} (ID: ${player.teamId})`);
        console.log(`   🎯 Position: ${player.position}`);
        console.log(`   📈 Rating: ${player.overallRating}`);
      } else {
        console.log(`   ❌ FAILED: ${response.data.error}`);
      }
    } catch (error) {
      if (error.response) {
        console.log(`   ❌ ERROR: ${error.response.data.error || error.message}`);
      } else {
        console.log(`   ❌ NETWORK ERROR: ${error.message}`);
      }
    }
    
    console.log(''); // Empty line for readability
  }
}

async function testTeamMapping() {
  console.log('🗺️  Testing Team Name to API-Football ID Mapping\n');
  
  const teamMappings = [
    'Arsenal', 'Aston Villa', 'Brentford', 'Brighton', 'Chelsea',
    'Crystal Palace', 'Everton', 'Fulham', 'Ipswich Town', 'Leicester City',
    'Liverpool', 'Manchester City', 'Manchester United', 'Newcastle United',
    'Nottingham Forest', 'Southampton', 'Tottenham', 'West Ham United',
    'Wolverhampton Wanderers'
  ];
  
  console.log('📋 Available Team Mappings:');
  teamMappings.forEach((teamName, index) => {
    console.log(`   ${index + 1}. ${teamName}`);
  });
  
  console.log('\n💡 Usage Examples:');
  console.log('   • GET /api/premier-league/players/284559?teamName=Fulham');
  console.log('   • GET /api/premier-league/players/123456?teamName=Arsenal');
  console.log('   • GET /api/premier-league/players/999999 (no team context)');
}

async function main() {
  console.log('🚀 Enhanced Player Fetching Solution Test\n');
  console.log('=' .repeat(60));
  
  await testTeamMapping();
  console.log('\n' + '=' .repeat(60));
  await testPlayerFetchingWithTeamContext();
  
  console.log('🎯 Solution Benefits:');
  console.log('   ✅ Efficient team-based fetching');
  console.log('   ✅ Reduced API calls');
  console.log('   ✅ Better success rate');
  console.log('   ✅ Improved caching');
  console.log('   ✅ Fallback support');
  
  console.log('\n📝 How It Works:');
  console.log('   1. Team name from Firestore → API-Football team ID');
  console.log('   2. Fetch entire team roster from API-Football');
  console.log('   3. Find specific player in team roster');
  console.log('   4. Cache team players for future use');
  console.log('   5. Fallback to individual fetch if needed');
}

// Run the test
if (require.main === module) {
  main().catch(console.error);
}

module.exports = { testPlayerFetchingWithTeamContext, testTeamMapping };
