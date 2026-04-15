const UnifiedDataService = require("./UnifiedDataService");
const MockDataService = require("./MockDataService");

class FixtureProcessingService {
  constructor() {
    this.unifiedDataService = new UnifiedDataService();
    this.mockDataService = new MockDataService();
    // In-memory debounce for extreme concurrency
    if (!global._liveSyncInProgress) {
      global._liveSyncInProgress = false;
    }
  }

  // Process fixtures with team details and prediction status
  async getProcessedFixtures(filters = {}) {
    try {
      console.log("[FIXTURE] Processing fixtures with team details...");

      const PredictionService = require("./PredictionService");
      const predictionService = new PredictionService();

      const fixtures = await this.unifiedDataService.getFixtures();
      const teams = await this.unifiedDataService.getTeams();

      const processedFixtures = await Promise.all(fixtures.map(async (fixture) => {
        const homeTeam = teams.find((t) => t.id.toString() === (fixture.homeTeamId || "").toString());
        const awayTeam = teams.find((t) => t.id.toString() === (fixture.awayTeamId || "").toString());

        // Use venue information from database (synced from API-Football)
        const venue = fixture.venue || (fixture.stadium ? fixture.stadium.name : "TBD");

        // Evaluate prediction status per match using the new strict logic
        const predictionStatusEval = await predictionService.evaluatePredictionStatus(fixture);
        let canPredict = predictionStatusEval.isOpen;

        // Apply additional safety checks (like kickoff time)
        if (canPredict && !this.canMakePrediction(fixture)) {
          canPredict = false;
        }

        // Apply hide override
        if (fixture.predictionEnabled === false) {
          canPredict = false;
        }

        return {
          ...fixture,
          homeTeam: homeTeam || null,
          awayTeam: awayTeam || null,
          status: this.getFixtureStatus(fixture),
          dbStatus: fixture.status, // Preserve DB status for transformation
          rawStatus: fixture.rawStatus || null,
          minute: fixture.elapsed || null, // Map elapsed to minute
          canPredict: canPredict,
          predictionStatus: predictionStatusEval.status,
          predictionMessage: predictionStatusEval.message,
          predictionSettings: {
            status: fixture.predictionStatus || "auto_24h",
            openingTime: fixture.predictionOpeningTime,
            closingTime: fixture.predictionClosingTime,
          },
          lockTime: this.getLockTime(fixture.kickoff),
          matchId: `match_${fixture.id}`,
          homeTeamName: homeTeam?.name || fixture.homeTeamName || "Unknown Team",
          awayTeamName: awayTeam?.name || fixture.awayTeamName || "Unknown Team",
          venue: venue,
          predictionEnabled: fixture.predictionEnabled !== false,
          isHidden: fixture.isHidden === true,
        };
      }));

      // Apply filters
      let filteredFixtures = processedFixtures;

      if (filters.gameweek !== undefined && filters.gameweek !== null) {
        filteredFixtures = filteredFixtures.filter((f) => f.week === parseInt(filters.gameweek));
      }

      if (filters.status) {
        filteredFixtures = filteredFixtures.filter((f) => f.status === filters.status);
      }

      if (filters.upcoming) {
        const now = new Date();
        filteredFixtures = filteredFixtures.filter((f) => new Date(f.kickoff) > now);
      }

      // Sort by kickoff time (earliest first) if upcoming filter is applied
      if (filters.upcoming) {
        filteredFixtures.sort((a, b) => new Date(a.kickoff) - new Date(b.kickoff));
      }

      if (filters.limit) {
        filteredFixtures = filteredFixtures.slice(0, parseInt(filters.limit));
      }

      console.log(`[SUCCESS] Processed ${filteredFixtures.length} fixtures${filters.upcoming ? " (sorted by kickoff time)" : ""}`);
      return filteredFixtures;
    } catch (error) {
      console.error("[ERROR] Error processing fixtures:", error);
      throw error;
    }
  }

  // Determine if prediction can be made (5 minutes before kickoff)
  canMakePrediction(fixture) {
    const kickoff = new Date(fixture.kickoff);
    const lockTime = new Date(kickoff.getTime() - (5 * 60 * 1000)); // 5 minutes before
    return new Date() < lockTime;
  }

