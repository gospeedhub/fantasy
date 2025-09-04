const MockDataService = require('./MockDataService');

class PremierLeagueService {
  constructor() {
    this.mockDataService = new MockDataService();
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

  // Get player details with statistics
  async getPlayerDetails(playerId) {
    try {
      const player = await this.mockDataService.getPlayer(playerId);
      if (!player) {
        throw new Error('Player not found');
      }
      
      const playerStats = await this.mockDataService.getPlayerStatistics();
      // Handle both string and integer IDs for stats lookup
      const numericId = parseInt(playerId);
      const stats = playerStats[playerId] || playerStats[numericId] || playerStats[numericId.toString()];
      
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
      console.error('Error fetching player details:', error);
      throw error;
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
