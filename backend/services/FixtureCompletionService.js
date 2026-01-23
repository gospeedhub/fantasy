const admin = require('firebase-admin');

/**
 * FixtureCompletionService
 * Automatically detects completed matches based on kickoff dates and updates them to FT status
 * with random match results. This triggers:
 * 1. Player match stats population
 * 2. Prediction scoring
 * 3. Weekly point calculations
 * 
 * Enhanced to:
 * - Check ALL past gameweeks (not just current)
 * - Sync matches from mock data to Firestore first
 * - Handle all finished fixtures across all gameweeks
 */
class FixtureCompletionService {
  constructor() {
    this.db = admin.firestore();
    this.matchDuration = 2 * 60 * 60 * 1000; // 2 hours for match completion
    this.MockDataService = require('./MockDataService');
    this.mockDataService = new this.MockDataService();
    this.GameweekService = require('./GameweekService');
    this.gameweekService = new this.GameweekService();
  }

  /**
   * Sync matches from mock data to Firestore
   * Ensures all matches from mock data exist in Firestore before processing
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Sync result
   */
  async syncMatchesFromMockData(season = '2025/26') {
    try {
      console.log(`[SYNC] Syncing matches from mock data to Firestore for season ${season}...`);

      // Get fixtures from mock data
      let mockFixtures = [];
      try {
        mockFixtures = await this.mockDataService.getFixtures();
        console.log(`[SYNC] Loaded ${mockFixtures.length} fixtures from mock data`);
      } catch (error) {
        console.warn(`[WARNING] Could not load fixtures from mock data: ${error.message}. Continuing...`);
        return { synced: 0, errors: 0 };
      }

      if (!mockFixtures || mockFixtures.length === 0) {
        console.log(`[INFO] No fixtures found in mock data`);
        return { synced: 0, errors: 0 };
      }

      let syncedCount = 0;
      let errorCount = 0;

      // Get existing matches from Firestore
      const existingMatchesSnapshot = await this.db
        .collection('matches')
        .where('season', '==', season)
        .get();

      const existingMatchIds = new Set();
      existingMatchesSnapshot.forEach(doc => {
        const data = doc.data();
        const matchId = data.matchId || `match_${data.id}` || doc.id;
        existingMatchIds.add(matchId);
      });

      console.log(`[SYNC] Found ${existingMatchIds.size} existing matches in Firestore`);

      // Process fixtures in batches
      const batchSize = 50;
      for (let i = 0; i < mockFixtures.length; i += batchSize) {
        const batch = mockFixtures.slice(i, i + batchSize);

        const batchPromises = batch.map(async (fixture) => {
          try {
            const matchId = `match_${fixture.id}`;

            // Skip if match already exists
            if (existingMatchIds.has(matchId)) {
              return;
            }

            // Convert kickoff date
            let kickoffDate;
            if (fixture.kickoff) {
              kickoffDate = fixture.kickoff instanceof Date ? fixture.kickoff : new Date(fixture.kickoff);
            } else if (fixture.date) {
              kickoffDate = fixture.date instanceof Date ? fixture.date : new Date(fixture.date);
            } else {
              console.warn(`[WARNING] Fixture ${fixture.id} has no kickoff date, skipping`);
              return;
            }

            // Create match document
            const matchData = {
              matchId: matchId,
              homeTeamId: fixture.homeTeamId,
              awayTeamId: fixture.awayTeamId,
              homeTeamName: fixture.homeTeamName || `Team ${fixture.homeTeamId}`,
              awayTeamName: fixture.awayTeamName || `Team ${fixture.awayTeamId}`,
              kickoff: admin.firestore.Timestamp.fromDate(kickoffDate),
              gameweek: fixture.week || fixture.gameweek || 1,
              season: season,
              status: 'NS', // Not Started (will be updated to FT if finished)
              homeScore: 0,
              awayScore: 0,
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
              updatedAt: admin.firestore.FieldValue.serverTimestamp()
            };

            // Store in Firestore
            await this.db.collection('matches').doc(matchId).set(matchData);
            syncedCount++;

          } catch (error) {
            console.error(`[ERROR] Error syncing fixture ${fixture.id}:`, error.message);
            errorCount++;
            // Continue processing other fixtures
          }
        });

        await Promise.allSettled(batchPromises);
        console.log(`[PROGRESS] Synced batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(mockFixtures.length / batchSize)}`);
      }

      console.log(`[SUCCESS] Synced ${syncedCount} matches from mock data, ${errorCount} errors`);
      return { synced: syncedCount, errors: errorCount };

    } catch (error) {
      console.error(`[ERROR] Error syncing matches from mock data:`, error);
      // Continue even if sync fails
      return { synced: 0, errors: 1 };
    }
  }

