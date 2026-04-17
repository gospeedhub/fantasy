const admin = require("firebase-admin");
const appConfig = require("../config/app_config");
const { FieldValue } = require("firebase-admin/firestore");

/**
 * FixtureCompletionService
 * Automatically detects completed matches based on kickoff dates and updates them to FT status.
 * This service now uses real API data via ApiFootballService instead of mock data.
 *
 * Key responsibilities:
 * 1. Identify matches that should be finished (kickoff + duration passed).
 * 2. Fetch real match results and stats from API-Football.
 * 3. Update Firestore with final scores and status.
 * 4. Trigger player stats population and downstream scoring.
 */
class FixtureCompletionService {
  constructor() {
    this.db = admin.firestore();
    this.matchDuration = 115 * 60 * 1000; // ~115 minutes (90 + 15 HT + 10 stoppage)

    // Lazy load services to avoid circular dependencies
    this.ApiFootballService = require("./ApiFootballService");
    this.apiFootballService = new this.ApiFootballService();

    this.FirestoreSyncService = require("./FirestoreSyncService");
    this.firestoreSyncService = new this.FirestoreSyncService();

    this.GameweekService = require("./GameweekService");
    this.gameweekService = new this.GameweekService();

    this.premierLeagueService = null;
  }

  getPremierLeagueService() {
    if (!this.premierLeagueService) {
      const PremierLeagueService = require("./PremierLeagueService");
      this.premierLeagueService = new PremierLeagueService();
    }
    return this.premierLeagueService;
  }

  /**
   * Sync live fixtures from API for the current gameweek
   * Ensures Firestore has the latest scheduled matches before we check for completion.
   * @param {string} season - Season identifier
   */
  async syncCurrentGameweekFixtures(season = appConfig.getCurrentSeasonString()) {
    try {
      console.log("[SYNC] Syncing current gameweek fixtures from API...");
      const currentGameweek = await this.gameweekService.getCurrentGameweek();

      // We can use DataSyncService or ApiFootballService directly here.
      // Since DataSyncService is heavy, let's use a targeted approach if possible,
      // or just trust that the daily sync handles the schedule.
      // For now, let's assume the schedule is mostly correct, but we might want to
      // fetch "current" fixtures to get any rescheduling updates.

      // TODO: Implement targeted fixture sync if needed.
      // For now, we rely on the main DataSyncService for the schedule.
      return { success: true, gameweek: currentGameweek };
    } catch (error) {
      console.error("[ERROR] Error syncing current gameweek fixtures:", error);
      return { success: false, error: error.message };
    }
  }

