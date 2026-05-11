const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

/**
 * BracketSelectionService
 * Logic for calculating FIFA Bracket accuracy and selecting winners.
 */
class BracketSelectionService {
  constructor() {
    this.db = admin.firestore();
  }

  /**
   * Main execution logic
   * @param {Object} options - { season: '2026', dryRun: true/false }
   */
  async runSelection(options = {}) {
    const { season = '2026', dryRun = true } = options;
    logger.info(`[BRACKET] Starting selection for ${season} (Dry Run: ${dryRun})`);

    try {
      // 1. Fetch Official Results
      const results = await this._getOfficialResults(season);
      if (!results.final_m1 || !results.final_m1.winnerId) {
        throw new Error("Final match result not yet updated in system.");
      }

      // 2. Fetch All Finalized User Predictions
      const usersSnap = await this.db.collection("user_bracket_predictions")
        .where("isFinalized", "==", true)
        .get();

      if (usersSnap.empty) {
        return { success: false, message: "No finalized predictions found." };
      }

      const candidates = [];
      const allParticipants = [];
      const finalWinnerId = results.final_m1.winnerId;

      // 3. Process each user
      usersSnap.forEach(doc => {
        const data = doc.data();
        const predictions = data.predictions || {};
        const stats = this._calculateUserStats(predictions, results);
        
        const participant = {
          userId: doc.id,
          displayName: data.displayName || "Unknown",
          teamName: data.teamName || "No Team",
          ...stats
        };

        allParticipants.push(participant);

        // Gatekeeper for Winners: Must have predicted the correct Final Winner
        if (predictions.final_m1 === finalWinnerId) {
          candidates.push(participant);
        }
      });

      // 4. Rank candidates and participants
      const rankFn = (a, b) => {
        if (b.accuracyScore !== a.accuracyScore) {
          return b.accuracyScore - a.accuracyScore;
        }
        return b.participationCount - a.participationCount;
      };

      candidates.sort(rankFn);
      allParticipants.sort(rankFn);

      // 5. Determine Selection Pool (from winners)
      let selectionPool = [];
      let topScore = 0;
      let topParticipation = 0;

      if (candidates.length > 0) {
        topScore = candidates[0].accuracyScore;
        topParticipation = candidates[0].participationCount;
        selectionPool = candidates.filter(c => 
          c.accuracyScore === topScore && c.participationCount === topParticipation
        );
      }

      // 6. Select Final Winner(s)
      let finalWinner = null;
      if (selectionPool.length > 0) {
        const randomIndex = Math.floor(Math.random() * selectionPool.length);
        finalWinner = selectionPool[randomIndex];
      }

      if (!dryRun && finalWinner) {
        await this._saveWinner(season, finalWinner, topScore);
      }

      return {
        success: true,
        summary: {
          totalParticipants: allParticipants.length,
          correctWinnerCount: candidates.length,
          topOverallScore: allParticipants.length > 0 ? allParticipants[0].accuracyScore : 0,
          selectionPoolSize: selectionPool.length,
        },
        message: candidates.length === 0 
          ? "No users predicted the correct final winner. Showing top participants by accuracy." 
          : `Found ${candidates.length} eligible candidates.`,
        winner: finalWinner,
        candidates: candidates.slice(0, 10),
        topParticipants: allParticipants.slice(0, 10) // "Best Losers" or Top overall
      };

    } catch (error) {
      logger.error(`[BRACKET] Selection failed: ${error.message}`);
      return { success: false, error: error.message };
    }
  }

  /**
   * Fetches official knockout results from Firestore
   */
  async _getOfficialResults(season) {
    const snap = await this.db
      .collection("knockout_stages")
      .doc(`fifa_${season}`)
      .collection("matches")
      .get();
    const results = {};
    snap.forEach(doc => {
      results[doc.id] = doc.data();
    });
    return results;
  }

  /**
   * Calculates weighted accuracy and participation for a user
   */
  _calculateUserStats(userPredictions, officialResults) {
    let accuracyScore = 0;
    let participationCount = 0;

    // Weighting Config
    const weights = {
      r32: 1,
      r16: 2,
      qf: 3,
      sf: 4,
      finalMatch: 5
    };

    for (const matchId in officialResults) {
      const official = officialResults[matchId];
      const userPred = userPredictions[matchId];

      if (userPred) {
        participationCount++;
        if (userPred === official.winnerId) {
          const roundWeight = weights[official.round] || 1;
          accuracyScore += roundWeight;
        }
      }
    }

    return { accuracyScore, participationCount };
  }

  /**
   * Saves the finalized winner to Firestore
   */
  async _saveWinner(season, winner, score) {
    const userDoc = await this.db.collection("users").doc(winner.userId).get();
    const userData = userDoc.data() || {};

    const winnerData = {
      winners: [{
        userId: winner.userId,
        displayName: userData.displayName || winner.displayName,
        teamName: userData.teamName || winner.teamName,
        accuracyScore: score,
        participationCount: winner.participationCount,
        selectedAt: admin.firestore.FieldValue.serverTimestamp()
      }],
      season: season,
      awardedAt: admin.firestore.FieldValue.serverTimestamp(),
      type: "tournament"
    };

    await this.db.collection("bracket_winners").doc(`bracket_${season}`).set(winnerData);
  }
}

module.exports = BracketSelectionService;
