const MockDataService = require('./MockDataService');
const ApiFootballService = require('./ApiFootballService');
const admin = require('firebase-admin');

class PremierLeagueService {
  constructor() {
    this.mockDataService = new MockDataService();
    this.apiFootballService = new ApiFootballService();
    this.db = admin.firestore();
    
    // Team name to API-Football ID mapping for efficient player fetching
    this.teamNameToApiFootballId = {
      'Arsenal': 50,
      'Aston Villa': 66,
      'Brentford': 55,
      'Brighton': 51,
      'Chelsea': 49,
      'Crystal Palace': 52,
      'Everton': 45,
      'Fulham': 36,
      'Ipswich Town': 57,
      'Leicester City': 46,
      'Liverpool': 40,
      'Manchester City': 50,
      'Manchester United': 33,
      'Newcastle United': 34,
      'Nottingham Forest': 65,
      'Southampton': 41,
      'Tottenham': 47,
      'West Ham United': 48,
      'Wolverhampton Wanderers': 39
    };
  }

  // Get all Premier League teams
  async getAllTeams() {
    try {
      const teams = await this.mockDataService.getTeams();
      const standings = await this.mockDataService.getStandings();
      
      // Enhance teams with statistics from standings
      const enhancedTeams = teams.map(team => {
        const teamStats = standings.find(stat => stat.teamId === team.id);
        
        if (teamStats) {
          return {
            ...team,
            // Map standings data to team properties
            leaguePosition: standings.findIndex(stat => stat.teamId === team.id) + 1,
            points: teamStats.points || 0,
            gamesPlayed: teamStats.played || 0,
            wins: teamStats.won || 0,
            draws: teamStats.drawn || 0,
            losses: teamStats.lost || 0,
            goalsFor: teamStats.gf || 0,
            goalsAgainst: teamStats.ga || 0,
            goalDifference: teamStats.gd || 0,
          };
        }
        
        return {
          ...team,
          leaguePosition: 0,
          points: 0,
          gamesPlayed: 0,
          wins: 0,
          draws: 0,
          losses: 0,
          goalsFor: 0,
          goalsAgainst: 0,
          goalDifference: 0,
        };
      });
      
      return enhancedTeams;
    } catch (error) {
      console.error('Error fetching teams:', error);
      throw error;
    }
  }

  // Get team by ID
  async getTeamById(teamId) {
    try {
      const team = await this.mockDataService.getTeam(teamId);
      if (!team) {
        throw new Error('Team not found');
      }
      
      // Get team statistics
      const standings = await this.mockDataService.getStandings();
      const teamStats = standings.find(stat => stat.teamId === parseInt(teamId));
      
      if (teamStats) {
        return {
          ...team,
          // Map standings data to team properties
          leaguePosition: standings.findIndex(stat => stat.teamId === parseInt(teamId)) + 1,
          points: teamStats.points || 0,
          gamesPlayed: teamStats.played || 0,
          wins: teamStats.won || 0,
          draws: teamStats.drawn || 0,
          losses: teamStats.lost || 0,
          goalsFor: teamStats.gf || 0,
          goalsAgainst: teamStats.ga || 0,
          goalDifference: teamStats.gd || 0,
        };
      }
      
      return {
        ...team,
        leaguePosition: 0,
        points: 0,
        gamesPlayed: 0,
        wins: 0,
        draws: 0,
        losses: 0,
        goalsFor: 0,
        goalsAgainst: 0,
        goalDifference: 0,
      };
    } catch (error) {
      console.error('Error fetching team:', error);
      throw error;
    }
  }