  // Get lock time for prediction
  getLockTime(kickoff) {
    const kickoffDate = new Date(kickoff);
    return new Date(kickoffDate.getTime() - (5 * 60 * 1000));
  }

  // Get fixture status (upcoming, live, completed)
  getFixtureStatus(fixture) {
    // 1. Prioritize real-time status from database if available (normalization ensures consistency)
    const dbStatus = fixture.status?.toUpperCase();
    if (["LIVE", "HALFTIME"].includes(dbStatus)) return "live";
    if (["FT", "COMPLETED", "FINISHED"].includes(dbStatus)) return "completed";

    // 2. Fallback to time-based estimation for upcoming or recently started matches without live data
    const now = new Date();
    const kickoff = new Date(fixture.kickoff);

    if (now < kickoff) return "upcoming";
    if (now >= kickoff && now <= new Date(kickoff.getTime() + (3 * 60 * 60 * 1000))) {
      return "live"; // 3 hours window fallback
    }
    return "completed";
  }

  // Get fixtures with prediction status for a user
  async getFixturesWithPredictionStatus(userId, leagueId, gameweek = null) {
    try {
      console.log("[FIXTURE] Getting fixtures with prediction status...", { userId, leagueId, gameweek });

      const PredictionService = require("./PredictionService");
      const predictionService = new PredictionService();

      const fixtures = await this.getProcessedFixtures({ gameweek });

      // Filter out hidden matches for the user's prediction screen
      const visibleFixtures = fixtures.filter(f => f.isHidden !== true);

      // Get user's predictions for these fixtures
      const userPredictions = await Promise.all(
        visibleFixtures.map(async (fixture) => {
          const prediction = await predictionService.getWeeklyMatchPredictionByUser(userId, fixture.matchId);
          return {
            fixtureId: fixture.id,
            matchId: fixture.matchId,
            prediction: prediction,
          };
        }),
      );

      const fixturesWithPredictions = visibleFixtures.map((fixture) => {
        const userPrediction = userPredictions.find((p) => p.fixtureId === fixture.id);

        return {
          ...fixture,
          userPrediction: userPrediction?.prediction || null,
          predictionLocked: !fixture.canPredict,
          hasUserPrediction: !!userPrediction?.prediction,
        };
      });

      console.log(`[SUCCESS] Retrieved ${fixturesWithPredictions.length} fixtures with prediction status`);
      return fixturesWithPredictions;
    } catch (error) {
      console.error("[ERROR] Error getting fixtures with prediction status:", error);
      throw error;
    }
  }

  // Get live match updates
  async getLiveMatchUpdates() {
    try {
      // Trigger background sync if data is stale (non-blocking)
      this._triggerBackgroundSyncIfStale();

      console.log("[FIXTURE] Getting live match updates...");

      const fixtures = await this.getProcessedFixtures();

      const now = new Date();
      const fiveMinsFromNow = new Date(now.getTime() + 5 * 60 * 1000);

      const liveFixtures = fixtures.filter((f) => {
        // Officially live matches
        if (f.status === "live") return true;

        // Matches starting within 5 minutes
        if (f.status === "upcoming") {
          const kickoff = new Date(f.kickoff);
          return kickoff <= fiveMinsFromNow;
        }
        return false;
      });

      // Use real scores from fixture data
      const liveMatches = liveFixtures.map((fixture) => {
        // Transform database status and fields to match Flutter frontend expectations
        // Use the preserved dbStatus/rawStatus for high-precision UI indicators
        let frontendStatus = "live";
        if (fixture.dbStatus === "HALFTIME" || fixture.rawStatus === "HT") {
          frontendStatus = "halftime";
        }

        return {
          fixtureId: fixture.id,
          matchId: fixture.matchId,
          homeTeam: fixture.homeTeam,
          awayTeam: fixture.awayTeam,
          homeTeamName: fixture.homeTeamName,
          awayTeamName: fixture.awayTeamName,
          status: frontendStatus,
          minute: fixture.minute, // Use the preserved minute (mapped from elapsed)
          kickoff: fixture.kickoff,
          week: fixture.week,
          homeScore: fixture.homeTeamScore ?? 0,
          awayScore: fixture.awayTeamScore ?? 0,
          venue: fixture.venue || "TBD",
          lastUpdated: fixture.updatedAt || new Date().toISOString(),
          leagueId: fixture.leagueId,
          leagueLogo: fixture.leagueLogoUrl || (fixture.leagueId === 39 || !fixture.leagueId ? "https://media.api-sports.io/football/leagues/39.png" : null),
        };
      });

      console.log(`[SUCCESS] Retrieved ${liveMatches.length} live matches`);
      return liveMatches;
    } catch (error) {
      console.error("[ERROR] Error getting live match updates:", error);
      throw error;
    }
  }


