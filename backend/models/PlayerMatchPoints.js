const admin = require('firebase-admin');

class PlayerMatchPoints {
  constructor(data = {}) {
    this.playerId = data.playerId || '';
    this.matchId = data.matchId || '';
    this.rulesetId = data.rulesetId || '';
    this.pointsTotal = data.pointsTotal || 0;
    this.breakdownJson = data.breakdownJson || {};
    this.computedAt = data.computedAt || admin.firestore.FieldValue.serverTimestamp();
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      playerId: this.playerId,
      matchId: this.matchId,
      rulesetId: this.rulesetId,
      pointsTotal: this.pointsTotal,
      breakdownJson: this.breakdownJson,
      computedAt: this.computedAt
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    return new PlayerMatchPoints({
      playerId: doc.id.split('_')[0],
      matchId: doc.id.split('_')[1],
      rulesetId: data.rulesetId,
      pointsTotal: data.pointsTotal,
      breakdownJson: data.breakdownJson,
      computedAt: data.computedAt
    });
  }

  // Get composite key for Firestore
  getCompositeKey() {
    return `${this.playerId}_${this.matchId}_${this.rulesetId}`;
  }

  // Get breakdown as formatted string
  getBreakdownString() {
    const breakdown = [];
    for (const [key, value] of Object.entries(this.breakdownJson)) {
      if (value !== 0) {
        breakdown.push(`${key}: ${value > 0 ? '+' : ''}${value}`);
      }
    }
    return breakdown.join(', ');
  }

  // Get points delta from previous computation
  getPointsDelta(previousPoints) {
    if (!previousPoints) return 0;
    return this.pointsTotal - previousPoints.pointsTotal;
  }

  // Validate points
  validate() {
    const errors = [];
    
    if (!this.playerId) errors.push('Player ID is required');
    if (!this.matchId) errors.push('Match ID is required');
    if (!this.rulesetId) errors.push('Ruleset ID is required');
    if (typeof this.pointsTotal !== 'number') errors.push('Points total must be a number');
    if (!this.breakdownJson || typeof this.breakdownJson !== 'object') {
      errors.push('Breakdown must be an object');
    }
    
    return errors;
  }

  // Check if points are positive
  isPositive() {
    return this.pointsTotal > 0;
  }

  // Get top contributing factors (sorted by absolute value)
  getTopContributors(limit = 3) {
    const contributors = Object.entries(this.breakdownJson)
      .filter(([_, value]) => value !== 0)
      .sort((a, b) => Math.abs(b[1]) - Math.abs(a[1]))
      .slice(0, limit);
    
    return contributors.map(([key, value]) => ({
      factor: key,
      points: value,
      isPositive: value > 0
    }));
  }

  // Get summary for display
  getSummary() {
    const positive = Object.values(this.breakdownJson)
      .filter(v => v > 0)
      .reduce((sum, v) => sum + v, 0);
    
    const negative = Object.values(this.breakdownJson)
      .filter(v => v < 0)
      .reduce((sum, v) => sum + v, 0);
    
    return {
      total: this.pointsTotal,
      positive,
      negative,
      net: positive + negative
    };
  }
}

module.exports = PlayerMatchPoints;
