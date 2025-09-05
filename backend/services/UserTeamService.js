const admin = require('firebase-admin');
const ScoringEngineService = require('./ScoringEngineService');

class UserTeamService {
  constructor() {
    this.db = admin.firestore();
    this.scoringEngine = new ScoringEngineService();
  }

  // Save user team
  async saveUserTeam(userId, leagueId, teamData) {
    try {
      // Calculate team statistics using scoring engine
      const teamStats = await this.calculateTeamStats(teamData);
      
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
        // Team statistics calculated using scoring engine
        stats: teamStats,
        // Fantasy team performance tracking (based on player performance)
        totalFantasyPoints: 0, // Total fantasy points earned from player performance
        averagePointsPerWeek: 0, // Average points per gameweek
        bestWeekScore: 0, // Highest weekly score
        worstWeekScore: 0, // Lowest weekly score
        weeksPlayed: 0, // Number of gameweeks participated
        // Weekly performance tracking
        weeklyScores: [], // Array of weekly scores
        // Season performance
        seasonStats: {
          totalFantasyPoints: 0,
          averagePointsPerWeek: 0,
          bestWeekScore: 0,
          worstWeekScore: 0,
          consistency: 0, // Standard deviation of weekly scores
          totalWeeks: 0
        }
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

  // Save general fantasy team (without league ID)
  async saveGeneralFantasyTeam(userId, teamData) {
    try {
      console.log('Saving general fantasy team for user:', userId);
      console.log('Team data received:', JSON.stringify(teamData, null, 2));
      
      // For general fantasy teams, we'll skip the complex stats calculation
      // and just save the basic team data
      const team = {
        userId: userId,
        leagueId: null, // No league ID for general fantasy teams
        teamName: teamData.teamName || 'My Team',
        formation: teamData.formation || { id: 'default', name: '4-4-2', positions: { GK: 1, DEF: 4, MID: 4, FWD: 2 } },
        selectedPlayers: teamData.selectedPlayers || [],
        substitutes: teamData.substitutes || [],
        captain: teamData.captain || null,
        viceCaptain: teamData.viceCaptain || null,
        totalTeamValue: teamData.totalTeamValue || 0,
        remainingBudget: teamData.remainingBudget || 50,
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        isComplete: teamData.isComplete || false,
        // Basic stats for general fantasy teams
        stats: {
          totalCost: teamData.totalTeamValue || 0,
          remainingBudget: teamData.remainingBudget || 50,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
          formation: teamData.formation?.name || '4-4-2',
          playerDistribution: { goalkeepers: 0, defenders: 0, midfielders: 0, forwards: 0 },
          totalFantasyPoints: 0,
          averageFantasyPoints: 0,
          playerScores: [],
          topPerformers: [],
          teamPerformance: { balance: 0, strength: 0, potential: 0 },
          budgetEfficiency: 0,
          formationBalance: 0
        },
        // Fantasy team performance tracking (based on player performance)
        totalFantasyPoints: 0, // Total fantasy points earned from player performance
        averagePointsPerWeek: 0, // Average points per gameweek
        bestWeekScore: 0, // Highest weekly score
        worstWeekScore: 0, // Lowest weekly score
        weeksPlayed: 0, // Number of gameweeks participated
        // Weekly performance tracking
        weeklyScores: [], // Array of weekly scores
        // Season performance
        seasonStats: {
          totalFantasyPoints: 0,
          averagePointsPerWeek: 0,
          bestWeekScore: 0,
          worstWeekScore: 0,
          consistency: 0, // Standard deviation of weekly scores
          totalWeeks: 0
        }
      };

      console.log('Processed team data:', JSON.stringify(team, null, 2));

      // Save to general fantasy teams collection
      await this.db.collection('generalFantasyTeams')
        .doc(userId)
        .set(team);

      console.log('General fantasy team saved successfully');
      return team;
    } catch (error) {
      console.error('Error saving general fantasy team:', error);
      throw new Error('Failed to save general fantasy team: ' + error.message);
    }
  }

  // Get general fantasy team
  async getGeneralFantasyTeam(userId) {
    try {
      const teamDoc = await this.db.collection('generalFantasyTeams')
        .doc(userId)
        .get();

      if (!teamDoc.exists) {
        return null;
      }

      return teamDoc.data();
    } catch (error) {
      console.error('Error getting general fantasy team:', error);
      throw new Error('Failed to get general fantasy team');
    }
  }

  // Delete general fantasy team
  async deleteGeneralFantasyTeam(userId) {
    try {
      await this.db.collection('generalFantasyTeams')
        .doc(userId)
        .delete();

      return true;
    } catch (error) {
      console.error('Error deleting general fantasy team:', error);
      throw new Error('Failed to delete general fantasy team');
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

  // Calculate team statistics using scoring engine (fantasy points from player performance)
  async calculateTeamStats(teamData) {
    try {
      const positionCosts = {
        GK: 1,
        DEF: 2,
        MID: 3,
        FWD: 5,
      };

      const positionCounts = { GK: 0, DEF: 0, MID: 0, FWD: 0 };
      let totalCost = 0;
      let totalFantasyPoints = 0;
      let playerScores = [];

      // Calculate costs and get fantasy points for selected players
      for (const playerId of teamData.selectedPlayers || []) {
        const player = await this.getPlayerById(playerId);
        if (player) {
          const cost = positionCosts[player.position] || 1;
          totalCost += cost;
          positionCounts[player.position]++;

          // Get player's fantasy points using scoring engine
          try {
            const playerStats = await this.scoringEngine.getPlayerStatistics(playerId);
            if (playerStats.success) {
              const playerFantasyPoints = playerStats.data.fantasy.pointsTotal;
              totalFantasyPoints += playerFantasyPoints;
              playerScores.push({
                playerId: playerId,
                playerName: player.name,
                position: player.position,
                fantasyPoints: playerFantasyPoints,
                breakdown: playerStats.data.fantasy.breakdown
              });
            }
          } catch (error) {
            console.warn(`Could not get fantasy points for player ${playerId}:`, error.message);
            // If scoring engine fails, use a default score based on position
            const defaultPoints = this.getDefaultPlayerFantasyPoints(player.position);
            totalFantasyPoints += defaultPoints;
            playerScores.push({
              playerId: playerId,
              playerName: player.name,
              position: player.position,
              fantasyPoints: defaultPoints,
              breakdown: { default: defaultPoints }
            });
          }
        }
      }

      // Calculate average fantasy points per player
      const averageFantasyPoints = teamData.selectedPlayers && teamData.selectedPlayers.length > 0 
        ? Math.round(totalFantasyPoints / teamData.selectedPlayers.length * 100) / 100 
        : 0;

      // Get top performing players
      const topPerformers = this.getTopPerformers(playerScores, 3);

      // Analyze team performance
      const teamPerformance = this.analyzeTeamPerformance(playerScores, positionCounts);

      return {
        // Budget and formation stats
        totalCost: totalCost,
        remainingBudget: 50 - totalCost,
        positionCounts: positionCounts,
        formation: `${positionCounts.DEF}-${positionCounts.MID}-${positionCounts.FWD}`,
        playerDistribution: {
          goalkeepers: positionCounts.GK,
          defenders: positionCounts.DEF,
          midfielders: positionCounts.MID,
          forwards: positionCounts.FWD
        },
        // Fantasy points stats (based on player performance)
        totalFantasyPoints: totalFantasyPoints,
        averageFantasyPoints: averageFantasyPoints,
        playerScores: playerScores,
        topPerformers: topPerformers,
        teamPerformance: teamPerformance,
        // Team analysis
        budgetEfficiency: Math.round((totalCost / 50) * 100) / 100,
        formationBalance: this.calculateFormationBalance(positionCounts)
      };
    } catch (error) {
      console.error('Error calculating team stats:', error);
      return {
        totalCost: 0,
        remainingBudget: 50,
        positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
        formation: 'Invalid',
        playerDistribution: { goalkeepers: 0, defenders: 0, midfielders: 0, forwards: 0 },
        totalFantasyPoints: 0,
        averageFantasyPoints: 0,
        playerScores: [],
        topPerformers: [],
        teamPerformance: { balance: 0, strength: 0, potential: 0 },
        budgetEfficiency: 0,
        formationBalance: 0
      };
    }
  }

  // Get default player fantasy points based on position (fallback when scoring engine fails)
  getDefaultPlayerFantasyPoints(position) {
    const defaultPoints = {
      GK: 15, // Goalkeepers typically score well due to clean sheets and saves
      DEF: 12, // Defenders get points from clean sheets and occasional goals
      MID: 18, // Midfielders are often the highest scorers due to goals and assists
      FWD: 16  // Forwards score goals but may not get as many assists
    };
    return defaultPoints[position] || 15;
  }

  // Get top performing players
  getTopPerformers(playerScores, count = 3) {
    return playerScores
      .sort((a, b) => b.fantasyPoints - a.fantasyPoints)
      .slice(0, count)
      .map(player => ({
        playerId: player.playerId,
        name: player.playerName,
        position: player.position,
        fantasyPoints: player.fantasyPoints
      }));
  }

  // Analyze team performance based on player fantasy points
  analyzeTeamPerformance(playerScores, positionCounts) {
    if (playerScores.length === 0) {
      return { balance: 0, strength: 0, potential: 0 };
    }

    const points = playerScores.map(p => p.fantasyPoints);
    const avgPoints = points.reduce((sum, score) => sum + score, 0) / points.length;
    const maxPoints = Math.max(...points);
    const minPoints = Math.min(...points);

    // Calculate balance (how consistent the team is)
    const variance = points.reduce((sum, score) => sum + Math.pow(score - avgPoints, 2), 0) / points.length;
    const balance = Math.max(0, 1 - (variance / 100)); // Normalize to 0-1

    // Calculate strength (overall team quality)
    const strength = Math.min(1, avgPoints / 25); // Normalize to 0-1, assuming 25 is excellent

    // Calculate potential (how much room for improvement)
    const potential = Math.max(0, (30 - avgPoints) / 30); // Assuming 30 is max potential

    return {
      balance: Math.round(balance * 100) / 100,
      strength: Math.round(strength * 100) / 100,
      potential: Math.round(potential * 100) / 100,
      averagePoints: Math.round(avgPoints * 100) / 100,
      highestPoints: maxPoints,
      lowestPoints: minPoints
    };
  }

  // Calculate formation balance
  calculateFormationBalance(positionCounts) {
    const totalPlayers = Object.values(positionCounts).reduce((sum, count) => sum + count, 0);
    if (totalPlayers === 0) return 0;

    const idealDistribution = { GK: 1, DEF: 4, MID: 4, FWD: 2 }; // 4-4-2 as ideal
    const balance = 1 - (
      Math.abs(positionCounts.GK - idealDistribution.GK) +
      Math.abs(positionCounts.DEF - idealDistribution.DEF) +
      Math.abs(positionCounts.MID - idealDistribution.MID) +
      Math.abs(positionCounts.FWD - idealDistribution.FWD)
    ) / 10; // Normalize to 0-1 scale

    return Math.round(balance * 100) / 100;
  }

  // Get player by ID using scoring engine's mock data service
  async getPlayerById(playerId) {
    try {
      // Use the scoring engine's mock data service to get player info
      const playerStats = await this.scoringEngine.getPlayerStatistics(playerId);
      if (playerStats.success) {
        return {
          id: playerId,
          position: playerStats.data.player.position,
          name: playerStats.data.player.name,
          teamId: playerStats.data.player.teamId,
          photoUrl: playerStats.data.player.photoUrl
        };
      }
    } catch (error) {
      console.warn(`Could not get player ${playerId} from scoring engine:`, error.message);
    }

    // Fallback to mock implementation if scoring engine fails
    return {
      id: playerId,
      position: 'MID', // Default position
      name: `Player ${playerId}`,
      teamId: 'unknown',
      photoUrl: ''
    };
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
      console.log('Validating team data:', JSON.stringify(teamData, null, 2));
      
      // Basic validation - check if required fields exist
      if (!teamData) {
        console.log('Validation failed: No team data provided');
        return {
          isValid: false,
          totalCost: 0,
          remainingBudget: 50,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
          errors: ['Team data is required'],
          formation: 'Invalid'
        };
      }

      // Check if team name exists
      if (!teamData.teamName || teamData.teamName.trim() === '') {
        return {
          isValid: false,
          totalCost: 0,
          remainingBudget: 50,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
          errors: ['Team name is required'],
          formation: 'Invalid'
        };
      }

      // Check if selected players exist
      if (!teamData.selectedPlayers || !Array.isArray(teamData.selectedPlayers)) {
        return {
          isValid: false,
          totalCost: 0,
          remainingBudget: 50,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
          errors: ['Selected players array is required'],
          formation: 'Invalid'
        };
      }

      // Check if formation exists (be more lenient)
      if (!teamData.formation) {
        console.log('Warning: No formation provided, using default');
        // Don't fail validation, just use a default formation
      }

      // For general fantasy teams, be more lenient with validation
      // Just check basic requirements without strict position validation
      const selectedPlayers = teamData.selectedPlayers;
      const errors = [];

      // Check if we have exactly 11 players (be more lenient)
      if (selectedPlayers.length !== 11) {
        console.log(`Warning: Team has ${selectedPlayers.length} players instead of 11`);
        // For general fantasy teams, we'll be more lenient
        if (selectedPlayers.length < 11) {
          errors.push(`Team must have exactly 11 starting players (currently has ${selectedPlayers.length})`);
        } else {
          console.log('Team has more than 11 players, this might be okay for general fantasy teams');
        }
      }

      // Check if we have substitutes (optional but good to have)
      const substitutes = teamData.substitutes || [];
      if (substitutes.length === 0) {
        // This is just a warning, not an error
        console.log('Warning: No substitutes selected');
      }

      // For general fantasy teams, we'll be more lenient with budget and position validation
      // since we don't have real player data during validation
      const totalCost = teamData.totalTeamValue || 0;
      const remainingBudget = teamData.remainingBudget || 50;

      // Basic budget check (be very lenient for general fantasy teams)
      if (totalCost > 200) { // Very high limit for general fantasy teams
        console.log(`Warning: Team cost (${totalCost}) seems very high`);
        errors.push(`Team cost (${totalCost}) seems too high`);
      }

      // For general fantasy teams, we'll be very lenient with validation
      // Only fail if there are critical errors
      const isValid = selectedPlayers.length >= 11 && totalCost <= 200 && errors.length === 0;

      const result = {
        isValid: isValid,
        totalCost: totalCost,
        remainingBudget: remainingBudget,
        positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 }, // We don't calculate this for general teams
        errors: errors,
        formation: teamData.formation || 'Unknown'
      };

      console.log('Validation result:', JSON.stringify(result, null, 2));
      return result;
    } catch (error) {
      console.error('Error validating team:', error);
      return {
        isValid: false,
        totalCost: 0,
        remainingBudget: 50,
        positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
        errors: ['Error validating team: ' + error.message],
        formation: 'Invalid'
      };
    }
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
