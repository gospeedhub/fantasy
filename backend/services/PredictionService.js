const admin = require('firebase-admin');
const { SeasonWinnerPrediction, WeeklyMatchPrediction, PredictionStats } = require('../models/Prediction');
const FixtureProcessingService = require('./FixtureProcessingService');

class PredictionService {
  constructor() {
    this.db = admin.firestore();
    this.fixtureService = new FixtureProcessingService();
  }

  // Season Winner Prediction Methods
  async createSeasonWinnerPrediction(predictionData, userId) {
    try {
      console.log('[PREDICTION] Creating season winner prediction:', { predictionData, userId });
      
      const prediction = new SeasonWinnerPrediction({
        ...predictionData,
        userId,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Validate prediction
      const errors = prediction.validate();
      if (errors.length > 0) {
        throw new Error(`Validation failed: ${errors.join(', ')}`);
      }

      // Check if user already has a prediction for this league
      const existingPrediction = await this.getSeasonWinnerPredictionByUser(userId, predictionData.leagueId);
      if (existingPrediction) {
        throw new Error('User already has a season winner prediction for this league');
      }

      // Create the prediction document
      const docRef = await this.db.collection('seasonWinnerPredictions').add(prediction.toFirestore());
      
      // Get the created prediction
      const createdDoc = await docRef.get();
      const createdPrediction = SeasonWinnerPrediction.fromFirestore(createdDoc);
      
      console.log('[SUCCESS] Season winner prediction created successfully:', createdPrediction.id);
      return createdPrediction;
    } catch (error) {
      console.error('[ERROR] Error creating season winner prediction:', error);
      throw error;
    }
  }

  async getSeasonWinnerPredictionByUser(userId, leagueId) {
    try {
      const snapshot = await this.db
        .collection('seasonWinnerPredictions')
        .where('userId', '==', userId)
        .where('leagueId', '==', leagueId)
        .limit(1)
        .get();

      if (snapshot.empty) return null;

      const doc = snapshot.docs[0];
      return SeasonWinnerPrediction.fromFirestore(doc);
    } catch (error) {
      console.error('[ERROR] Error getting season winner prediction:', error);
      throw error;
    }
  }

  async getSeasonWinnerPredictionsByLeague(leagueId) {
    try {
      const snapshot = await this.db
        .collection('seasonWinnerPredictions')
        .where('leagueId', '==', leagueId)
        .orderBy('createdAt', 'desc')
        .get();

      return snapshot.docs.map(doc => SeasonWinnerPrediction.fromFirestore(doc));
    } catch (error) {
      console.error('[ERROR] Error getting season winner predictions by league:', error);
      throw error;
    }
  }

  async updateSeasonWinnerPrediction(predictionId, updates) {
    try {
      const updateData = {
        ...updates,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await this.db
        .collection('seasonWinnerPredictions')
        .doc(predictionId)
        .update(updateData);

      // Get updated prediction
      const doc = await this.db.collection('seasonWinnerPredictions').doc(predictionId).get();
      return SeasonWinnerPrediction.fromFirestore(doc);
    } catch (error) {
      console.error('[ERROR] Error updating season winner prediction:', error);
      throw error;
    }
  }

  // Weekly Match Prediction Methods
  async createWeeklyMatchPrediction(predictionData, userId) {
    try {
      console.log('[PREDICTION] Creating weekly match prediction:', { predictionData, userId });
      
      const prediction = new WeeklyMatchPrediction({
        ...predictionData,
        userId,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Validate prediction
      const errors = prediction.validate();
      if (errors.length > 0) {
        throw new Error(`Validation failed: ${errors.join(', ')}`);
      }

      // Check if prediction can still be made
      if (!prediction.canPredict()) {
        throw new Error('Cannot make prediction after match has started');
      }

      // Check if user already has a prediction for this match
      const existingPrediction = await this.getWeeklyMatchPredictionByUser(userId, predictionData.matchId);
      if (existingPrediction) {
        throw new Error('User already has a prediction for this match');
      }

      // Create the prediction document
      const docRef = await this.db.collection('weeklyMatchPredictions').add(prediction.toFirestore());
      
      // Get the created prediction
      const createdDoc = await docRef.get();
      const createdPrediction = WeeklyMatchPrediction.fromFirestore(createdDoc);
      
      console.log('[SUCCESS] Weekly match prediction created successfully:', createdPrediction.id);
      return createdPrediction;
    } catch (error) {
      console.error('[ERROR] Error creating weekly match prediction:', error);
      throw error;
    }
  }

  async getWeeklyMatchPredictionByUser(userId, matchId) {
    try {
      const snapshot = await this.db
        .collection('weeklyMatchPredictions')
        .where('userId', '==', userId)
        .where('matchId', '==', matchId)
        .limit(1)
        .get();

      if (snapshot.empty) return null;

      const doc = snapshot.docs[0];
      return WeeklyMatchPrediction.fromFirestore(doc);
    } catch (error) {
      console.error('[ERROR] Error getting weekly match prediction:', error);
      throw error;
    }
  }

  async getWeeklyMatchPredictionsByLeague(leagueId, gameweek = null) {
    try {
      let query = this.db
        .collection('weeklyMatchPredictions')
        .where('leagueId', '==', leagueId);

      if (gameweek !== null) {
        // If gameweek is provided, we need to join with matches collection
        // This is a simplified version - in production you might want to denormalize gameweek
        query = query.orderBy('matchKickoff', 'desc');
      } else {
        query = query.orderBy('createdAt', 'desc');
      }

      const snapshot = await query.get();
      return snapshot.docs.map(doc => WeeklyMatchPrediction.fromFirestore(doc));
    } catch (error) {
      console.error('[ERROR] Error getting weekly match predictions by league:', error);
      throw error;
    }
  }

  async getUpcomingMatchesForPrediction(limit = 10) {
    try {
      return await this.fixtureService.getUpcomingMatchesForPrediction(limit);
    } catch (error) {
      console.error('[ERROR] Error getting upcoming matches:', error);
      throw error;
    }
  }

  // Get user's season winner prediction
  async getSeasonWinnerPredictionByUser(userId) {
    try {
      const snapshot = await this.db
        .collection('seasonWinnerPredictions')
        .where('userId', '==', userId)
        .limit(1)
        .get();
      
      if (snapshot.empty) {
        return null;
      }
      
      const doc = snapshot.docs[0];
      return { id: doc.id, ...doc.data() };
    } catch (error) {
      console.error('[ERROR] Error getting season winner prediction:', error);
      throw error;
    }
  }

  // Get user's weekly match predictions
  async getWeeklyMatchPredictionsByUser(userId, gameweek = null) {
    try {
      let query = this.db
        .collection('weeklyMatchPredictions')
        .where('userId', '==', userId);

      if (gameweek !== null) {
        query = query.orderBy('matchKickoff', 'desc');
      } else {
        query = query.orderBy('createdAt', 'desc');
      }

      const snapshot = await query.get();
      return snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() }));
    } catch (error) {
      console.error('[ERROR] Error getting weekly match predictions:', error);
      throw error;
    }
  }

  // Get prediction stats for user
  async getPredictionStats(userId) {
    try {
      const [seasonPrediction, weeklyPredictions] = await Promise.all([
        this.getSeasonWinnerPredictionByUser(userId),
        this.getWeeklyMatchPredictionsByUser(userId)
      ]);
          
          return {
        seasonPrediction: seasonPrediction ? 1 : 0,
        weeklyPredictions: weeklyPredictions.length,
        totalPredictions: (seasonPrediction ? 1 : 0) + weeklyPredictions.length
      };
    } catch (error) {
      console.error('[ERROR] Error getting prediction stats:', error);
      throw error;
    }
  }

  // Get prediction leaderboard
  async getPredictionLeaderboard() {
    try {
      const snapshot = await this.db
        .collection('seasonWinnerPredictions')
        .get();
      
      return snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() }));
    } catch (error) {
      console.error('[ERROR] Error getting prediction leaderboard:', error);
      throw error;
    }
  }

  // Get fixtures with prediction status for a user
  async getFixturesWithPredictionStatus(userId, leagueId, gameweek = null) {
    try {
      console.log('🔮 Getting fixtures with prediction status...', { userId, leagueId, gameweek });
      
      const fixtures = await this.fixtureService.getFixturesWithPredictionStatus(userId, leagueId, gameweek);
      
      console.log(`[SUCCESS] Retrieved ${fixtures.length} fixtures with prediction status`);
      return fixtures;
    } catch (error) {
      console.error('[ERROR] Error getting fixtures with prediction status:', error);
      throw error;
    }
  }

  // Get live match updates
  async getLiveMatchUpdates() {
    try {
      console.log('🔮 Getting live match updates...');
      
      const liveMatches = await this.fixtureService.getLiveMatchUpdates();
      
      console.log(`[SUCCESS] Retrieved ${liveMatches.length} live matches`);
      return liveMatches;
    } catch (error) {
      console.error('[ERROR] Error getting live match updates:', error);
      throw error;
    }
  }

  // Get fixtures by gameweek
  async getFixturesByGameweek(gameweek) {
    try {
      return await this.fixtureService.getFixturesByGameweek(gameweek);
    } catch (error) {
      console.error('[ERROR] Error getting fixtures by gameweek:', error);
      throw error;
    }
  }

  // Get current gameweek
  getCurrentGameweek() {
    return this.fixtureService.getCurrentGameweek();
  }

  // Get next gameweek
  getNextGameweek() {
    return this.fixtureService.getNextGameweek();
  }

  async updateWeeklyMatchPrediction(predictionId, updates) {
    try {
      const updateData = {
        ...updates,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await this.db
        .collection('weeklyMatchPredictions')
        .doc(predictionId)
        .update(updateData);

      // Get updated prediction
      const doc = await this.db.collection('weeklyMatchPredictions').doc(predictionId).get();
      return WeeklyMatchPrediction.fromFirestore(doc);
    } catch (error) {
      console.error('[ERROR] Error updating weekly match prediction:', error);
      throw error;
    }
  }

  // Prediction Stats Methods
  async getPredictionStats(userId, leagueId) {
    try {
      const doc = await this.db
        .collection('predictionStats')
        .doc(`${userId}_${leagueId}`)
        .get();

      if (doc.exists) {
        return PredictionStats.fromFirestore(doc);
      }

      // Create default stats if none exist
      const defaultStats = new PredictionStats({
        userId,
        leagueId
      });

      await this.db
        .collection('predictionStats')
        .doc(`${userId}_${leagueId}`)
        .set(defaultStats.toFirestore());

      return defaultStats;
    } catch (error) {
      console.error('[ERROR] Error getting prediction stats:', error);
      throw error;
    }
  }

  async updatePredictionStats(userId, leagueId, isCorrect, pointsEarned, isSeasonPrediction = false) {
    try {
      const statsRef = this.db.collection('predictionStats').doc(`${userId}_${leagueId}`);
      
      await this.db.runTransaction(async (transaction) => {
        const statsDoc = await transaction.get(statsRef);
        
        let stats;
        if (statsDoc.exists) {
          stats = PredictionStats.fromFirestore(statsDoc);
        } else {
          stats = new PredictionStats({ userId, leagueId });
        }

        stats.updateWithPrediction(isCorrect, pointsEarned, isSeasonPrediction);
        transaction.set(statsRef, stats.toFirestore());
      });

      return await this.getPredictionStats(userId, leagueId);
    } catch (error) {
      console.error('[ERROR] Error updating prediction stats:', error);
      throw error;
    }
  }

  async getLeaguePredictionLeaderboard(leagueId) {
    try {
      const snapshot = await this.db
        .collection('predictionStats')
        .where('leagueId', '==', leagueId)
        .orderBy('totalPointsEarned', 'desc')
        .orderBy('accuracyPercentage', 'desc')
        .limit(50)
        .get();

      return snapshot.docs.map(doc => PredictionStats.fromFirestore(doc));
    } catch (error) {
      console.error('[ERROR] Error getting league prediction leaderboard:', error);
      throw error;
    }
  }

  // Process match results and update predictions
  async processMatchResult(matchId, actualResult, actualHomeScore, actualAwayScore) {
    try {
      console.log('🔮 Processing match result:', { matchId, actualResult, actualHomeScore, actualAwayScore });

      // Get all predictions for this match
      const snapshot = await this.db
        .collection('weeklyMatchPredictions')
        .where('matchId', '==', matchId)
        .get();

      const predictions = snapshot.docs.map(doc => WeeklyMatchPrediction.fromFirestore(doc));
      
      // Update each prediction
      const updatePromises = predictions.map(async (prediction) => {
        const isCorrect = prediction.calculateCorrectness();
        const pointsEarned = prediction.calculatePoints();

        // Update prediction
        await this.updateWeeklyMatchPrediction(prediction.id, {
          isCorrect,
          pointsAwarded: pointsEarned,
          actualResult,
          actualHomeScore,
          actualAwayScore
        });

        // Update user stats
        await this.updatePredictionStats(
          prediction.userId,
          prediction.leagueId,
          isCorrect,
          pointsEarned,
          false // isSeasonPrediction = false
        );
      });

      await Promise.all(updatePromises);
      console.log(`[SUCCESS] Processed ${predictions.length} predictions for match ${matchId}`);
    } catch (error) {
      console.error('[ERROR] Error processing match result:', error);
      throw error;
    }
  }

  // Process season end and update season winner predictions
  async processSeasonEnd(leagueId, actualWinnerTeamId) {
    try {
      console.log('🔮 Processing season end:', { leagueId, actualWinnerTeamId });

      // Get all season winner predictions for this league
      const predictions = await this.getSeasonWinnerPredictionsByLeague(leagueId);
      
      // Update each prediction
      const updatePromises = predictions.map(async (prediction) => {
        const isCorrect = prediction.predictedTeamId === actualWinnerTeamId;
        const pointsEarned = isCorrect ? 50 : 0; // 50 points for correct season winner prediction

        // Update prediction
        await this.updateSeasonWinnerPrediction(prediction.id, {
          isCorrect,
          pointsAwarded: pointsEarned
        });

        // Update user stats
        await this.updatePredictionStats(
          prediction.userId,
          prediction.leagueId,
          isCorrect,
          pointsEarned,
          true // isSeasonPrediction = true
        );
      });

      await Promise.all(updatePromises);
      console.log(`[SUCCESS] Processed ${predictions.length} season winner predictions for league ${leagueId}`);
    } catch (error) {
      console.error('[ERROR] Error processing season end:', error);
      throw error;
    }
  }
}

module.exports = PredictionService;