  /**
   * Check and complete finished fixtures
   * Detects matches where kickoff date has passed and status is not FT
   * ONLY checks current gameweek to avoid wasteful reads on already-completed gameweeks
   * @param {string} season - Season identifier (optional)
   * @returns {Promise<Object>} Completion result
   */
  async checkAndCompleteFinishedFixtures(season = '2025/26') {
    try {
      console.log(`[FIXTURE_COMPLETION] Checking for finished fixtures in season ${season}...`);

      // STEP 1: Get current gameweek
      console.log(`[STEP 1] Getting current gameweek...`);
      let currentGameweek;
      try {
        currentGameweek = await this.gameweekService.getCurrentGameweek();
        console.log(`[INFO] Current gameweek: ${currentGameweek}`);
      } catch (error) {
        console.error(`[ERROR] Could not get current gameweek: ${error.message}`);
        return {
          success: false,
          error: 'Could not determine current gameweek',
          checked: 0,
          completed: 0,
          skipped: 0,
          errors: 0,
          synced: 0
        };
      }

      // STEP 2: Sync matches from mock data to Firestore first (only for current gameweek)
      console.log(`[STEP 2] Syncing matches from mock data for Gameweek ${currentGameweek}...`);
      const syncResult = await this.syncMatchesFromMockData(season);
      console.log(`[SYNC] Synced ${syncResult.synced} matches, ${syncResult.errors} errors`);

      const now = new Date();
      const completionThreshold = new Date(now.getTime() - this.matchDuration); // 2 hours ago

      // STEP 3: Get ONLY current gameweek matches from Firestore
      console.log(`[STEP 3] Getting matches for current Gameweek ${currentGameweek}...`);
      const matchesSnapshot = await this.db
        .collection('matches')
        .where('season', '==', season)
        .where('gameweek', '==', currentGameweek)
        .get();

      if (matchesSnapshot.empty) {
        console.log(`[INFO] No matches found for Gameweek ${currentGameweek}`);
        return {
          success: true,
          checked: 0,
          completed: 0,
          skipped: 0,
          errors: 0,
          synced: syncResult.synced
        };
      }

      let completedCount = 0;
      let skippedCount = 0;
      let errorCount = 0;

      // Process matches in batches
      const batchSize = 50;
      const matches = [];
      matchesSnapshot.forEach(doc => {
        matches.push({ id: doc.id, ...doc.data() });
      });

      console.log(`[INFO] Processing ${matches.length} matches for Gameweek ${currentGameweek}...`);

      for (let i = 0; i < matches.length; i += batchSize) {
        const batch = matches.slice(i, i + batchSize);

        const batchPromises = batch.map(async (match) => {
          try {
            // Check if match kickoff has passed (with 2 hour buffer for match completion)
            const kickoffDate = match.kickoff?.toDate ? match.kickoff.toDate() : new Date(match.kickoff);

            if (!kickoffDate || isNaN(kickoffDate.getTime())) {
              console.log(`[WARNING] Invalid kickoff date for match ${match.matchId || match.id}`);
              return;
            }

            // Check if match is already completed
            const isAlreadyCompleted = match.status === 'FT' || match.status === 'AET' || match.status === 'PEN';

            // Match is finished if kickoff was more than 2 hours ago
            // Only checking current gameweek (past gameweeks already finalized)
            if (kickoffDate <= completionThreshold) {
              if (isAlreadyCompleted) {
                // Match is already FT - skip it since we only check current gameweek
                // Player stats should already be populated from when it first completed
                console.log(`[SKIP] Match ${match.matchId || match.id} (GW${match.gameweek || '?'}) already FT - skipping`);

                skippedCount++; // Count as skipped for statistics (already completed)
              } else {
                // Match is not yet completed, complete it now
                // Generate random match results
                const results = this.generateRandomMatchResults();

                // Determine actual result (HOME, DRAW, AWAY)
                let actualResult = 'DRAW';
                if (results.homeScore > results.awayScore) {
                  actualResult = 'HOME';
                } else if (results.awayScore > results.homeScore) {
                  actualResult = 'AWAY';
                }

                // Update match to FT status with results
                await this.db.collection('matches').doc(match.id).update({
                  status: 'FT',
                  homeScore: results.homeScore,
                  awayScore: results.awayScore,
                  actualResult: actualResult,
                  completedAt: admin.firestore.FieldValue.serverTimestamp(),
                  updatedAt: admin.firestore.FieldValue.serverTimestamp(),
                  autoCompleted: true // Flag to indicate this was auto-completed
                });

                console.log(`[COMPLETED] Match ${match.matchId || match.id} (GW${match.gameweek || '?'}): ${results.homeScore}-${results.awayScore} (${actualResult})`);
                completedCount++;

                // After completing match, populate player stats for this gameweek
                try {
                  if (match.gameweek) {
                    const WeeklyPointsService = require('./WeeklyPointsService');
                    const weeklyPointsService = new WeeklyPointsService();
                    console.log(`[POPULATE] Populating player stats for newly completed Gameweek ${match.gameweek}`);
                    await weeklyPointsService.populatePlayerMatchStatsForGameweek(match.gameweek, season);
                  }
                } catch (populateError) {
                  console.error(`[ERROR] Error populating player stats for match ${match.matchId || match.id}:`, populateError.message);
                  // Continue - don't fail the entire process
                }
              }
            } else {
              // Match hasn't finished yet
              skippedCount++;
            }
          } catch (error) {
            console.error(`[ERROR] Error completing match ${match.matchId || match.id}:`, error.message);
            errorCount++;
            // Continue processing other matches
          }
        });

        await Promise.allSettled(batchPromises);
        console.log(`[PROGRESS] Processed batch ${Math.floor(i / batchSize) + 1}/${Math.ceil(matches.length / batchSize)}`);
      }

      console.log(`[SUCCESS] Fixture completion check completed: ${completedCount} completed, ${skippedCount} skipped, ${errorCount} errors`);

      return {
        success: true,
        checked: matches.length,
        completed: completedCount,
        skipped: skippedCount,
        errors: errorCount,
        synced: syncResult.synced,
        season
      };
    } catch (error) {
      console.error(`[ERROR] Error checking and completing finished fixtures:`, error);
      // Continue execution even on error
      return {
        success: false,
        error: error.message,
        checked: 0,
        completed: 0,
        skipped: 0,
        errors: 0,
        synced: 0
      };
    }
  }

