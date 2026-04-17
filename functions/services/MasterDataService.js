const admin = require("firebase-admin");
const { FieldValue, Filter } = require("firebase-admin/firestore");
const ApiFootballService = require("./ApiFootballService");
const FirestoreSyncService = require("./FirestoreSyncService");
const appConfig = require("../config/app_config");


class MasterDataService {
  constructor() {
    this.apiService = new ApiFootballService();
    this.syncService = new FirestoreSyncService();
    this.db = admin.firestore();
    this.teamsCollection = "master_teams";
    this.playersCollection = "master_players";
    this.leagues = [39, 40, 41, 42]; // PL, Championship, L1, L2
  }

  /**
   * Sync all teams from the English pyramid into the Master Pool
   */
  async syncTeamsFromAPI() {
    console.log("[MASTER-DATA] Starting Master Team Sync for England...");
    const season = appConfig.getCurrentSeasonYear();
    let totalSynced = 0;

    for (const leagueId of this.leagues) {
      try {
        console.log(`[MASTER-DATA] Fetching teams for league ${leagueId}, season ${season}...`);
        const data = await this.apiService.makeRequest("/teams", {
          league: leagueId,
          season: season,
        });

        if (!data || !data.response) continue;

        const batch = this.db.batch();
        for (const teamItem of data.response) {
          const team = teamItem.team;
          const venue = teamItem.venue;

          const teamRef = this.db.collection(this.teamsCollection).doc(team.id.toString());
          batch.set(teamRef, {
            id: team.id,
            name: team.name,
            code: team.code,
            country: team.country,
            founded: team.founded,
            logo: team.logo,
            venueName: venue.name,
            venueCity: venue.city,
            venueCapacity: venue.capacity,
            lastUpdated: FieldValue.serverTimestamp(),
            sourceLeagues: FieldValue.arrayUnion(leagueId),
          }, { merge: true });

          totalSynced++;
        }

        await batch.commit();
        console.log(`[MASTER-DATA] Completed sync for league ${leagueId}.`);
      } catch (error) {
        console.error(`[ERROR] Failed to sync league ${leagueId}:`, error.message);
      }
    }

    return { success: true, totalSynced };
  }

  /**
   * Search for a team in the Master Pool
   */
  /**
   * Search for teams in the master pool (Case Insensitive)
   */
  async searchTeams(query) {
    if (!query || query.length < 2) return [];

    const q = query.toLowerCase();
    const snapshot = await this.db.collection(this.teamsCollection)
      .where("nameLower", ">=", q)
      .where("nameLower", "<=", q + "\uf8ff")
      .limit(20)
      .get();

    return snapshot.docs.map(doc => doc.data());
  }

  /**
   * Get all teams from the Master Pool
   */
  async getAllMasterTeams() {
    const snapshot = await this.db.collection(this.teamsCollection)
      .orderBy("name")
      .get();

    return snapshot.docs.map(doc => doc.data());
  }

  /**
   * Search for a player in the Master Pool, or fetch from API if not found (Case Insensitive)
   */
  async searchPlayers(query, teamId = null) {
    if (!query || query.length < 3) return [];

    const q = query.toLowerCase();
    // 1. Try local master pool first
    const snapshot = await this.db.collection(this.playersCollection)
      .where("nameLower", ">=", q)
      .where("nameLower", "<=", q + "\uf8ff")
      .limit(10)
      .get();

    let localResults = snapshot.docs.map(doc => doc.data());

    // 2. If results are sparse, search API-Football and "Seed" the master pool on-demand
    if (localResults.length < 5) {
      try {
        console.log(`[MASTER-DATA] Low local results for "${query}", searching API-Football...`);
        const apiData = await this.apiService.makeRequest("/players", {
          search: query,
          league: 39, // Required by API-Football when using search query
        });

        if (apiData && apiData.response) {
          const batch = this.db.batch();
          const apiResults = apiData.response.map(item => {
            const p = item.player;
            const playerRef = this.db.collection(this.playersCollection).doc(p.id.toString());
            const playerData = {
              id: p.id,
              name: p.name,
              firstname: p.firstname,
              lastname: p.lastname,
              age: p.age,
              nationality: p.nationality,
              photo: p.photo,
              lastUpdated: FieldValue.serverTimestamp(),
            };
            batch.set(playerRef, playerData, { merge: true });
            return playerData;
          });

          await batch.commit();

          // Merge and de-duplicate
          const merged = [...localResults];
          apiResults.forEach(arp => {
            if (!merged.find(m => m.id === arp.id)) {
              merged.push(arp);
            }
          });
          return merged.slice(0, 20);
        }
      } catch (error) {
        console.error("[MASTER-DATA] API Search failed:", error.message);
      }
    }

    return localResults;
  }

