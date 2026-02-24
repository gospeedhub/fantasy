const admin = require('firebase-admin');

class SeasonWinnerPrediction {
  constructor(data = {}) {
    this.id = data.id || '';
    this.userId = data.userId || '';
    this.predictedTeamId = data.predictedTeamId || '';
    this.predictedTeamName = data.predictedTeamName || '';
    this.predictedGoals = data.predictedGoals || null;
    this.topScorer = data.topScorer || null;
    this.actualGoals = data.actualGoals || null;
    this.actualTopScorer = data.actualTopScorer || null;
    this.createdAt = data.createdAt || admin.firestore.FieldValue.serverTimestamp();
    this.updatedAt = data.updatedAt || admin.firestore.FieldValue.serverTimestamp();
    this.isCorrect = data.isCorrect !== undefined ? data.isCorrect : null;
    this.pointsAwarded = data.pointsAwarded || 0;
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      userId: this.userId,
      predictedTeamId: this.predictedTeamId,
      predictedTeamName: this.predictedTeamName,
      predictedGoals: this.predictedGoals,
      topScorer: this.topScorer,
      actualGoals: this.actualGoals,
      actualTopScorer: this.actualTopScorer,
      createdAt: this.createdAt,
      updatedAt: this.updatedAt,
      isCorrect: this.isCorrect,
      pointsAwarded: this.pointsAwarded
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    return new SeasonWinnerPrediction({
      id: doc.id,
      userId: data.userId,
      predictedTeamId: data.predictedTeamId,
      predictedTeamName: data.predictedTeamName,
      predictedGoals: data.predictedGoals,
      topScorer: data.topScorer,
      actualGoals: data.actualGoals,
      actualTopScorer: data.actualTopScorer,
      createdAt: data.createdAt,
      updatedAt: data.updatedAt,
      isCorrect: data.isCorrect,
      pointsAwarded: data.pointsAwarded
    });
  }

  // Validate prediction data
  validate() {
    const errors = [];

    if (!this.userId) errors.push('User ID is required');
    if (!this.predictedTeamId) errors.push('Predicted team ID is required');
    if (!this.predictedTeamName) errors.push('Predicted team name is required');

    // Validate goals prediction if provided
    if (this.predictedGoals !== null && this.predictedGoals !== undefined) {
      if (typeof this.predictedGoals !== 'number' || this.predictedGoals < 0) {
        errors.push('Predicted goals must be a non-negative number');
      }
    }

    // Validate top scorer if provided
    if (this.topScorer && this.topScorer.trim().length > 100) {
      errors.push('Top scorer name must be 100 characters or less');
    }

    return errors;
  }
}

