const MockDataService = require('./mockDataService');

class PremierLeagueService {
  constructor() {
    this.mockDataService = new MockDataService();
  }

  // Get all Premier League teams
  async getAllTeams() {
    try {
      const teams = await this.mockDataService.getTeams();
      return teams;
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
      return team;
    } catch (error) {
      console.error('Error fetching team:', error);
      throw error;
    }
  }

  // Get team players
  async getTeamPlayers(teamId) {
    try {
      const players = await this.mockDataService.getPlayers({ teamId: parseInt(teamId) });
      return players;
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
      
      return teamStats;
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
      const stats = await this.mockDataService.getPlayerStatistics(playerId);
      return stats;
    } catch (error) {
      console.error('Error fetching player stats:', error);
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
