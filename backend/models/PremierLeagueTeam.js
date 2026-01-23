const Joi = require('joi');

class PremierLeagueTeam {
  constructor(data) {
    this.id = data.id;
    this.name = data.name;
    this.shortName = data.shortName;
    this.fullName = data.fullName;
    this.city = data.city;
    this.stadium = data.stadium;
    this.founded = data.founded;
    this.manager = data.manager;
    this.website = data.website;
    this.primaryColor = data.primaryColor;
    this.secondaryColor = data.secondaryColor;
    this.logoUrl = data.logoUrl;
    this.crestUrl = data.crestUrl;
    this.leaguePosition = data.leaguePosition;
    this.points = data.points;
    this.gamesPlayed = data.gamesPlayed;
    this.wins = data.wins;
    this.draws = data.draws;
    this.losses = data.losses;
    this.goalsFor = data.goalsFor;
    this.goalsAgainst = data.goalsAgainst;
    this.goalDifference = data.goalDifference;
  }

  static validationSchema() {
    return Joi.object({
      id: Joi.string().required(),
      name: Joi.string().required(),
      shortName: Joi.string().required(),
      fullName: Joi.string().required(),
      city: Joi.string().required(),
      stadium: Joi.string().required(),
      founded: Joi.string().required(),
      manager: Joi.string().required(),
      website: Joi.string().uri().required(),
      primaryColor: Joi.string().pattern(/^#[0-9A-F]{6}$/i).required(),
      secondaryColor: Joi.string().pattern(/^#[0-9A-F]{6}$/i).required(),
      logoUrl: Joi.string().uri().required(),
      crestUrl: Joi.string().uri().required(),
      leaguePosition: Joi.number().integer().min(1).max(20).required(),
      points: Joi.number().integer().min(0).required(),
      gamesPlayed: Joi.number().integer().min(0).required(),
      wins: Joi.number().integer().min(0).required(),
      draws: Joi.number().integer().min(0).required(),
      losses: Joi.number().integer().min(0).required(),
      goalsFor: Joi.number().integer().min(0).required(),
      goalsAgainst: Joi.number().integer().min(0).required(),
      goalDifference: Joi.number().integer().required()
    });
  }

  toJSON() {
    return {
      id: this.id,
      name: this.name,
      shortName: this.shortName,
      fullName: this.fullName,
      city: this.city,
      stadium: this.stadium,
      founded: this.founded,
      manager: this.manager,
      website: this.website,
      primaryColor: this.primaryColor,
      secondaryColor: this.secondaryColor,
      logoUrl: this.logoUrl,
      crestUrl: this.crestUrl,
      leaguePosition: this.leaguePosition,
      points: this.points,
      gamesPlayed: this.gamesPlayed,
      wins: this.wins,
      draws: this.draws,
      losses: this.losses,
      goalsFor: this.goalsFor,
      goalsAgainst: this.goalsAgainst,
      goalDifference: this.goalDifference
    };
  }

  static fromJSON(json) {
    return new PremierLeagueTeam(json);
  }
}

module.exports = PremierLeagueTeam;
