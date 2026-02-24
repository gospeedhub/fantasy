const admin = require('firebase-admin');
const appConfig = require('../config/app_config');

/**
 * WinnerSelectionService
 *
 * Reads ALREADY-CALCULATED rankings and prediction data from Firestore.
 * Does NOT recalculate points — that is handled by the scoring pipeline.
 */
class WinnerSelectionService {
    constructor() {
        this.db = admin.firestore();
    }

    /**
     * Private shuffle utility (Fisher-Yates)
     */
    _shuffle(array) {
        for (let i = array.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            [array[i], array[j]] = [array[j], array[i]];
        }
        return array;
    }

    /**
     * Select top N winners from standings, shuffling ties.
     */
    _selectTopWinners(standings, count = 3, pointKey = 'totalPoints') {
        if (!standings || standings.length === 0) return [];

        // Sort standings by points descending first
        const sortedStandings = [...standings].sort((a, b) => (b[pointKey] || 0) - (a[pointKey] || 0));

        // Group by points
        const groups = [];
        let currentGroup = [];
        let currentPoints = -1;

        for (const entry of sortedStandings) {
            const pts = entry[pointKey] ?? 0;
            if (pts !== currentPoints) {
                if (currentGroup.length > 0) groups.push(currentGroup);
                currentGroup = [entry];
                currentPoints = pts;
            } else {
                currentGroup.push(entry);
            }
        }
        if (currentGroup.length > 0) groups.push(currentGroup);

        const winners = [];
        for (const group of groups) {
            if (winners.length >= count) break;

            const remainingNeeded = count - winners.length;
            this._shuffle(group);

            const toAdd = group.slice(0, remainingNeeded);
            for (let i = 0; i < toAdd.length; i++) {
                winners.push({
                    ...toAdd[i],
                    rank: winners.length + 1
                });
            }
        }
        return winners;
    }

    /**
     * Enriches winner objects with live data from 'users' and 'userTeams' collections.
     * Ensures displayName and teamName are accurate and up-to-date.
     */
    async _enrichWinners(winners) {
        for (const winner of winners) {
            try {
                // 1. Fetch live Display Name from 'users' collection
                const userDoc = await this.db.collection('users').doc(winner.userId).get();
                if (userDoc.exists) {
                    const userData = userDoc.data();
                    winner.displayName = userData.displayName || userData.name || winner.displayName || 'Unknown Player';
                }

                // 2. Fetch live Team Name from 'userTeams' collection
                const teamSnap = await this.db.collection('userTeams').where('userId', '==', winner.userId).limit(1).get();
                if (!teamSnap.empty) {
                    winner.teamName = teamSnap.docs[0].data().teamName || 'No Team';
                } else {
                    winner.teamName = 'No Team';
                }
            } catch (e) {
                console.error(`[WINNER ENRICHMENT] Error for user ${winner.userId}:`, e.message);
            }
        }
        return winners;
    }