  /**
   * Internal mechanism to ensure data freshness for live updates
   * If last update was > 60s ago, trigger background sync
   * Uses Atomic Locking (Transaction) to prevent thundering herd at 1M scale
   * @private
   */
  async _triggerBackgroundSyncIfStale() {
    // Layer 1: In-memory debounce (Fastest)
    if (global._liveSyncInProgress) return;

    const admin = require("firebase-admin");
    const { FieldValue } = require("firebase-admin/firestore");
    const db = admin.firestore();
    const lockRef = db.collection("systemConfig").doc("livePulse");

    try {
      // 1. Generate a unique token for this specific request
      const syncToken = Math.random().toString(36).substring(2, 15);
      let isWinner = false;

      await db.runTransaction(async (transaction) => {
        const configDoc = await transaction.get(lockRef);
        const now = new Date();
        let isStale = true;
        let isLocked = false;

        if (configDoc.exists) {
          const data = configDoc.data();
          isLocked = data.isSyncLocked === true;

          const lockedAt = data.syncLockedAt?.toDate();
          if (isLocked && lockedAt && (now.getTime() - lockedAt.getTime() > 300000)) {
            isLocked = false;
          }

          const fixturesUpdateRaw = data.lastLiveAt;
          if (fixturesUpdateRaw) {
            const fixturesUpdatedAt = fixturesUpdateRaw.toDate ?
              fixturesUpdateRaw.toDate() :
              new Date(fixturesUpdateRaw);
            if ((now.getTime() - fixturesUpdatedAt.getTime()) / 1000 < 60) {
              isStale = false;
            }
          }
        }

        // Only proceed if stale AND not already being synced
        if (isStale && !isLocked) {
          isWinner = true;
          transaction.set(lockRef, {
            isSyncLocked: true,
            syncLockedAt: FieldValue.serverTimestamp(),
            lastTriggeredBy: "on_demand_user",
            syncToken: syncToken // Set our unique token
          }, { merge: true });
        }
      });

      // 2. Final Verification: Check if we are actually the winner
      if (isWinner) {
        // We re-check to ensure no race condition occurred between transaction batches
        const finalDoc = await lockRef.get();
        if (finalDoc.data()?.syncToken !== syncToken) {
          console.log("[HEARTBEAT] Lock challenge lost (another request won). Skipping sync.");
          return;
        }

        console.log("[HEARTBEAT] Atomic Lock WON. Triggering background sync...");
        global._liveSyncInProgress = true;

        setImmediate(() => {
          const AutomationService = require("./AutomationService");
          const automation = new AutomationService();
          automation.runLiveFixtureSync().finally(async () => {
            global._liveSyncInProgress = false;
            // Always release the Firestore lock in the finally block
            await lockRef.set({ isSyncLocked: false }, { merge: true });
            console.log("[HEARTBEAT] Atomic Lock Released.");
          }).catch((err) => {
            console.error("[ERROR] On-demand sync failed:", err.message);
          });
        });
      }
    } catch (error) {
      console.warn("[WARNING] Atomic lock contention or check failed:", error.message);
    }
  }

