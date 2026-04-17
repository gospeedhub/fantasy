// const MockDataService = require('./MockDataService'); // COMMENTED OUT - Using Firestore instead
const ApiFootballService = require("./ApiFootballService");
const { FieldValue } = require("firebase-admin/firestore");
const admin = require("firebase-admin");
const appConfig = require("../config/app_config");

class PremierLeagueService {
  constructor() {
    // this.mockDataService = new MockDataService(); // COMMENTED OUT - Using Firestore instead
    this.apiFootballService = new ApiFootballService();
    this.db = admin.firestore();

    // Team name to API-Football ID mapping for efficient player fetching
    this.teamNameToApiFootballId = {
      "Arsenal": 50,
      "Aston Villa": 66,
      "Brentford": 55,
      "Brighton": 51,
      "Chelsea": 49,
      "Crystal Palace": 52,
      "Everton": 45,
      "Fulham": 36,
      "Ipswich Town": 57,
      "Leicester City": 46,
      "Liverpool": 40,
      "Manchester City": 50,
      "Manchester United": 33,
      "Newcastle United": 34,
      "Nottingham Forest": 65,
      "Southampton": 41,
      "Tottenham": 47,
      "West Ham United": 48,
      "Wolverhampton Wanderers": 39,
    };
  }

  /**
   * Sanitize season string for use as Firestore document ID
   * Firestore document IDs cannot contain "/" - replace with "_"
   */
  _sanitizeSeasonId(season) {
    if (!season) return this._getSeasonId();
    return season.toString().replace(/\//g, "_");
  }

  /**
   * Internal helper to get current season string from config
   */
  _getSeasonId() {
    return appConfig.getCurrentSeasonString().replace(/\//g, "_");
  }

  /**
   * Get a Firestore document reference for a match
   * Prioritizes nested fixtures but falls back to top-level if exists
   * @param {string} matchId - Match ID
   * @param {string} season - Optional season identifier
   */
  async getMatchRef(matchId, season = null) {
    const numericId = matchId.toString().replace("match_", "");
    const seasonId = this._sanitizeSeasonId(season || appConfig.getCurrentSeasonString());
    
    // 1. Primary path: fixtures/{season}/matches/{id}
    const nestedRef = this.db.collection("fixtures").doc(seasonId).collection("matches").doc(numericId);
    const nestedSnap = await nestedRef.get();
    
    if (nestedSnap.exists) {
      return nestedRef;
    }

    // 2. Legacy fallback: matches/{id}
    const legacyRef = this.db.collection("matches").doc(numericId);
    const legacySnap = await legacyRef.get();
    
    if (legacySnap.exists) {
      console.log(`[INFO] PremierLeagueService: Using legacy match path for ${matchId}`);
      return legacyRef;
    }

    // 3. Last resort: search all seasons
    return await this.findMatchAcrossSeasons(matchId);
  }

  /**
   * Find a match document anywhere in the system using Collection Group
   * @param {string} matchId - Match ID
   */
  async findMatchAcrossSeasons(matchId) {
    const numericId = matchId.toString().replace("match_", "");
    console.log(`[INFO] PremierLeagueService: Searching for match ${numericId} across all collections...`);
    
    const snapshot = await this.db.collectionGroup("matches")
      .where("id", "==", parseInt(numericId))
      .limit(1)
      .get();

    if (!snapshot.empty) {
      return snapshot.docs[0].ref;
    }

    // Return the default nested reference even if it doesn't exist yet (for creation/updates)
    const seasonId = this._getSeasonId();
    return this.db.collection("fixtures").doc(seasonId).collection("matches").doc(numericId);
  }

  /**
   * Get all Premier League teams from Firestore
   * Expected Firestore structure: collection('teams') with documents keyed by team ID
   * If your collection structure is different, update the collection name and field mappings below
   */
  async getAllTeams() {
    try {
      // REAL DATA: Fetch from Firestore
      const teamsSnapshot = await this.db.collection("teams").get();

      let teams = teamsSnapshot.docs.map((doc) => {
        const data = doc.data();
        return {
          id: data.id || doc.id,
          name: data.name,
          shortName: data.shortName || data.short_name,
          fullName: data.fullName || data.full_name || data.name,
          city: data.city || "",
          stadium: data.stadium || "",
          capacity: data.capacity || 0,
          founded: data.founded || 0,
          logoUrl: data.logoUrl || data.logo_url || "",
          crestUrl: data.crestUrl || data.logo_url || data.logoUrl || "",
          primaryColor: data.primaryColor || data.primary_color || "#1e40af",
          secondaryColor: data.secondaryColor || data.secondary_color || "#ffffff",
          leaguePosition: data.leaguePosition || data.league_position || 0,
          points: data.points || 0,
          gamesPlayed: data.gamesPlayed || data.games_played || 0,
          wins: data.wins || 0,
          draws: data.draws || 0,
          losses: data.losses || 0,
          goalsFor: data.goalsFor || data.goals_for || 0,
          goalsAgainst: data.goalsAgainst || data.goals_against || 0,
          goalDifference: data.goalDifference || data.goal_difference || 0,
          manager: data.manager || "Unknown",
          website: data.website || "",
        };
      });

      // If no teams in Firestore, trigger a sync
      if (teams.length === 0) {
        console.log("[SMART LOAD] No teams found in Firestore, syncing from API...");
        await this.syncAllTeamsToFirestore();
        // Re-fetch after sync
        const syncedSnapshot = await this.db.collection("teams").get();
        teams = syncedSnapshot.docs.map((doc) => {
          const data = doc.data();
          return {
            id: data.id || doc.id,
            name: data.name,
            shortName: data.shortName || data.short_name,
            fullName: data.fullName || data.full_name || data.name,
            city: data.city || "",
            stadium: data.stadium || "",
            capacity: data.capacity || 0,
            founded: data.founded || 0,
            logoUrl: data.logoUrl || data.logo_url || "",
            crestUrl: data.crestUrl || data.logo_url || data.logoUrl || "",
            primaryColor: data.primaryColor || data.primary_color || "#1e40af",
            secondaryColor: data.secondaryColor || data.secondary_color || "#ffffff",
            leaguePosition: data.leaguePosition || data.league_position || 0,
            points: data.points || 0,
            gamesPlayed: data.gamesPlayed || data.games_played || 0,
            wins: data.wins || 0,
            draws: data.draws || 0,
            losses: data.losses || 0,
            goalsFor: data.goalsFor || data.goals_for || 0,
            goalsAgainst: data.goalsAgainst || data.goals_against || 0,
            goalDifference: data.goalDifference || data.goal_difference || 0,
            manager: data.manager || "Unknown",
            website: data.website || "",
          };
        });
      }

      // BACKEND MERGE: Automatically merge with standings to get live stats
      try {
        const standings = await this.getLeagueTable();
        const standingsMap = {};
        standings.forEach((s) => {
          standingsMap[s.teamId.toString()] = s;
        });

        teams = teams.map((team) => {
          const stats = standingsMap[team.id.toString()];
          if (stats) {
            return {
              ...team,
              leaguePosition: stats.position ?? team.leaguePosition ?? 0,
              points: stats.points ?? team.points ?? 0,
              gamesPlayed: stats.gamesPlayed ?? team.gamesPlayed ?? 0,
              wins: stats.wins ?? team.wins ?? 0,
              draws: stats.draws ?? team.draws ?? 0,
              losses: stats.losses ?? team.losses ?? 0,
              goalsFor: stats.goalsFor ?? team.goalsFor ?? 0,
              goalsAgainst: stats.goalsAgainst ?? team.goalsAgainst ?? 0,
              goalDifference: stats.goalDifference ?? team.goalDifference ?? 0,
            };
          }
          return team;
        });
      } catch (mergeError) {
        console.error("[PREMIER LEAGUE] Error merging standings during getAllTeams:", mergeError.message);
      }

      // Sort by league position after merge
      teams.sort((a, b) => {
        const posA = a.leaguePosition || 999;
        const posB = b.leaguePosition || 999;
        return posA - posB;
      });

      console.log(`[FIRESTORE] Fetched and merged ${teams.length} teams from Firestore`);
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
      console.error("[ERROR] Error fetching teams from Firestore:", error);
      throw error;
    }
  }

  /**
   * Get all Premier League teams merged with their current standings
   * Efficiently performs both lookups and merges them on the backend
   */
  async getAllTeamsWithStandings() {
    try {
      // Parallel fetch for speed
      const [teams, standings] = await Promise.all([
        this.getAllTeams(),
        this.getLeagueTable(),
      ]);

      const standingsMap = {};
      standings.forEach((s) => {
        standingsMap[s.teamId.toString()] = s;
      });

      const mergedTeams = teams.map((team) => {
        const stats = standingsMap[team.id.toString()];
        if (stats) {
          return {
            ...team,
            leaguePosition: stats.position || team.leaguePosition || 0,
            points: stats.points || 0,
            gamesPlayed: stats.gamesPlayed || 0,
            wins: stats.wins || 0,
            draws: stats.draws || 0,
            losses: stats.losses || 0,
            goalsFor: stats.goalsFor || 0,
            goalsAgainst: stats.goalsAgainst || 0,
            goalDifference: stats.goalDifference || 0,
          };
        }
        return team;
      });

      console.log(`[BACKEND MERGE] Merged standings for ${mergedTeams.length} teams`);
      return mergedTeams;
    } catch (error) {
      console.error("[ERROR] Error in getAllTeamsWithStandings:", error);
      // Fallback to just teams if standings fail
      return this.getAllTeams();
    }
  }

  /**
   * Get team by ID from Firestore
   * Expected Firestore structure: collection('teams').doc(teamId)
   */
  async getTeamById(teamId) {
    try {
      let teamDoc = await this.db.collection("teams").doc(teamId.toString()).get();

      if (!teamDoc.exists || (teamDoc.exists && teamDoc.data().manager === "Unknown")) {
        console.log(`[SMART LOAD] Team ${teamId} needs sync (missing or unknown manager), syncing from API...`);
        try {
          await this.syncSpecificTeamToFirestore(teamId);
          // Re-fetch after sync
          teamDoc = await this.db.collection("teams").doc(teamId.toString()).get();
        } catch (syncError) {
          console.error(`[ERROR] Sync failed for team ${teamId}:`, syncError);
        }
      }

      if (!teamDoc.exists) {
        throw new Error("Team not found");
      }

      const data = teamDoc.data();
      const team = {
        id: data.id || teamDoc.id,
        name: data.name,
        shortName: data.shortName || data.short_name,
        fullName: data.fullName || data.full_name || data.name,
        city: data.city || "",
        stadium: data.stadium || "",
        capacity: data.capacity || 0,
        founded: data.founded || 0,
        logoUrl: data.logoUrl || data.logo_url || "",
        crestUrl: data.crestUrl || data.logo_url || data.logoUrl || "",
        primaryColor: data.primaryColor || data.primary_color || "#1e40af",
        secondaryColor: data.secondaryColor || data.secondary_color || "#ffffff",
        leaguePosition: data.leaguePosition || data.league_position || 0,
        points: data.points || 0,
        gamesPlayed: data.gamesPlayed || data.games_played || 0,
        wins: data.wins || 0,
        draws: data.draws || 0,
        losses: data.losses || 0,
        goalsFor: data.goalsFor || data.goals_for || 0,
        goalsAgainst: data.goalsAgainst || data.goals_against || 0,
        goalDifference: data.goalDifference || data.goal_difference || 0,
        manager: data.manager || "Unknown",
        website: data.website || "",
      };

      console.log(`[FIRESTORE] Fetched team ${teamId} from Firestore: ${team.name}`);

      // BACKEND MERGE: Automatically merge with standings to get live stats
      try {
        const standings = await this.getLeagueTable();
        const teamStanding = standings.find((s) => s.teamId.toString() === team.id.toString());

        if (teamStanding) {
          return {
            ...team,
            leaguePosition: teamStanding.position ?? team.leaguePosition ?? 0,
            points: teamStanding.points ?? team.points ?? 0,
            gamesPlayed: teamStanding.gamesPlayed ?? team.gamesPlayed ?? 0,
            wins: teamStanding.wins ?? team.wins ?? 0,
            draws: teamStanding.draw ?? team.draws ?? 0,
            losses: teamStanding.losses ?? team.losses ?? 0,
            goalsFor: teamStanding.goalsFor ?? team.goalsFor ?? 0,
            goalsAgainst: teamStanding.goalsAgainst ?? team.goalsAgainst ?? 0,
            goalDifference: teamStanding.goalDifference ?? team.goalDifference ?? 0,
          };
        }
      } catch (mergeError) {
        console.error(`[PREMIER LEAGUE] Error merging standings for team ${teamId}:`, mergeError.message);
      }

      return team;
    } catch (error) {
      console.error("[ERROR] Error fetching team from Firestore:", error);
      throw error;
    }
  }

  /**
   * Get multiple players by their IDs in a single batch
   * @param {Array<String|Number>} playerIds - Array of player IDs
   * @return {Promise<Array>} Array of player objects
   */
  async getPlayersBatch(playerIds) {
    if (!playerIds || playerIds.length === 0) return [];

    try {
      const uniqueIds = [...new Set(playerIds.map((id) => id.toString()))];
      const refs = uniqueIds.map((id) => this.db.collection("players").doc(id));

      const docs = await this.db.getAll(...refs);
      const players = [];

      docs.forEach((doc) => {
        if (doc.exists) {
          const data = doc.data();
          players.push({
            ...data,
            id: data.id || doc.id,
            name: data.name || "Unknown Player",
            teamId: data.teamId || data.team_id || "",
            teamName: data.teamName || data.team_name || "",
            teamShortName: data.teamShortName || data.team_short_name || "UNK",
            position: data.position || "MID",
            photoUrl: data.photoUrl || data.imageUrl || "",
            marketValue: data.marketValue || 0,
            overallRating: data.overallRating || 70,
          });
        }
      });

      console.log(`[BATCH] Fetched ${players.length} players from Firestore in one request`);
      return players;
    } catch (error) {
      console.error("[ERROR] Error in getPlayersBatch:", error);
      return [];
    }
  }

  /**
   * Get player statistics for multiple players in a single batch
   * @param {Array<String|Number>} playerIds - Array of player IDs
   * @param {String} season - Season identifier
   * @return {Promise<Map>} Map of playerId -> statistics
   */
  async getPlayersStatisticsBatch(playerIds, season = null) {
    if (!playerIds || playerIds.length === 0) return new Map();

    if (!season) {
      season = require("../config/app_config").getCurrentSeasonString();
    }

    try {
      const seasonId = this._sanitizeSeasonId(season);
      const uniqueIds = [...new Set(playerIds.map((id) => id.toString()))];

      const refs = uniqueIds.map((id) =>
        this.db.collection("players").doc(id).collection("statistics").doc(seasonId),
      );

      const docs = await this.db.getAll(...refs);
      const statsMap = new Map();

      docs.forEach((doc, index) => {
        const playerId = uniqueIds[index];
        if (doc.exists) {
          const data = doc.data();
          statsMap.set(playerId, {
            ...data,
            goals: data.goals || 0,
            assists: data.assists || 0,
            appearances: data.appearances || 0,
            minutesPlayed: data.minutesPlayed || data.minutes_played || 0,
            shotsOnTarget: data.shotsOnTarget || 0,
            keyPasses: data.keyPasses || 0,
            cleanSheets: data.cleanSheets || 0,
            tackles: data.tackles || 0,
            blocks: data.blocks || 0,
            interceptions: data.interceptions || 0,
            clearances: data.clearances || 0,
            saves: data.saves || 0,
            penaltySaves: data.penaltySaves || 0,
            goalsAgainst: data.goalsAgainst || 0,
            yellowCards: data.yellowCards || 0,
            redCards: data.redCards || 0,
          });
        }
      });

      console.log(`[BATCH] Fetched statistics for ${statsMap.size} players in one request`);
      return statsMap;
    } catch (error) {
      console.error("[ERROR] Error in getPlayersStatisticsBatch:", error);
      return new Map();
    }
  }

  /**
   * Get team players from Firestore
   * Expected Firestore structure: collection('players') with teamId field
   * Player statistics: collection('players').doc(playerId).collection('statistics').doc(season)
   */
  async getTeamPlayers(teamId) {
    if (!teamId) {
      console.warn("[PREMIER LEAGUE] getTeamPlayers called with null teamId");
      return [];
    }
    try {
      // REAL DATA: Fetch players from Firestore
      const playersQuery = this.db.collection("players").where("teamId", "==", teamId.toString());
      let playersSnapshot = await playersQuery.get();

      if (playersSnapshot.empty) {
        console.log(`[SMART LOAD] No players found for team ${teamId} in Firestore, syncing from API...`);
        try {
          await this.syncTeamPlayersToFirestore(teamId);
          // Re-fetch after sync
          playersSnapshot = await playersQuery.get();
        } catch (syncError) {
          console.error(`[ERROR] Sync failed for team ${teamId} players:`, syncError);
        }
      }

      const playerDocs = playersSnapshot.docs;
      const playerIds = playerDocs.map((doc) => doc.id);

      // Fetch all statistics in ONE batch request instead of a loop
      const statsMap = await this.getPlayersStatisticsBatch(playerIds);

      const players = playerDocs.map((doc) => {
        const playerData = doc.data();
        const stats = statsMap.get(doc.id) || {
          goals: 0, assists: 0, appearances: 0, minutesPlayed: 0,
        };

        return {
          id: playerData.id || doc.id,
          name: playerData.name,
          teamId: playerData.teamId || playerData.team_id,
          teamShortName: playerData.teamShortName || playerData.team_short_name || "",
          teamName: playerData.teamName || playerData.team_name || "",
          position: playerData.position || "MID",
          age: playerData.age || 0,
          nationality: playerData.nationality || "",
          overallRating: playerData.overallRating || playerData.overall_rating || 70,
          marketValue: playerData.marketValue || playerData.market_value || 0,
          photoUrl: playerData.photoUrl || playerData.photo_url || playerData.imageUrl || playerData.image_url || "",
          pointsColor: playerData.pointsColor || playerData.points_color || "#008000",
          imageUrl: playerData.imageUrl || playerData.image_url || playerData.photoUrl || playerData.photo_url || "",
          totalPoints: playerData.totalPoints || playerData.total_points || playerData.points || 0,
          points: playerData.points || 0,
          stats: stats,
        };
      });

      console.log(`[FIRESTORE] Fetched ${players.length} players for team ${teamId} from Firestore with batched stats`);
      return players;
    } catch (error) {
      console.error("[ERROR] Error fetching team players from Firestore:", error);
      throw error;
    }
  }

  /**
   * Get all players from Firestore with smart loading
   */
  async getAllPlayers(filters = {}) {
    try {
      let playersQuery = this.db.collection("players");

      if (filters.teamId) {
        playersQuery = playersQuery.where("teamId", "==", filters.teamId.toString());
      }
      if (filters.position) {
        playersQuery = playersQuery.where("position", "==", filters.position);
      }

      let snapshot = await playersQuery.get();

      // Smart Load: If empty and we have a teamId, sync that team.
      if (snapshot.empty && filters.teamId) {
        console.log(`[SMART LOAD] No players found for team ${filters.teamId} in Firestore, syncing...`);
        try {
          await this.syncTeamPlayersToFirestore(filters.teamId);
          snapshot = await playersQuery.get();
        } catch (syncError) {
          console.error(`[ERROR] Sync failed for team ${filters.teamId} players:`, syncError);
        }
      }

      const players = [];
      const season = appConfig.getCurrentSeasonString();
      const statsSeason = require("../config/app_config").getCurrentSeasonString(); // Use 2024/25 for real statistics
      const seasonId = this._sanitizeSeasonId(season);
      const statsSeasonId = this._sanitizeSeasonId(statsSeason);

      // Extract player IDs for batch fetching
      const playerIds = snapshot.docs.map((doc) => doc.id);

      // Fetch all statistics in ONE batch request
      // This replaces the N+1 query loop that was causing 60s+ latency
      let statsMap = new Map();
      if (playerIds.length > 0) {
        try {
          statsMap = await this.getPlayersStatisticsBatch(playerIds, statsSeason);
        } catch (e) {
          console.error("[ERROR] Failed to batch fetch stats:", e);
        }
      }

      for (const doc of snapshot.docs) {
        const playerData = doc.data();
        const stats = statsMap.get(doc.id);

        players.push({
          id: playerData.id || doc.id,
          name: playerData.name,
          teamId: playerData.teamId || playerData.team_id,
          teamShortName: playerData.teamShortName || playerData.team_short_name || "",
          teamName: playerData.teamName || playerData.team_name || "",
          position: playerData.position || "MID",
          age: playerData.age || 0,
          nationality: playerData.nationality || "",
          overallRating: playerData.overallRating || playerData.overall_rating || 70,
          marketValue: playerData.marketValue || playerData.market_value || 0,
          photoUrl: playerData.photoUrl || playerData.photo_url || playerData.imageUrl || playerData.image_url || "",
          imageUrl: playerData.imageUrl || playerData.image_url || playerData.photoUrl || playerData.photo_url || "",
          totalPoints: playerData.totalPoints || playerData.total_points || playerData.points || 0,
          points: playerData.points || 0,
          stats: stats ? {
            goals: stats.goals || 0,
            assists: stats.assists || 0,
            minutesPlayed: stats.minutesPlayed || stats.minutes_played || 0,
            shotsOnTarget: stats.shotsOnTarget || 0,
            cleanSheets: stats.cleanSheets || 0,
            yellowCards: stats.yellowCards || 0,
            redCards: stats.redCards || 0,
            tackles: stats.tackles || 0,
            blocks: stats.blocks || 0,
            interceptions: stats.interceptions || 0,
            clearances: stats.clearances || 0,
            saves: stats.saves || 0,
            penaltySaves: stats.penaltySaves || 0,
            goalsAgainst: stats.goalsAgainst || 0,
          } : {
            goals: 0,
            assists: 0,
            minutesPlayed: 0,
            shotsOnTarget: 0,
            cleanSheets: 0,
            yellowCards: 0,
            redCards: 0,
            tackles: 0,
            blocks: 0,
            interceptions: 0,
            clearances: 0,
            saves: 0,
            penaltySaves: 0,
            goalsAgainst: 0,
          },
        });
      }

      // Apply search query if provided
      let resultPlayers = players;
      if (filters.q) {
        const searchTerm = filters.q.toLowerCase();
        resultPlayers = players.filter((p) =>
          (p.name && p.name.toLowerCase().includes(searchTerm)) ||
          (p.teamName && p.teamName.toLowerCase().includes(searchTerm)),
        );
      }

      console.log(`[FIRESTORE] Fetched ${resultPlayers.length} total players from Firestore`);
      return resultPlayers;
    } catch (error) {
      console.error("[ERROR] Error fetching all players:", error);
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
      const season = require("../config/app_config").getCurrentSeasonString(); // Current season format
      const seasonId = this._sanitizeSeasonId(season);
      const standingDoc = await this.db
        .collection("standings")
        .doc(seasonId)
        .collection("teams")
        .doc(teamId.toString())
        .get();

      if (!standingDoc.exists) {
        throw new Error("Team stats not found");
      }

      const standingData = standingDoc.data();
      const team = await this.getTeamById(teamId);

      // Calculate additional statistics
      const winRate = standingData.gamesPlayed > 0 ?
        ((standingData.wins / standingData.gamesPlayed) * 100).toFixed(1) :
        0;
      const goalsPerGame = standingData.gamesPlayed > 0 ?
        (standingData.goalsFor / standingData.gamesPlayed).toFixed(2) :
        0;
      const goalsConcededPerGame = standingData.gamesPlayed > 0 ?
        (standingData.goalsAgainst / standingData.gamesPlayed).toFixed(2) :
        0;

      return {
        ...standingData,
        position: standingData.position || 0,
        teamName: team?.name || "",
        teamShortName: team?.shortName || "",
        winRate: parseFloat(winRate),
        goalsPerGame: parseFloat(goalsPerGame),
        goalsConcededPerGame: parseFloat(goalsConcededPerGame),
        cleanSheets: 0, // Would need additional data
        form: "WWDLW", // Would need recent match data
        lastFiveResults: ["W", "W", "D", "L", "W"], // Would need recent match data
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
      console.error("[ERROR] Error fetching team stats from Firestore:", error);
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
      const season = require("../config/app_config").getCurrentSeasonString(); // Current season format
      const seasonId = this._sanitizeSeasonId(season);
      let standingsSnapshot = await this.db
        .collection("standings")
        .doc(seasonId)
        .collection("teams")
        .orderBy("position", "asc")
        .get();

      // SEASON FALLBACK: If requested season doesn't exist, search for any available season
      if (standingsSnapshot.empty) {
        console.log(`[PREMIER LEAGUE] Standings for ${seasonId} not found, searching for available seasons...`);
        const allStandingsSnapshot = await this.db.collection("standings").limit(5).get();

        if (!allStandingsSnapshot.empty) {
          for (const doc of allStandingsSnapshot.docs) {
            if (doc.id === seasonId) continue;

            const fallbackSnapshot = await this.db
              .collection("standings")
              .doc(doc.id)
              .collection("teams")
              .orderBy("position", "asc")
              .limit(1)
              .get();

            if (!fallbackSnapshot.empty) {
              console.log(`[INFO] PremierLeague: Using fallback standings from season ${doc.id} for UI stats`);
              standingsSnapshot = await this.db
                .collection("standings")
                .doc(doc.id)
                .collection("teams")
                .orderBy("position", "asc")
                .get();
              break;
            }
          }
        }
      }

      const standings = [];
      standingsSnapshot.forEach((doc) => {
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
      console.error("[ERROR] Error fetching league table from Firestore:", error);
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
      const season = require("../config/app_config").getCurrentSeasonString(); // Current season format
      const seasonId = this._sanitizeSeasonId(season);
      const fixturesSnapshot = await this.db
        .collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .get();

      const fixtures = [];
      fixturesSnapshot.forEach((doc) => {
        const data = doc.data();
        // Flutter compatibility: ensure 'kickoff' field is available
        const kickoffValue = data.kickoff || data.date || "";
        const weekValue = data.week || data.gameweek || 0;

        fixtures.push({
          id: data.id || doc.id,
          homeTeamId: data.homeTeamId || data.home_team_id,
          awayTeamId: data.awayTeamId || data.away_team_id,
          homeTeamName: data.homeTeamName || data.home_team_name || "",
          awayTeamName: data.awayTeamName || data.away_team_name || "",
          homeTeamScore: data.homeTeamScore || data.home_team_score || null,
          awayTeamScore: data.awayTeamScore || data.away_team_score || null,
          date: data.date || kickoffValue, // Keep 'date' for backward compatibility
          kickoff: kickoffValue, // Flutter expects 'kickoff' field
          status: data.status || "NS",
          venue: data.venue || "",
          referee: data.referee || "",
          season: data.season || season,
          gameweek: data.gameweek || weekValue,
          week: weekValue, // Flutter compatibility: also return as 'week'
          round: data.round || "",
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
      console.error("[ERROR] Error fetching fixtures from Firestore:", error);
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
      const season = require("../config/app_config").getCurrentSeasonString(); // Current season format

      // Get player basic info
      const playerDoc = await this.db.collection("players").doc(playerId.toString()).get();
      if (!playerDoc.exists) {
        throw new Error("Player not found");
      }

      // Get player statistics
      const statsDoc = await this.db
        .collection("players")
        .doc(playerId.toString())
        .collection("statistics")
        .doc(season)
        .get();

      if (!statsDoc.exists) {
        console.log(`[SMART-SYNC] Stats missing for player ${playerId}. Attempting on-demand sync...`);
        // Trigger sync for this player to populate stats
        this.syncPlayerToFirestore(playerId).catch((err) =>
          console.error(`[SMART-SYNC] Failed on-demand sync for ${playerId}:`, err),
        );

        throw new Error("Player stats not found. Syncing in progress, please refresh in 10 seconds.");
      }

      const playerData = playerDoc.data();
      const stats = statsDoc.data();

      // Smart Sync: Check if stats are stale (older than 24 hours)
      const lastUpdate = stats.updatedAt ? stats.updatedAt.toDate() : new Date(0);
      const isStale = (Date.now() - lastUpdate.getTime()) > 24 * 60 * 60 * 1000;

      if (isStale) {
        console.log(`[SMART-SYNC] Stats stale for player ${playerId}. Triggering background refresh.`);
        this.syncPlayerToFirestore(playerId).catch((err) =>
          console.error(`[SMART-SYNC] Failed background refresh for ${playerId}:`, err),
        );
      }

      // Calculate additional statistics
      const goalsPerGame = stats.appearances > 0 ?
        (stats.goals / stats.appearances).toFixed(2) :
        0;
      const assistsPerGame = stats.appearances > 0 ?
        (stats.assists / stats.appearances).toFixed(2) :
        0;
      const minutesPerGame = stats.appearances > 0 ?
        Math.round(stats.minutesPlayed / stats.appearances) :
        0;
      const shotsAccuracy = stats.shotsOnTarget > 0 ?
        ((stats.shotsOnTarget / (stats.shotsOnTarget + (stats.goals * 2))) * 100).toFixed(1) :
        0;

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
      console.error("[ERROR] Error fetching player stats from Firestore:", error);
      throw error;
    }
  }

  // Get player details with statistics (with API-Football fallback)
  async getPlayerDetails(playerId, teamName = null) {
    try {
      console.log(`[PREMIER LEAGUE] Fetching player details for ID: ${playerId}${teamName ? ` (Team: ${teamName})` : ""}`);

      // REAL DATA: First try Firestore
      try {
        const playerDoc = await this.db.collection("players").doc(playerId.toString()).get();
        if (playerDoc.exists) {
          const playerData = playerDoc.data();
          const season = require("../config/app_config").getCurrentSeasonString(); // Current season format
          const seasonId = this._sanitizeSeasonId(season);

          // Get statistics
          let stats = null;
          try {
            const statsDoc = await playerDoc.ref.collection("statistics").doc(seasonId).get();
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
            teamName: playerData.teamName || playerData.team_name || "",
            teamShortName: playerData.teamShortName || playerData.team_short_name || "UNK",
            position: playerData.position || "UNK",
            age: playerData.age || 0,
            nationality: playerData.nationality || "Unknown",
            overallRating: playerData.overallRating || playerData.overall_rating || 0,
            marketValue: playerData.marketValue || playerData.market_value || 0,
            photoUrl: playerData.photoUrl || playerData.photo_url || playerData.imageUrl || playerData.image_url || "",
            pointsColor: playerData.pointsColor || playerData.points_color || "#008000",
            imageUrl: playerData.imageUrl || playerData.image_url || playerData.photoUrl || playerData.photo_url || "",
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
              redCards: stats.redCards || stats.red_cards || 0,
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
              redCards: 0,
            },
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
      console.log(`[SMART LOAD] Player ${playerId} not found in Firestore or cache, syncing from API...`);
      try {
        await this.syncPlayerToFirestore(playerId, teamName);
        // Recursively call to get the freshly synced data with all the Firestore mapping logic
        return await this.getPlayerDetails(playerId, teamName);
      } catch (syncError) {
        console.error(`[ERROR] Sync failed for player ${playerId}:`, syncError);
      }

      // If all methods fail, return a structured error response
      console.log(`[WARNING] Player ${playerId} not found in any data source`);
      return {
        id: playerId,
        name: "Player Not Found",
        teamId: null,
        teamName: teamName || "Unknown Team",
        teamShortName: "UNK",
        position: "UNK",
        age: 0,
        nationality: "Unknown",
        overallRating: 0,
        marketValue: 0,
        photoUrl: "",
        pointsColor: "#FF0000",
        imageUrl: "",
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
          redCards: 0,
        },
        error: `Player ${playerId} not found in Firestore or API-Football`,
      };
    } catch (error) {
      console.error(`[ERROR] Failed to fetch player ${playerId}:`, error);

      // Return a structured error response instead of throwing
      return {
        id: playerId,
        name: "Error Loading Player",
        teamId: null,
        teamName: teamName || "Unknown Team",
        teamShortName: "UNK",
        position: "UNK",
        age: 0,
        nationality: "Unknown",
        overallRating: 0,
        marketValue: 0,
        photoUrl: "",
        pointsColor: "#FF0000",
        imageUrl: "",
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
          redCards: 0,
        },
        error: `Error fetching player ${playerId}: ${error.message}`,
      };
    }
  }

  // Enrich player with statistics from Firestore
  async enrichPlayerWithStats(player) {
    try {
      // REAL DATA: Get stats from Firestore
      const season = require("../config/app_config").getCurrentSeasonString();
      const seasonId = this._sanitizeSeasonId(season);
      const statsDoc = await this.db
        .collection("players")
        .doc(player.id.toString())
        .collection("statistics")
        .doc(seasonId)
        .get();

      if (statsDoc.exists) {
        const stats = statsDoc.data();

        // Calculate additional statistics
        const goalsPerGame = stats.appearances > 0 ?
          (stats.goals / stats.appearances).toFixed(2) :
          0;
        const assistsPerGame = stats.appearances > 0 ?
          (stats.assists / stats.appearances).toFixed(2) :
          0;
        const minutesPerGame = stats.appearances > 0 ?
          Math.round(stats.minutesPlayed / stats.appearances) :
          0;
        const shotsAccuracy = stats.shotsOnTarget > 0 ?
          ((stats.shotsOnTarget / (stats.shotsOnTarget + (stats.goals * 2))) * 100).toFixed(1) :
          0;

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
          },
        };
      }

      return player;

    } catch (error) {
      console.error("[ERROR] Error enriching player with stats from Firestore:", error);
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
          const playerDoc = await this.db.collection("players").doc(playerId.toString()).get();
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
        const player = teamPlayers.find((p) => p.id.toString() === playerId.toString());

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

  /**
   * Sync a player from API-Football to the primary 'players' collection
   * @param {string|number} playerId The API-Football player ID
   * @param {string} teamName Optional team name for optimization
   */
  async syncPlayerToFirestore(playerId, teamName = null) {
    try {
      console.log(`[SYNC] Triggering real-time sync for player ${playerId}${teamName ? ` (Team: ${teamName})` : ""}`);

      // 1. Fetch from API
      const apiPlayer = await this.fetchPlayerFromApiFootball(playerId, teamName);

      if (apiPlayer) {
        // 2. Persist to 'players' collection using FirestoreSyncService
        const FirestoreSyncService = require("./FirestoreSyncService");
        const firestoreSyncService = new FirestoreSyncService();

        // Ensure player object has necessary fields for upsertPlayers
        // upsertPlayers expects an array of players
        await firestoreSyncService.upsertPlayers([apiPlayer]);

        console.log(`[SYNC] Successfully synced player ${playerId} (${apiPlayer.name}) to Firestore players collection`);
        return apiPlayer;
      }
      return null;
    } catch (error) {
      console.error(`[SYNC] Failed to sync player ${playerId}:`, error);
      throw error;
    }
  }

  /**
   * Verify presence of players in Firestore. Syncs missing ones.
   * This validates the team save flow.
   * @param {Array<String|Number>} playerIds - Array of player IDs
   */
  async ensurePlayersExist(playerIds) {
    if (!playerIds || playerIds.length === 0) return;

    try {
      const uniqueIds = [...new Set(playerIds.map((id) => id.toString()))];
      const refs = uniqueIds.map((id) => this.db.collection("players").doc(id));
      const docs = await this.db.getAll(...refs);

      const missingIds = [];
      docs.forEach((doc, index) => {
        const data = doc.exists ? doc.data() : null;
        if (!doc.exists || !data || !data.name || data.name === "Unknown Player") {
          missingIds.push(uniqueIds[index]);
        }
      });

      if (missingIds.length > 0) {
        console.log(`[ENSURE] Found ${missingIds.length} missing players: ${missingIds.join(", ")}. Triggering sync...`);

        // Sync each missing player
        // For efficiency, we process them one by one but fetchPlayerFromApiFootball
        // will attempt to sync the whole team if it can find the teamId
        for (const pid of missingIds) {
          try {
            await this.syncPlayerToFirestore(pid);
          } catch (e) {
            console.log(`[WARNING] Failed to sync missing player ${pid}: ${e.message}`);
          }
        }
      } else {
        console.log(`[ENSURE] All ${uniqueIds.length} players verified in Firestore.`);
      }
    } catch (error) {
      console.error("[ERROR] Error in ensurePlayersExist:", error);
    }
  }

  /**
   * Sync all Premier League teams and their current standings to Firestore
   */
  async syncAllTeamsToFirestore() {
    try {
      console.log("[SYNC] Triggering full sync for all Premier League teams...");

      // 1 & 2. Fetch teams and standings from API in parallel
      const [apiTeams, apiStandings] = await Promise.all([
        this.apiFootballService.getPremierLeagueTeams(),
        this.apiFootballService.getPremierLeagueStandings(),
      ]);

      // 3. Fetch managers for teams and merge standings data sequentially to avoid rate limits
      console.log("[SYNC] Fetching managers for all teams sequentially...");
      const enrichedTeams = [];
      
      for (const team of apiTeams) {
        // Try to get coach for this team
        let managerName = "Unknown";
        try {
          // Fetching sequentially naturally spaces out requests and avoids the "Burst" rate limit
          const coachData = await this.apiFootballService.getCoachByTeamId(team.id);
          if (coachData && coachData.name) {
            managerName = coachData.name;
          }
        } catch (coachError) {
          console.warn(`[SYNC] Failed to fetch coach for team ${team.id}:`, coachError.message);
        }

        const standing = apiStandings.find((s) => s.teamId.toString() === team.id.toString());
        const baseTeam = {
          ...team,
          manager: managerName,
        };

        if (standing) {
          enrichedTeams.push({
            ...baseTeam,
            leaguePosition: standing.position,
            points: standing.points,
            gamesPlayed: standing.gamesPlayed,
            wins: standing.wins,
            draws: standing.draws,
            losses: standing.losses,
            goalsFor: standing.goalsFor,
            goalsAgainst: standing.goalsAgainst,
            goalDifference: standing.goalDifference,
          });
        } else {
          enrichedTeams.push(baseTeam);
        }
      }

      // 4. Persist to Firestore
      const FirestoreSyncService = require("./FirestoreSyncService");
      const firestoreSyncService = new FirestoreSyncService();
      await firestoreSyncService.upsertTeams(enrichedTeams);

      // 5. Also sync standings specifically to the standings collection
      if (apiStandings.length > 0) {
        await firestoreSyncService.upsertLeagueStandings(apiStandings);
      }

      console.log(`[SYNC] Successfully synced ${enrichedTeams.length} teams to Firestore`);
      return enrichedTeams;
    } catch (error) {
      console.error("[SYNC] Failed to sync all teams:", error);
      throw error;
    }
  }

  /**
   * Sync all Premier League fixtures for a specific season to Firestore
   */
  async syncFixturesToFirestore(season = require("../config/app_config").getCurrentSeasonYear()) {
    try {
      console.log(`[SYNC] Triggering full sync for all Premier League fixtures (Season: ${season})...`);

      // 1. Fetch fixtures from API
      const apiFixtures = await this.apiFootballService.getPremierLeagueFixtures(season);

      if (apiFixtures && apiFixtures.length > 0) {
        // 2. Persist to Firestore
        const FirestoreSyncService = require("./FirestoreSyncService");
        const firestoreSyncService = new FirestoreSyncService();
        await firestoreSyncService.upsertFixtures(apiFixtures, season);

        console.log(`[SYNC] Successfully synced ${apiFixtures.length} fixtures to Firestore`);
        return apiFixtures;
      }
      return [];
    } catch (error) {
      console.error("[SYNC] Failed to sync fixtures:", error);
      throw error;
    }
  }

  /**
   * Sync only live fixtures from API to Firestore
   * Used for high-frequency updates during match windows
   */
  async syncLiveFixturesToFirestore() {
    try {
      console.log("[SYNC-LIVE] Syncing live fixtures to Firestore...");

      // 1. Fetch live fixtures from API
      const liveFixtures = await this.apiFootballService.getLiveFixtures();
      const apiLiveIds = new Set((liveFixtures || []).map(f => f.id.toString()));

      // 2. Orphan Detection: Find matches we think are live in our DB but aren't in the API response
      const admin = require("firebase-admin");
      const { FieldValue } = require("firebase-admin/firestore");
      
      const localLiveSnapshot = await admin.firestore().collectionGroup("matches")
        .where("status", "==", "LIVE")
        .get();
      
      const orphanedIds = localLiveSnapshot.docs
        .map(doc => doc.id)
        .filter(id => !apiLiveIds.has(id));

      if (orphanedIds.length > 0) {
        console.log(`[SYNC-LIVE] Detected ${orphanedIds.length} orphaned matches. Resolving...`);
        for (const id of orphanedIds) {
          try {
            // UNIFIED: getFixtureDetails now returns statistics and players in one call
            const details = await this.apiFootballService.getFixtureDetails(id);
            if (details) {
              const statusNormalized = this.apiFootballService._normalizeStatus(details.status.short);
              
              const resolvedFixture = {
                ...details,
                status: statusNormalized,
                rawStatus: details.status.short,
                updatedAt: new Date().toISOString()
              };

              // If match is finished but statistics were missing in the first call, try one fallback
              if ((statusNormalized === "FT") && !details.matchStats) {
                try {
                  console.log(`[SYNC-LIVE] Fallback: Fetching final corner statistics for match ${id}...`);
                  resolvedFixture.matchStats = await this.apiFootballService.getFixtureStatistics(id);
                } catch (statsError) {
                  console.warn(`[WARNING] Failed to fetch fallback statistics for orphan ${id}:`, statsError.message);
                }
              }

              liveFixtures.push(resolvedFixture);
              console.log(`[SYNC-LIVE] Resolved orphan match ${id} to status: ${statusNormalized} (Efficient 1-Call)`);
            }
          } catch (resolveError) {
            console.warn(`[WARNING] Failed to resolve orphaned match ${id}:`, resolveError.message);
          }
        }

        // Auto-sync standings when orphaned matches are resolved
        this.syncAllTeamsToFirestore().catch((err) => {
          console.error(`[SYNC-LIVE] Standings sync failed: ${err.message}`);
        });
      }

      // 3. Always update the "Live Pulse" timestamp on any successful API check
      // This protects API credits by enforcing a cooldown even if no matches are playing.
      // We only skip this if the API call itself fails (handled in catch).
      await admin.firestore().collection("systemConfig").doc("livePulse").set({
        lastLiveAt: FieldValue.serverTimestamp(),
        lastSyncStatus: "success",
        liveMatchCount: liveFixtures?.length || 0
      }, { merge: true });

      if (!liveFixtures || liveFixtures.length === 0) {
        console.log("[SYNC-LIVE] No live fixtures currently playing. Pulse updated to prevent polling storm.");
        return [];
      }

      // 3. Save each live fixture to Firestore
      const FirestoreSyncService = require("./FirestoreSyncService");
      const firestoreSyncService = new FirestoreSyncService();

      const currentSeason = require("../config/app_config").getCurrentSeasonString();
      await firestoreSyncService.upsertFixtures(liveFixtures, currentSeason);

      console.log(`[SYNC-LIVE] Successfully updated ${liveFixtures.length} live matches.`);
      return liveFixtures;
    } catch (error) {
      console.error("[SYNC-LIVE] Error during live fixture sync:", error.message);
      return [];
    }
  }

  /**
   * Sync seasonal statistics for the entire league
   * Uses a rate-limited sequential loop to avoid bot detection and rate limits
   */
  async syncLeagueStatistics(season = require("../config/app_config").getCurrentSeasonYear()) {
    try {
      console.log(`[SYNC] Starting full league statistics sync for season ${season}...`);

      // 1. Get all teams
      const teams = await this.getAllTeams();
      console.log(`[SYNC] Found ${teams.length} teams to sync.`);

      const results = {
        totalTeams: teams.length,
        syncedTeams: 0,
        failedTeams: 0,
        errors: [],
      };

      // 2. Iterate through teams with random delays
      for (const team of teams) {
        try {
          console.log(`[SYNC] Syncing statistics for team: ${team.name} (${team.id})`);
          await this.syncTeamPlayersToFirestore(team.id);
          results.syncedTeams++;

          // Rate limiting & Bot prevention: Wait 10-15 seconds between teams
          // Free plan is 10 requests per minute. Each team sync is at least 1 request.
          const delay = 10000 + Math.random() * 5000;
          if (results.syncedTeams < teams.length) {
            console.log(`[SYNC] Rate limiting: Waiting ${Math.round(delay / 1000)}s before next team...`);
            await new Promise((resolve) => setTimeout(resolve, delay));
          }
        } catch (error) {
          console.error(`[SYNC] Error syncing team ${team.name}:`, error.message);
          results.failedTeams++;
          results.errors.push({ team: team.name, error: error.message });
        }
      }

      console.log(`[SYNC] Full league sync completed. Synced: ${results.syncedTeams}, Failed: ${results.failedTeams}`);
      return results;
    } catch (error) {
      console.error("[SYNC] Critical failure in league statistics sync:", error);
      throw error;
    }
  }

  /**
   * Sync a specific team's details to Firestore
   */
  async syncSpecificTeamToFirestore(teamId) {
    try {
      console.log(`[SYNC] Triggering efficient sync for team ID: ${teamId}`);

      // 1. Fetch team, standings, and coach in parallel for this specific team
      const [apiTeams, apiStandings] = await Promise.all([
        this.apiFootballService.apiClient.get("/teams", { params: { id: teamId } }),
        this.apiFootballService.getPremierLeagueStandings(),
      ]);

      if (!apiTeams.data || !apiTeams.data.response || apiTeams.data.response.length === 0) {
        throw new Error(`Team ${teamId} not found in API`);
      }

      const rawTeam = apiTeams.data.response[0];
      const team = {
        id: rawTeam.team.id,
        name: rawTeam.team.name,
        shortName: rawTeam.team.code || rawTeam.team.name.substring(0, 3).toUpperCase(),
        fullName: rawTeam.team.name,
        city: rawTeam.venue.city,
        stadium: rawTeam.venue.name,
        capacity: rawTeam.venue.capacity,
        founded: rawTeam.team.founded,
        logoUrl: rawTeam.team.logo,
        crestUrl: rawTeam.team.logo,
        primaryColor: "#1e40af",
        secondaryColor: "#ffffff",
        website: rawTeam.team.website || "",
      };

      // 2. Try to get coach
      let managerName = "Unknown";
      try {
        const coachData = await this.apiFootballService.getCoachByTeamId(teamId);
        if (coachData && coachData.name) {
          managerName = coachData.name;
        }
      } catch (coachError) {
        console.warn(`[SYNC] Failed to fetch coach for team ${teamId}:`, coachError.message);
      }

      // 3. Merge standing
      const standing = apiStandings.find((s) => s.teamId.toString() === teamId.toString());
      const enrichedTeam = {
        ...team,
        manager: managerName,
        leaguePosition: standing ? standing.position : 0,
        points: standing ? standing.points : 0,
        gamesPlayed: standing ? standing.gamesPlayed : 0,
        wins: standing ? standing.wins : 0,
        draws: standing ? standing.draws : 0,
        losses: standing ? standing.losses : 0,
        goalsFor: standing ? standing.goalsFor : 0,
        goalsAgainst: standing ? standing.goalsAgainst : 0,
        goalDifference: standing ? standing.goalDifference : 0,
      };

      // 4. Persist
      const FirestoreSyncService = require("./FirestoreSyncService");
      const firestoreSyncService = new FirestoreSyncService();
      await firestoreSyncService.upsertTeams([enrichedTeam]);

      console.log(`[SYNC] Successfully synced specific team: ${enrichedTeam.name}`);
      return enrichedTeam;
    } catch (error) {
      console.error(`[SYNC] Failed to sync team ${teamId}:`, error);
      // Fallback to the slow way if efficient sync fails
      console.log("[SYNC] Falling back to syncAllTeamsToFirestore...");
      const allTeams = await this.syncAllTeamsToFirestore();
      return allTeams.find((t) => t.id.toString() === teamId.toString());
    }
  }

  /**
   * Sync all players for a specific team to Firestore
   */
  async syncTeamPlayersToFirestore(teamId) {
    try {
      console.log(`[SYNC] Triggering player sync for team ID: ${teamId}`);

      // 1. Fetch players from API
      const apiPlayers = await this.apiFootballService.getTeamPlayers(teamId);

      if (apiPlayers && apiPlayers.length > 0) {
        // 2. Persist to Firestore
        const FirestoreSyncService = require("./FirestoreSyncService");
        const firestoreSyncService = new FirestoreSyncService();
        await firestoreSyncService.upsertPlayers(apiPlayers);

        console.log(`[SYNC] Successfully synced ${apiPlayers.length} players for team ${teamId}`);
        return apiPlayers;
      }
      return [];
    } catch (error) {
      console.error(`[SYNC] Failed to sync players for team ${teamId}:`, error);
      throw error;
    }
  }

  // Get player's team ID from Firestore
  async getPlayerTeamId(playerId) {
    try {
      // REAL DATA: Try Firestore first
      const playerDoc = await this.db.collection("players").doc(playerId.toString()).get();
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
      console.error("[ERROR] Error getting player team ID from Firestore:", error);
      return null;
    }
  }

  // Resolve team name to team ID using API-Football
  async resolveTeamIdFromName(teamName) {
    try {
      console.log(`[API-FOOTBALL] Resolving team ID for: ${teamName}`);
      const teams = await this.apiFootballService.getPremierLeagueTeams();
      const team = teams.find((t) =>
        t.name.toLowerCase().includes(teamName.toLowerCase()) ||
        t.shortName.toLowerCase().includes(teamName.toLowerCase()) ||
        t.fullName.toLowerCase().includes(teamName.toLowerCase()),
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
      let teamName = "Unknown Team";

      // If stats contain team information, use it
      if (stats.teamId) {
        teamId = stats.teamId;
        teamName = stats.teamName || "Unknown Team";
      } else if (stats.teamName) {
        // Try to resolve team name to team ID
        teamId = await this.resolveTeamIdFromName(stats.teamName);
        teamName = stats.teamName;
      }

      const player = {
        id: playerId,
        name: stats.name || "Unknown Player",
        teamId: teamId,
        teamName: teamName,
        teamShortName: stats.teamShortName || "UNK",
        position: stats.position || "MID",
        age: stats.age || 25,
        nationality: stats.nationality || "Unknown",
        overallRating: stats.overallRating || 70,
        marketValue: stats.marketValue || 1000000,
        photoUrl: stats.photoUrl || "",
        pointsColor: "#008000",
        imageUrl: stats.photoUrl || "",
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
          redCards: stats.redCards || 0,
        },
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
      const playerRef = this.db.collection("cachedPlayers").doc(player.id.toString());
      await playerRef.set({
        ...player,
        cachedAt: FieldValue.serverTimestamp(),
        source: "api-football",
      });
    } catch (error) {
      console.error("Error caching player:", error);
    }
  }

  // Cache team players in batch
  async cacheTeamPlayers(teamId, players) {
    try {
      const batch = this.db.batch();
      players.forEach((player) => {
        const playerRef = this.db.collection("cachedPlayers").doc(player.id.toString());
        batch.set(playerRef, {
          ...player,
          teamId: teamId,
          cachedAt: FieldValue.serverTimestamp(),
          source: "api-football",
        });
      });
      await batch.commit();
    } catch (error) {
      console.error("Error caching team players:", error);
    }
  }

  // Get cached player
  async getCachedPlayer(playerId) {
    try {
      const playerDoc = await this.db.collection("cachedPlayers").doc(playerId.toString()).get();
      if (playerDoc.exists) {
        const playerData = playerDoc.data();
        // Check if cache is still valid (24 hours)
        const cacheAge = Date.now() - playerData.cachedAt.toMillis();
        if (cacheAge < 24 * 60 * 60 * 1000) { // 24 hours
          return playerData;
        } else {
          // Remove expired cache
          await this.db.collection("cachedPlayers").doc(playerId.toString()).delete();
        }
      }
      return null;
    } catch (error) {
      console.error("Error getting cached player:", error);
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
          source: "api-football",
        };
      }

      return {
        ...player,
        source: "api-football",
      };
    } catch (error) {
      console.error("Error enriching API-Football player:", error);
      return {
        ...player,
        source: "api-football",
      };
    }
  }

  // Get formations
  async getFormations() {
    // Return common formations
    return [
      { id: "4-3-3", name: "4-3-3", description: "Attacking formation with wingers" },
      { id: "4-4-2", name: "4-4-2", description: "Balanced formation with two strikers" },
      { id: "3-5-2", name: "3-5-2", description: "Defensive formation with wing-backs" },
      { id: "4-2-3-1", name: "4-2-3-1", description: "Modern formation with attacking midfielder" },
      { id: "5-3-2", name: "5-3-2", description: "Very defensive formation" },
    ];
  }
}

module.exports = PremierLeagueService;