  /**
   * Generate random match results
   * Creates realistic scorelines
   * @returns {Object} Match results with homeScore and awayScore
   */
  generateRandomMatchResults() {
    // Most common scorelines in football (weighted probabilities)
    const commonScores = [
      { home: 1, away: 0, weight: 15 }, // 1-0
      { home: 2, away: 1, weight: 12 }, // 2-1
      { home: 1, away: 1, weight: 12 }, // 1-1 (draw)
      { home: 2, away: 0, weight: 10 }, // 2-0
      { home: 0, away: 1, weight: 10 }, // 0-1
      { home: 1, away: 2, weight: 8 },  // 1-2
      { home: 0, away: 0, weight: 8 },  // 0-0 (draw)
      { home: 2, away: 2, weight: 6 },  // 2-2 (draw)
      { home: 3, away: 1, weight: 5 },  // 3-1
      { home: 1, away: 3, weight: 4 },  // 1-3
      { home: 3, away: 0, weight: 3 },  // 3-0
      { home: 0, away: 2, weight: 3 },  // 0-2
      { home: 3, away: 2, weight: 2 },  // 3-2
      { home: 2, away: 3, weight: 2 },  // 2-3
      { home: 4, away: 0, weight: 1 },  // 4-0
      { home: 0, away: 3, weight: 1 },  // 0-3
      { home: 4, away: 1, weight: 1 },  // 4-1
      { home: 1, away: 4, weight: 1 }   // 1-4
    ];

    // Create weighted array
    const weightedScores = [];
    commonScores.forEach(score => {
      for (let i = 0; i < score.weight; i++) {
        weightedScores.push({ home: score.home, away: score.away });
      }
    });

    // Pick random score from weighted array
    const randomIndex = Math.floor(Math.random() * weightedScores.length);
    const selectedScore = weightedScores[randomIndex];

    return {
      homeScore: selectedScore.home,
      awayScore: selectedScore.away
    };
  }

