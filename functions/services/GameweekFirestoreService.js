const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const appConfig = require("../config/app_config");

/**
 * Centralized Gameweek Management Service
 * Stores current gameweek in Firestore and provides access to all services
 * Updated daily by cron job from FPL API
 */
class GameweekFirestoreService {
  /**
   * @param {admin.firestore.Firestore} db - Firestore database instance.
   */
  constructor(db) {
    this.db = db || admin.firestore();
    this.collectionName = "systemConfig";
    this.documentId = "gameweekConfig";
  }

  /**
   * Get highest completed gameweek from fixtures collection (Live Discovery)
   * @param {string} season - Season identifier
   * @return {Promise<number>} Highest gameweek with at least one completed match
   */
  async getHighestCompletedGameweek(season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[INFO] GameweekFirestoreService: Discovering highest completed gameweek for ${season}...`);
      
      const seasonId = season.replace(/\//g, "_");
      
      // Query for all matches in the season that are finished
      // Note: We don't filter by a single week because we want to find the MAX week
      const snapshot = await this.db.collection("fixtures")
        .doc(seasonId)
        .collection("matches")
        .where("status", "in", ["FT", "AET", "PEN"])
        .get();

      if (snapshot.empty) {
        console.log("[WARNING] GameweekFirestoreService: No completed matches found in fixtures collection.");
        return 0;
      }

      let maxGw = 0;
      snapshot.forEach(doc => {
        const data = doc.data();
        const gw = parseInt(data.gameweek || data.week || 0);
        if (gw > maxGw) maxGw = gw;
      });

      console.log(`[SUCCESS] GameweekFirestoreService: Highest completed gameweek discovered: ${maxGw}`);
      return maxGw;
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error discovering highest completed gameweek:", error);
      return 0;
    }
  }

  /**
   * Sync the highest completed gameweek to Firestore as maxResultsWeek
   * This enables the UI to limit results navigation to weeks that actually have results.
   * @param {string} source - Source of the discovery
   * @return {Promise<number>} The discovered max results week
   */
  async syncMaxResultsWeek(source = "Automated Discovery") {
    try {
      const maxGw = await this.getHighestCompletedGameweek();
      
     
      // This prevents resetting maxResultsWeek to 0 if discovery fails or finds no data.
      if (maxGw <= 0) {
        console.log(`[IGNORE] GameweekFirestoreService: Skipping sync to preserve previous value. Discovered: ${maxGw}`);
        return 0;
      }

      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      
      await docRef.set({
        maxResultsWeek: maxGw,
        lastMaxResultsUpdate: FieldValue.serverTimestamp(),
        maxResultsSource: source
      }, { merge: true });

      console.log(`[SUCCESS] GameweekFirestoreService: maxResultsWeek synced to ${maxGw}`);
      return maxGw;
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error syncing maxResultsWeek:", error);
      return 0;
    }
  }

  /**
   * Get current gameweek from Firestore
   * @return {Promise<number>} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      console.log("[INFO] GameweekFirestoreService: Fetching current gameweek...");

      // First attempt Live Discovery from fixtures
      const discoveredGw = await this.getHighestCompletedGameweek();
      
      if (discoveredGw > 0) {
        // Current week is typically the one AFTER the last completed one, 
        // OR the last completed one if the season is in full swing.
        // For the purpose of "scorable range", highest completed is the key.
        return discoveredGw;
      }

      // Fallback: Check systemConfig ONLY if fixtures discovery fails/returns 0
      console.log("[INFO] GameweekFirestoreService: Falling back to systemConfig check...");
      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      const doc = await docRef.get();

      if (doc.exists) {
        return doc.data().currentGameweek || 1;
      }

      console.log("[WARNING] GameweekFirestoreService: No authoritative source found. Returning 1 as ultimate fallback.");
      return 1;
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error getting current gameweek:", error);
      return 1; // Ultimate fallback
    }
  }

  /**
   * Set current gameweek in Firestore
   * @param {number} gameweek - Gameweek number to set
   * @param {string} source - Source of the update (e.g., 'FPL API', 'Manual')
   * @return {Promise<void>}
   */
  async setCurrentGameweek(gameweek, source = "Unknown") {
    try {
      console.log(`[INFO] GameweekFirestoreService: Setting current gameweek to ${gameweek} (source: ${source})`);

      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      const now = FieldValue.serverTimestamp();

      await docRef.set({
        currentGameweek: gameweek,
        lastUpdated: now,
        source: source,
        season: appConfig.getCurrentSeasonString(), // Will be updated by FPL API
        version: 1,
      }, { merge: true });

      console.log(`[SUCCESS] GameweekFirestoreService: Gameweek ${gameweek} saved to Firestore`);
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error setting current gameweek:", error);
      throw error;
    }
  }

  /**
   * Update gameweek from FPL API (called by daily cron job)
   * @return {Promise<{success: boolean, gameweek: number, message: string}>}
   */
  async updateFromFPLAPI() {
    try {
      console.log("[INFO] GameweekFirestoreService: Starting daily gameweek update from FPL API...");

      const FPLApiService = require("./FPLApiService");
      const fplApiService = new FPLApiService();

      // Get current gameweek from FPL API
      const fplGameweek = await fplApiService.getCurrentGameweek();

      if (fplGameweek > 0) {
        // Get current season from FPL API
        const season = await fplApiService.getCurrentSeason();

        // Update Firestore with new gameweek
        const docRef = this.db.collection(this.collectionName).doc(this.documentId);

        await docRef.set({
          currentGameweek: fplGameweek,
          lastUpdated: FieldValue.serverTimestamp(),
          source: "FPL API Daily Cron",
          season: season,
          version: FieldValue.increment(1),
          updateHistory: FieldValue.arrayUnion({
            gameweek: fplGameweek,
            season: season,
            timestamp: new Date().toISOString(),
            source: "FPL API",
          }),
        }, { merge: true });

        console.log(`[SUCCESS] GameweekFirestoreService: Daily update completed - Gameweek: ${fplGameweek}, Season: ${season}`);

        return {
          success: true,
          gameweek: fplGameweek,
          season: season,
          message: `Successfully updated to gameweek ${fplGameweek} (${season})`,
        };
      } else {
        throw new Error("FPL API returned invalid gameweek");
      }
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Daily update failed:", error);

      return {
        success: false,
        gameweek: null,
        message: `Daily update failed: ${error.message}`,
      };
    }
  }

  /**
   * Get gameweek configuration details
   * @return {Promise<Object>} Gameweek configuration object
   */
  async getGameweekConfig() {
    try {
      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      const doc = await docRef.get();

      if (doc.exists) {
        return doc.data();
      } else {
        return {
          currentGameweek: 1,
          season: appConfig.getCurrentSeasonString(),
          source: "Default",
          lastUpdated: new Date(),
          version: 0,
        };
      }
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error getting gameweek config:", error);
      throw error;
    }
  }

  /**
   * Get next gameweek
   * @return {Promise<number>} Next gameweek number
   */
  async getNextGameweek() {
    try {
      const current = await this.getCurrentGameweek();
      return Math.min(38, current + 1);
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error getting next gameweek:", error);
      return 1; // Fallback
    }
  }

  /**
   * Get previous gameweek
   * @return {Promise<number>} Previous gameweek number
   */
  async getPreviousGameweek() {
    try {
      const current = await this.getCurrentGameweek();
      return Math.max(1, current - 1);
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error getting previous gameweek:", error);
      return 1; // Fallback
    }
  }

  /**
   * Check if gameweek config is stale (older than 25 hours)
   * @return {Promise<boolean>} True if stale
   */
  async isGameweekConfigStale() {
    try {
      const config = await this.getGameweekConfig();
      const lastUpdated = config.lastUpdated?.toDate?.() || config.lastUpdated;

      if (!lastUpdated) {
        return true; // No timestamp means stale
      }

      const now = new Date();
      const hoursSinceUpdate = (now - lastUpdated) / (1000 * 60 * 60);

      return hoursSinceUpdate > 25; // Stale if older than 25 hours
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error checking staleness:", error);
      return true; // Assume stale on error
    }
  }

  /**
   * Force refresh gameweek from FPL API (manual trigger)
   * @return {Promise<Object>} Update result
   */
  async forceRefresh() {
    console.log("[INFO] GameweekFirestoreService: Force refresh requested...");
    return await this.updateFromFPLAPI();
  }


  /**
   * Initialize gameweek config if it doesn't exist
   * @return {Promise<void>}
   */
  async initializeIfNeeded() {
    try {
      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      const doc = await docRef.get();

      if (!doc.exists) {
        console.log("[INFO] GameweekFirestoreService: Initializing gameweek config...");
        await docRef.set({
          currentGameweek: 1,
          maxResultsWeek: 1,
          lastUpdated: FieldValue.serverTimestamp(),
          source: "Initial setup",
          season: appConfig.getCurrentSeasonString(),
          version: 1,
        }, { merge: true });
      }
    } catch (error) {
      console.error("[ERROR] GameweekFirestoreService: Error initializing config:", error);
    }
  }

  /**
   * Get service status for monitoring
   * @return {Promise<Object>} Service status information
   */
  async getServiceStatus() {
    try {
      const config = await this.getGameweekConfig();
      const isStale = await this.isGameweekConfigStale();

      return {
        currentGameweek: config.currentGameweek || 1,
        season: config.season || appConfig.getCurrentSeasonString(),
        lastUpdated: config.lastUpdated?.toDate?.() || config.lastUpdated,
        source: config.source || "Unknown",
        isStale: isStale,
        version: config.version || 0,
        serviceHealth: isStale ? "WARNING" : "HEALTHY",
      };
    } catch (error) {
      return {
        currentGameweek: 1,
        season: appConfig.getCurrentSeasonString(),
        lastUpdated: new Date(),
        source: "Error",
        isStale: true,
        version: 0,
        serviceHealth: "ERROR",
        error: error.message,
      };
    }
  }
}

module.exports = GameweekFirestoreService;
