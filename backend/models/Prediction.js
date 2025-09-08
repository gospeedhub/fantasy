const admin = require('firebase-admin');

class SeasonWinnerPrediction {
  constructor(data = {}) {
    this.id = data.id || '';
    this.userId = data.userId || '';
    this.predictedTeamId = data.predictedTeamId || '';
    this.predictedTeamName = data.predictedTeamName || '';
    this.reason = data.reason || '';
    this.predictedGoals = data.predictedGoals || null;
    this.topScorer = data.topScorer || null;
    this.actualGoals = data.actualGoals || null;
    this.actualTopScorer = data.actualTopScorer || null;
    this.createdAt = data.createdAt || admin.firestore.FieldValue.serverTimestamp();
    this.updatedAt = data.updatedAt || admin.firestore.FieldValue.serverTimestamp();
    this.isCorrect = data.isCorrect || false;
    this.pointsAwarded = data.pointsAwarded || 0;
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      userId: this.userId,
      predictedTeamId: this.predictedTeamId,
      predictedTeamName: this.predictedTeamName,
      reason: this.reason,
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
      reason: data.reason,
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
    if (!this.reason || this.reason.trim().length === 0) errors.push('Reason is required');
    if (this.reason && this.reason.length > 500) errors.push('Reason must be 500 characters or less');
    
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
    this.matchId = data.matchId || '';
    this.homeTeamId = data.homeTeamId || '';
    this.homeTeamName = data.homeTeamName || '';
    this.awayTeamId = data.awayTeamId || '';
    this.awayTeamName = data.awayTeamName || '';
    this.predictedResult = data.predictedResult || ''; // 'HOME_WIN', 'AWAY_WIN', 'DRAW'
    this.predictedHomeScore = data.predictedHomeScore || null;
    this.predictedAwayScore = data.predictedAwayScore || null;
    this.reason = data.reason || '';
    this.matchKickoff = data.matchKickoff || null;
    this.createdAt = data.createdAt || admin.firestore.FieldValue.serverTimestamp();
    this.updatedAt = data.updatedAt || admin.firestore.FieldValue.serverTimestamp();
    this.isCorrect = data.isCorrect || false;
    this.pointsAwarded = data.pointsAwarded || 0;
    this.actualResult = data.actualResult || null;
    this.actualHomeScore = data.actualHomeScore || null;
    this.actualAwayScore = data.actualAwayScore || null;
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      userId: this.userId,
      matchId: this.matchId,
      homeTeamId: this.homeTeamId,
      homeTeamName: this.homeTeamName,
      awayTeamId: this.awayTeamId,
      awayTeamName: this.awayTeamName,
      predictedResult: this.predictedResult,
      predictedHomeScore: this.predictedHomeScore,
      predictedAwayScore: this.predictedAwayScore,
      reason: this.reason,
      matchKickoff: this.matchKickoff,
      createdAt: this.createdAt,
      updatedAt: this.updatedAt,
      isCorrect: this.isCorrect,
      pointsAwarded: this.pointsAwarded,
      actualResult: this.actualResult,
      actualHomeScore: this.actualHomeScore,
      actualAwayScore: this.actualAwayScore
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    return new WeeklyMatchPrediction({
      id: doc.id,
      userId: data.userId,
      matchId: data.matchId,
      homeTeamId: data.homeTeamId,
      homeTeamName: data.homeTeamName,
      awayTeamId: data.awayTeamId,
      awayTeamName: data.awayTeamName,
      predictedResult: data.predictedResult,
      predictedHomeScore: data.predictedHomeScore,
      predictedAwayScore: data.predictedAwayScore,
      reason: data.reason,
      matchKickoff: data.matchKickoff,
      createdAt: data.createdAt,
      updatedAt: data.updatedAt,
      isCorrect: data.isCorrect,
      pointsAwarded: data.pointsAwarded,
      actualResult: data.actualResult,
      actualHomeScore: data.actualHomeScore,
      actualAwayScore: data.actualAwayScore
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
    if (!this.reason || this.reason.trim().length === 0) errors.push('Reason is required');
    if (this.reason && this.reason.length > 500) errors.push('Reason must be 500 characters or less');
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
}

class PredictionStats {
  constructor(data = {}) {
    this.userId = data.userId || '';
    this.leagueId = data.leagueId || '';
    this.totalSeasonPredictions = data.totalSeasonPredictions || 0;
    this.correctSeasonPredictions = data.correctSeasonPredictions || 0;
    this.totalWeeklyPredictions = data.totalWeeklyPredictions || 0;
    this.correctWeeklyPredictions = data.correctWeeklyPredictions || 0;
    this.totalPointsEarned = data.totalPointsEarned || 0;
    this.accuracyPercentage = data.accuracyPercentage || 0.0;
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
  updateWithPrediction(isCorrect, pointsEarned, isSeasonPrediction = false) {
    if (isSeasonPrediction) {
      this.totalSeasonPredictions++;
      if (isCorrect) this.correctSeasonPredictions++;
    } else {
      this.totalWeeklyPredictions++;
      if (isCorrect) this.correctWeeklyPredictions++;
    }
    
    this.totalPointsEarned += pointsEarned;
    this.accuracyPercentage = this.calculateAccuracyPercentage();
    this.updatedAt = admin.firestore.FieldValue.serverTimestamp();
  }
}

module.exports = {
  SeasonWinnerPrediction,
  WeeklyMatchPrediction,
  PredictionStats
};