  /**
   * Complete fixtures for a specific gameweek
   * @param {number} gameweek - Gameweek number
   * @param {string} season - Season identifier
   * @returns {Promise<Object>} Completion result
   */
  async completeGameweekFixtures(gameweek, season = '2025/26') {
    try {
      console.log(`[FIXTURE_COMPLETION] Completing fixtures for Gameweek ${gameweek}...`);

      // Get all matches for this gameweek
      const matchesSnapshot = await this.db
        .collection('matches')
        .where('gameweek', '==', gameweek)
        .where('season', '==', season)
        .get();

      if (matchesSnapshot.empty) {
        console.log(`[INFO] No matches found for Gameweek ${gameweek}`);
        return {
          success: true,
          gameweek,
          completed: 0,
          skipped: 0,
          errors: 0
        };
      }

      let completedCount = 0;
      let skippedCount = 0;
      let errorCount = 0;

      const now = new Date();
      const completionThreshold = new Date(now.getTime() - this.matchDuration);

      for (const doc of matchesSnapshot.docs) {
        try {
          const match = doc.data();

          // Skip if already completed
          if (match.status === 'FT' || match.status === 'AET' || match.status === 'PEN') {
            skippedCount++;
            continue;
          }

          // Check if match should be completed
          const kickoffDate = match.kickoff?.toDate ? match.kickoff.toDate() : new Date(match.kickoff);

          if (!kickoffDate || isNaN(kickoffDate.getTime())) {
            console.log(`[WARNING] Invalid kickoff date for match ${match.matchId || doc.id}`);
            continue;
          }

          // Complete match if kickoff has passed
          if (kickoffDate <= completionThreshold) {
            const results = this.generateRandomMatchResults();
            let actualResult = 'DRAW';
            if (results.homeScore > results.awayScore) {
              actualResult = 'HOME';
            } else if (results.awayScore > results.homeScore) {
              actualResult = 'AWAY';
            }

            await doc.ref.update({
              status: 'FT',
              homeScore: results.homeScore,
              awayScore: results.awayScore,
              actualResult: actualResult,
              completedAt: admin.firestore.FieldValue.serverTimestamp(),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
              autoCompleted: true
            });

            console.log(`[COMPLETED] Match ${match.matchId || doc.id}: ${results.homeScore}-${results.awayScore} (${actualResult})`);
            completedCount++;
          } else {
            skippedCount++;
          }
        } catch (error) {
          console.error(`[ERROR] Error completing match ${doc.id}:`, error);
          errorCount++;
        }
      }

      console.log(`[SUCCESS] Completed fixtures for Gameweek ${gameweek}: ${completedCount} completed, ${skippedCount} skipped, ${errorCount} errors`);

      return {
        success: true,
        gameweek,
        completed: completedCount,
        skipped: skippedCount,
        errors: errorCount
      };
    } catch (error) {
      console.error(`[ERROR] Error completing gameweek fixtures:`, error);
      return {
        success: false,
        error: error.message,
        gameweek,
        completed: 0,
        skipped: 0,
        errors: 0
      };
    }
  }
}

module.exports = FixtureCompletionService;

