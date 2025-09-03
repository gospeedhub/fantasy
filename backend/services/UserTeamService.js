const admin = require('firebase-admin');

class UserTeamService {
  constructor() {
    this.db = admin.firestore();
  }

  // Save user team
  async saveUserTeam(userId, leagueId, teamData) {
    try {
      const team = {
        userId: userId,
        leagueId: leagueId,
        teamName: teamData.teamName || 'My Team',
        formation: teamData.formation,
        selectedPlayers: teamData.selectedPlayers || [],
        substitutes: teamData.substitutes || [],
        captain: teamData.captain || null,
        viceCaptain: teamData.viceCaptain || null,
        totalTeamValue: teamData.totalTeamValue || 0,
        remainingBudget: teamData.remainingBudget || 50,
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        isComplete: teamData.isComplete || false,
      };

      await this.db.collection('userTeams')
        .doc(userId)
        .collection('teams')
        .doc(leagueId)
        .set(team);

      return team;
    } catch (error) {
      console.error('Error saving user team:', error);
      throw new Error('Failed to save team');
    }
  }

  // Get user team for specific league
  async getUserTeam(userId, leagueId) {
    try {
      const teamDoc = await this.db.collection('userTeams')
        .doc(userId)
        .collection('teams')
        .doc(leagueId)
        .get();

      if (!teamDoc.exists) {
        return null;
      }

      return teamDoc.data();
    } catch (error) {
      console.error('Error getting user team:', error);
      throw new Error('Failed to get team');
    }
  }

  // Get all teams for a league
  async getLeagueTeams(leagueId) {
    try {
      const teamsQuery = await this.db.collectionGroup('teams')
        .where('leagueId', '==', leagueId)
        .get();

      return teamsQuery.docs.map(doc => doc.data());
    } catch (error) {
      console.error('Error getting league teams:', error);
      throw new Error('Failed to get league teams');
    }
  }

  // Validate team with new cost system
  validateTeam(teamData) {
    try {
      const positionCosts = {
        GK: 1,
        DEF: 2,
        MID: 3,
        FWD: 5,
      };

      let totalCost = 0;
      const positionCounts = { GK: 0, DEF: 0, MID: 0, FWD: 0 };
      const errors = [];

      // Calculate costs for selected players
      for (const playerId of teamData.selectedPlayers || []) {
        // In real implementation, you'd fetch player data
        // For now, we'll assume we have player data or use a default
        const player = this.getPlayerById(playerId);
        if (player) {
          const cost = positionCosts[player.position] || 1;
          totalCost += cost;
          positionCounts[player.position]++;
        } else {
          // If player not found, assume default cost
          totalCost += 1;
          positionCounts.GK++;
        }
      }

      // Validate formation
      const isValidFormation = 
        positionCounts.GK === 1 &&
        positionCounts.DEF >= 3 && positionCounts.DEF <= 5 &&
        positionCounts.MID >= 3 && positionCounts.MID <= 6 &&
        positionCounts.FWD >= 1 && positionCounts.FWD <= 3 &&
        (teamData.selectedPlayers || []).length === 11;

      // Validate budget
      const isWithinBudget = totalCost <= 50;

      // Check for specific errors
      if ((teamData.selectedPlayers || []).length !== 11) {
        errors.push('Team must have exactly 11 starting players');
      }

      if (positionCounts.GK !== 1) {
        errors.push('Team must have exactly 1 goalkeeper');
      }

      if (positionCounts.DEF < 3 || positionCounts.DEF > 5) {
        errors.push('Team must have 3-5 defenders');
      }

      if (positionCounts.MID < 3 || positionCounts.MID > 6) {
        errors.push('Team must have 3-6 midfielders');
      }

      if (positionCounts.FWD < 1 || positionCounts.FWD > 3) {
        errors.push('Team must have 1-3 forwards');
      }

      if (!isWithinBudget) {
        errors.push(`Team cost (${totalCost}) exceeds budget (50)`);
      }

      return {
        isValid: isValidFormation && isWithinBudget,
        totalCost: totalCost,
        remainingBudget: 50 - totalCost,
        positionCounts: positionCounts,
        errors: errors,
        formation: `${positionCounts.DEF}-${positionCounts.MID}-${positionCounts.FWD}`
      };
    } catch (error) {
      console.error('Error validating team:', error);
      return {
        isValid: false,
        totalCost: 0,
        remainingBudget: 50,
        positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
        errors: ['Error validating team'],
        formation: 'Invalid'
      };
    }
  }

  // Mock method to get player by ID (in real implementation, this would fetch from database)
  getPlayerById(playerId) {
    // This is a mock implementation
    // In real implementation, you would fetch player data from your database
    return {
      id: playerId,
      position: 'GK', // Default position
      name: 'Player',
    };
  }

  // Update team completion status
  async updateTeamCompletion(userId, leagueId, isComplete) {
    try {
      await this.db.collection('userTeams')
        .doc(userId)
        .collection('teams')
        .doc(leagueId)
        .update({
          isComplete: isComplete,
          lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp()
        });
    } catch (error) {
      console.error('Error updating team completion:', error);
      throw new Error('Failed to update team completion');
    }
  }

  // Delete user team
  async deleteUserTeam(userId, leagueId) {
    try {
      await this.db.collection('userTeams')
        .doc(userId)
        .collection('teams')
        .doc(leagueId)
        .delete();
    } catch (error) {
      console.error('Error deleting user team:', error);
      throw new Error('Failed to delete team');
    }
  }

  // Get team statistics for a league
  async getLeagueTeamStats(leagueId) {
    try {
      const teams = await this.getLeagueTeams(leagueId);
      
      const stats = {
        totalTeams: teams.length,
        completedTeams: teams.filter(team => team.isComplete).length,
        averageTeamValue: 0,
        averageRemainingBudget: 0,
        positionDistribution: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
      };

      if (teams.length > 0) {
        const totalValue = teams.reduce((sum, team) => sum + (team.totalTeamValue || 0), 0);
        const totalBudget = teams.reduce((sum, team) => sum + (team.remainingBudget || 0), 0);
        
        stats.averageTeamValue = Math.round(totalValue / teams.length);
        stats.averageRemainingBudget = Math.round(totalBudget / teams.length);
      }

      return stats;
    } catch (error) {
      console.error('Error getting league team stats:', error);
      throw new Error('Failed to get league team stats');
    }
  }
}

module.exports = UserTeamService;