  // Get team players
  async getTeamPlayers(teamId) {
    try {
      const players = await this.mockDataService.getPlayers({ teamId: parseInt(teamId) });
      const playerStats = await this.mockDataService.getPlayerStatistics();
      
      // Enhance players with their statistics
      const enhancedPlayers = players.map(player => {
        // Handle both string and integer IDs for stats lookup
        const numericId = parseInt(player.id);
        const stats = playerStats[player.id] || playerStats[numericId] || playerStats[numericId.toString()];
        if (stats) {
          return {
            ...player,
            stats: {
              ...player.stats,
              goals: stats.goals || 0,
              assists: stats.assists || 0,
              appearances: stats.appearances || 0,
              minutesPlayed: stats.minutesPlayed || 0,
              shotsOnTarget: stats.shotsOnTarget || 0,
              keyPasses: stats.keyPasses || 0,
              cleanSheets: stats.cleanSheets || 0,
              tackles: stats.tackles || 0,
              blocks: stats.blocks || 0,
              interceptions: stats.interceptions || 0,
              clearances: stats.clearances || 0,
              saves: stats.saves || 0,
              penaltySaves: stats.penaltySaves || 0,
              goalsAgainst: stats.goalsAgainst || 0,
              yellowCards: stats.yellowCards || 0,
              redCards: stats.redCards || 0,
            }
          };
        }
        return player;
      });
      
      return enhancedPlayers;
    } catch (error) {
      console.error('Error fetching team players:', error);
      throw error;
    }
  }

  // Get team statistics
  async getTeamStats(teamId) {
    try {
      const standings = await this.mockDataService.getStandings();
      const teamStats = standings.find(team => team.teamId === parseInt(teamId));
      
      if (!teamStats) {
        throw new Error('Team stats not found');
      }
      
      // Get team details for additional information
      const team = await this.mockDataService.getTeam(teamId);
      const position = standings.findIndex(stat => stat.teamId === parseInt(teamId)) + 1;
      
      // Calculate additional statistics
      const winRate = teamStats.played > 0 ? ((teamStats.won / teamStats.played) * 100).toFixed(1) : 0;
      const goalsPerGame = teamStats.played > 0 ? (teamStats.gf / teamStats.played).toFixed(2) : 0;
      const goalsConcededPerGame = teamStats.played > 0 ? (teamStats.ga / teamStats.played).toFixed(2) : 0;
      
      return {
        ...teamStats,
        position: position,
        teamName: team?.name || '',
        teamShortName: team?.shortName || '',
        winRate: parseFloat(winRate),
        goalsPerGame: parseFloat(goalsPerGame),
        goalsConcededPerGame: parseFloat(goalsConcededPerGame),
        cleanSheets: 0, // Would need additional data
        form: 'WWDLW', // Would need recent match data
        lastFiveResults: ['W', 'W', 'D', 'L', 'W'], // Would need recent match data
      };
    } catch (error) {
      console.error('Error fetching team stats:', error);
      throw error;
    }
  }

  // Get league table
  async getLeagueTable() {
    try {
      const standings = await this.mockDataService.getStandings();
      return standings;
    } catch (error) {
      console.error('Error fetching league table:', error);
      throw error;
    }
  }

  // Get fixtures
  async getFixtures() {
    try {
      const fixtures = await this.mockDataService.getFixtures();
      return fixtures;
    } catch (error) {
      console.error('Error fetching fixtures:', error);
      throw error;
    }
  }

  // Get player statistics
  async getPlayerStats(playerId) {
    try {
      const playerStats = await this.mockDataService.getPlayerStatistics();
      const player = await this.mockDataService.getPlayer(playerId);
      
      // Handle both string and integer IDs for stats lookup
      const numericId = parseInt(playerId);
      const stats = playerStats[playerId] || playerStats[numericId] || playerStats[numericId.toString()];
      if (!stats) {
        throw new Error('Player stats not found');
      }
      
      // Calculate additional statistics
      const goalsPerGame = stats.appearances > 0 ? (stats.goals / stats.appearances).toFixed(2) : 0;
      const assistsPerGame = stats.appearances > 0 ? (stats.assists / stats.appearances).toFixed(2) : 0;
      const minutesPerGame = stats.appearances > 0 ? Math.round(stats.minutesPlayed / stats.appearances) : 0;
      const shotsAccuracy = stats.shotsOnTarget > 0 ? ((stats.shotsOnTarget / (stats.shotsOnTarget + (stats.goals * 2))) * 100).toFixed(1) : 0;
      
      return {
        ...stats,
        player: player,
        goalsPerGame: parseFloat(goalsPerGame),
        assistsPerGame: parseFloat(assistsPerGame),
        minutesPerGame: minutesPerGame,
        shotsAccuracy: parseFloat(shotsAccuracy),
      };
    } catch (error) {
      console.error('Error fetching player stats:', error);
      throw error;
    }
  }