  // Get upcoming matches for prediction
  // filterWithin24Hours: if true, only returns matches within 24 hours (for making predictions)
  //                      if false, returns all upcoming matches (for banner countdown)
  async getUpcomingMatchesForPrediction(limit = 10, filterWithin24Hours = true, isAdmin = false) {
    try {
      const logMessage = filterWithin24Hours ?
        "Getting upcoming matches for prediction (within 24 hours)..." :
        "Getting all upcoming matches for banner...";
      console.log("[FIXTURE]", logMessage, { limit, filterWithin24Hours, isAdmin });

      const fixtures = await this.getProcessedFixtures({
        upcoming: true,
        isAdmin: isAdmin,
      });

      const now = new Date();
      // 1. Filter out hidden matches UNLESS an admin is viewing them (for management)
      let filteredFixtures = isAdmin ? fixtures : fixtures.filter(f => f.isHidden !== true);

      // 2. Filter logic:
      // - If filterWithin24Hours is true, only return matches that are currently OPEN for prediction
      // - If filterWithin24Hours is false, return all matches (e.g. for the home screen banner)
      if (filterWithin24Hours) {
        console.log(`[FIXTURE] Filtering ${filteredFixtures.length} fixtures to those currently open for prediction...`);
        filteredFixtures = filteredFixtures.filter((fixture) => fixture.canPredict === true);
        console.log(`[FIXTURE] After filtering: ${filteredFixtures.length} matches open`);
      }

      // Sort by kickoff time (earliest first) BEFORE applying limit
      filteredFixtures.sort((a, b) => new Date(a.kickoff) - new Date(b.kickoff));

      // Apply limit after sorting
      const limitedFixtures = filteredFixtures.slice(0, limit);

      const statusMap = {
        "auto": "auto_24h",
        "auto_24h": "auto_24h",
        "open": "forced_open",
        "closed": "forced_closed",
        "scheduled": "scheduled",
        "forced_open": "forced_open",
        "forced_closed": "forced_closed"
      };

      const upcomingMatches = limitedFixtures.map((fixture) => {
        // Ensure times are ISO strings for the frontend pickers/parsers
        const formatTime = (time) => {
          if (!time) return null;
          if (typeof time === "string") return time;
          if (time.toDate) return time.toDate().toISOString();
          if (time instanceof Date) return time.toISOString();
          return time; // Fallback
        };

        return {
          matchId: fixture.matchId,
          fixtureId: fixture.id.toString(),
          homeTeamId: fixture.homeTeamId.toString(),
          homeTeamName: fixture.homeTeamName,
          awayTeamId: fixture.awayTeamId.toString(),
          awayTeamName: fixture.awayTeamName,
          kickoff: fixture.kickoff,
          week: fixture.week,
          status: fixture.status,
          canPredict: fixture.canPredict,
          predictionStatus: statusMap[fixture.predictionStatus] || "auto_24h",
          predictionOpeningTime: formatTime(fixture.predictionOpeningTime),
          predictionClosingTime: formatTime(fixture.predictionClosingTime),
          lockTime: fixture.lockTime,
          homeTeam: fixture.homeTeam,
          awayTeam: fixture.awayTeam,
          isHidden: fixture.isHidden === true,
        };
      });

      const successMessage = filterWithin24Hours ?
        `Retrieved ${upcomingMatches.length} upcoming matches within 24 hours (sorted by kickoff time)` :
        `Retrieved ${upcomingMatches.length} upcoming matches (sorted by kickoff time)`;
      console.log(`[SUCCESS] ${successMessage}`);
      return upcomingMatches;
    } catch (error) {
      console.error("[ERROR] Error getting upcoming matches:", error);
      throw error;
    }
  }

  // Get fixtures by gameweek
  async getFixturesByGameweek(gameweek) {
    try {
      const fixtures = await this.getProcessedFixtures({ gameweek });
      return fixtures;
    } catch (error) {
      console.error("[ERROR] Error getting fixtures by gameweek:", error);
      throw error;
    }
  }

  // Get current gameweek from Firestore (updated daily by cron job)
  async getCurrentGameweek() {
    try {
      const GameweekFirestoreService = require("./GameweekFirestoreService");
      const gameweekFirestoreService = new GameweekFirestoreService();

      const gameweek = await gameweekFirestoreService.getCurrentGameweek();
      console.log(`[SUCCESS] FixtureProcessingService: Current gameweek from Firestore: ${gameweek}`);
      return gameweek;
    } catch (error) {
      console.log("[WARNING] FixtureProcessingService: Firestore failed, using fallback calculation:", error.message);

      // Fallback to safe default
      console.log("[INFO] FixtureProcessingService: Using safe fallback gameweek: 1");
      return 1; // Safe fallback for current season
    }
  }

