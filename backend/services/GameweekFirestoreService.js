const admin = require('firebase-admin');

/**
 * Centralized Gameweek Management Service
 * Stores current gameweek in Firestore and provides access to all services
 * Updated daily by cron job from FPL API
 */
class GameweekFirestoreService {
  constructor() {
    this.db = admin.firestore();
    this.collectionName = 'systemConfig';
    this.documentId = 'gameweekConfig';
  }

  /**
   * Get current gameweek from Firestore
   * @returns {Promise<number>} Current gameweek number
   */
  async getCurrentGameweek() {
    try {
      console.log('[INFO] GameweekFirestoreService: Fetching current gameweek from Firestore...');
      
      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      const doc = await docRef.get();
      
      if (doc.exists) {
        const data = doc.data();
        const gameweek = data.currentGameweek || 1;
        
        console.log(`[SUCCESS] GameweekFirestoreService: Current gameweek from Firestore: ${gameweek}`);
        console.log(`[INFO] Last updated: ${data.lastUpdated?.toDate?.() || data.lastUpdated}`);
        
        return gameweek;
      } else {
        console.log('[WARNING] GameweekFirestoreService: No gameweek config found in Firestore, creating default...');
        
        // Create default gameweek config
        await this.setCurrentGameweek(1, 'Default initialization');
        
        return 1;
      }
    } catch (error) {
      console.error('[ERROR] GameweekFirestoreService: Error getting current gameweek:', error);
      
      // Fallback to safe default if Firestore fails
      console.log('[WARNING] GameweekFirestoreService: Using safe fallback gameweek due to Firestore error');
      return 7; // Safe fallback for current season
    }
  }

  /**
   * Set current gameweek in Firestore
   * @param {number} gameweek - Gameweek number to set
   * @param {string} source - Source of the update (e.g., 'FPL API', 'Manual')
   * @returns {Promise<void>}
   */
  async setCurrentGameweek(gameweek, source = 'Unknown') {
    try {
      console.log(`[INFO] GameweekFirestoreService: Setting current gameweek to ${gameweek} (source: ${source})`);
      
      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      const now = admin.firestore.FieldValue.serverTimestamp();
      
      await docRef.set({
        currentGameweek: gameweek,
        lastUpdated: now,
        source: source,
        season: '2025/26', // Will be updated by FPL API
        version: 1,
      }, { merge: true });
      
      console.log(`[SUCCESS] GameweekFirestoreService: Gameweek ${gameweek} saved to Firestore`);
      
    } catch (error) {
      console.error('[ERROR] GameweekFirestoreService: Error setting current gameweek:', error);
      throw error;
    }
  }

  /**
   * Update gameweek from FPL API (called by daily cron job)
   * @returns {Promise<{success: boolean, gameweek: number, message: string}>}
   */
  async updateFromFPLAPI() {
    try {
      console.log('[INFO] GameweekFirestoreService: Starting daily gameweek update from FPL API...');
      
      const FPLApiService = require('./FPLApiService');
      const fplApiService = new FPLApiService();
      
      // Get current gameweek from FPL API
      const fplGameweek = await fplApiService.getCurrentGameweek();
      
      if (fplGameweek > 0) {
        // Get current season from FPL API
        const season = await fplApiService.getCurrentSeason();
        
        // Update Firestore with new gameweek
        const docRef = this.db.collection(this.collectionName).doc(this.documentId);
        const now = admin.firestore.FieldValue.serverTimestamp();
        
        await docRef.set({
          currentGameweek: fplGameweek,
          lastUpdated: now,
          source: 'FPL API',
          season: season,
          version: admin.firestore.FieldValue.increment(1),
          updateHistory: admin.firestore.FieldValue.arrayUnion({
            gameweek: fplGameweek,
            season: season,
            timestamp: new Date().toISOString(),
            source: 'FPL API'
          })
        }, { merge: true });
        
        console.log(`[SUCCESS] GameweekFirestoreService: Daily update completed - Gameweek: ${fplGameweek}, Season: ${season}`);
        
        return {
          success: true,
          gameweek: fplGameweek,
          season: season,
          message: `Successfully updated to gameweek ${fplGameweek} (${season})`
        };
        
      } else {
        throw new Error('FPL API returned invalid gameweek');
      }
      
    } catch (error) {
      console.error('[ERROR] GameweekFirestoreService: Daily update failed:', error);
      
      return {
        success: false,
        gameweek: null,
        message: `Daily update failed: ${error.message}`
      };
    }
  }

  /**
   * Get gameweek configuration details
   * @returns {Promise<Object>} Gameweek configuration object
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
          season: '2025/26',
          source: 'Default',
          lastUpdated: new Date(),
          version: 0
        };
      }
    } catch (error) {
      console.error('[ERROR] GameweekFirestoreService: Error getting gameweek config:', error);
      throw error;
    }
  }

  /**
   * Get next gameweek
   * @returns {Promise<number>} Next gameweek number
   */
  async getNextGameweek() {
    try {
      const current = await this.getCurrentGameweek();
      return Math.min(38, current + 1);
    } catch (error) {
      console.error('[ERROR] GameweekFirestoreService: Error getting next gameweek:', error);
      return 1; // Fallback
    }
  }

  /**
   * Get previous gameweek
   * @returns {Promise<number>} Previous gameweek number
   */
  async getPreviousGameweek() {
    try {
      const current = await this.getCurrentGameweek();
      return Math.max(1, current - 1);
    } catch (error) {
      console.error('[ERROR] GameweekFirestoreService: Error getting previous gameweek:', error);
      return 1; // Fallback
    }
  }

  /**
   * Check if gameweek config is stale (older than 25 hours)
   * @returns {Promise<boolean>} True if stale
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
      console.error('[ERROR] GameweekFirestoreService: Error checking staleness:', error);
      return true; // Assume stale on error
    }
  }

  /**
   * Force refresh gameweek from FPL API (manual trigger)
   * @returns {Promise<Object>} Update result
   */
  async forceRefresh() {
    console.log('[INFO] GameweekFirestoreService: Force refresh requested...');
    return await this.updateFromFPLAPI();
  }


  /**
   * Initialize gameweek config if it doesn't exist
   * @returns {Promise<void>}
   */
  async initializeIfNeeded() {
    try {
      const docRef = this.db.collection(this.collectionName).doc(this.documentId);
      const doc = await docRef.get();
      
      if (!doc.exists) {
        console.log('[INFO] GameweekFirestoreService: Initializing gameweek config...');
        await this.setCurrentGameweek(1, 'Initial setup');
      }
    } catch (error) {
      console.error('[ERROR] GameweekFirestoreService: Error initializing config:', error);
    }
  }

  /**
   * Get service status for monitoring
   * @returns {Promise<Object>} Service status information
   */
  async getServiceStatus() {
    try {
      const config = await this.getGameweekConfig();
      const isStale = await this.isGameweekConfigStale();
      
      return {
        currentGameweek: config.currentGameweek || 1,
        season: config.season || '2025/26',
        lastUpdated: config.lastUpdated?.toDate?.() || config.lastUpdated,
        source: config.source || 'Unknown',
        isStale: isStale,
        version: config.version || 0,
        serviceHealth: isStale ? 'WARNING' : 'HEALTHY'
      };
    } catch (error) {
      return {
        currentGameweek: 1,
        season: '2025/26',
        lastUpdated: new Date(),
        source: 'Error',
        isStale: true,
        version: 0,
        serviceHealth: 'ERROR',
        error: error.message
      };
    }
  }
}

module.exports = GameweekFirestoreService;