  // Get player details with statistics (with API-Football fallback)
  async getPlayerDetails(playerId, teamName = null) {
    try {
      console.log(`[PREMIER LEAGUE] Fetching player details for ID: ${playerId}${teamName ? ` (Team: ${teamName})` : ''}`);
      
      // First try: Mock data
      const player = await this.mockDataService.getPlayer(playerId);
      if (player) {
        console.log(`[INFO] Player ${playerId} found in mock data: ${player.name}`);
        return await this.enrichPlayerWithStats(player);
      }
      
      // Second try: Check cache
      const cachedPlayer = await this.getCachedPlayer(playerId);
      if (cachedPlayer) {
        console.log(`[INFO] Player ${playerId} found in cache: ${cachedPlayer.name}`);
        return cachedPlayer;
      }
      
      // Third try: API-Football fallback with team context
      console.log(`[FALLBACK] Player ${playerId} not found in mock data or cache, trying API-Football${teamName ? ` with team context: ${teamName}` : ''}`);
      const apiPlayer = await this.fetchPlayerFromApiFootball(playerId, teamName);
      
      if (apiPlayer) {
        console.log(`[SUCCESS] Player ${playerId} fetched from API-Football: ${apiPlayer.name}`);
        return apiPlayer;
      }
      
      // If all methods fail, return a structured error response
      console.log(`[WARNING] Player ${playerId} not found in any data source`);
      return {
        id: playerId,
        name: 'Player Not Found',
        teamId: null,
        teamName: teamName || 'Unknown Team',
        teamShortName: 'UNK',
        position: 'UNK',
        age: 0,
        nationality: 'Unknown',
        overallRating: 0,
        marketValue: 0,
        photoUrl: '',
        pointsColor: '#FF0000',
        imageUrl: '',
        points: 0,
        stats: {
          minutes: 0,
          goals: 0,
          assists: 0,
          shotsOnTarget: 0,
          keyPasses: 0,
          cleanSheet: 0,
          tackles: 0,
          blocks: 0,
          interceptions: 0,
          clearances: 0,
          saves: 0,
          penaltySaves: 0,
          goalsAgainst: 0,
          yellowCards: 0,
          redCards: 0
        },
        error: `Player ${playerId} not found in mock data or API-Football`
      };
      
    } catch (error) {
      console.error(`[ERROR] Failed to fetch player ${playerId}:`, error);
      
      // Return a structured error response instead of throwing
      return {
        id: playerId,
        name: 'Error Loading Player',
        teamId: null,
        teamName: teamName || 'Unknown Team',
        teamShortName: 'UNK',
        position: 'UNK',
        age: 0,
        nationality: 'Unknown',
        overallRating: 0,
        marketValue: 0,
        photoUrl: '',
        pointsColor: '#FF0000',
        imageUrl: '',
        points: 0,
        stats: {
          minutes: 0,
          goals: 0,
          assists: 0,
          shotsOnTarget: 0,
          keyPasses: 0,
          cleanSheet: 0,
          tackles: 0,
          blocks: 0,
          interceptions: 0,
          clearances: 0,
          saves: 0,
          penaltySaves: 0,
          goalsAgainst: 0,
          yellowCards: 0,
          redCards: 0
        },
        error: `Error fetching player ${playerId}: ${error.message}`
      };
    }
  }