    /**
     * Finalize weekly winners by reading the pre-computed gameweekRankings doc.
     */
    async processWeeklyWinner(gameweek, season = '2025/26') {
        try {
            console.log(`[WINNER SELECTION] Processing weekly winners — GW${gameweek} (${season})`);

            const safeSeason = season.replace(/\//g, '-');
            const rankingsDocId = `${gameweek}_${safeSeason}`;

            const rankingsDoc = await this.db
                .collection('gameweekRankings')
                .doc(rankingsDocId)
                .get();

            if (!rankingsDoc.exists) {
                throw new Error(
                    `No rankings found for GW${gameweek} (${season}). ` +
                    `Run the weekly points calculation first (gameweekRankings/${rankingsDocId}).`
                );
            }

            const data = rankingsDoc.data();
            const standings = data.standings || data.rankings || [];

            if (standings.length === 0) {
                throw new Error(`gameweekRankings/${rankingsDocId} exists but has no entries.`);
            }

            // Select top 3, shuffling ties
            const topWinners = this._selectTopWinners(standings, 3, 'totalPoints');

            // Enrich winner data with live profile info
            await this._enrichWinners(topWinners);

            console.log(`[WINNER SELECTION] GW${gameweek} winners selected: ${topWinners.length} users`);

            const docId = `gw_${gameweek}_${safeSeason}`;
            const winnerData = {
                gameweek,
                season: safeSeason,
                originalSeason: season,
                winners: topWinners.map(w => ({
                    userId: w.userId,
                    displayName: w.displayName,
                    teamName: w.teamName,
                    totalPoints: w.totalPoints || 0,
                    rank: w.rank,
                    tieBreakerUsed: 'random_shuffle'
                })),
                processedAt: admin.firestore.FieldValue.serverTimestamp(),
            };

            await this.db.collection('weekly_winners').doc(docId).set(winnerData);

            console.log(`[WINNER SELECTION: SUCCESS] Weekly winners GW${gameweek} saved.`);
            return { success: true, data: winnerData };

        } catch (error) {
            console.error(`[WINNER SELECTION: ERROR] Weekly winners (GW${gameweek}):`, error.message);
            return { success: false, error: error.message };
        }
    }

    /**
     * Finalize season winners by reading the pre-computed seasonalRankings doc.
     */
    async processSeasonWinner(season = '2025/26') {
        try {
            console.log(`[WINNER SELECTION] Processing season winners — ${season}`);

            const safeSeason = season.replace(/\//g, '-');

            const rankingsDoc = await this.db
                .collection('seasonalRankings')
                .doc(safeSeason)
                .get();

            if (!rankingsDoc.exists) {
                throw new Error(
                    `No seasonal rankings found for ${season}. ` +
                    `Run the seasonal rankings calculation first (seasonalRankings/${safeSeason}).`
                );
            }

            const data = rankingsDoc.data();
            const rankings = data.rankings || data.standings || [];

            if (rankings.length === 0) {
                throw new Error(`seasonalRankings/${safeSeason} exists but has no entries.`);
            }

            // Select top 3, shuffling ties
            const topWinners = this._selectTopWinners(rankings, 3, 'totalSeasonPoints');

            // Enrich winner data with live profile info
            await this._enrichWinners(topWinners);

            console.log(`[WINNER SELECTION] Season winners selected: ${topWinners.length} users`);

            const docId = `season_${safeSeason}`;
            const winnerData = {
                season: safeSeason,
                originalSeason: season,
                winners: topWinners.map(w => ({
                    userId: w.userId,
                    displayName: w.displayName,
                    teamName: w.teamName,
                    totalPoints: w.totalSeasonPoints || w.totalPoints || 0,
                    rank: w.rank,
                    tieBreakerUsed: 'random_shuffle'
                })),
                processedAt: admin.firestore.FieldValue.serverTimestamp(),
            };

            await this.db.collection('season_winners').doc(docId).set(winnerData);

            console.log(`[WINNER SELECTION: SUCCESS] Season winners saved.`);
            return { success: true, data: winnerData };

        } catch (error) {
            console.error(`[WINNER SELECTION: ERROR] Season winners (${season}):`, error.message);
            return { success: false, error: error.message };
        }
    }

    /**
     * Finalize the Seasonal Prediction Winners.
     */
    async processPredictionWinner(season) {
        season = season || appConfig.getCurrentSeasonString();
        try {
            const safeSeason = season.replace(/\//g, '-');
            const standingsSeason = season.replace(/\//g, '_');

            console.log(`[PREDICTION WINNER] Reading PL standings to find champion (${season})…`);

            const standingsSnap = await this.db
                .collection('standings')
                .doc(standingsSeason)
                .collection('teams')
                .orderBy('position', 'asc')
                .limit(1)
                .get();

            if (standingsSnap.empty) {
                throw new Error(`No standings found for ${season}. Sync standings first.`);
            }

            const championDoc = standingsSnap.docs[0];
            const championData = championDoc.data();
            const actualWinnerTeamId = (championData.teamId || championDoc.id).toString();
            const actualWinnerTeamName = championData.name || championData.teamName || 'Unknown Team';

            console.log(`[PREDICTION WINNER] Champion: ${actualWinnerTeamName}`);

            const snapshot = await this.db
                .collection('seasonWinnerPredictions')
                .where('predictedTeamId', '==', actualWinnerTeamId)
                .get();

            if (snapshot.empty) {
                throw new Error(`No users predicted ${actualWinnerTeamName}.`);
            }

            let correctPredictors = snapshot.docs.map(doc => ({
                userId: doc.data().userId || '',
                displayName: doc.data().displayName || doc.data().userDisplayName || 'Unknown User',
                teamName: doc.data().teamName || 'Unknown Team'
            }));

            // Shuffle all correct predictors (giving everyone equal chance, no "predicted earlier" metric)
            this._shuffle(correctPredictors);
            const selectedWinners = correctPredictors.slice(0, 3);

            // Enrich winner data with live profile info
            await this._enrichWinners(selectedWinners);

            const docId = `pred_${safeSeason}`;
            const winnerData = {
                season: safeSeason,
                originalSeason: season,
                actualWinnerTeamId,
                actualWinnerTeamName,
                winners: selectedWinners.map((w, idx) => ({
                    ...w,
                    rank: idx + 1
                })),
                totalCorrectPredictors: correctPredictors.length,
                tieBreakerUsed: 'random_shuffle',
                processedAt: admin.firestore.FieldValue.serverTimestamp(),
            };

            await this.db.collection('season_prediction_winners').doc(docId).set(winnerData);

            console.log(`[PREDICTION WINNER: SUCCESS] Saved ${selectedWinners.length} prediction winners.`);
            return { success: true, data: winnerData };

        } catch (error) {
            console.error(`[PREDICTION WINNER: ERROR]:`, error.message);
            return { success: false, error: error.message };
        }
    }
}

module.exports = WinnerSelectionService;
