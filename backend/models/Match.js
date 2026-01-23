const admin = require('firebase-admin');

class Match {
  constructor(data = {}) {
    this.matchId = data.matchId || '';
    this.homeTeamId = data.homeTeamId || '';
    this.awayTeamId = data.awayTeamId || '';
    this.kickoff = data.kickoff || null;
    this.status = data.status || 'SCHEDULED'; // SCHEDULED, LIVE, FT
    this.gameweek = data.gameweek || 0;
    this.season = data.season || '';
    this.homeScore = data.homeScore || 0;
    this.awayScore = data.awayScore || 0;
    this.createdAt = data.createdAt || admin.firestore.FieldValue.serverTimestamp();
    this.updatedAt = data.updatedAt || admin.firestore.FieldValue.serverTimestamp();
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      matchId: this.matchId,
      homeTeamId: this.homeTeamId,
      awayTeamId: this.awayTeamId,
      kickoff: this.kickoff,
      status: this.status,
      gameweek: this.gameweek,
      season: this.season,
      homeScore: this.homeScore,
      awayScore: this.awayScore,
      createdAt: this.createdAt,
      updatedAt: this.updatedAt
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    return new Match({
      matchId: doc.id,
      homeTeamId: data.homeTeamId,
      awayTeamId: data.awayTeamId,
      kickoff: data.kickoff,
      status: data.status,
      gameweek: data.gameweek,
      season: data.season,
      homeScore: data.homeScore,
      awayScore: data.awayScore,
      createdAt: data.createdAt,
      updatedAt: data.updatedAt
    });
  }

  // Check if match is finished
  isFinished() {
    return this.status === 'FT';
  }

  // Check if match is live
  isLive() {
    return this.status === 'LIVE';
  }

  // Check if match is scheduled
  isScheduled() {
    return this.status === 'SCHEDULED';
  }

  // Get match result
  getResult() {
    if (!this.isFinished()) return null;
    
    if (this.homeScore > this.awayScore) return 'HOME_WIN';
    if (this.awayScore > this.homeScore) return 'AWAY_WIN';
    return 'DRAW';
  }

  // Get total goals
  getTotalGoals() {
    return this.homeScore + this.awayScore;
  }

  // Check if match has clean sheet for home team
  hasHomeCleanSheet() {
    return this.isFinished() && this.awayScore === 0;
  }

  // Check if match has clean sheet for away team
  hasAwayCleanSheet() {
    return this.isFinished() && this.homeScore === 0;
  }

  // Validate match data
  validate() {
    const errors = [];
    
    if (!this.matchId) errors.push('Match ID is required');
    if (!this.homeTeamId) errors.push('Home team ID is required');
    if (!this.awayTeamId) errors.push('Away team ID is required');
    if (this.homeTeamId === this.awayTeamId) errors.push('Home and away teams cannot be the same');
    if (!this.kickoff) errors.push('Kickoff time is required');
    if (!['SCHEDULED', 'LIVE', 'FT'].includes(this.status)) {
      errors.push('Invalid match status');
    }
    if (this.gameweek < 0) errors.push('Gameweek cannot be negative');
    if (this.homeScore < 0) errors.push('Home score cannot be negative');
    if (this.awayScore < 0) errors.push('Away score cannot be negative');
    
    return errors;
  }

  // Get match display name
  getDisplayName(homeTeamName = '', awayTeamName = '') {
    return `${homeTeamName || this.homeTeamId} vs ${awayTeamName || this.awayTeamId}`;
  }

  // Get score display
  getScoreDisplay() {
    if (this.isScheduled()) return 'vs';
    return `${this.homeScore} - ${this.awayScore}`;
  }

  // Check if match is in current gameweek
  isInGameweek(targetGameweek) {
    return this.gameweek === targetGameweek;
  }

  // Get match duration (for live matches)
  getDuration() {
    if (!this.isLive()) return null;
    
    const now = new Date();
    const kickoffTime = this.kickoff.toDate ? this.kickoff.toDate() : new Date(this.kickoff);
    const diffMs = now - kickoffTime;
    const diffMins = Math.floor(diffMs / (1000 * 60));
    
    return Math.min(diffMins, 90); // Cap at 90 minutes
  }
}

module.exports = Match;