class WeeklyMatchPrediction {
  constructor(data = {}) {
    this.id = data.id || '';
    this.userId = data.userId || '';
    this.leagueId = data.leagueId || '';
    this.matchId = data.matchId || '';
    this.homeTeamId = data.homeTeamId || '';
    this.homeTeamName = data.homeTeamName || '';
    this.awayTeamId = data.awayTeamId || '';
    this.awayTeamName = data.awayTeamName || '';
    this.predictedResult = data.predictedResult || ''; // 'HOME_WIN', 'AWAY_WIN', 'DRAW'
    this.predictedHomeScore = data.predictedHomeScore !== undefined && data.predictedHomeScore !== null ? Number(data.predictedHomeScore) : null;
    this.predictedAwayScore = data.predictedAwayScore !== undefined && data.predictedAwayScore !== null ? Number(data.predictedAwayScore) : null;

    // Enhanced prediction features
    this.predictionType = data.predictionType || 'MATCH_RESULT'; // 'MATCH_RESULT', 'PLAYER_PERFORMANCE', 'ADVANCED_PREDICTION'
    this.confidence = Number(data.confidence) || 5; // 1-10 confidence level
    this.playerId = data.playerId || null; // For player performance predictions
    this.playerPredictionType = data.playerPredictionType || null; // 'GOAL_SCORER', 'ASSIST_PROVIDER', 'CLEAN_SHEET', etc.

    // More options prediction fields
    this.moreOptions = data.moreOptions || {
      totalGoals: null,           // Over/Under 2.5, 3.5, etc.
      bothTeamsToScore: null,     // Yes/No
      corners: null,              // Over/Under 8.5, 10.5, etc.
    };
    this.predictionOdds = data.predictionOdds || {}; // Store odds for each prediction
    this.predictionConfidence = data.predictionConfidence || {}; // Confidence per prediction type

    // Scoring and results
    this.isCorrect = data.isCorrect !== undefined ? data.isCorrect : null;
    this.pointsAwarded = Number(data.pointsAwarded) || 0;
    this.scoringBreakdown = data.scoringBreakdown || {};
    this.calculationDetails = data.calculationDetails || {};

    // Actual results
    this.actualResult = data.actualResult || null;
    this.actualHomeScore = data.actualHomeScore !== undefined && data.actualHomeScore !== null ? Number(data.actualHomeScore) : null;
    this.actualAwayScore = data.actualAwayScore !== undefined && data.actualAwayScore !== null ? Number(data.actualAwayScore) : null;

    // Metadata
    this.matchKickoff = data.matchKickoff || null;
    this.createdAt = data.createdAt || admin.firestore.FieldValue.serverTimestamp();
    this.updatedAt = data.updatedAt || admin.firestore.FieldValue.serverTimestamp();
    this.processedAt = data.processedAt || null;
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      userId: this.userId,
      leagueId: this.leagueId,
      matchId: this.matchId,
      homeTeamId: this.homeTeamId,
      homeTeamName: this.homeTeamName,
      awayTeamId: this.awayTeamId,
      awayTeamName: this.awayTeamName,
      predictedResult: this.predictedResult,
      predictedHomeScore: this.predictedHomeScore,
      predictedAwayScore: this.predictedAwayScore,
      predictionType: this.predictionType,
      confidence: this.confidence,
      playerId: this.playerId,
      playerPredictionType: this.playerPredictionType,
      moreOptions: this.moreOptions,
      predictionOdds: this.predictionOdds,
      predictionConfidence: this.predictionConfidence,
      isCorrect: this.isCorrect,
      pointsAwarded: this.pointsAwarded,
      scoringBreakdown: this.scoringBreakdown,
      calculationDetails: this.calculationDetails,
      actualResult: this.actualResult,
      actualHomeScore: this.actualHomeScore,
      actualAwayScore: this.actualAwayScore,
      matchKickoff: this.matchKickoff,
      createdAt: this.createdAt,
      updatedAt: this.updatedAt,
      processedAt: this.processedAt
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    return new WeeklyMatchPrediction({
      id: doc.id,
      userId: data.userId,
      leagueId: data.leagueId,
      matchId: data.matchId,
      homeTeamId: data.homeTeamId,
      homeTeamName: data.homeTeamName,
      awayTeamId: data.awayTeamId,
      awayTeamName: data.awayTeamName,
      predictedResult: data.predictedResult,
      predictedHomeScore: data.predictedHomeScore,
      predictedAwayScore: data.predictedAwayScore,
      predictionType: data.predictionType,
      confidence: data.confidence,
      playerId: data.playerId,
      playerPredictionType: data.playerPredictionType,
      moreOptions: data.moreOptions,
      predictionOdds: data.predictionOdds,
      predictionConfidence: data.predictionConfidence,
      isCorrect: data.isCorrect,
      pointsAwarded: data.pointsAwarded,
      scoringBreakdown: data.scoringBreakdown,
      calculationDetails: data.calculationDetails,
      actualResult: data.actualResult,
      actualHomeScore: data.actualHomeScore,
      actualAwayScore: data.actualAwayScore,
      matchKickoff: data.matchKickoff,
      createdAt: data.createdAt,
      updatedAt: data.updatedAt,
      processedAt: data.processedAt
    });
  }

  // Validate prediction data
  validate() {
    const errors = [];

    if (!this.userId) errors.push('User ID is required');
    if (!this.matchId) errors.push('Match ID is required');
    if (!this.homeTeamId) errors.push('Home team ID is required');
    if (!this.homeTeamName) errors.push('Home team name is required');
    if (!this.awayTeamId) errors.push('Away team ID is required');
    if (!this.awayTeamName) errors.push('Away team name is required');
    if (!this.predictedResult) errors.push('Predicted result is required');
    if (!['HOME_WIN', 'AWAY_WIN', 'DRAW'].includes(this.predictedResult)) {
      errors.push('Predicted result must be HOME_WIN, AWAY_WIN, or DRAW');
    }
    if (!this.matchKickoff) errors.push('Match kickoff time is required');

    // Validate score predictions if provided
    if (this.predictedHomeScore !== null && this.predictedHomeScore < 0) {
      errors.push('Predicted home score cannot be negative');
    }
    if (this.predictedAwayScore !== null && this.predictedAwayScore < 0) {
      errors.push('Predicted away score cannot be negative');
    }

    return errors;
  }

