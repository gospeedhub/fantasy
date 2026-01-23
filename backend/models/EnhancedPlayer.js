const Joi = require('joi');

class EnhancedPlayer {
  constructor(data) {
    this.id = data.id;
    this.name = data.name;
    this.position = data.position;
    this.priceMillions = data.priceMillions;
    this.teamCode = data.teamCode;
    this.countryCode = data.countryCode;
    this.imageUrl = data.imageUrl;
    
    // Premier League specific fields
    this.premierLeagueTeamId = data.premierLeagueTeamId;
    this.premierLeagueTeamName = data.premierLeagueTeamName;
    this.premierLeagueTeamShortName = data.premierLeagueTeamShortName;
    this.premierLeagueTeamLogoUrl = data.premierLeagueTeamLogoUrl;
    this.premierLeagueAppearances = data.premierLeagueAppearances || 0;
    this.premierLeagueGoals = data.premierLeagueGoals || 0;
    this.premierLeagueAssists = data.premierLeagueAssists || 0;
    this.premierLeagueCleanSheets = data.premierLeagueCleanSheets || 0;
    this.premierLeagueFormRating = data.premierLeagueFormRating || 0.0;
    this.premierLeaguePosition = data.premierLeaguePosition || 'UNK';
    this.premierLeaguePrice = data.premierLeaguePrice || 0;
    this.isInjured = data.isInjured || false;
    this.injuryStatus = data.injuryStatus || '';
    this.returnDate = data.returnDate ? new Date(data.returnDate) : null;
    this.expectedPoints = data.expectedPoints || 0.0;
    this.actualPoints = data.actualPoints || 0.0;
  }

  static validationSchema() {
    return Joi.object({
      id: Joi.string().required(),
      name: Joi.string().required(),
      position: Joi.string().valid('GK', 'DEF', 'MID', 'FWD').required(),
      priceMillions: Joi.number().positive().required(),
      teamCode: Joi.string().required(),
      countryCode: Joi.string().required(),
      imageUrl: Joi.string().uri().allow(null, ''),
      
      // Premier League fields
      premierLeagueTeamId: Joi.string().required(),
      premierLeagueTeamName: Joi.string().required(),
      premierLeagueTeamShortName: Joi.string().required(),
      premierLeagueTeamLogoUrl: Joi.string().uri().allow(null, ''),
      premierLeagueAppearances: Joi.number().integer().min(0),
      premierLeagueGoals: Joi.number().integer().min(0),
      premierLeagueAssists: Joi.number().integer().min(0),
      premierLeagueCleanSheets: Joi.number().integer().min(0),
      premierLeagueFormRating: Joi.number().min(0).max(10),
      premierLeaguePosition: Joi.string().valid('GK', 'DEF', 'MID', 'FWD'),
      premierLeaguePrice: Joi.number().integer().min(0),
      isInjured: Joi.boolean(),
      injuryStatus: Joi.string().allow(''),
      returnDate: Joi.date().allow(null),
      expectedPoints: Joi.number(),
      actualPoints: Joi.number()
    });
  }

  toJSON() {
    return {
      id: this.id,
      name: this.name,
      position: this.position,
      priceMillions: this.priceMillions,
      teamCode: this.teamCode,
      countryCode: this.countryCode,
      imageUrl: this.imageUrl,
      premierLeagueTeamId: this.premierLeagueTeamId,
      premierLeagueTeamName: this.premierLeagueTeamName,
      premierLeagueTeamShortName: this.premierLeagueTeamShortName,
      premierLeagueTeamLogoUrl: this.premierLeagueTeamLogoUrl,
      premierLeagueAppearances: this.premierLeagueAppearances,
      premierLeagueGoals: this.premierLeagueGoals,
      premierLeagueAssists: this.premierLeagueAssists,
      premierLeagueCleanSheets: this.premierLeagueCleanSheets,
      premierLeagueFormRating: this.premierLeagueFormRating,
      premierLeaguePosition: this.premierLeaguePosition,
      premierLeaguePrice: this.premierLeaguePrice,
      isInjured: this.isInjured,
      injuryStatus: this.injuryStatus,
      returnDate: this.returnDate?.toISOString(),
      expectedPoints: this.expectedPoints,
      actualPoints: this.actualPoints
    };
  }

  static fromJSON(json) {
    return new EnhancedPlayer(json);
  }

  // Helper methods
  getFormRating() {
    return this.premierLeagueFormRating;
  }

  getTotalPoints() {
    return this.actualPoints;
  }

  isAvailable() {
    return !this.isInjured;
  }

  getPositionCategory() {
    switch (this.premierLeaguePosition) {
      case 'GK': return 'Goalkeeper';
      case 'DEF': return 'Defender';
      case 'MID': return 'Midfielder';
      case 'FWD': return 'Forward';
      default: return 'Unknown';
    }
  }
}

module.exports = EnhancedPlayer;