  // Get next gameweek
  async getNextGameweek() {
    const current = await this.getCurrentGameweek();
    return Math.min(38, current + 1);
  }

  // Format kickoff time for display
  formatKickoffTime(kickoffString) {
    try {
      const kickoff = new Date(kickoffString);
      return {
        date: kickoff.toLocaleDateString(),
        time: kickoff.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }),
        full: kickoff.toLocaleString(),
        iso: kickoff.toISOString(),
      };
    } catch (error) {
      console.error("[ERROR] Error formatting kickoff time:", error);
      return {
        date: "Unknown",
        time: "Unknown",
        full: kickoffString,
        iso: kickoffString,
      };
    }
  }

  // Get time until kickoff
  getTimeUntilKickoff(kickoffString) {
    try {
      const kickoff = new Date(kickoffString);
      const now = new Date();
      const diff = kickoff.getTime() - now.getTime();

      if (diff <= 0) {
        return {
          expired: true,
          days: 0,
          hours: 0,
          minutes: 0,
          totalMinutes: 0,
        };
      }

      const days = Math.floor(diff / (24 * 60 * 60 * 1000));
      const hours = Math.floor((diff % (24 * 60 * 60 * 1000)) / (60 * 60 * 1000));
      const minutes = Math.floor((diff % (60 * 60 * 1000)) / (60 * 1000));

      return {
        expired: false,
        days,
        hours,
        minutes,
        totalMinutes: Math.floor(diff / (60 * 1000)),
      };
    } catch (error) {
      console.error("[ERROR] Error calculating time until kickoff:", error);
      return {
        expired: true,
        days: 0,
        hours: 0,
        minutes: 0,
        totalMinutes: 0,
      };
    }
  }

  // Get time until prediction locks
  getTimeUntilLock(kickoffString) {
    try {
      const kickoff = new Date(kickoffString);
      const lockTime = new Date(kickoff.getTime() - (5 * 60 * 1000)); // 5 minutes before
      const now = new Date();
      const diff = lockTime.getTime() - now.getTime();

      if (diff <= 0) {
        return {
          locked: true,
          days: 0,
          hours: 0,
          minutes: 0,
          totalMinutes: 0,
        };
      }

      const days = Math.floor(diff / (24 * 60 * 60 * 1000));
      const hours = Math.floor((diff % (24 * 60 * 60 * 1000)) / (60 * 60 * 1000));
      const minutes = Math.floor((diff % (60 * 60 * 1000)) / (60 * 1000));

      return {
        locked: false,
        days,
        hours,
        minutes,
        totalMinutes: Math.floor(diff / (60 * 1000)),
      };
    } catch (error) {
      console.error("[ERROR] Error calculating time until lock:", error);
      return {
        locked: true,
        days: 0,
        hours: 0,
        minutes: 0,
        totalMinutes: 0,
      };
    }
  }

  // Get match results for a specific week
  async getMatchResults(week) {
    try {
      console.log(`[FIXTURE] Getting results for week ${week}...`);

      const filters = {};
      if (week) filters.gameweek = parseInt(week);

      const fixtures = await this.getProcessedFixtures(filters);

      // Filter for completed matches
      const completedFixtures = fixtures.filter((f) => f.status === "completed");

      // Transform to match frontend expectations
      return completedFixtures.map((fixture) => ({
        fixtureId: fixture.id,
        matchId: fixture.matchId,
        homeTeam: fixture.homeTeam,
        awayTeam: fixture.awayTeam,
        homeTeamName: fixture.homeTeamName,
        awayTeamName: fixture.awayTeamName,
        status: "completed",
        kickoff: fixture.kickoff,
        week: fixture.week,
        homeScore: fixture.homeTeamScore ?? 0,
        awayScore: fixture.awayTeamScore ?? 0,
        venue: fixture.venue || "TBD",
        leagueId: fixture.leagueId,
        leagueLogo: fixture.leagueLogoUrl || (fixture.leagueId === 39 || !fixture.leagueId ? "https://media.api-sports.io/football/leagues/39.png" : null),
        lastUpdated: fixture.updatedAt || new Date().toISOString(),
      }));
    } catch (error) {
      console.error("[ERROR] Error getting match results:", error);
      throw error;
    }
  }
}

module.exports = FixtureProcessingService;