  // Enrich player with statistics from mock data
  async enrichPlayerWithStats(player) {
    try {
      const playerStats = await this.mockDataService.getPlayerStatistics();
      const numericId = parseInt(player.id);
      const stats = playerStats[player.id] || playerStats[numericId] || playerStats[numericId.toString()];
      
      if (stats) {
        // Calculate additional statistics
        const goalsPerGame = stats.appearances > 0 ? (stats.goals / stats.appearances).toFixed(2) : 0;
        const assistsPerGame = stats.appearances > 0 ? (stats.assists / stats.appearances).toFixed(2) : 0;
        const minutesPerGame = stats.appearances > 0 ? Math.round(stats.minutesPlayed / stats.appearances) : 0;
        const shotsAccuracy = stats.shotsOnTarget > 0 ? ((stats.shotsOnTarget / (stats.shotsOnTarget + (stats.goals * 2))) * 100).toFixed(1) : 0;
        
        return {
          ...player,
          stats: {
            ...player.stats,
            goals: stats.goals || 0,
            assists: stats.assists || 0,
            appearances: stats.appearances || 0,
            minutesPlayed: stats.minutesPlayed || 0,
            shotsOnTarget: stats.shotsOnTarget || 0,
            keyPasses: stats.keyPasses || 0,
            cleanSheets: stats.cleanSheets || 0,
            tackles: stats.tackles || 0,
            blocks: stats.blocks || 0,
            interceptions: stats.interceptions || 0,
            clearances: stats.clearances || 0,
            saves: stats.saves || 0,
            penaltySaves: stats.penaltySaves || 0,
            goalsAgainst: stats.goalsAgainst || 0,
            yellowCards: stats.yellowCards || 0,
            redCards: stats.redCards || 0,
          },
          calculatedStats: {
            goalsPerGame: parseFloat(goalsPerGame),
            assistsPerGame: parseFloat(assistsPerGame),
            minutesPerGame: minutesPerGame,
            shotsAccuracy: parseFloat(shotsAccuracy),
          }
        };
      }
      
      return player;
    } catch (error) {
      console.error('Error enriching player with stats:', error);
      return player;
    }
  }

  // Fetch player from API-Football with team-based optimization
  async fetchPlayerFromApiFootball(playerId, teamName = null) {
    try {
      let teamId = null;
      
      // If teamName is provided, use it to get API-Football team ID
      if (teamName && this.teamNameToApiFootballId[teamName]) {
        teamId = this.teamNameToApiFootballId[teamName];
        console.log(`[API-FOOTBALL] Using team name "${teamName}" -> API-Football ID: ${teamId}`);
      } else {
        // Fallback to existing logic - try to get player's team ID from mock data or cache
        teamId = await this.getPlayerTeamId(playerId);
        if (teamId) {
          console.log(`[API-FOOTBALL] Found team ID ${teamId} from mock data/cache for player ${playerId}`);
        }
      }
      
      if (!teamId) {
        // If we don't know the team, try to fetch individual player statistics
        console.log(`[API-FOOTBALL] Fetching individual player statistics for ${playerId}`);
        const playerStats = await this.apiFootballService.getPlayerStatistics(playerId);
        if (playerStats) {
          // Create a basic player object from statistics
          const player = await this.createPlayerFromStats(playerId, playerStats);
          if (player) {
            await this.cachePlayer(player);
            return await this.enrichApiFootballPlayer(player);
          }
        }
      } else {
        // Fetch entire team to get multiple players efficiently
        console.log(`[API-FOOTBALL] Fetching team ${teamId} players for player ${playerId}`);
        const teamPlayers = await this.fetchTeamPlayersFromApiFootball(teamId);
        const player = teamPlayers.find(p => p.id.toString() === playerId.toString());
        
        if (player) {
          console.log(`[SUCCESS] Found player ${playerId} in team ${teamId} roster`);
          return await this.enrichApiFootballPlayer(player);
        } else {
          console.log(`[WARNING] Player ${playerId} not found in team ${teamId} roster, trying individual fetch`);
          // Fallback to individual player fetch if not found in team roster
          const playerStats = await this.apiFootballService.getPlayerStatistics(playerId);
          if (playerStats) {
            const player = await this.createPlayerFromStats(playerId, playerStats);
            if (player) {
              await this.cachePlayer(player);
              return await this.enrichApiFootballPlayer(player);
            }
          }
        }
      }
      
      throw new Error(`Player ${playerId} not found in API-Football`);
    } catch (error) {
      console.error(`[ERROR] Failed to fetch player ${playerId} from API-Football:`, error);
      throw error;
    }
  }

