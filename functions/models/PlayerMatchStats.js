const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const crypto = require("crypto");

class PlayerMatchStats {
  constructor(data = {}) {
    this.playerId = data.playerId || "";
    this.matchId = data.matchId || "";
    this.minutes = data.minutes || 0;
    this.goals = data.goals || 0;
    this.assists = data.assists || 0;
    this.shotsOnTarget = data.shotsOnTarget || 0;
    this.keyPasses = data.keyPasses || 0;
    this.cleanSheet = data.cleanSheet || false;
    this.tackles = data.tackles || 0;
    this.blocks = data.blocks || 0;
    this.interceptions = data.interceptions || 0;
    this.clearances = data.clearances || 0;
    this.saves = data.saves || 0;
    this.penaltySaves = data.penaltySaves || 0;
    this.penaltyMisses = data.penaltyMisses || 0;
    this.ownGoals = data.ownGoals || 0;
    this.goalsAgainst = data.goalsAgainst || 0;
    this.yellowCards = data.yellowCards || 0;
    this.redCards = data.redCards || 0;
    this.sourceHash = data.sourceHash || this.generateSourceHash(data);
    this.ingestedAt = data.ingestedAt || FieldValue.serverTimestamp();
  }

  // Generate source hash for idempotency
  generateSourceHash(data) {
    const payload = `${data.provider || "default"}:${data.matchId}:${data.playerId}:${data.payloadVersion || "v1"}`;
    return crypto.createHash("sha256").update(payload).digest("hex");
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      playerId: this.playerId,
      matchId: this.matchId,
      minutes: this.minutes,
      goals: this.goals,
      assists: this.assists,
      shotsOnTarget: this.shotsOnTarget,
      keyPasses: this.keyPasses,
      cleanSheet: this.cleanSheet,
      tackles: this.tackles,
      blocks: this.blocks,
      interceptions: this.interceptions,
      clearances: this.clearances,
      saves: this.saves,
      penaltySaves: this.penaltySaves,
      penaltyMisses: this.penaltyMisses,
      ownGoals: this.ownGoals,
      goalsAgainst: this.goalsAgainst,
      yellowCards: this.yellowCards,
      redCards: this.redCards,
      sourceHash: this.sourceHash,
      ingestedAt: this.ingestedAt,
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    // Prefer data fields, fallback to ID parsing (assuming matchId_playerId format)
    let pId = data.playerId;
    let mId = data.matchId;

    if (!mId || !pId) {
      const parts = doc.id.split("_");
      // If simple matchId_playerId (e.g. 123456_player123)
      if (parts.length === 2) {
        mId = mId || parts[0];
        pId = pId || parts[1];
      } else if (parts.length > 2) {
        // Handle complex IDs if possible, but data fields should exist
        mId = mId || parts[0];
        pId = pId || parts.slice(1).join("_");
      }
    }

    return new PlayerMatchStats({
      playerId: pId,
      matchId: mId,
      minutes: data.minutes,
      goals: data.goals,
      assists: data.assists,
      shotsOnTarget: data.shotsOnTarget,
      keyPasses: data.keyPasses,
      cleanSheet: data.cleanSheet,
      tackles: data.tackles,
      blocks: data.blocks,
      interceptions: data.interceptions,
      clearances: data.clearances,
      saves: data.saves,
      penaltySaves: data.penaltySaves,
      penaltyMisses: data.penaltyMisses,
      ownGoals: data.ownGoals,
      goalsAgainst: data.goalsAgainst,
      yellowCards: data.yellowCards,
      redCards: data.redCards,
      sourceHash: data.sourceHash,
      ingestedAt: data.ingestedAt,
    });
  }

  // Get composite key for Firestore
  getCompositeKey() {
    return `${this.playerId}_${this.matchId}`;
  }

  // Validate stats
  validate() {
    const errors = [];

    if (!this.playerId) errors.push("Player ID is required");
    if (!this.matchId) errors.push("Match ID is required");
    if (this.minutes < 0 || this.minutes > 120) errors.push("Minutes must be between 0 and 120");
    if (this.goals < 0) errors.push("Goals cannot be negative");
    if (this.assists < 0) errors.push("Assists cannot be negative");
    if (this.yellowCards < 0) errors.push("Yellow cards cannot be negative");
    if (this.redCards < 0) errors.push("Red cards cannot be negative");

    return errors;
  }

  // Check if player played enough minutes for clean sheet
  isEligibleForCleanSheet() {
    return this.minutes >= 60 && this.goalsAgainst === 0;
  }

  // Get all stats as a flat object for scoring
  getStatsForScoring() {
    return {
      minutes: this.minutes,
      goals: this.goals,
      assists: this.assists,
      sot: this.shotsOnTarget,
      keyPasses: this.keyPasses,
      cleanSheet: this.cleanSheet,
      tackles: this.tackles,
      blocks: this.blocks,
      interceptions: this.interceptions,
      clearances: this.clearances,
      saves: this.saves,
      penaltySaves: this.penaltySaves,
      penaltyMisses: this.penaltyMisses,
      ownGoals: this.ownGoals,
      goalsAgainst: this.goalsAgainst,
      yellowCards: this.yellowCards,
      redCards: this.redCards,
    };
  }
}

module.exports = PlayerMatchStats;
