const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");

class ScoringRuleset {
  constructor(data = {}) {
    this.rulesetId = data.rulesetId || "";
    this.season = data.season || "";
    this.isActive = data.isActive || false;
    this.configJson = data.configJson || this.getDefaultConfig();
    this.createdAt = data.createdAt || FieldValue.serverTimestamp();
    this.updatedAt = data.updatedAt || FieldValue.serverTimestamp();
  }

  // Default scoring configuration
  getDefaultConfig() {
    return {
      id: "v1.0",
      enableSOT: false, 
      enableKP: false,  
      enableMinutes: true,
      points: {
        goal: { FWD: 4, MID: 5, DEF: 6, GK: 6 },
        assist: 3,
        cleanSheet: { DEF: 4, GK: 4, MID: 1 },
        gcPerTwo: -1,
        savePerThree: 1,
        penaltySave: 5,
        penaltyMiss: -2,
        ownGoal: -2,
        yellow: -1,
        red: -3,
        minutes: { under60: 1, overEqual60: 2 },
      },
      optional: {
        tackle: 0,      
        block: 0,       
        interception: 0, 
        clearance: 0, 
      },
    };
  }

  // Convert to Firestore document
  toFirestore() {
    return {
      rulesetId: this.rulesetId,
      season: this.season,
      isActive: this.isActive,
      configJson: this.configJson,
      createdAt: this.createdAt,
      updatedAt: this.updatedAt,
    };
  }

  // Create from Firestore document
  static fromFirestore(doc) {
    const data = doc.data();
    return new ScoringRuleset({
      rulesetId: doc.id,
      season: data.season,
      isActive: data.isActive,
      configJson: data.configJson,
      createdAt: data.createdAt,
      updatedAt: data.updatedAt,
    });
  }

  // Validate configuration
  validate() {
    const errors = [];

    if (!this.rulesetId) errors.push("Ruleset ID is required");
    if (!this.season) errors.push("Season is required");
    if (!this.configJson) errors.push("Configuration is required");

    // Validate points structure
    if (this.configJson.points) {
      const points = this.configJson.points;
      if (!points.goal || !points.assist) {
        errors.push("Goal and assist points must be defined");
      }
    }

    return errors;
  }
}

module.exports = ScoringRuleset;