  // Get player's team ID from mock data or cache
  async getPlayerTeamId(playerId) {
    try {
      // Try mock data first
      const player = await this.mockDataService.getPlayer(playerId);
      if (player && player.teamId) {
        return player.teamId.toString();
      }
      
      // Try cache
      const cachedPlayer = await this.getCachedPlayer(playerId);
      if (cachedPlayer && cachedPlayer.teamId) {
        return cachedPlayer.teamId.toString();
      }
      
      return null;
    } catch (error) {
      console.error('Error getting player team ID:', error);
      return null;
    }
  }

  // Resolve team name to team ID using API-Football
  async resolveTeamIdFromName(teamName) {
    try {
      console.log(`[API-FOOTBALL] Resolving team ID for: ${teamName}`);
      const teams = await this.apiFootballService.getPremierLeagueTeams();
      const team = teams.find(t => 
        t.name.toLowerCase().includes(teamName.toLowerCase()) ||
        t.shortName.toLowerCase().includes(teamName.toLowerCase()) ||
        t.fullName.toLowerCase().includes(teamName.toLowerCase())
      );
      
      if (team) {
        console.log(`[SUCCESS] Found team ID ${team.id} for ${teamName}`);
        return team.id;
      }
      
      console.log(`[WARNING] No team found for ${teamName}`);
      return null;
    } catch (error) {
      console.error(`[ERROR] Failed to resolve team ID for ${teamName}:`, error);
      return null;
    }
  }

  // Create player object from API-Football statistics
  async createPlayerFromStats(playerId, stats) {
    try {
      // Try to get team information from the stats or resolve it
      let teamId = null;
      let teamName = 'Unknown Team';
      
      // If stats contain team information, use it
      if (stats.teamId) {
        teamId = stats.teamId;
        teamName = stats.teamName || 'Unknown Team';
      } else if (stats.teamName) {
        // Try to resolve team name to team ID
        teamId = await this.resolveTeamIdFromName(stats.teamName);
        teamName = stats.teamName;
      }
      
      const player = {
        id: playerId,
        name: stats.name || 'Unknown Player',
        teamId: teamId,
        teamName: teamName,
        teamShortName: stats.teamShortName || 'UNK',
        position: stats.position || 'MID',
        age: stats.age || 25,
        nationality: stats.nationality || 'Unknown',
        overallRating: stats.overallRating || 70,
        marketValue: stats.marketValue || 1000000,
        photoUrl: stats.photoUrl || '',
        pointsColor: '#008000',
        imageUrl: stats.photoUrl || '',
        points: 0,
        stats: {
          minutes: stats.minutesPlayed || 0,
          goals: stats.goals || 0,
          assists: stats.assists || 0,
          shotsOnTarget: stats.shotsOnTarget || 0,
          keyPasses: stats.keyPasses || 0,
          cleanSheet: stats.cleanSheets || 0,
          tackles: stats.tackles || 0,
          blocks: stats.blocks || 0,
          interceptions: stats.interceptions || 0,
          clearances: stats.clearances || 0,
          saves: stats.saves || 0,
          penaltySaves: stats.penaltySaves || 0,
          goalsAgainst: stats.goalsAgainst || 0,
          yellowCards: stats.yellowCards || 0,
          redCards: stats.redCards || 0
        }
      };
      
      console.log(`[SUCCESS] Created player object for ${playerId}: ${player.name} (${teamName})`);
      return player;
    } catch (error) {
      console.error(`[ERROR] Failed to create player from stats for ${playerId}:`, error);
      return null;
    }
  }

  // Fetch team players from API-Football (bulk operation)
  async fetchTeamPlayersFromApiFootball(teamId) {
    try {
      console.log(`[API-FOOTBALL] Fetching all players for team ${teamId}`);
      const players = await this.apiFootballService.getTeamPlayers(teamId);
      
      if (players && players.length > 0) {
        // Cache all team players to reduce future API calls
        await this.cacheTeamPlayers(teamId, players);
        console.log(`[CACHE] Cached ${players.length} players for team ${teamId}`);
      }
      
      return players || [];
    } catch (error) {
      console.error(`[ERROR] Failed to fetch team ${teamId} players from API-Football:`, error);
      return [];
    }
  }

