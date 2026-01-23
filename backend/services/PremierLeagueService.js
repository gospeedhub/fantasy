// const MockDataService = require('./MockDataService'); // COMMENTED OUT - Using Firestore instead
const ApiFootballService = require('./ApiFootballService');
const admin = require('firebase-admin');

class PremierLeagueService {
  constructor() {
    // this.mockDataService = new MockDataService(); // COMMENTED OUT - Using Firestore instead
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

  /**
   * Sanitize season string for use as Firestore document ID
   * Firestore document IDs cannot contain "/" - replace with "_"
   */
  _sanitizeSeasonId(season) {
    if (!season) return '2025_26'; // Default fallback
    return season.toString().replace(/\//g, '_');
  }

  /**
   * Get all Premier League teams from Firestore
   * Expected Firestore structure: collection('teams') with documents keyed by team ID
   * If your collection structure is different, update the collection name and field mappings below
   */
  async getAllTeams() {
    try {
      // REAL DATA: Fetch from Firestore
      const teamsSnapshot = await this.db.collection('teams').get();
      const teams = [];
      
      teamsSnapshot.forEach(doc => {
        const data = doc.data();
        teams.push({
          id: data.id || doc.id,
          name: data.name,
          shortName: data.shortName || data.short_name,
          fullName: data.fullName || data.full_name || data.name,
          city: data.city || '',
          stadium: data.stadium || '',
          capacity: data.capacity || 0,
          founded: data.founded || 0,
          logoUrl: data.logoUrl || data.logo_url || '',
          primaryColor: data.primaryColor || data.primary_color || '#1e40af',
          secondaryColor: data.secondaryColor || data.secondary_color || '#ffffff',
          leaguePosition: data.leaguePosition || data.league_position || 0,
          points: data.points || 0,
          gamesPlayed: data.gamesPlayed || data.games_played || 0,
          wins: data.wins || 0,
          draws: data.draws || 0,
          losses: data.losses || 0,
          goalsFor: data.goalsFor || data.goals_for || 0,
          goalsAgainst: data.goalsAgainst || data.goals_against || 0,
          goalDifference: data.goalDifference || data.goal_difference || 0,
          manager: data.manager || 'Unknown',
          website: data.website || ''
        });
      });

      // Sort by league position if available
      teams.sort((a, b) => {
        const posA = a.leaguePosition || 999;
        const posB = b.leaguePosition || 999;
        return posA - posB;
      });

      console.log(`[FIRESTORE] Fetched ${teams.length} teams from Firestore`);
      return teams;

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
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
      */
    } catch (error) {
      console.error('[ERROR] Error fetching teams from Firestore:', error);
      throw error;
    }
  }

  /**
   * Get team by ID from Firestore
   * Expected Firestore structure: collection('teams').doc(teamId)
   */
  async getTeamById(teamId) {
    try {
      // REAL DATA: Fetch from Firestore
      const teamDoc = await this.db.collection('teams').doc(teamId.toString()).get();
      
      if (!teamDoc.exists) {
        throw new Error('Team not found');
      }

      const data = teamDoc.data();
      const team = {
        id: data.id || teamDoc.id,
        name: data.name,
        shortName: data.shortName || data.short_name,
        fullName: data.fullName || data.full_name || data.name,
        city: data.city || '',
        stadium: data.stadium || '',
        capacity: data.capacity || 0,
        founded: data.founded || 0,
        logoUrl: data.logoUrl || data.logo_url || '',
        primaryColor: data.primaryColor || data.primary_color || '#1e40af',
        secondaryColor: data.secondaryColor || data.secondary_color || '#ffffff',
        leaguePosition: data.leaguePosition || data.league_position || 0,
        points: data.points || 0,
        gamesPlayed: data.gamesPlayed || data.games_played || 0,
        wins: data.wins || 0,
        draws: data.draws || 0,
        losses: data.losses || 0,
        goalsFor: data.goalsFor || data.goals_for || 0,
        goalsAgainst: data.goalsAgainst || data.goals_against || 0,
        goalDifference: data.goalDifference || data.goal_difference || 0,
        manager: data.manager || 'Unknown',
        website: data.website || ''
      };

      console.log(`[FIRESTORE] Fetched team ${teamId} from Firestore: ${team.name}`);
      return team;

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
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
      */
    } catch (error) {
      console.error('[ERROR] Error fetching team from Firestore:', error);
      throw error;
    }
  }

  /**
   * Get team players from Firestore
   * Expected Firestore structure: collection('players') with teamId field
   * Player statistics: collection('players').doc(playerId).collection('statistics').doc(season)
   */
  async getTeamPlayers(teamId) {
    try {
      // REAL DATA: Fetch players from Firestore
      let playersQuery = this.db.collection('players').where('teamId', '==', teamId.toString());
      const playersSnapshot = await playersQuery.get();
      
      const players = [];
      
      for (const doc of playersSnapshot.docs) {
        const playerData = doc.data();
        
        // Try to get player statistics from subcollection
        let stats = null;
        try {
          // Try current season first (adjust season as needed)
          const season = '2025/26'; // Current season format
          const seasonId = this._sanitizeSeasonId(season);
          const statsDoc = await doc.ref.collection('statistics').doc(seasonId).get();
          if (statsDoc.exists) {
            stats = statsDoc.data();
          }
        } catch (statsError) {
          console.log(`[INFO] No statistics found for player ${doc.id}`);
        }

        const player = {
          id: playerData.id || doc.id,
          name: playerData.name,
          teamId: playerData.teamId || playerData.team_id,
          teamShortName: playerData.teamShortName || playerData.team_short_name || '',
          teamName: playerData.teamName || playerData.team_name || '',
          position: playerData.position || 'MID',
          age: playerData.age || 0,
          nationality: playerData.nationality || '',
          overallRating: playerData.overallRating || playerData.overall_rating || 70,
          marketValue: playerData.marketValue || playerData.market_value || 0,
          photoUrl: playerData.photoUrl || playerData.photo_url || playerData.imageUrl || playerData.image_url || '',
          pointsColor: playerData.pointsColor || playerData.points_color || '#008000',
          imageUrl: playerData.imageUrl || playerData.image_url || playerData.photoUrl || playerData.photo_url || '',
          points: playerData.points || 0,
          stats: stats ? {
            goals: stats.goals || 0,
            assists: stats.assists || 0,
            appearances: stats.appearances || 0,
            minutesPlayed: stats.minutesPlayed || stats.minutes_played || 0,
            shotsOnTarget: stats.shotsOnTarget || stats.shots_on_target || 0,
            keyPasses: stats.keyPasses || stats.key_passes || 0,
            cleanSheets: stats.cleanSheets || stats.clean_sheets || 0,
            tackles: stats.tackles || 0,
            blocks: stats.blocks || 0,
            interceptions: stats.interceptions || 0,
            clearances: stats.clearances || 0,
            saves: stats.saves || 0,
            penaltySaves: stats.penaltySaves || stats.penalty_saves || 0,
            goalsAgainst: stats.goalsAgainst || stats.goals_against || 0,
            yellowCards: stats.yellowCards || stats.yellow_cards || 0,
            redCards: stats.redCards || stats.red_cards || 0,
          } : {
            goals: 0,
            assists: 0,
            appearances: 0,
            minutesPlayed: 0,
            shotsOnTarget: 0,
            keyPasses: 0,
            cleanSheets: 0,
            tackles: 0,
            blocks: 0,
            interceptions: 0,
            clearances: 0,
            saves: 0,
            penaltySaves: 0,
            goalsAgainst: 0,
            yellowCards: 0,
            redCards: 0,
          }
        };
        
        players.push(player);
      }

      console.log(`[FIRESTORE] Fetched ${players.length} players for team ${teamId} from Firestore`);
      return players;

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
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
      */
    } catch (error) {
      console.error('[ERROR] Error fetching team players from Firestore:', error);
      throw error;
    }
  }

  /**
   * Get team statistics from Firestore
   * Expected Firestore structure: collection('standings').doc(season).collection('teams').doc(teamId)
   */
  async getTeamStats(teamId) {
    try {
      // REAL DATA: Fetch from Firestore
      const season = '2025/26'; // Current season format
      const seasonId = this._sanitizeSeasonId(season);
      const standingDoc = await this.db
        .collection('standings')
        .doc(seasonId)
        .collection('teams')
        .doc(teamId.toString())
        .get();

      if (!standingDoc.exists) {
        throw new Error('Team stats not found');
      }

      const standingData = standingDoc.data();
      const team = await this.getTeamById(teamId);

      // Calculate additional statistics
      const winRate = standingData.gamesPlayed > 0 
        ? ((standingData.wins / standingData.gamesPlayed) * 100).toFixed(1) 
        : 0;
      const goalsPerGame = standingData.gamesPlayed > 0 
        ? (standingData.goalsFor / standingData.gamesPlayed).toFixed(2) 
        : 0;
      const goalsConcededPerGame = standingData.gamesPlayed > 0 
        ? (standingData.goalsAgainst / standingData.gamesPlayed).toFixed(2) 
        : 0;

      return {
        ...standingData,
        position: standingData.position || 0,
        teamName: team?.name || '',
        teamShortName: team?.shortName || '',
        winRate: parseFloat(winRate),
        goalsPerGame: parseFloat(goalsPerGame),
        goalsConcededPerGame: parseFloat(goalsConcededPerGame),
        cleanSheets: 0, // Would need additional data
        form: 'WWDLW', // Would need recent match data
        lastFiveResults: ['W', 'W', 'D', 'L', 'W'], // Would need recent match data
      };

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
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
      */
    } catch (error) {
      console.error('[ERROR] Error fetching team stats from Firestore:', error);
      throw error;
    }
  }

  /**
   * Get league table from Firestore
   * Expected Firestore structure: collection('standings').doc(season).collection('teams')
   */
  async getLeagueTable() {
    try {
      // REAL DATA: Fetch from Firestore
      const season = '2025/26'; // Current season format
      const seasonId = this._sanitizeSeasonId(season);
      const standingsSnapshot = await this.db
        .collection('standings')
        .doc(seasonId)
        .collection('teams')
        .orderBy('position', 'asc')
        .get();

      const standings = [];
      standingsSnapshot.forEach(doc => {
        const data = doc.data();
        standings.push({
          teamId: data.teamId || doc.id,
          position: data.position || 0,
          points: data.points || 0,
          gamesPlayed: data.gamesPlayed || data.games_played || 0,
          wins: data.wins || 0,
          draws: data.draws || 0,
          losses: data.losses || 0,
          goalsFor: data.goalsFor || data.goals_for || 0,
          goalsAgainst: data.goalsAgainst || data.goals_against || 0,
          goalDifference: data.goalDifference || data.goal_difference || 0,
        });
      });

      console.log(`[FIRESTORE] Fetched ${standings.length} standings from Firestore`);
      return standings;

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
      const standings = await this.mockDataService.getStandings();
      return standings;
      */
    } catch (error) {
      console.error('[ERROR] Error fetching league table from Firestore:', error);
      throw error;
    }
  }

  /**
   * Get fixtures from Firestore
   * Expected Firestore structure: collection('fixtures').doc(season).collection('matches')
   */
  async getFixtures() {
    try {
      // REAL DATA: Fetch from Firestore
      const season = '2025/26'; // Current season format
      const seasonId = this._sanitizeSeasonId(season);
      const fixturesSnapshot = await this.db
        .collection('fixtures')
        .doc(seasonId)
        .collection('matches')
        .get();

      const fixtures = [];
      fixturesSnapshot.forEach(doc => {
        const data = doc.data();
        // Flutter compatibility: ensure 'kickoff' field is available
        const kickoffValue = data.kickoff || data.date || '';
        const weekValue = data.week || data.gameweek || 0;
        
        fixtures.push({
          id: data.id || doc.id,
          homeTeamId: data.homeTeamId || data.home_team_id,
          awayTeamId: data.awayTeamId || data.away_team_id,
          homeTeamName: data.homeTeamName || data.home_team_name || '',
          awayTeamName: data.awayTeamName || data.away_team_name || '',
          homeTeamScore: data.homeTeamScore || data.home_team_score || null,
          awayTeamScore: data.awayTeamScore || data.away_team_score || null,
          date: data.date || kickoffValue, // Keep 'date' for backward compatibility
          kickoff: kickoffValue, // Flutter expects 'kickoff' field
          status: data.status || 'NS',
          venue: data.venue || '',
          referee: data.referee || '',
          season: data.season || season,
          gameweek: data.gameweek || weekValue,
          week: weekValue, // Flutter compatibility: also return as 'week'
          round: data.round || '',
          leagueId: data.leagueId || 39,
        });
      });

      console.log(`[FIRESTORE] Fetched ${fixtures.length} fixtures from Firestore`);
      return fixtures;

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
      const fixtures = await this.mockDataService.getFixtures();
      return fixtures;
      */
    } catch (error) {
      console.error('[ERROR] Error fetching fixtures from Firestore:', error);
      throw error;
    }
  }

  /**
   * Get player statistics from Firestore
   * Expected Firestore structure: collection('players').doc(playerId).collection('statistics').doc(season)
   */
  async getPlayerStats(playerId) {
    try {
      // REAL DATA: Fetch from Firestore
      const season = '2025/26'; // Current season format
      
      // Get player basic info
      const playerDoc = await this.db.collection('players').doc(playerId.toString()).get();
      if (!playerDoc.exists) {
        throw new Error('Player not found');
      }

      // Get player statistics
      const statsDoc = await this.db
        .collection('players')
        .doc(playerId.toString())
        .collection('statistics')
        .doc(season)
        .get();

      if (!statsDoc.exists) {
        throw new Error('Player stats not found');
      }

      const playerData = playerDoc.data();
      const stats = statsDoc.data();

      // Calculate additional statistics
      const goalsPerGame = stats.appearances > 0 
        ? (stats.goals / stats.appearances).toFixed(2) 
        : 0;
      const assistsPerGame = stats.appearances > 0 
        ? (stats.assists / stats.appearances).toFixed(2) 
        : 0;
      const minutesPerGame = stats.appearances > 0 
        ? Math.round(stats.minutesPlayed / stats.appearances) 
        : 0;
      const shotsAccuracy = stats.shotsOnTarget > 0 
        ? ((stats.shotsOnTarget / (stats.shotsOnTarget + (stats.goals * 2))) * 100).toFixed(1) 
        : 0;

      return {
        ...stats,
        player: {
          id: playerData.id || playerDoc.id,
          name: playerData.name,
          teamId: playerData.teamId || playerData.team_id,
          position: playerData.position,
          photoUrl: playerData.photoUrl || playerData.photo_url || playerData.imageUrl || playerData.image_url,
        },
        goalsPerGame: parseFloat(goalsPerGame),
        assistsPerGame: parseFloat(assistsPerGame),
        minutesPerGame: minutesPerGame,
        shotsAccuracy: parseFloat(shotsAccuracy),
      };

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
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
      */
    } catch (error) {
      console.error('[ERROR] Error fetching player stats from Firestore:', error);
      throw error;
    }
  }

  // Get player details with statistics (with API-Football fallback)
  async getPlayerDetails(playerId, teamName = null) {
    try {
      console.log(`[PREMIER LEAGUE] Fetching player details for ID: ${playerId}${teamName ? ` (Team: ${teamName})` : ''}`);
      
      // REAL DATA: First try Firestore
      try {
        const playerDoc = await this.db.collection('players').doc(playerId.toString()).get();
        if (playerDoc.exists) {
          const playerData = playerDoc.data();
          const season = '2025/26'; // Current season format
          const seasonId = this._sanitizeSeasonId(season);
          
          // Get statistics
          let stats = null;
          try {
            const statsDoc = await playerDoc.ref.collection('statistics').doc(seasonId).get();
            if (statsDoc.exists) {
              stats = statsDoc.data();
            }
          } catch (statsError) {
            console.log(`[INFO] No statistics found for player ${playerId}`);
          }

          const player = {
            id: playerData.id || playerDoc.id,
            name: playerData.name,
            teamId: playerData.teamId || playerData.team_id,
            teamName: playerData.teamName || playerData.team_name || '',
            teamShortName: playerData.teamShortName || playerData.team_short_name || 'UNK',
            position: playerData.position || 'UNK',
            age: playerData.age || 0,
            nationality: playerData.nationality || 'Unknown',
            overallRating: playerData.overallRating || playerData.overall_rating || 0,
            marketValue: playerData.marketValue || playerData.market_value || 0,
            photoUrl: playerData.photoUrl || playerData.photo_url || playerData.imageUrl || playerData.image_url || '',
            pointsColor: playerData.pointsColor || playerData.points_color || '#008000',
            imageUrl: playerData.imageUrl || playerData.image_url || playerData.photoUrl || playerData.photo_url || '',
            points: playerData.points || 0,
            stats: stats ? {
              minutes: stats.minutesPlayed || stats.minutes_played || 0,
              goals: stats.goals || 0,
              assists: stats.assists || 0,
              shotsOnTarget: stats.shotsOnTarget || stats.shots_on_target || 0,
              keyPasses: stats.keyPasses || stats.key_passes || 0,
              cleanSheet: stats.cleanSheets || stats.clean_sheets || 0,
              tackles: stats.tackles || 0,
              blocks: stats.blocks || 0,
              interceptions: stats.interceptions || 0,
              clearances: stats.clearances || 0,
              saves: stats.saves || 0,
              penaltySaves: stats.penaltySaves || stats.penalty_saves || 0,
              goalsAgainst: stats.goalsAgainst || stats.goals_against || 0,
              yellowCards: stats.yellowCards || stats.yellow_cards || 0,
              redCards: stats.redCards || stats.red_cards || 0
            } : {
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
            }
          };

          console.log(`[FIRESTORE] Player ${playerId} found in Firestore: ${player.name}`);
          return player;
        }
      } catch (firestoreError) {
        console.log(`[INFO] Player ${playerId} not found in Firestore, trying API-Football fallback`);
      }

      // Second try: Check cache
      const cachedPlayer = await this.getCachedPlayer(playerId);
      if (cachedPlayer) {
        console.log(`[INFO] Player ${playerId} found in cache: ${cachedPlayer.name}`);
        return cachedPlayer;
      }
      
      // Third try: API-Football fallback with team context
      console.log(`[FALLBACK] Player ${playerId} not found in Firestore or cache, trying API-Football${teamName ? ` with team context: ${teamName}` : ''}`);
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
        error: `Player ${playerId} not found in Firestore or API-Football`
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

  // Enrich player with statistics from Firestore
  async enrichPlayerWithStats(player) {
    try {
      // REAL DATA: Get stats from Firestore
      const season = '2025/26'; // Current season format
      const seasonId = this._sanitizeSeasonId(season);
      const statsDoc = await this.db
        .collection('players')
        .doc(player.id.toString())
        .collection('statistics')
        .doc(seasonId)
        .get();

      if (statsDoc.exists) {
        const stats = statsDoc.data();
        
        // Calculate additional statistics
        const goalsPerGame = stats.appearances > 0 
          ? (stats.goals / stats.appearances).toFixed(2) 
          : 0;
        const assistsPerGame = stats.appearances > 0 
          ? (stats.assists / stats.appearances).toFixed(2) 
          : 0;
        const minutesPerGame = stats.appearances > 0 
          ? Math.round(stats.minutesPlayed / stats.appearances) 
          : 0;
        const shotsAccuracy = stats.shotsOnTarget > 0 
          ? ((stats.shotsOnTarget / (stats.shotsOnTarget + (stats.goals * 2))) * 100).toFixed(1) 
          : 0;
        
        return {
          ...player,
          stats: {
            ...player.stats,
            goals: stats.goals || 0,
            assists: stats.assists || 0,
            appearances: stats.appearances || 0,
            minutesPlayed: stats.minutesPlayed || stats.minutes_played || 0,
            shotsOnTarget: stats.shotsOnTarget || stats.shots_on_target || 0,
            keyPasses: stats.keyPasses || stats.key_passes || 0,
            cleanSheets: stats.cleanSheets || stats.clean_sheets || 0,
            tackles: stats.tackles || 0,
            blocks: stats.blocks || 0,
            interceptions: stats.interceptions || 0,
            clearances: stats.clearances || 0,
            saves: stats.saves || 0,
            penaltySaves: stats.penaltySaves || stats.penalty_saves || 0,
            goalsAgainst: stats.goalsAgainst || stats.goals_against || 0,
            yellowCards: stats.yellowCards || stats.yellow_cards || 0,
            redCards: stats.redCards || stats.red_cards || 0,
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

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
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
      */
    } catch (error) {
      console.error('[ERROR] Error enriching player with stats from Firestore:', error);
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
        // Try to get player's team ID from Firestore
        try {
          const playerDoc = await this.db.collection('players').doc(playerId.toString()).get();
          if (playerDoc.exists) {
            const playerData = playerDoc.data();
            teamId = playerData.teamId || playerData.team_id;
            if (teamId) {
              console.log(`[API-FOOTBALL] Found team ID ${teamId} from Firestore for player ${playerId}`);
            }
          }
        } catch (firestoreError) {
          // Continue to fallback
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

  // Get player's team ID from Firestore
  async getPlayerTeamId(playerId) {
    try {
      // REAL DATA: Try Firestore first
      const playerDoc = await this.db.collection('players').doc(playerId.toString()).get();
      if (playerDoc.exists) {
        const playerData = playerDoc.data();
        if (playerData.teamId || playerData.team_id) {
          return (playerData.teamId || playerData.team_id).toString();
        }
      }
      
      // Try cache
      const cachedPlayer = await this.getCachedPlayer(playerId);
      if (cachedPlayer && cachedPlayer.teamId) {
        return cachedPlayer.teamId.toString();
      }
      
      return null;

      /* COMMENTED OUT - MOCK DATA IMPLEMENTATION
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
      */
    } catch (error) {
      console.error('[ERROR] Error getting player team ID from Firestore:', error);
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
