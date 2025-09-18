const MockDataService = require('./services/mockDataService');

// Standalone test for mock data integration with scoring algorithm
async function testMockDataScoringStandalone() {
  console.log('[INFO] Testing Mock Data Integration with FPL-Style Scoring (Standalone)...\n');

  const mockDataService = new MockDataService();

  // Mock FPL scoring algorithm (same as in ScoringEngineService)
  function scorePlayer(stats, position, rules) {
    const P = rules.points;
    const breakdown = {};

    // Goals & assists
    const goalPoints = P.goal[position] * (stats.goals || 0);
    breakdown.goals = goalPoints;
    
    const assistPoints = P.assist * (stats.assists || 0);
    breakdown.assists = assistPoints;

    // Optional attacking granularity
    if (rules.enableSOT) {
      breakdown.sot = (stats.sot || 0) * 1;
    }
    if (rules.enableKP) {
      breakdown.kp = (stats.keyPasses || 0) * 1;
    }

    // Minutes & clean sheet
    const minutes = stats.minutes || 0;
    if (rules.enableMinutes) {
      breakdown.minutes = minutes >= 60 ? P.minutes.overEqual60 : 
                         (minutes > 0 ? P.minutes.under60 : 0);
    }

    if (minutes >= 60 && stats.cleanSheet) {
      if (position === 'DEF' || position === 'GK') {
        breakdown.cleanSheet = P.cleanSheet[position];
      } else if (position === 'MID') {
        breakdown.cleanSheet = P.cleanSheet.MID;
      }
    }

    // Conceded goals (for DEF/GK)
    if (position === 'DEF' || position === 'GK') {
      const goalsAgainst = stats.goalsAgainst || 0;
      breakdown.goalsAgainst = Math.floor(goalsAgainst / 2) * P.gcPerTwo;
    }

    // Goalkeeper extras
    if (position === 'GK') {
      const saves = stats.saves || 0;
      breakdown.saves = Math.floor(saves / 3) * P.savePerThree;
      breakdown.penaltySaves = (stats.penaltySaves || 0) * P.penaltySave;
    }

    // Cards
    breakdown.yellow = (stats.yellowCards || 0) * P.yellow;
    breakdown.red = (stats.redCards || 0) * P.red;

    // Optional defensive granular stats
    if (rules.optional) {
      const defensiveStats = ['tackle', 'block', 'interception', 'clearance'];
      defensiveStats.forEach(stat => {
        if (rules.optional[stat]) {
          const value = stats[stat + 's'] || 0;
          breakdown[stat] = value * rules.optional[stat];
        }
      });
    }

    // Calculate total
    const pointsTotal = Object.values(breakdown).reduce((sum, value) => sum + value, 0);

    return {
      pointsTotal,
      breakdown
    };
  }

  // Default FPL ruleset
  const defaultRuleset = {
    points: {
      goal: { FWD: 4, MID: 5, DEF: 6, GK: 6 },
      assist: 3,
      minutes: { overEqual60: 2, under60: 1 },
      cleanSheet: { FWD: 0, MID: 1, DEF: 4, GK: 4 },
      gcPerTwo: -1,
      savePerThree: 1,
      penaltySave: 5,
      yellow: -1,
      red: -3
    },
    enableSOT: true,
    enableKP: true,
    enableMinutes: true,
    optional: {
      tackle: 0,
      block: 0,
      interception: 0,
      clearance: 0
    }
  };

  try {
    // Test 1: Get all players with stats
    console.log('[STATUS] Test 1: Getting all players with stats...');
    const playersWithStats = await mockDataService.getAllPlayersWithStats();
    console.log(`[SUCCESS] Found ${playersWithStats.length} players with stats`);
    
    if (playersWithStats.length > 0) {
      const samplePlayer = playersWithStats[0];
      console.log(`📋 Sample player: ${samplePlayer.name} (${samplePlayer.position})`);
      console.log(`   Stats: ${JSON.stringify(samplePlayer.stats, null, 2)}`);
    }

    // Test 2: Get single player with stats
    console.log('\n[STATUS] Test 2: Getting single player with stats...');
    const playerWithStats = await mockDataService.getPlayerWithStats(1001);
    if (playerWithStats) {
      console.log(`[SUCCESS] Player: ${playerWithStats.name} (${playerWithStats.position})`);
      console.log(`   Stats: ${JSON.stringify(playerWithStats.stats, null, 2)}`);
    } else {
      console.log('[ERROR] Player not found');
    }

    // Test 3: Calculate fantasy points for all players
    console.log('\n[STATUS] Test 3: Calculating fantasy points for all players...');
    const playersWithPoints = playersWithStats.map(player => {
      const { pointsTotal, breakdown } = scorePlayer(
        player.stats,
        player.position,
        defaultRuleset
      );

      return {
        ...player,
        fantasy: {
          pointsTotal,
          breakdown
        }
      };
    });

    console.log(`[SUCCESS] Calculated points for ${playersWithPoints.length} players`);
    
    // Show top 5 players by points
    const topPlayers = playersWithPoints
      .sort((a, b) => b.fantasy.pointsTotal - a.fantasy.pointsTotal)
      .slice(0, 5);
    
    console.log('\n[SUCCESS] Top 5 Players by Fantasy Points:');
    topPlayers.forEach((player, index) => {
      console.log(`${index + 1}. ${player.name} (${player.position}) - ${player.fantasy.pointsTotal} points`);
      console.log(`   Breakdown: ${JSON.stringify(player.fantasy.breakdown)}`);
    });

    // Test 4: Test specific player scoring
    console.log('\n[STATUS] Test 4: Testing specific player scoring...');
    if (playerWithStats) {
      const { pointsTotal, breakdown } = scorePlayer(
        playerWithStats.stats,
        playerWithStats.position,
        defaultRuleset
      );
      
      console.log(`[SUCCESS] Player: ${playerWithStats.name}`);
      console.log(`   Position: ${playerWithStats.position}`);
      console.log(`   Total Points: ${pointsTotal}`);
      console.log(`   Breakdown: ${JSON.stringify(breakdown)}`);
    }

    // Test 5: Test filtering
    console.log('\n[STATUS] Test 5: Testing filtering...');
    const forwards = playersWithPoints.filter(p => p.position === 'FWD');
    console.log(`[SUCCESS] Found ${forwards.length} forwards`);
    
    const topForwards = forwards
      .sort((a, b) => b.fantasy.pointsTotal - a.fantasy.pointsTotal)
      .slice(0, 3);
    
    console.log('\n[FIRE] Top 3 Forwards:');
    topForwards.forEach((player, index) => {
      console.log(`${index + 1}. ${player.name} - ${player.fantasy.pointsTotal} points`);
    });

    // Test 6: Verify data consistency
    console.log('\n[STATUS] Test 6: Verifying data consistency...');
    const allPlayers = await mockDataService.getPlayers();
    const allStats = await mockDataService.getPlayerStatistics();
    
    console.log(`[SUCCESS] Players count: ${allPlayers.length}`);
    console.log(`[SUCCESS] Stats entries: ${Object.keys(allStats).length}`);
    
    // Check if all players have stats
    const playersWithStatsIds = new Set(playersWithStats.map(p => p.id));
    const playersWithoutStats = allPlayers.filter(p => !playersWithStatsIds.has(p.id));
    
    if (playersWithoutStats.length > 0) {
      console.log(`[WARNING]  ${playersWithoutStats.length} players without stats`);
    } else {
      console.log('[SUCCESS] All players have stats data');
    }

    // Test 7: Test position distribution
    console.log('\n[STATUS] Test 7: Position distribution...');
    const positionCounts = {};
    playersWithPoints.forEach(player => {
      positionCounts[player.position] = (positionCounts[player.position] || 0) + 1;
    });
    
    Object.entries(positionCounts).forEach(([position, count]) => {
      console.log(`   ${position}: ${count} players`);
    });

    console.log('\n[SUCCESS] All tests completed successfully!');
    console.log('\n📈 Summary:');
    console.log(`   Total players processed: ${playersWithPoints.length}`);
    console.log(`   Average points: ${(playersWithPoints.reduce((sum, p) => sum + p.fantasy.pointsTotal, 0) / playersWithPoints.length).toFixed(2)}`);
    console.log(`   Highest points: ${Math.max(...playersWithPoints.map(p => p.fantasy.pointsTotal))}`);
    console.log(`   Lowest points: ${Math.min(...playersWithPoints.map(p => p.fantasy.pointsTotal))}`);

  } catch (error) {
    console.error('[ERROR] Test failed:', error);
  }
}

// Run the test
testMockDataScoringStandalone();