  // Cache individual player
  async cachePlayer(player) {
    try {
      const playerRef = this.db.collection('cachedPlayers').doc(player.id.toString());
      await playerRef.set({
        ...player,
        cachedAt: admin.firestore.FieldValue.serverTimestamp(),
        source: 'api-football'
      });
    } catch (error) {
      console.error('Error caching player:', error);
    }
  }

  // Cache team players in batch
  async cacheTeamPlayers(teamId, players) {
    try {
      const batch = this.db.batch();
      players.forEach(player => {
        const playerRef = this.db.collection('cachedPlayers').doc(player.id.toString());
        batch.set(playerRef, {
          ...player,
          teamId: teamId,
          cachedAt: admin.firestore.FieldValue.serverTimestamp(),
          source: 'api-football'
        });
      });
      await batch.commit();
    } catch (error) {
      console.error('Error caching team players:', error);
    }
  }

  // Get cached player
  async getCachedPlayer(playerId) {
    try {
      const playerDoc = await this.db.collection('cachedPlayers').doc(playerId.toString()).get();
      if (playerDoc.exists) {
        const playerData = playerDoc.data();
        // Check if cache is still valid (24 hours)
        const cacheAge = Date.now() - playerData.cachedAt.toMillis();
        if (cacheAge < 24 * 60 * 60 * 1000) { // 24 hours
          return playerData;
        } else {
          // Remove expired cache
          await this.db.collection('cachedPlayers').doc(playerId.toString()).delete();
        }
      }
      return null;
    } catch (error) {
      console.error('Error getting cached player:', error);
      return null;
    }
  }

  // Enrich API-Football player with additional data
  async enrichApiFootballPlayer(player) {
    try {
      // Get player statistics from API-Football
      const stats = await this.apiFootballService.getPlayerStatistics(player.id);
      
      if (stats) {
        // Calculate additional statistics
        const goalsPerGame = stats.appearances > 0 ? (stats.goals / stats.appearances).toFixed(2) : 0;
        const assistsPerGame = stats.appearances > 0 ? (stats.assists / stats.appearances).toFixed(2) : 0;
        const minutesPerGame = stats.appearances > 0 ? Math.round(stats.minutesPlayed / stats.appearances) : 0;
        
        return {
          ...player,
          stats: {
            ...player.stats,
            goals: stats.goals || 0,
            assists: stats.assists || 0,
            appearances: stats.appearances || 0,
            minutesPlayed: stats.minutesPlayed || 0,
            shotsOnTarget: stats.shotsOnTarget || 0,
            keyPasses: stats.keyPasses || 0,
            cleanSheets: stats.cleanSheets || 0,
            tackles: stats.tackles || 0,
            blocks: stats.blocks || 0,
            interceptions: stats.interceptions || 0,
            clearances: stats.clearances || 0,
            saves: stats.saves || 0,
            penaltySaves: stats.penaltySaves || 0,
            goalsAgainst: stats.goalsAgainst || 0,
            yellowCards: stats.yellowCards || 0,
            redCards: stats.redCards || 0,
          },
          calculatedStats: {
            goalsPerGame: parseFloat(goalsPerGame),
            assistsPerGame: parseFloat(assistsPerGame),
            minutesPerGame: minutesPerGame,
            shotsAccuracy: 0, // Would need additional calculation
          },
          source: 'api-football'
        };
      }
      
      return {
        ...player,
        source: 'api-football'
      };
    } catch (error) {
      console.error('Error enriching API-Football player:', error);
      return {
        ...player,
        source: 'api-football'
      };
    }
  }

  // Get formations
  async getFormations() {
    // Return common formations
    return [
      { id: '4-3-3', name: '4-3-3', description: 'Attacking formation with wingers' },
      { id: '4-4-2', name: '4-4-2', description: 'Balanced formation with two strikers' },
      { id: '3-5-2', name: '3-5-2', description: 'Defensive formation with wing-backs' },
      { id: '4-2-3-1', name: '4-2-3-1', description: 'Modern formation with attacking midfielder' },
      { id: '5-3-2', name: '5-3-2', description: 'Very defensive formation' }
    ];
  }
}

module.exports = PremierLeagueService;