  // Check if prediction can be made (before match starts)
  canPredict() {
    if (!this.matchKickoff) return false;

    // Handle both Firestore timestamp and regular Date objects
    const kickoffDate = this.matchKickoff.toDate ? this.matchKickoff.toDate() : new Date(this.matchKickoff);
    return new Date() < kickoffDate;
  }

  // Check if match is finished
  isMatchFinished() {
    return this.actualResult !== null;
  }

  // Calculate if prediction is correct
  calculateCorrectness() {
    if (!this.isMatchFinished()) return false;

    if (this.predictedResult === 'HOME_WIN' && this.actualResult === 'HOME_WIN') return true;
    if (this.predictedResult === 'AWAY_WIN' && this.actualResult === 'AWAY_WIN') return true;
    if (this.predictedResult === 'DRAW' && this.actualResult === 'DRAW') return true;

    return false;
  }

  // Calculate points based on prediction accuracy
  calculatePoints() {
    if (!this.isCorrect) return 0;

    // Base points for correct result
    let points = 3;

    // Bonus points for exact score prediction
    if (this.predictedHomeScore === this.actualHomeScore &&
      this.predictedAwayScore === this.actualAwayScore) {
      points += 2; // Bonus for exact score
    }

    return points;
  }

  // Get predicted score display
  getPredictedScoreDisplay() {
    if (this.predictedHomeScore !== null && this.predictedAwayScore !== null) {
      return `${this.predictedHomeScore} - ${this.predictedAwayScore}`;
    }
    return this.predictedResult.replace('_', ' ');
  }

  // Get actual score display
  getActualScoreDisplay() {
    if (this.actualHomeScore !== null && this.actualAwayScore !== null) {
      return `${this.actualHomeScore} - ${this.actualAwayScore}`;
    }
    return 'TBD';
  }

  // Get confidence level display
  getConfidenceDisplay() {
    if (this.confidence <= 3) return 'Low';
    if (this.confidence <= 6) return 'Medium';
    if (this.confidence <= 8) return 'High';
    return 'Very High';
  }

  // Get prediction type display
  getPredictionTypeDisplay() {
    switch (this.predictionType) {
      case 'MATCH_RESULT': return 'Match Result';
      case 'PLAYER_PERFORMANCE': return 'Player Performance';
      case 'ADVANCED_PREDICTION': return 'Advanced Prediction';
      default: return this.predictionType;
    }
  }

  // Get total potential points for this prediction
  getTotalPotentialPoints() {
    let totalPoints = 0;

    // Base match prediction points
    if (this.predictionType === 'MATCH_RESULT') {
      totalPoints += 5; // Maximum for exact score
    }

    // Player prediction points
    if (this.playerPredictionType) {
      switch (this.playerPredictionType) {
        case 'GOAL_SCORER':
          totalPoints += 6; // Maximum for GK/DEF goal
          break;
        case 'ASSIST_PROVIDER':
          totalPoints += 3;
          break;
        case 'CLEAN_SHEET':
          totalPoints += 4; // Maximum for GK/DEF
          break;
        case 'FIRST_GOAL_SCORER':
          totalPoints += 8;
          break;
      }
    }

    return totalPoints;
  }

  // Get prediction summary
  getPredictionSummary() {
    return {
      id: this.id,
      matchId: this.matchId,
      predictionType: this.predictionType,
      confidence: this.confidence,
      confidenceLevel: this.getConfidenceDisplay(),
      potentialPoints: this.getTotalPotentialPoints(),
      isCorrect: this.isCorrect,
      pointsAwarded: this.pointsAwarded,
      createdAt: this.createdAt
    };
  }

  // Advanced prediction scoring methods
  getTotalGoalsPoints(prediction) {
    const pointsMap = {
      'Over 1.5': 2,
      'Over 2.5': 3,
      'Over 3.5': 4,
      'Under 2.5': 3,
      'Under 3.5': 2,
    };
    return pointsMap[prediction] || 2;
  }