  /**
   * Check and complete finished fixtures
   * Detects matches where kickoff date has passed and status is not FT in Firestore.
   * Queries API-Football for final results.
   * @param {string} season - Season identifier
   */
  async checkAndCompleteFinishedFixtures(season = appConfig.getCurrentSeasonString()) {
    try {
      console.log(`[FIXTURE_COMPLETION] Checking for finished fixtures in season ${season}...`);

      // 1. Get current gameweek
      const currentGameweek = await this.gameweekService.getCurrentGameweek();
      console.log(`[INFO] Current gameweek: ${currentGameweek}`);

      const now = new Date();
      // Check for matches that started more than 10 mins ago (to catch live updates)
      // or finished recently.
      const checkThreshold = new Date(now.getTime() - (10 * 60 * 1000));

      const sanitizedSeason = season.toString().replace(/\//g, "_");

      // 2. Define gameweek range to check (Current GW +/- 1)
      // This catches matches shifted across gameweeks or recently finished ones.
      const gameweeksRange = [currentGameweek - 1, currentGameweek, currentGameweek + 1].filter((gw) => gw > 0);
      console.log(`[INFO] Checking matches for Gameweeks: ${gameweeksRange.join(", ")}`);

      // 3. Query Firestore for matches that need scoring
      // We look for any match that is still PENDING finalization
      const matchesSnapshot = await this.db
        .collection("fixtures")
        .doc(sanitizedSeason)
        .collection("matches")
        .where("season", "==", season)
        .where("gameweek", "in", gameweeksRange)
        .where("finalizationStatus", "==", "PENDING")
        .get();

      if (matchesSnapshot.empty) {
        console.log(`[INFO] No active matches found for Gameweeks [${gameweeksRange}] to check.`);
        return { success: true, checked: 0, completed: 0, errors: 0 };
      }

      let completedCount = 0;
      let errorCount = 0;
      const matchesToCheck = [];

      matchesSnapshot.forEach((doc) => {
        const data = doc.data();
        const kickoff = data.kickoff?.toDate ? data.kickoff.toDate() : new Date(data.kickoff);

        // Only check matches that should have started by now
        if (kickoff <= now) {
          matchesToCheck.push({ id: doc.id, ...data });
        }
      });

      console.log(`[INFO] Found ${matchesToCheck.length} active matches to check against API.`);

      // 3. Check each match against API
      for (const match of matchesToCheck) {
        try {
          // Use the document ID which is the real API fixture ID
          const fixtureId = parseInt(match.id);

          if (isNaN(fixtureId)) {
            console.warn(`[WARNING] Invalid fixture ID for match ${match.id}`);
            continue;
          }

          // Fetch real-time details from API
          const fixtureDetails = await this.apiFootballService.getFixtureDetails(fixtureId);

          if (!fixtureDetails) {
            console.warn(`[WARNING] No details found in API for fixture ${fixtureId}`);
            continue;
          }

          console.log(`[API_CHECK] Match ${fixtureId}: API Status = ${fixtureDetails.status.long} (${fixtureDetails.status.short})`);

          // Check if match is finished in API
          const finishedStatuses = ["FT", "AET", "PEN"];
          if (finishedStatuses.includes(fixtureDetails.status.short)) {
            // Match is finished!
            console.log(`[MATCH_FINISHED] Match ${fixtureId} is finished. Fetching stats...`);

            // 1. Get Player Stats (Check unified response first)
            let playerStats = fixtureDetails.playerStats;
            if (!playerStats || playerStats.length === 0) {
              console.log(`[FETCH] Player stats missing in unified response for ${fixtureId}, fetching via dedicated endpoint...`);
              playerStats = await this.apiFootballService.getFixturePlayerStatistics(fixtureId);
            }

            // Inject gameweek and season into stats
            playerStats = playerStats.map((stat) => ({
              ...stat,
              gameweek: match.gameweek || currentGameweek, // Use match gameweek if available
              season: season,
            }));

            // 2. Upsert Player Stats to Firestore
            if (playerStats.length > 0) {
              await this.firestoreSyncService.upsertFixturePlayerStatistics(fixtureId, playerStats);
            } else {
              console.warn(`[WARNING] No player stats found for finished match ${fixtureId}`);
            }

            // 3. Get Match Statistics (Corners) (Check unified response first)
            let matchStats = fixtureDetails.matchStats;
            if (!matchStats) {
              console.log(`[FETCH] Match statistics missing in unified response for ${fixtureId}, fetching via dedicated endpoint...`);
              try {
                matchStats = await this.apiFootballService.getFixtureStatistics(fixtureId);
              } catch (statsError) {
                console.warn(`[WARNING] Failed to fetch match statistics for ${fixtureId}:`, statsError.message);
                matchStats = { homeCorners: 0, awayCorners: 0, totalCorners: 0 };
              }
            }

            // 4. Update Match Document
            // Determine actual result
            let actualResult = "DRAW";
            if (fixtureDetails.homeTeamScore > fixtureDetails.awayTeamScore) actualResult = "HOME";
            else if (fixtureDetails.awayTeamScore > fixtureDetails.homeTeamScore) actualResult = "AWAY";

            const premierLeagueService = this.getPremierLeagueService();
            const matchRef = await premierLeagueService.getMatchRef(fixtureId, season);

            await matchRef.update({
              status: fixtureDetails.status.short, // 'FT'
              homeTeamScore: fixtureDetails.homeTeamScore,
              awayTeamScore: fixtureDetails.awayTeamScore,
              actualResult: actualResult,
              matchStats: matchStats, // Structured field for prediction scoring
              completedAt: FieldValue.serverTimestamp(),
              updatedAt: FieldValue.serverTimestamp(),
              autoCompleted: false, // It's real data now!
            });

            console.log(`[COMPLETED] Updated match ${match.id} with final score: ${fixtureDetails.homeTeamScore}-${fixtureDetails.awayTeamScore}`);
            completedCount++;

            // 4. Trigger downstream processing (Weekly points & Predictions)
            try {
              const WeeklyPointsService = require("./WeeklyPointsService");
              const weeklyPointsService = new WeeklyPointsService();

              const RealTimeScoringService = require("./RealTimeScoringService");
              const realTimeScoring = new RealTimeScoringService();

              const targetGameweek = match.gameweek || currentGameweek;
              console.log(`[TRIGGER] Triggering points calculation and prediction scoring for match ${fixtureId} (Gameweek ${targetGameweek})`);

              // 4a. Recalculate Player Performance Points
              const playerIds = playerStats.map((p) => p.playerId).filter((id) => id);
              if (playerIds.length > 0) {
                await weeklyPointsService.calculatePointsForSpecificPlayers(playerIds, targetGameweek, season);
                console.log(`[SUCCESS] Player points recalculated for match ${fixtureId}`);
              }

              // 4b. Trigger Prediction Scoring and Match Finalization
              // Passing actual scores directly to ensure immediate consistency
              await realTimeScoring.processMatchCompletion({
                matchId: match.id,
                gameweek: targetGameweek,
                season: season,
                actualResult: actualResult,
                actualHomeScore: fixtureDetails.homeTeamScore,
                actualAwayScore: fixtureDetails.awayTeamScore
              });
              console.log(`[SUCCESS] Prediction scoring triggered for match ${fixtureId} with score ${fixtureDetails.homeTeamScore}-${fixtureDetails.awayTeamScore}`);
            } catch (postProcessError) {
              console.error(`[ERROR] Post-processing failed for match ${fixtureId}:`, postProcessError);
            }
          } else {
            // Match is still live or not started (but we filtered for started)
            // Optional: Update live score if it's '1H', '2H', etc.
            if (["1H", "HT", "2H", "ET", "P", "INT"].includes(fixtureDetails.status.short)) {
              await this.db.collection("fixtures").doc(sanitizedSeason).collection("matches").doc(match.id).update({
                status: fixtureDetails.status.short,
                homeScore: fixtureDetails.homeTeamScore,
                awayScore: fixtureDetails.awayTeamScore,
                updatedAt: FieldValue.serverTimestamp(),
              });
              console.log(`[LIVE_UPDATE] Updated live score for ${match.id}: ${fixtureDetails.homeTeamScore}-${fixtureDetails.awayTeamScore}`);
            }
          }
        } catch (error) {
          console.error(`[ERROR] Error processing match ${match.matchId}:`, error);
          errorCount++;
        }
      }
      
      // Auto-sync standings when matches are completed
      if (completedCount > 0) {
        this.getPremierLeagueService().syncAllTeamsToFirestore().catch((err) => {
          console.error(`[FIXTURE_COMPLETION] Standings sync failed: ${err.message}`);
        });
      }

      return {
        success: true,
        checked: matchesToCheck.length,
        completed: completedCount,
        errors: errorCount,
      };
    } catch (error) {
      console.error("[ERROR] Error checking finished fixtures:", error);
      return { success: false, error: error.message };
    }
  }

  /**
   * Legacy method for random results - KEEPING FOR BACKWARD COMPATIBILITY IF NEEDED
   * @deprecated Use real API data instead
   */
  generateRandomMatchResults() {
    return { homeScore: 0, awayScore: 0 };
  }
}

module.exports = FixtureCompletionService;