  /**
   * Get all teams currently assigned to the active season
   */
  async getActiveSeasonTeams() {
    console.log("[MASTER-DATA] Fetching active season teams...");
    const snapshot = await this.db.collection("teams").orderBy("name", "asc").get();
    return snapshot.docs.map(doc => doc.data());
  }

  /**
   * Assign a team from the Master Pool to the current active season
   */
  async assignTeamToSeason(teamId) {
    const masterTeamRef = this.db.collection(this.teamsCollection).doc(teamId.toString());
    const masterTeamSnap = await masterTeamRef.get();

    if (!masterTeamSnap.exists) {
      throw new Error(`Team ${teamId} not found in Master Reference Pool.`);
    }

    const masterTeam = masterTeamSnap.data();
    const currentLeagueId = appConfig.getLeagueId();

    // Enforcement: 20-team limit for Premier League (39)
    if (currentLeagueId === 39) {
      const activeTeamsSnapshot = await this.db.collection("teams").get();
      if (activeTeamsSnapshot.size >= 20) {
        // Check if team is already in the list
        const existing = activeTeamsSnapshot.docs.find(doc => doc.id === teamId.toString());
        if (!existing) {
          throw new Error("PREMIER_LEAGUE_LIMIT_REACHED: This league already has 20 active teams. Please remove a relegated team before adding a new one.");
        }
      }
    }

    // Map Master Data to Active Schema (aligning with PremierLeagueService.js)
    const activeTeamData = {
      id: masterTeam.id,
      name: masterTeam.name,
      shortName: masterTeam.code || masterTeam.name.substring(0, 3).toUpperCase(),
      fullName: masterTeam.name,
      city: masterTeam.venueCity || "",
      stadium: masterTeam.venueName || "",
      capacity: masterTeam.venueCapacity || 0,
      founded: masterTeam.founded || 0,
      logoUrl: masterTeam.logo || "",
      crestUrl: masterTeam.logo || "",
      primaryColor: "#1e40af", // Default base color
      secondaryColor: "#ffffff",
      leaguePosition: 0,
      points: 0,
      gamesPlayed: 0,
      wins: 0,
      draws: 0,
      losses: 0,
      goalsFor: 0,
      goalsAgainst: 0,
      goalDifference: 0,
      manager: "Unknown",
      website: "",
      isManual: true, // Flag for manual management override tracking
      lastUpdated: FieldValue.serverTimestamp(),
    };

    await this.db.collection("teams").doc(teamId.toString()).set(activeTeamData, { merge: true });

    return { success: true, teamName: masterTeam.name };
  }

