const admin = require("firebase-admin");
const appConfig = require("../config/app_config");
const { FieldValue } = require("firebase-admin/firestore");

/**
 * FirestoreSyncService - Handles all Firestore operations for API-Football data
 * This service syncs data from API-Football to Firestore for direct frontend access
 */
class FirestoreSyncService {
  constructor() {
    this.db = admin.firestore();
  }

  /**
   * Sanitize season string for use as Firestore document ID
   * Firestore document IDs cannot contain "/" - replace with "_"
   */
  sanitizeSeasonId(season) {
    if (!season) return appConfig.getCurrentSeasonString().toString().replace(/\//g, "_");

    let seasonStr = season.toString();

    // If it's just a year (e.g., "2025"), convert to "2025_26"
    if (/^\d{4}$/.test(seasonStr)) {
      const year = parseInt(seasonStr);
      return `${year}_${(year + 1).toString().slice(-2)}`;
    }

    // Default: replace "/" with "_"
    return seasonStr.replace(/\//g, "_");
  }

  /**
   * Get season from API response and sanitize it
   */
  getSanitizedSeason(season, defaultSeason = appConfig.getCurrentSeasonString()) {
    const seasonStr = season || defaultSeason;
    return this.sanitizeSeasonId(seasonStr);
  }

  /**
   * Upsert teams to Firestore
   */
  async upsertTeams(teams) {
    const batch = this.db.batch();
    let count = 0;

    try {
      for (const team of teams) {
        const teamRef = this.db.collection("teams").doc(team.id.toString());
        const teamData = {
          id: team.id.toString(),
          name: team.name,
          shortName: team.shortName || team.name.substring(0, 3).toUpperCase(),
          fullName: team.fullName || team.name,
          city: team.city || "",
          stadium: team.stadium || "",
          capacity: team.capacity || 0,
          founded: team.founded || 0,
          logoUrl: team.logoUrl || "",
          crestUrl: team.crestUrl || team.logoUrl || "",
          nameLower: (team.name || "").toLowerCase(),
          primaryColor: team.primaryColor || "#1e40af",
          secondaryColor: team.secondaryColor || "#ffffff",
          leaguePosition: team.leaguePosition || 0,
          points: team.points || 0,
          gamesPlayed: team.gamesPlayed || 0,
          wins: team.wins || 0,
          draws: team.draws || 0,
          losses: team.losses || 0,
          goalsFor: team.goalsFor || 0,
          goalsAgainst: team.goalsAgainst || 0,
          goalDifference: team.goalDifference || 0,
          manager: team.manager || "Unknown",
          website: team.website || "",
          updatedAt: FieldValue.serverTimestamp(),
          createdAt: FieldValue.serverTimestamp(),
        };

        batch.set(teamRef, teamData, { merge: true });
        count++;

        // Firestore batch limit is 500 operations, but use smaller batches to avoid timeout
        // Commit every 100 operations to prevent DEADLINE_EXCEEDED errors
        if (count % 100 === 0) {
          await batch.commit();
          console.log(`[INFO] FirestoreSync: Committed batch of ${count} teams`);
          // Create new batch for next operations
          batch = this.db.batch();
          // Small delay to avoid overwhelming Firestore
          await new Promise((resolve) => setTimeout(resolve, 100));
        }
      }

      if (count % 100 !== 0) {
        await batch.commit();
      }

      console.log(`[SUCCESS] FirestoreSync: Upserted ${teams.length} teams to Firestore`);
      return { success: true, count: teams.length };
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error upserting teams:", error.message);
      throw error;
    }
  }

  /**
   * Upsert players to Firestore
   */
  async upsertPlayers(players) {
    const batch = this.db.batch();
    let count = 0;

    try {
      for (const player of players) {
        const playerRef = this.db.collection("players").doc(player.id.toString());
        const playerData = {
          id: player.id.toString(),
          name: player.name,
          teamId: player.teamId ? player.teamId.toString() : null,
          teamShortName: player.teamShortName || "",
          teamName: player.teamName || "",
          position: player.position || "MID",
          age: player.age || 0,
          nationality: player.nationality || "",
          overallRating: player.overallRating || 70,
          marketValue: player.marketValue || 0,
          photoUrl: player.photoUrl || player.imageUrl || "",
          imageUrl: player.imageUrl || player.photoUrl || "",
          nameLower: (player.name || "").toLowerCase(),
          pointsColor: player.pointsColor || "#008000",
          points: player.points || 0,
          // Flutter compatibility fields
          isInjured: player.isInjured || false,
          injuryStatus: player.injuryStatus || null,
          form: player.form || player.overallRating || 5,
          totalPoints: player.totalPoints || 0,
          price: player.marketValue ? (player.marketValue / 1000000.0) : 0.0, // Calculate price from marketValue
          updatedAt: FieldValue.serverTimestamp(),
          createdAt: FieldValue.serverTimestamp(),
        };

        batch.set(playerRef, playerData, { merge: true });

        // If player object contains statistics, also upsert them to the statistics subcollection
        if (player.statistics) {
          const seasonId = this.getSanitizedSeason(player.statistics.season, require("../config/app_config").getCurrentSeasonString());
          const statsRef = playerRef.collection("statistics").doc(seasonId);

          const statsData = {
            season: player.statistics.season || require("../config/app_config").getCurrentSeasonString(),
            appearances: player.statistics.appearances || 0,
            goals: player.statistics.goals || 0,
            assists: player.statistics.assists || 0,
            shotsOnTarget: player.statistics.shotsOnTarget || 0,
            keyPasses: player.statistics.keyPasses || 0,
            cleanSheets: player.statistics.cleanSheets || 0,
            tackles: player.statistics.tackles || 0,
            blocks: player.statistics.blocks || 0,
            interceptions: player.statistics.interceptions || 0,
            clearances: player.statistics.clearances || 0,
            saves: player.statistics.saves || 0,
            penaltySaves: player.statistics.penaltySaves || 0,
            goalsAgainst: player.statistics.goalsAgainst || 0,
            yellowCards: player.statistics.yellowCards || 0,
            redCards: player.statistics.redCards || 0,
            minutesPlayed: player.statistics.minutesPlayed || 0,
            updatedAt: FieldValue.serverTimestamp(),
            createdAt: FieldValue.serverTimestamp(),
          };

          batch.set(statsRef, statsData, { merge: true });
          count++; // Increment for the stats doc
        }

        count++; // Increment for the player doc

        // Firestore batch limit is 500 operations, but use smaller batches to avoid timeout
        // Commit if we're approaching the limit or every 150 operations (players + potential stats)
        if (count >= 400) {
          await batch.commit();
          console.log(`[INFO] FirestoreSync: Committed batch of ${count} operations`);
          // Create new batch for next operations
          batch = this.db.batch();
          count = 0;
          // Small delay to avoid overwhelming Firestore
          await new Promise((resolve) => setTimeout(resolve, 100));
        }
      }

      if (count % 100 !== 0) {
        await batch.commit();
      }

      console.log(`[SUCCESS] FirestoreSync: Upserted ${players.length} players to Firestore`);
      return { success: true, count: players.length };
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error upserting players:", error.message);
      throw error;
    }
  }

  /**
   * Upsert player statistics to Firestore
   */
  /**
   * Upsert player statistics to Firestore
   */
  async upsertPlayerStatistics(playerStats) {
    const batch = this.db.batch();
    let count = 0;

    try {
      for (const [playerId, stats] of Object.entries(playerStats)) {
        // Sanitize season ID for Firestore document ID
        const seasonId = this.getSanitizedSeason(stats.season, require("../config/app_config").getCurrentSeasonString());
        const statsRef = this.db
          .collection("players")
          .doc(playerId.toString())
          .collection("statistics")
          .doc(seasonId);

        const statsData = {
          season: stats.season || appConfig.getCurrentSeasonString(),
          appearances: stats.appearances || 0,
          goals: stats.goals || 0,
          assists: stats.assists || 0,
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
          minutesPlayed: stats.minutesPlayed || 0,
          updatedAt: FieldValue.serverTimestamp(),
          createdAt: FieldValue.serverTimestamp(),
        };

        batch.set(statsRef, statsData, { merge: true });
        count++;

        // Firestore batch limit is 500 operations, but use smaller batches to avoid timeout
        // Commit every 100 operations to prevent DEADLINE_EXCEEDED errors
        if (count % 100 === 0) {
          await batch.commit();
          console.log(`[INFO] FirestoreSync: Committed batch of ${count} player statistics`);
          // Create new batch for next operations
          batch = this.db.batch();
          // Small delay to avoid overwhelming Firestore
          await new Promise((resolve) => setTimeout(resolve, 100));
        }
      }

      if (count % 100 !== 0) {
        await batch.commit();
      }

      console.log(`[SUCCESS] FirestoreSync: Upserted ${Object.keys(playerStats).length} player statistics to Firestore`);
      return { success: true, count: Object.keys(playerStats).length };
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error upserting player statistics:", error.message);
      throw error;
    }
  }

  /**
   * Upsert fixture player statistics (match-level) to Firestore
   * Stores data in 'player_match_stats' collection
   */
  async upsertFixturePlayerStatistics(fixtureId, playerStats) {
    if (!playerStats || playerStats.length === 0) {
      return { success: true, count: 0 };
    }

    const batch = this.db.batch();
    let count = 0;

    try {
      console.log(`[SYNC] Upserting ${playerStats.length} player stats for fixture ${fixtureId}`);

      for (const stat of playerStats) {
        // Create unique ID combining match+player for idempotency
        const docId = `${fixtureId}_${stat.playerId}`;
        const statsRef = this.db.collection("player_match_stats").doc(docId);

        // Add timestamps
        const dataWithTimestamp = {
          ...stat,
          updatedAt: FieldValue.serverTimestamp(),
          _lastSynced: new Date().toISOString(),
        };

        batch.set(statsRef, dataWithTimestamp, { merge: true });
        count++;

        // Commit in batches
        if (count % 400 === 0) {
          await batch.commit();
          // Re-init batch
          batch = this.db.batch();
        }
      }

      // Commit remaining
      if (count % 400 !== 0) {
        await batch.commit();
      }

      console.log(`[SUCCESS] FirestoreSync: Upserted ${count} player match stats for ${fixtureId}`);
      return { success: true, count };
    } catch (error) {
      console.error(`[ERROR] FirestoreSync: Error upserting fixture player stats for ${fixtureId}:`, error.message);
      throw error;
    }
  }

  /**
   * Upsert league standings to Firestore
   */
  async upsertLeagueStandings(standings, season = require("../config/app_config").getCurrentSeasonString()) {
    const batch = this.db.batch();
    let count = 0;

    try {
      // Sanitize season ID for Firestore document ID
      const seasonId = this.sanitizeSeasonId(season);

      // Fetch existing standings to calculate position changes
      const existingStandingsRef = this.db
        .collection("standings")
        .doc(seasonId)
        .collection("teams");
      const existingSnapshot = await existingStandingsRef.get();
      const existingStandings = {};
      existingSnapshot.forEach((doc) => {
        const data = doc.data();
        existingStandings[data.teamId] = {
          position: data.position || 0,
          points: data.points || 0,
          goalsFor: data.goalsFor || 0,
          goalsAgainst: data.goalsAgainst || 0,
          createdAt: data.createdAt,
        };
      });

      for (const standing of standings) {
        const teamId = standing.teamId.toString();
        const existing = existingStandings[teamId];
        const currentPosition = standing.position || 0;
        const currentPoints = standing.points || 0;
        const currentGoalsFor = standing.goalsFor || 0;
        const currentGoalsAgainst = standing.goalsAgainst || 0;

        // Calculate changes
        const previousPosition = existing ? existing.position : currentPosition;
        const previousPoints = existing ? existing.points : currentPoints;
        const previousGoalsFor = existing ? existing.goalsFor : currentGoalsFor;
        const previousGoalsAgainst = existing ? existing.goalsAgainst : currentGoalsAgainst;

        const positionChanged = existing && existing.position !== currentPosition;
        const pointsChanged = existing && existing.points !== currentPoints;
        const goalsChanged = existing &&
          (existing.goalsFor !== currentGoalsFor || existing.goalsAgainst !== currentGoalsAgainst);

        const standingRef = this.db
          .collection("standings")
          .doc(seasonId)
          .collection("teams")
          .doc(teamId);

        const standingData = {
          teamId: teamId,
          season: season,
          position: currentPosition,
          points: currentPoints,
          // Support both field name formats for Flutter compatibility
          gamesPlayed: standing.gamesPlayed || standing.played || 0,
          played: standing.played || standing.gamesPlayed || 0, // Flutter expects 'played'
          wins: standing.wins || standing.win || 0,
          win: standing.win || standing.wins || 0, // Flutter expects 'won' but we'll map it
          draws: standing.draws || standing.draw || 0,
          draw: standing.draw || standing.draws || 0, // Flutter expects 'drawn' but we'll map it
          losses: standing.losses || standing.lose || 0,
          lose: standing.lose || standing.losses || 0, // Flutter expects 'lost' but we'll map it
          goalsFor: currentGoalsFor,
          goalsAgainst: currentGoalsAgainst,
          goalDifference: standing.goalDifference || 0,
          // Flutter compatibility fields - add team info
          teamName: standing.teamName || "",
          teamShortName: standing.teamShortName || "",
          teamLogoUrl: standing.teamLogoUrl || "",
          // Flutter compatibility fields - calculated/updated fields
          previousPosition: previousPosition,
          form: standing.form || "",
          gameweek: standing.gameweek || 0,
          positionChanged: positionChanged,
          pointsChanged: pointsChanged,
          goalsChanged: goalsChanged,
          // Flutter expects 'won', 'drawn', 'lost' - add aliases
          won: standing.win || standing.wins || 0,
          drawn: standing.draw || standing.draws || 0,
          lost: standing.lose || standing.losses || 0,
          updatedAt: FieldValue.serverTimestamp(),
          createdAt: existing && existing.createdAt ? undefined : FieldValue.serverTimestamp(), // Only set on create
        };

        // Remove undefined fields to avoid overwriting with undefined
        Object.keys(standingData).forEach((key) => {
          if (standingData[key] === undefined) {
            delete standingData[key];
          }
        });

        batch.set(standingRef, standingData, { merge: true });
        count++;

        // Firestore batch limit is 500 operations, but use smaller batches to avoid timeout
        // Commit every 100 operations to prevent DEADLINE_EXCEEDED errors
        if (count % 100 === 0) {
          await batch.commit();
          console.log(`[INFO] FirestoreSync: Committed batch of ${count} standings`);
          // Create new batch for next operations
          batch = this.db.batch();
          // Small delay to avoid overwhelming Firestore
          await new Promise((resolve) => setTimeout(resolve, 100));
        }
      }

      // Also update the season document with metadata
      const seasonRef = this.db.collection("standings").doc(seasonId);
      batch.set(seasonRef, {
        season: season, // Keep original format in data
        seasonId: seasonId, // Also store sanitized ID
        lastUpdated: FieldValue.serverTimestamp(),
        teamCount: standings.length,
      }, { merge: true });

      if (count % 100 !== 0) {
        await batch.commit();
      }

      console.log(`[SUCCESS] FirestoreSync: Upserted ${standings.length} league standings to Firestore`);
      return { success: true, count: standings.length };
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error upserting league standings:", error.message);
      throw error;
    }
  }

  /**
   * Get league standings from Firestore
   */
  async getLeagueStandings(season = require("../config/app_config").getCurrentSeasonString()) {
    try {
      // Sanitize season ID for Firestore document ID
      const seasonId = this.sanitizeSeasonId(season);

      const standingsSnapshot = await this.db
        .collection("standings")
        .doc(seasonId)
        .collection("teams")
        .orderBy("position", "asc")
        .get();

      const standings = [];
      standingsSnapshot.forEach((doc) => {
        const data = doc.data();
        standings.push(data);
      });

      console.log(`[INFO] FirestoreSync: Retrieved ${standings.length} standings entries from Firestore`);
      return standings;
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error getting league standings:", error.message);
      return [];
    }
  }

  /**
   * Upsert fixtures to Firestore
   */
  async upsertFixtures(fixtures, season = require("../config/app_config").getCurrentSeasonString()) {
    let batch = this.db.batch();
    let count = 0;

    try {
      // Sanitize season ID for Firestore document ID
      const seasonId = this.sanitizeSeasonId(season);

      for (const fixture of fixtures) {
        const fixtureRef = this.db
          .collection("fixtures")
          .doc(seasonId)
          .collection("matches")
          .doc(fixture.id.toString());

        // Flutter compatibility: map 'date' to 'kickoff' and keep both
        const dateValue = fixture.date || fixture.kickoff || "";
        const gameweekValue = fixture.gameweek || fixture.week || 0;

        const fixtureData = {
          id: fixture.id.toString(),
          homeTeamId: fixture.homeTeamId ? fixture.homeTeamId.toString() : null,
          awayTeamId: fixture.awayTeamId ? fixture.awayTeamId.toString() : null,
          homeTeamName: fixture.homeTeamName || "",
          awayTeamName: fixture.awayTeamName || "",
          homeTeamScore: fixture.homeTeamScore || null,
          awayTeamScore: fixture.awayTeamScore || null,
          // Flutter compatibility: store both 'date' and 'kickoff'
          date: dateValue,
          kickoff: dateValue, // Flutter expects 'kickoff' field
          status: fixture.status || "NS",
          rawStatus: fixture.rawStatus || null,
          elapsed: fixture.elapsed || null, // Capture match progress minutes
          venue: fixture.venue || "",
          referee: fixture.referee || "",
          season: season,
          // Additional fields from API-Football
          round: fixture.round || "",
          gameweek: gameweekValue,
          week: gameweekValue, // Flutter compatibility: also store as 'week'
          leagueId: fixture.leagueId || 39,
          leagueLogoUrl: fixture.leagueLogo || null,
          finalizationStatus: fixture.finalizationStatus || "PENDING",
          updatedAt: FieldValue.serverTimestamp(),
          createdAt: FieldValue.serverTimestamp(),
        };

        batch.set(fixtureRef, fixtureData, { merge: true });
        count++;

        // Firestore batch limit is 500 operations, but use smaller batches to avoid timeout
        // Commit every 100 operations to prevent DEADLINE_EXCEEDED errors
        if (count % 100 === 0) {
          await batch.commit();
          console.log(`[INFO] FirestoreSync: Committed batch of ${count} fixtures`);
          // Create new batch for next operations
          batch = this.db.batch();
          // Small delay to avoid overwhelming Firestore
          await new Promise((resolve) => setTimeout(resolve, 100));
        }
      }

      // Also update the season document with metadata
      const seasonRef = this.db.collection("fixtures").doc(seasonId);
      batch.set(seasonRef, {
        season: season, // Keep original format in data
        seasonId: seasonId, // Also store sanitized ID
        lastUpdated: FieldValue.serverTimestamp(),
        fixtureCount: fixtures.length,
      }, { merge: true });

      if (count % 100 !== 0) {
        await batch.commit();
      }

      console.log(`[SUCCESS] FirestoreSync: Upserted ${fixtures.length} fixtures to Firestore`);
      return { success: true, count: fixtures.length };
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error upserting fixtures:", error.message);
      throw error;
    }
  }

  /**
   * Get teams from Firestore
   */
  async getTeams() {
    try {
      const teamsSnapshot = await this.db.collection("teams").get();
      const teams = [];

      teamsSnapshot.forEach((doc) => {
        const data = doc.data();
        teams.push({
          id: data.id,
          name: data.name,
          shortName: data.shortName,
          fullName: data.fullName,
          city: data.city,
          stadium: data.stadium,
          capacity: data.capacity,
          founded: data.founded,
          logoUrl: data.logoUrl,
          primaryColor: data.primaryColor,
          secondaryColor: data.secondaryColor,
          leaguePosition: data.leaguePosition || 0,
          points: data.points || 0,
          gamesPlayed: data.gamesPlayed || 0,
          wins: data.wins || 0,
          draws: data.draws || 0,
          losses: data.losses || 0,
          goalsFor: data.goalsFor || 0,
          goalsAgainst: data.goalsAgainst || 0,
          goalDifference: data.goalDifference || 0,
          manager: data.manager,
          website: data.website,
        });
      });

      return teams;
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error getting teams:", error.message);
      throw error;
    }
  }

  /**
   * Get players from Firestore
   */
  async getPlayers(filters = {}) {
    try {
      let query = this.db.collection("players");

      if (filters.teamId) {
        query = query.where("teamId", "==", filters.teamId.toString());
      }

      if (filters.position) {
        query = query.where("position", "==", filters.position.toUpperCase());
      }

      const playersSnapshot = await query.get();
      const players = [];

      playersSnapshot.forEach((doc) => {
        const data = doc.data();

        // Apply search filter if provided
        if (filters.q) {
          const searchTerm = filters.q.toLowerCase();
          if (!data.name.toLowerCase().includes(searchTerm)) {
            return; // Skip this player
          }
        }

        players.push({
          id: data.id,
          name: data.name,
          teamId: data.teamId,
          teamShortName: data.teamShortName,
          teamName: data.teamName,
          position: data.position,
          age: data.age,
          nationality: data.nationality,
          overallRating: data.overallRating,
          marketValue: data.marketValue,
          photoUrl: data.photoUrl || data.imageUrl,
          pointsColor: data.pointsColor,
          imageUrl: data.imageUrl || data.photoUrl,
          points: data.points,
        });
      });

      return players;
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error getting players:", error.message);
      throw error;
    }
  }

  /**
   * Get player statistics from Firestore
   */
  async getPlayerStatistics(playerId, season = require("../config/app_config").getCurrentSeasonString()) {
    try {
      // Sanitize season ID for Firestore document ID
      const seasonId = this.sanitizeSeasonId(season);
      let statsRef = this.db
        .collection("players")
        .doc(playerId.toString())
        .collection("statistics")
        .doc(seasonId);

      let statsDoc = await statsRef.get();

      if (!statsDoc.exists) {
        // Fallback: If requested season doesn't exist, try to find any available season
        console.log(`[INFO] FirestoreSync: Season ${seasonId} not found for player ${playerId}, searching for available seasons...`);
        const allStatsSnapshot = await this.db
          .collection("players")
          .doc(playerId.toString())
          .collection("statistics")
          .limit(1)
          .get();

        if (allStatsSnapshot.empty) {
          return null;
        }

        statsDoc = allStatsSnapshot.docs[0];
        console.log(`[INFO] FirestoreSync: Using fallback season ${statsDoc.id} for player ${playerId}`);
      }

      const data = statsDoc.data();
      return {
        season: data.season,
        appearances: data.appearances || 0,
        goals: data.goals || 0,
        assists: data.assists || 0,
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
        minutesPlayed: data.minutesPlayed || 0,
      };
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error getting player statistics:", error.message);
      throw error;
    }
  }

  /**
   * Get fixtures from Firestore
   */
  async getFixtures(season = require("../config/app_config").getCurrentSeasonString()) {
    try {
      // Sanitize season ID for Firestore document ID
      const seasonId = this.sanitizeSeasonId(season);

      const fixturesSnapshot = await this.db
        .collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .get();

      const fixtures = [];
      fixturesSnapshot.forEach((doc) => {
        const data = doc.data();
        fixtures.push(data);
      });

      console.log(`[INFO] FirestoreSync: Retrieved ${fixtures.length} fixtures from Firestore`);
      return fixtures;
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error getting fixtures:", error.message);
      throw error;
    }
  }

  /**
   * Update sync status in Firestore
   */
  async updateSyncStatus(dataType, status, recordsSynced = 0, errorMessage = null) {
    try {
      const statusRef = this.db.collection("syncStatus").doc(dataType);
      await statusRef.set({
        dataType: dataType,
        status: status,
        recordsSynced: recordsSynced,
        errorMessage: errorMessage,
        lastUpdated: FieldValue.serverTimestamp(),
      }, { merge: true });

      console.log(`[INFO] FirestoreSync: Updated sync status for ${dataType}: ${status}`);
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error updating sync status:", error.message);
      throw error;
    }
  }

  /**
   * Get sync status from Firestore
   */
  async getSyncStatus() {
    try {
      const statusSnapshot = await this.db.collection("syncStatus").get();
      const statuses = [];

      statusSnapshot.forEach((doc) => {
        const data = doc.data();
        statuses.push({
          data_type: data.dataType,
          sync_status: data.status,
          records_synced: data.recordsSynced || 0,
          error_message: data.errorMessage || null,
          last_updated: data.lastUpdated?.toDate() || null,
        });
      });

      return statuses;
    } catch (error) {
      console.error("[ERROR] FirestoreSync: Error getting sync status:", error.message);
      return [];
    }
  }

  /**
   * Sync gameweek data - stores fixtures and player stats by gameweek
   */
  async syncGameweekData(gameweek, fixtures, playerStats = {}) {
    const batch = this.db.batch();
    let count = 0;

    try {
      // Store fixtures for this gameweek
      for (const fixture of fixtures) {
        const fixtureRef = this.db
          .collection("gameweeks")
          .doc(`GW${gameweek}`)
          .collection("fixtures")
          .doc(fixture.id.toString());

        batch.set(fixtureRef, {
          ...fixture,
          gameweek: gameweek,
          updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        count++;
      }

      // Store player stats for this gameweek
      for (const [playerId, stats] of Object.entries(playerStats)) {
        const statsRef = this.db
          .collection("gameweeks")
          .doc(`GW${gameweek}`)
          .collection("playerStats")
          .doc(playerId.toString());

        batch.set(statsRef, {
          playerId: playerId.toString(),
          gameweek: gameweek,
          ...stats,
          updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        count++;
      }

      // Update gameweek metadata
      const gameweekRef = this.db.collection("gameweeks").doc(`GW${gameweek}`);
      batch.set(gameweekRef, {
        gameweek: gameweek,
        fixtureCount: fixtures.length,
        playerStatsCount: Object.keys(playerStats).length,
        lastUpdated: FieldValue.serverTimestamp(),
      }, { merge: true });

      if (count > 0) {
        await batch.commit();
      }

      console.log(`[SUCCESS] FirestoreSync: Synced gameweek ${gameweek} data (${fixtures.length} fixtures, ${Object.keys(playerStats).length} player stats)`);
      return { success: true, fixtureCount: fixtures.length, playerStatsCount: Object.keys(playerStats).length };
    } catch (error) {
      console.error(`[ERROR] FirestoreSync: Error syncing gameweek ${gameweek} data:`, error.message);
      throw error;
    }
  }
}

module.exports = FirestoreSyncService;