  getCornersPoints(prediction) {
    const pointsMap = {
      'Over 8.5': 2,
      'Over 10.5': 3,
      'Over 12.5': 4,
      'Under 8.5': 3,
      'Under 10.5': 2,
    };
    return pointsMap[prediction] || 2;
  }

  isTotalGoalsCorrect(prediction, actualGoals) {
    if (prediction.startsWith('Over')) {
      const threshold = parseFloat(prediction.split(' ')[1]);
      return actualGoals > threshold;
    } else if (prediction.startsWith('Under')) {
      const threshold = parseFloat(prediction.split(' ')[1]);
      return actualGoals < threshold;
    }
    return false;
  }

  isCornersCorrect(prediction, actualCorners) {
    if (prediction.startsWith('Over')) {
      const threshold = parseFloat(prediction.split(' ')[1]);
      return actualCorners > threshold;
    } else if (prediction.startsWith('Under')) {
      const threshold = parseFloat(prediction.split(' ')[1]);
      return actualCorners < threshold;
    }
    return false;
  }

  // Calculate advanced prediction points
  calculateAdvancedPoints(matchData) {
    const { actualHomeScore, actualAwayScore, matchStats = {} } = matchData;
    let totalPoints = 0;
    let breakdown = {};

    // Total Goals prediction scoring
    if (this.moreOptions.totalGoals) {
      const actualTotalGoals = actualHomeScore + actualAwayScore;
      const predictedTotalGoals = this.moreOptions.totalGoals;

      if (this.isTotalGoalsCorrect(predictedTotalGoals, actualTotalGoals)) {
        const points = this.getTotalGoalsPoints(predictedTotalGoals);
        totalPoints += points;
        breakdown.totalGoals = points;
      }
    }

    // Both Teams to Score prediction scoring
    if (this.moreOptions.bothTeamsToScore !== null && this.moreOptions.bothTeamsToScore !== undefined) {
      const actualBothTeamsScored = actualHomeScore > 0 && actualAwayScore > 0;

      // Convert string values to boolean for comparison
      let predictedBothTeamsScored;
      if (typeof this.moreOptions.bothTeamsToScore === 'string') {
        predictedBothTeamsScored = this.moreOptions.bothTeamsToScore.toLowerCase() === 'yes';
      } else {
        predictedBothTeamsScored = this.moreOptions.bothTeamsToScore;
      }

      if (predictedBothTeamsScored === actualBothTeamsScored) {
        const points = 4; // Base points for correct BTTS prediction
        totalPoints += points;
        breakdown.bothTeamsToScore = points;
      }
    }

    // Corners prediction scoring
    if (this.moreOptions.corners) {
      const actualCorners = matchStats.totalCorners || 0;
      const predictedCorners = this.moreOptions.corners;

      if (this.isCornersCorrect(predictedCorners, actualCorners)) {
        const points = this.getCornersPoints(predictedCorners);
        totalPoints += points;
        breakdown.corners = points;
      }
    }

    return { totalPoints, breakdown, isCorrect: totalPoints > 0 };
  }
}