  /**
   * Assign a player from the Master Pool to an active team
   */
  async assignPlayerToTeam(playerId, teamId, manualData = null) {
    // 1. Check if player already exists in ANY active team (to prevent cross-team duplication)
    const existingPlayerQuery = await this.db.collection(this.playersCollection)
      .where("id", "==", parseInt(playerId))
      .get();

    if (!existingPlayerQuery.empty) {
      const existingDoc = existingPlayerQuery.docs[0];
      const existingData = existingDoc.data();
      if (existingData.teamId && existingData.teamId.toString() !== teamId.toString()) {
        throw new Error(`Integrity Violation: Player already belongs to ${existingData.teamName || 'another team'}.`);
      }
    }

    const teamRef = this.db.collection("teams").doc(teamId.toString());
    const teamSnap = await teamRef.get();

    if (!teamSnap.exists) {
      throw new Error(`Target Team ${teamId} does not exist in the active season.`);
    }

    const teamData = teamSnap.data();
    let p;

    // 2. Resolve Player Metadata
    const masterPlayerRef = this.db.collection(this.playersCollection).doc(playerId.toString());
    const masterPlayerSnap = await masterPlayerRef.get();

    if (masterPlayerSnap.exists) {
      p = masterPlayerSnap.data();
    } else {
      // Try API-Football first
      try {
        p = await this.apiService.getPlayerById(playerId);
        await masterPlayerRef.set({ ...p, lastUpdated: FieldValue.serverTimestamp(), nameLower: p.name.toLowerCase() });
      } catch (e) {
        // If API fails, check if we provided manual data from the UI
        if (manualData) {
          p = manualData;
          // Seed the master pool for future searches
          await masterPlayerRef.set({ ...p, lastUpdated: FieldValue.serverTimestamp(), nameLower: (p.name || "").toLowerCase() });
        } else {
          throw new Error(`Player ${playerId} not found. Provide details for manual entry.`);
        }
      }
    }

    // Map to Active Schema
    const activePlayerData = {
      ...p,
      id: parseInt(playerId),
      teamId: teamId.toString(),
      teamName: teamData.name,
      teamShortName: teamData.shortName || teamData.name.substring(0, 3).toUpperCase(),
      position: p.position || "MID",
      age: p.age || 0,
      nationality: p.nationality || "",
      overallRating: p.overallRating || 70,
      marketValue: p.marketValue || 0,
      photoUrl: p.photo || p.photoUrl || p.imageUrl || "",
      imageUrl: p.imageUrl || p.photo || p.photoUrl || "",
      totalPoints: p.totalPoints || 0,
      points: p.points || 0,
      lastUpdated: FieldValue.serverTimestamp(),
      status: "active",
      isManual: true
    };

    const activePlayerRef = this.db.collection("players").doc(playerId.toString());


    // Save to both collections
    await Promise.all([
      activePlayerRef.set(activePlayerData, { merge: true }),
      masterPlayerRef.set(activePlayerData, { merge: true })
    ]);

    return { success: true, player: activePlayerData };
  }

  /**
   * Dynamic Schema Discovery: Learns the "True Source" schema from existing data.
   * Returns a blank template based on the most recent/complete documents.
   */
  /**
   * Helper to get the fixtures collection path for the current season
   */
  getFixturesPath() {
    const season = require("../config/app_config").getCurrentSeasonString();
    const seasonId = season.replace(/\//g, "_");
    return `fixtures/${seasonId}/matches`;
  }

  /**
   * Dynamic Schema Discovery: Learns the "True Source" schema from existing data.
   * Supports both top-level collections and nested paths.
   */
  async getCollectionSkeleton(path) {
    try {
      console.log(`[MASTER-DATA] Learning schema for path: ${path}`);

      const snapshot = await this.db.collection(path)
        .orderBy("updatedAt", "desc")
        .limit(5)
        .get();

      if (snapshot.empty) {
        return { name: "", updatedAt: FieldValue.serverTimestamp() };
      }

      // Find the document with the highest number of unique keys
      let bestDoc = snapshot.docs[0].data();
      snapshot.docs.forEach(doc => {
        if (Object.keys(doc.data()).length > Object.keys(bestDoc).length) {
          bestDoc = doc.data();
        }
      });

      const skeleton = {};
      for (const [key, value] of Object.entries(bestDoc)) {
        if (value === null) skeleton[key] = null;
        else if (Array.isArray(value)) skeleton[key] = [];
        else if (value !== null && typeof value === 'object') {
          if (value._seconds !== undefined) skeleton[key] = new Date().toISOString();
          else skeleton[key] = {};
        }
        else if (typeof value === 'number') skeleton[key] = 0;
        else if (typeof value === 'boolean') skeleton[key] = false;
        else skeleton[key] = "";
      }

      skeleton.updatedAt = new Date().toISOString();
      return skeleton;
    } catch (error) {
      console.error(`[ERROR] Schema discovery failed for ${path}:`, error.message);
      throw error;
    }
  }

  /**
   * Generic Document Patch: Handles updates, additions, and deletions.
   */
  async patchDocumentFields(path, id, { updates = {}, deletions = [] }) {
    const docRef = this.db.collection(path).doc(id.toString());
    const docSnap = await docRef.get();

    // Logic for upsert: We don't throw if docSnap doesn't exist
    // because the generic editor uses this for creation too.

    const payload = {};

    // Handle updates and additions with type preservation logic
    for (const [key, value] of Object.entries(updates)) {
      // Logic for special types (like Timestamps)
      if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}.*Z$/.test(value)) {
        payload[key] = admin.firestore.Timestamp.fromDate(new Date(value));
      } else {
        payload[key] = value;
      }
    }

    // Handle deletions
    deletions.forEach(key => {
      payload[key] = FieldValue.delete();
    });

    payload.lastUpdated = FieldValue.serverTimestamp();
    payload.isManual = true;

