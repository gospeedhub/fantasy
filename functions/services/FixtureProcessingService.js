const UnifiedDataService = require("./UnifiedDataService");
const MockDataService = require("./MockDataService");

class FixtureProcessingService {
  constructor() {
    this.unifiedDataService = new UnifiedDataService();
    this.mockDataService = new MockDataService();
  }

  // Process fixtures with team details and prediction status
  async getProcessedFixtures(filters = {}) {
    try {
      console.log("[FIXTURE] Processing fixtures with team details...");

      // Fetch global prediction settings from Firestore
      const admin = require("firebase-admin");
      const db = admin.firestore();
      const settingsDoc = await db.collection("systemConfig").doc("predictions").get();
      const settings = settingsDoc.exists ? settingsDoc.data() : { status: "scheduled" };

      const fixtures = await this.unifiedDataService.getFixtures();
      const teams = await this.unifiedDataService.getTeams();

      const processedFixtures = fixtures.map((fixture) => {
          const homeTeam = teams.find((t) => t.id === fixture.homeTeamId);
          const awayTeam = teams.find((t) => t.id === fixture.awayTeamId);

          // Use stadium information from fixture data (from updated fixtures.json)
          const venue = fixture.stadium ? fixture.stadium.name : "TBD";

          // Calculate canPredict using both time-based logic and admin overrides
          let canPredict = this.canMakePrediction(fixture);
          
          // Apply admin overrides
          if (settings.status === "forced_closed") {
            canPredict = false;
          } else if (fixture.predictionEnabled === false) {
            canPredict = false;
          }

          return {
            ...fixture,
            homeTeam: homeTeam || null,
            awayTeam: awayTeam || null,
            status: this.getFixtureStatus(fixture),
            canPredict: canPredict,
            lockTime: this.getLockTime(fixture.kickoff),
            matchId: `match_${fixture.id}`,
            homeTeamName: homeTeam?.name || "Unknown Team",
            awayTeamName: awayTeam?.name || "Unknown Team",
            venue: venue,
            predictionEnabled: fixture.predictionEnabled !== false,
            isHidden: fixture.isHidden === true,
          };
        });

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
    const now = new Date();
    const kickoff = new Date(fixture.kickoff);

    if (now < kickoff) return "upcoming";
    if (now >= kickoff && now <= new Date(kickoff.getTime() + (2 * 60 * 60 * 1000))) {
      return "live"; // 2 hours window for live status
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
      console.log("[FIXTURE] Getting live match updates...");

      const fixtures = await this.getProcessedFixtures();
      const liveFixtures = fixtures.filter((f) => f.status === "live");

      // Add sample live matches for testing if no real live matches
      let liveMatches = liveFixtures.map((fixture) => ({
        fixtureId: fixture.id,
        matchId: fixture.matchId,
        homeTeam: fixture.homeTeam,
        awayTeam: fixture.awayTeam,
        homeTeamName: fixture.homeTeamName,
        awayTeamName: fixture.awayTeamName,
        status: "live",
        kickoff: fixture.kickoff,
        week: fixture.week,
        homeScore: Math.floor(Math.random() * 3), // Random score 0-2
        awayScore: Math.floor(Math.random() * 3), // Random score 0-2
        lastUpdated: new Date().toISOString(),
      }));

      // If no live matches, add some sample live matches for testing
      if (liveMatches.length === 0) {
        console.log("[FIXTURE] No live matches found, adding sample live matches for testing...");

        const teams = await this.mockDataService.getTeams();
        const sampleTeams = teams.slice(0, 4); // Get first 4 teams for sample matches

        liveMatches = [
          {
            fixtureId: "sample_1",
            matchId: "match_sample_1",
            homeTeam: sampleTeams[0],
            awayTeam: sampleTeams[1],
            homeTeamName: sampleTeams[0]?.name || "Arsenal",
            awayTeamName: sampleTeams[1]?.name || "Chelsea",
            status: "live",
            kickoff: new Date(Date.now() - 30 * 60 * 1000).toISOString(), // Started 30 minutes ago
            week: 1,
            homeScore: 1,
            awayScore: 0,
            lastUpdated: new Date().toISOString(),
          },
          {
            fixtureId: "sample_2",
            matchId: "match_sample_2",
            homeTeam: sampleTeams[2],
            awayTeam: sampleTeams[3],
            homeTeamName: sampleTeams[2]?.name || "Manchester United",
            awayTeamName: sampleTeams[3]?.name || "Liverpool",
            status: "live",
            kickoff: new Date(Date.now() - 45 * 60 * 1000).toISOString(), // Started 45 minutes ago
            week: 1,
            homeScore: 2,
            awayScore: 1,
            lastUpdated: new Date().toISOString(),
          },
        ];
      }

      console.log(`[SUCCESS] Retrieved ${liveMatches.length} live matches`);
      return liveMatches;
    } catch (error) {
      console.error("[ERROR] Error getting live match updates:", error);
      throw error;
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

      // 2. Filter to matches within 24 hours if requested (for predictions screen)
      if (filterWithin24Hours) {
        console.log(`[FIXTURE] Filtering ${filteredFixtures.length} fixtures to those within 24 hours...`);
        filteredFixtures = filteredFixtures.filter((fixture) => {
          const kickoff = new Date(fixture.kickoff);
          const timeUntilKickoff = kickoff.getTime() - now.getTime();
          const hoursUntilKickoff = timeUntilKickoff / (1000 * 60 * 60);

          // Match must be in the future (>= 0) and within 24 hours (<= 24)
          // Using >= 0 to include matches that are starting now or very soon
          // Using <= 24 to include matches up to exactly 24 hours away
          const isWithinWindow = hoursUntilKickoff >= 0 && hoursUntilKickoff <= 24;

          if (isWithinWindow) {
            console.log(`[FIXTURE] Match ${fixture.homeTeamName} vs ${fixture.awayTeamName} is within 24 hours (${hoursUntilKickoff.toFixed(2)}h until kickoff)`);
          }

          return isWithinWindow;
        });
        console.log(`[FIXTURE] After filtering: ${filteredFixtures.length} matches within 24 hours`);
      }

      // Sort by kickoff time (earliest first) BEFORE applying limit
      filteredFixtures.sort((a, b) => new Date(a.kickoff) - new Date(b.kickoff));

      // Apply limit after sorting
      const limitedFixtures = filteredFixtures.slice(0, limit);

      const upcomingMatches = limitedFixtures.map((fixture) => ({
        matchId: fixture.matchId,
        fixtureId: fixture.id.toString(),
        homeTeamId: fixture.homeTeamId.toString(),
        homeTeamName: fixture.homeTeamName,
        awayTeamId: fixture.awayTeamId.toString(),
        awayTeamName: fixture.awayTeamName,
        kickoff: fixture.kickoff,
        week: fixture.week,
        status: "scheduled",
        canPredict: fixture.canPredict,
        lockTime: fixture.lockTime,
        homeTeam: fixture.homeTeam,
        awayTeam: fixture.awayTeam,
        isHidden: fixture.isHidden === true,
      }));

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
}

module.exports = FixtureProcessingService;
