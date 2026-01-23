const Joi = require('joi');

class Formation {
  constructor(data) {
    this.name = data.name;
    this.defenders = data.defenders;
    this.midfielders = data.midfielders;
    this.forwards = data.forwards;
    this.totalPlayers = data.totalPlayers;
    this.description = data.description;
    this.isValid = data.isValid;
    this.allowedVariations = data.allowedVariations || [];
  }

  static validationSchema() {
    return Joi.object({
      name: Joi.string().required(),
      defenders: Joi.number().integer().min(0).required(),
      midfielders: Joi.number().integer().min(0).required(),
      forwards: Joi.number().integer().min(0).required(),
      totalPlayers: Joi.number().integer().min(11).max(11).required(),
      description: Joi.string().required(),
      isValid: Joi.boolean().required(),
      allowedVariations: Joi.array().items(Joi.string())
    });
  }

  toJSON() {
    return {
      name: this.name,
      defenders: this.defenders,
      midfielders: this.midfielders,
      forwards: this.forwards,
      totalPlayers: this.totalPlayers,
      description: this.description,
      isValid: this.isValid,
      allowedVariations: this.allowedVariations
    };
  }

  static fromJSON(json) {
    return new Formation(json);
  }

  // Helper methods
  validateTeam(players) {
    if (players.length !== 11) {
      return { isValid: false, error: 'Team must have exactly 11 players' };
    }

    const gkCount = players.filter(p => p.premierLeaguePosition === 'GK').length;
    const defCount = players.filter(p => p.premierLeaguePosition === 'DEF').length;
    const midCount = players.filter(p => p.premierLeaguePosition === 'MID').length;
    const fwdCount = players.filter(p => p.premierLeaguePosition === 'FWD').length;

    if (gkCount !== 1) {
      return { isValid: false, error: 'Team must have exactly 1 goalkeeper' };
    }

    if (defCount !== this.defenders) {
      return { isValid: false, error: `Formation ${this.name} requires ${this.defenders} defenders, got ${defCount}` };
    }

    if (midCount !== this.midfielders) {
      return { isValid: false, error: `Formation ${this.name} requires ${this.midfielders} midfielders, got ${midCount}` };
    }

    if (fwdCount !== this.forwards) {
      return { isValid: false, error: `Formation ${this.name} requires ${this.forwards} forwards, got ${fwdCount}` };
    }

    return { isValid: true, error: null };
  }

  getFormationString() {
    return `${this.defenders}-${this.midfielders}-${this.forwards}`;
  }

  static getCommonFormations() {
    return [
      new Formation({
        name: '4-4-2',
        defenders: 4,
        midfielders: 4,
        forwards: 2,
        totalPlayers: 11,
        description: 'Classic balanced formation with solid defense and midfield',
        isValid: true,
        allowedVariations: ['4-4-1-1', '4-3-3']
      }),
      new Formation({
        name: '4-3-3',
        defenders: 4,
        midfielders: 3,
        forwards: 3,
        totalPlayers: 11,
        description: 'Attacking formation with three forwards',
        isValid: true,
        allowedVariations: ['4-2-3-1', '4-1-2-3']
      }),
      new Formation({
        name: '3-5-2',
        defenders: 3,
        midfielders: 5,
        forwards: 2,
        totalPlayers: 11,
        description: 'Midfield-heavy formation with wing-backs',
        isValid: true,
        allowedVariations: ['3-4-3', '3-6-1']
      }),
      new Formation({
        name: '4-2-3-1',
        defenders: 4,
        midfielders: 2,
        forwards: 3,
        totalPlayers: 11,
        description: 'Modern formation with attacking midfielders',
        isValid: true,
        allowedVariations: ['4-3-3', '4-4-2']
      }),
      new Formation({
        name: '5-3-2',
        defenders: 5,
        midfielders: 3,
        forwards: 2,
        totalPlayers: 11,
        description: 'Defensive formation with five defenders',
        isValid: true,
        allowedVariations: ['5-4-1', '3-5-2']
      })
    ];
  }
}

module.exports = Formation;