    await docRef.set(payload, { merge: true });
    return { success: true };
  }

  /**
   * Generic Document Delete
   */
  async deleteDocument(path, id) {
    console.log(`[MASTER-DATA] Deleting document: ${path}/${id}`);
    const docRef = this.db.collection(path).doc(id.toString());
    await docRef.delete();
    return { success: true };
  }

  /**
   * Sync and Seed players for an active season team.
   * Fetches current squad from API and populates 'players' collection.
   */
  async syncActiveTeamPlayers(teamId) {
    console.log(`[MASTER-DATA] Seeding players for team ${teamId}...`);
    try {
      const apiPlayers = await this.apiService.getTeamPlayers(teamId);

      if (apiPlayers && apiPlayers.length > 0) {
        // Use standard sync service logic to ensure schema consistency
        await this.syncService.upsertPlayers(apiPlayers);
        console.log(`[MASTER-DATA] Successfully seeded ${apiPlayers.length} players for team ${teamId}.`);
        return { success: true, count: apiPlayers.length };
      }

      console.warn(`[MASTER-DATA] No players found for team ${teamId} in API.`);
      return { success: true, count: 0 };
    } catch (error) {
      console.error(`[ERROR] Player seeding failed for team ${teamId}:`, error.message);
      throw error;
    }
  }

  /**
   * Update fields for an active team (Manual Overlay)
   * Includes cascading updates for fixtures and players if Name changes
   */
  async updateActiveTeam(teamId, updates) {
    const result = await this.patchDocumentFields("teams", teamId, { updates });

    // Cascading Identity Sync: If Name changed, update fixtures and players
    if (updates.name) {
      const newName = updates.name;
      const newShortName = updates.shortName || newName.substring(0, 3).toUpperCase();
      console.log(`[IDENTITY-CASCADE] Starting sync for Team ${teamId} -> "${newName}"`);

      // Execute updates in background to keep API responsive
      setImmediate(async () => {
        try {
          const fixturesPath = this.getFixturesPath();
          const batch = this.db.batch();
          const idSearch = [parseInt(teamId), teamId.toString()];

          // 1. Update Fixtures
          const [homeFixtures, awayFixtures] = await Promise.all([
            this.db.collection(fixturesPath).where("homeTeamId", "in", idSearch).get(),
            this.db.collection(fixturesPath).where("awayTeamId", "in", idSearch).get()
          ]);

          homeFixtures.forEach(doc => batch.update(doc.ref, { homeTeamName: newName }));
          awayFixtures.forEach(doc => batch.update(doc.ref, { awayTeamName: newName }));

          // 2. Update Players (Active & Master)
          const [activePlayers, masterPlayers] = await Promise.all([
            this.db.collection("players").where("teamId", "in", idSearch).get(),
            this.db.collection(this.playersCollection).where("teamId", "in", idSearch).get()
          ]);

          const playerUpdates = {
            teamName: newName,
            teamShortName: newShortName
          };

          activePlayers.forEach(doc => batch.update(doc.ref, playerUpdates));
          masterPlayers.forEach(doc => batch.update(doc.ref, playerUpdates));

          await batch.commit();
          console.log(`[SUCCESS] Identity Sync Complete. Updated ${homeFixtures.size + awayFixtures.size} fixtures and ${activePlayers.size + masterPlayers.size} player records.`);
        } catch (e) {
          console.error(`[ERROR] Identity Sync failed for team ${teamId}:`, e.message);
        }
      });
    }

    return result;
  }

  /**
   * Update fields for an active player (Manual Overlay)
   * Refactored to use generic patching logic
   */
  async updateActivePlayer(playerId, updates) {
    return this.patchDocumentFields("players", playerId, { updates });
  }

  /**
   * Remove a team from the active season
   */
  async deleteTeamFromSeason(teamId) {
    // 1. Delete team
    await this.db.collection("teams").doc(teamId.toString()).delete();
    return { success: true };
  }

  /**
   * Remove a player from the active season
   */
  async deletePlayerFromSeason(playerId) {
    await this.db.collection("players").doc(playerId.toString()).delete();
    return { success: true };
  }

  /**
   * Atomic Team Swap: Remove an old team and all its players, and add a new team.
   */
  async replaceTeamInSeason(oldTeamId, newTeamId) {
    return await this.db.runTransaction(async (transaction) => {
      const oldTeamRef = this.db.collection("teams").doc(oldTeamId.toString());
      const newMasterTeamRef = this.db.collection(this.teamsCollection).doc(newTeamId.toString());
      const newActiveTeamRef = this.db.collection("teams").doc(newTeamId.toString());

      const [oldTeamSnap, newMasterSnap, newActiveSnap] = await Promise.all([
        transaction.get(oldTeamRef),
        transaction.get(newMasterTeamRef),
        transaction.get(newActiveTeamRef),
      ]);

      if (!oldTeamSnap.exists) {
        throw new Error(`Current team ${oldTeamId} does not exist in the active season.`);
      }

      if (!newMasterSnap.exists) {
        throw new Error(`New team ${newTeamId} not found in Master Reference Pool.`);
      }

      if (newActiveSnap.exists) {
        throw new Error(`New team ${newTeamId} is already active in the season.`);
      }

      const masterTeam = newMasterSnap.data();

      // 1. Delete old team
      transaction.delete(oldTeamRef);

      // 2. Clean up players of old team
      // Note: We fetch them inside the transaction to ensure consistency
      const playersSnapshot = await this.db.collection("players")
        .where("teamId", "==", oldTeamId.toString())
        .get();

      playersSnapshot.docs.forEach(doc => {
        transaction.delete(doc.ref);
      });

      // 3. Create new team document
      const activeTeamData = {
        id: masterTeam.id,
        name: masterTeam.name,
        shortName: masterTeam.code || masterTeam.name.substring(0, 3).toUpperCase(),
        fullName: masterTeam.name,
        city: masterTeam.venueCity || "",
        stadium: masterTeam.venueName || "",
        capacity: masterTeam.venueCapacity || 0,
        founded: masterTeam.founded || 0,
        logoUrl: masterTeam.logo || "",
        crestUrl: masterTeam.logo || "",
        primaryColor: "#1e40af",
        secondaryColor: "#ffffff",
        leaguePosition: 0,
        points: 0,
        gamesPlayed: 0,
        wins: 0,
        draws: 0,
        losses: 0,
        goalsFor: 0,
        goalsAgainst: 0,
        goalDifference: 0,
        manager: "Unknown",
        website: "",
        isManual: true,
        lastUpdated: FieldValue.serverTimestamp(),
      };

      transaction.set(newActiveTeamRef, activeTeamData);

      // 4. Update existing fixtures to reflect the team swap
      // We want to update homeTeamId, awayTeamId, and denormalized names/logos in fixtures
      const fixturesPath = this.getFixturesPath();
      const homeFixtures = await this.db.collection(fixturesPath).where("homeTeamId", "==", parseInt(oldTeamId)).get();
      const awayFixtures = await this.db.collection(fixturesPath).where("awayTeamId", "==", parseInt(oldTeamId)).get();

      homeFixtures.forEach(doc => {
        transaction.update(doc.ref, {
          homeTeamId: parseInt(newTeamId),
          homeTeamName: activeTeamData.name,
          homeTeamLogo: activeTeamData.logoUrl
        });
      });

      awayFixtures.forEach(doc => {
        transaction.update(doc.ref, {
          awayTeamId: parseInt(newTeamId),
          awayTeamName: activeTeamData.name,
          awayTeamLogo: activeTeamData.logoUrl
        });
      });

      console.log(`[MASTER-DATA] Atomics: Replaced ${oldTeamId} with ${newTeamId}. ${playersSnapshot.size} players removed. ${homeFixtures.size + awayFixtures.size} fixtures updated.`);
      return {
        success: true,
        newTeamName: masterTeam.name,
        playersRemovedCount: playersSnapshot.size,
        fixturesUpdatedCount: homeFixtures.size + awayFixtures.size
      };
    });
  }

  /**
   * Update fields for a team standing (League Table)
   */
  async updateStanding(seasonId, teamId, updates) {
    console.log(`[MASTER-DATA] Updating standing for team ${teamId} in season ${seasonId}`);
    return this.patchDocumentFields(`standings/${seasonId}/teams`, teamId, { updates });
  }

  /**
   * Update season-long statistics for a specific player
   */
  async updatePlayerStats(playerId, seasonId, updates) {
    console.log(`[MASTER-DATA] Updating stats for player ${playerId} in season ${seasonId}`);
    return this.patchDocumentFields(`players/${playerId}/statistics`, seasonId, { updates });
  }
}

module.exports = new MasterDataService();