class PredictionStats {
  constructor(data = {}) {
    this.userId = data.userId || '';
    this.leagueId = data.leagueId || '';
    this.totalSeasonPredictions = Number(data.totalSeasonPredictions) || 0;
    this.correctSeasonPredictions = Number(data.correctSeasonPredictions) || 0;
    this.totalWeeklyPredictions = Number(data.totalWeeklyPredictions) || 0;
    this.correctWeeklyPredictions = Number(data.correctWeeklyPredictions) || 0;
    this.totalPointsEarned = Number(data.totalPointsEarned) || 0;
    this.accuracyPercentage = Number(data.accuracyPercentage) || 0.0;

    // Enhanced streak tracking
    this.currentStreak = Number(data.currentStreak) || 0;
    this.bestStreak = Number(data.bestStreak) || 0;
    this.longestCorrectStreak = Number(data.longestCorrectStreak) || 0;
    this.longestIncorrectStreak = Number(data.longestIncorrectStreak) || 0;

    // Confidence statistics
    this.averageConfidence = Number(data.averageConfidence) || 0.0;
    this.highConfidencePredictions = Number(data.highConfidencePredictions) || 0;
    this.highConfidenceAccuracy = Number(data.highConfidenceAccuracy) || 0.0;

    // Ranking
    this.rank = data.rank || 0;

    this.updatedAt = data.updatedAt || admin.firestore.FieldValue.serverTimestamp();
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      userId: this.userId,
      leagueId: this.leagueId,
      totalSeasonPredictions: this.totalSeasonPredictions,
      correctSeasonPredictions: this.correctSeasonPredictions,
      totalWeeklyPredictions: this.totalWeeklyPredictions,
      correctWeeklyPredictions: this.correctWeeklyPredictions,
      totalPointsEarned: this.totalPointsEarned,
      accuracyPercentage: this.accuracyPercentage,
      currentStreak: this.currentStreak,
      bestStreak: this.bestStreak,
      longestCorrectStreak: this.longestCorrectStreak,
      longestIncorrectStreak: this.longestIncorrectStreak,
      averageConfidence: this.averageConfidence,
      highConfidencePredictions: this.highConfidencePredictions,
      highConfidenceAccuracy: this.highConfidenceAccuracy,
      rank: this.rank,
      updatedAt: this.updatedAt
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    return new PredictionStats({
      userId: data.userId,
      leagueId: data.leagueId,
      totalSeasonPredictions: data.totalSeasonPredictions,
      correctSeasonPredictions: data.correctSeasonPredictions,
      totalWeeklyPredictions: data.totalWeeklyPredictions,
      correctWeeklyPredictions: data.correctWeeklyPredictions,
      totalPointsEarned: data.totalPointsEarned,
      accuracyPercentage: data.accuracyPercentage,
      currentStreak: data.currentStreak,
      bestStreak: data.bestStreak,
      longestCorrectStreak: data.longestCorrectStreak,
      longestIncorrectStreak: data.longestIncorrectStreak,
      averageConfidence: data.averageConfidence,
      highConfidencePredictions: data.highConfidencePredictions,
      highConfidenceAccuracy: data.highConfidenceAccuracy,
      rank: data.rank,
      updatedAt: data.updatedAt
    });
  }

  // Calculate accuracy percentage
  calculateAccuracyPercentage() {
    const totalPredictions = this.totalSeasonPredictions + this.totalWeeklyPredictions;
    if (totalPredictions === 0) return 0.0;

    const correctPredictions = this.correctSeasonPredictions + this.correctWeeklyPredictions;
    return Math.round((correctPredictions / totalPredictions) * 100 * 100) / 100; // Round to 2 decimal places
  }

  // Update stats with new prediction result
  updateWithPrediction(isCorrect, pointsEarned, isSeasonPrediction = false, confidence = 5) {
    if (isSeasonPrediction) {
      this.totalSeasonPredictions++;
      if (isCorrect) this.correctSeasonPredictions++;
    } else {
      this.totalWeeklyPredictions++;
      if (isCorrect) this.correctWeeklyPredictions++;
    }

    this.totalPointsEarned += pointsEarned;
    this.accuracyPercentage = this.calculateAccuracyPercentage();

    // Update streak tracking
    if (isCorrect) {
      this.currentStreak++;
      this.bestStreak = Math.max(this.bestStreak, this.currentStreak);
      this.longestCorrectStreak = Math.max(this.longestCorrectStreak, this.currentStreak);
    } else {
      this.currentStreak = 0;
      this.longestIncorrectStreak = Math.max(this.longestIncorrectStreak, this.currentStreak);
    }

    // Update confidence statistics
    const totalPredictions = this.totalSeasonPredictions + this.totalWeeklyPredictions;
    this.averageConfidence = ((this.averageConfidence * (totalPredictions - 1)) + confidence) / totalPredictions;

    if (confidence >= 8) {
      this.highConfidencePredictions++;
      // Update high confidence accuracy
      const highConfidenceCorrect = this.correctSeasonPredictions + this.correctWeeklyPredictions;
      this.highConfidenceAccuracy = this.highConfidencePredictions > 0 ?
        (highConfidenceCorrect / this.highConfidencePredictions) * 100 : 0;
    }

    this.updatedAt = admin.firestore.FieldValue.serverTimestamp();
  }
}

module.exports = {
  SeasonWinnerPrediction,
  WeeklyMatchPrediction,
  PredictionStats
};
