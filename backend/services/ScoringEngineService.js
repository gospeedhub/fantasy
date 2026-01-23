const admin = require('firebase-admin');
const PlayerMatchStats = require('../models/PlayerMatchStats');
const PlayerMatchPoints = require('../models/PlayerMatchPoints');
const ScoringRuleset = require('../models/ScoringRuleset');
const MockDataService = require('./MockDataService');
const PremierLeagueService = require('./PremierLeagueService');
const appConfig = require('../config/app_config');

class ScoringEngineService {
  constructor() {
    this.db = admin.firestore();
    this.mockDataService = new MockDataService();
    this.premierLeagueService = new PremierLeagueService();
    this.rulesetCache = new Map();
    this.cacheTimeout = 60000; // 60 seconds
  }

  /**
   * Score a player's performance based on stats and ruleset
   * @param {Object} stats - Player match statistics
   * @param {String} position - Player position (GK, DEF, MID, FWD)
   * @param {Object} rules - Scoring ruleset configuration
   * @returns {Object} {pointsTotal, breakdown}
   */
  scorePlayer(stats, position, rules) {
    const P = rules.points;
    const breakdown = {};

    // Goals & assists
    const goalPoints = P.goal[position] * (stats.goals || 0);
    breakdown.goals = goalPoints || 0;

    const assistPoints = P.assist * (stats.assists || 0);
    breakdown.assists = assistPoints || 0;

    // Optional attacking granularity
    if (rules.enableSOT) {
      breakdown.sot = (stats.sot || 0) * 1;
    }
    if (rules.enableKP) {
      breakdown.kp = (stats.keyPasses || 0) * 1;
    }

    // Minutes & clean sheet
    const minutes = stats.minutes || 0;
    if (rules.enableMinutes) {
      breakdown.minutes = minutes >= 60 ? P.minutes.overEqual60 :
        (minutes > 0 ? P.minutes.under60 : 0);
    }

    if (minutes >= 60 && stats.cleanSheet) {
      if (position === 'DEF' || position === 'GK') {
        breakdown.cleanSheet = P.cleanSheet[position] || 0;
      } else if (position === 'MID') {
        breakdown.cleanSheet = P.cleanSheet.MID || 0;
      }
    }

    // Conceded goals (for DEF/GK)
    if (position === 'DEF' || position === 'GK') {
      const goalsAgainst = stats.goalsAgainst || 0;
      breakdown.goalsAgainst = Math.floor(goalsAgainst / 2) * P.gcPerTwo;
    }

    // Goalkeeper extras
    if (position === 'GK') {
      const saves = stats.saves || 0;
      breakdown.saves = Math.floor(saves / 3) * P.savePerThree;
      breakdown.penaltySaves = (stats.penaltySaves || 0) * P.penaltySave;
    }

    // Own goals and penalty misses
    breakdown.ownGoals = (stats.ownGoals || 0) * P.ownGoal;
    breakdown.penaltyMisses = (stats.penaltyMisses || 0) * P.penaltyMiss;

    // Cards
    breakdown.yellow = (stats.yellowCards || 0) * P.yellow;
    breakdown.red = (stats.redCards || 0) * P.red;

    // Optional defensive granular stats
    if (rules.optional) {
      const defensiveStats = ['tackle', 'block', 'interception', 'clearance'];
      defensiveStats.forEach(stat => {
        if (rules.optional[stat]) {
          const value = stats[stat + 's'] || 0;
          breakdown[stat] = (value * rules.optional[stat]) || 0;
        }
      });
    }

    // Calculate BPS score (for ranking purposes, not included in total)
    const bpsScore = this.calculateBPS(stats, position);

    // Calculate total (excluding BPS score - this is only for ranking)
    const pointsTotal = Object.values(breakdown).reduce((sum, value) => sum + (value || 0), 0);

    // Ensure all breakdown values are numbers, not null/undefined
    const safeBreakdown = {};
    Object.keys(breakdown).forEach(key => {
      safeBreakdown[key] = breakdown[key] || 0;
    });

    return {
      pointsTotal: pointsTotal || 0,
      breakdown: safeBreakdown,
      bpsScore: bpsScore || 0
    };
  }

  /**
   * Get active scoring ruleset
   * @param {String} season - Season identifier
   * @returns {Object} Active ruleset configuration
   */
  async getActiveRuleset(season = '2025/26') {
    const cacheKey = `ruleset_${season}`;
    const cached = this.rulesetCache.get(cacheKey);

    if (cached && (Date.now() - cached.timestamp) < this.cacheTimeout) {
      return cached.ruleset;
    }

    try {
      const rulesetDoc = await this.db
        .collection('scoring_rulesets')
        .where('season', '==', season)
        .where('isActive', '==', true)
        .limit(1)
        .get();

      if (rulesetDoc.empty) {
        // Return default ruleset if none found
        const defaultRuleset = new ScoringRuleset({
          season,
          isActive: true
        });

        // Cache the default ruleset
        this.rulesetCache.set(cacheKey, {
          ruleset: defaultRuleset.configJson,
          timestamp: Date.now()
        });

        return defaultRuleset.configJson;
      }

      const ruleset = ScoringRuleset.fromFirestore(rulesetDoc.docs[0]);

      // Cache the ruleset
      this.rulesetCache.set(cacheKey, {
        ruleset: ruleset.configJson,
        timestamp: Date.now()
      });

      return ruleset.configJson;
    } catch (error) {
      console.error('Error fetching active ruleset:', error);
      throw new Error('Failed to fetch scoring ruleset');
    }
  }

  /**
   * Compute points for a player in a specific match
   * @param {String} playerId - Player ID
   * @param {String} matchId - Match ID
   * @param {String} position - Player position
   * @param {String} season - Season identifier
   * @returns {Object} Computed points with breakdown
   */
  async computePlayerMatchPoints(playerId, matchId, position, season = '2025/26') {
    try {
      // Get player stats - search by playerId and matchId fields instead of composite doc ID
      // Handle both string matchIds (like 'no_match_13') and numeric matchIds
      const parsedPlayerId = parseInt(playerId);
      const isNumericMatchId = !isNaN(parseInt(matchId)) && isFinite(matchId) && !matchId.toString().includes('no_match');

      let statsSnapshot;
      if (isNumericMatchId) {
        // MatchId is numeric (actual match ID)
        statsSnapshot = await this.db
          .collection('player_match_stats')
          .where('playerId', '==', parsedPlayerId)
          .where('matchId', '==', parseInt(matchId))
          .limit(1)
          .get();
      } else {
        // MatchId is a string (like 'no_match_13')
        statsSnapshot = await this.db
          .collection('player_match_stats')
          .where('playerId', '==', parsedPlayerId)
          .where('matchId', '==', matchId.toString())
          .limit(1)
          .get();
      }

      if (statsSnapshot.empty) {
        throw new Error(`Player match stats not found for playerId: ${playerId}, matchId: ${matchId}`);
      }

      const statsDoc = statsSnapshot.docs[0];
      const stats = PlayerMatchStats.fromFirestore(statsDoc);
      const ruleset = await this.getActiveRuleset(season);

      // Compute points
      const { pointsTotal, breakdown } = this.scorePlayer(
        stats.getStatsForScoring(),
        position,
        ruleset
      );

      // Create points record
      const points = new PlayerMatchPoints({
        playerId,
        matchId,
        rulesetId: ruleset.id,
        pointsTotal,
        breakdownJson: breakdown
      });

      // Save to database
      await this.db
        .collection('player_match_points')
        .doc(points.getCompositeKey())
        .set(points.toFirestore());

      return {
        success: true,
        data: {
          playerId,
          matchId,
          rulesetId: ruleset.id,
          pointsTotal,
          breakdown,
          computedAt: new Date()
        }
      };
    } catch (error) {
      console.error('Error computing player match points:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Compute points for all players in a match
   * @param {String} matchId - Match ID
   * @param {String} season - Season identifier
   * @returns {Object} Computation results
   */
  async computeMatchPoints(matchId, season = '2025/26') {
    try {
      console.log(`[SCORING] Computing points with BPS for match: ${matchId}`);
      const startTime = Date.now();

      // Get all player stats for this match
      const statsSnapshot = await this.db
        .collection('player_match_stats')
        .where('matchId', '==', matchId)
        .get();

      if (statsSnapshot.empty) {
        return {
          success: false,
          error: 'No player stats found for this match'
        };
      }

      const ruleset = await this.getActiveRuleset(season);
      const players = [];
      let successCount = 0;
      let errorCount = 0;

      // Process each player's stats and calculate base points + BPS
      for (const doc of statsSnapshot.docs) {
        try {
          const stats = PlayerMatchStats.fromFirestore(doc);

          // Get player position
          const playerDoc = await this.db
            .collection('players')
            .doc(stats.playerId)
            .get();

          const position = playerDoc.exists ? playerDoc.data().position : 'MID';

          // Compute base points and BPS score
          const { pointsTotal, breakdown, bpsScore } = this.scorePlayer(
            stats.getStatsForScoring(),
            position,
            ruleset
          );

          players.push({
            playerId: stats.playerId,
            matchId: stats.matchId,
            position,
            pointsTotal,
            breakdown,
            bpsScore,
            stats: stats.getStatsForScoring()
          });

          successCount++;
        } catch (error) {
          console.error(`Error processing player ${doc.id}:`, error);
          errorCount++;
        }
      }

      // Rank players by BPS and award bonus points
      const rankedPlayers = this.rankPlayersForBPS(players);

      // Batch write all player points with BPS bonuses
      const batch = this.db.batch();
      const results = [];

      for (const player of rankedPlayers) {
        try {
          const finalPoints = player.pointsTotal + (player.bpsBonus || 0);
          const finalBreakdown = {
            ...player.breakdown,
            bpsBonus: player.bpsBonus || 0
          };

          const points = new PlayerMatchPoints({
            playerId: player.playerId,
            matchId: player.matchId,
            rulesetId: ruleset.id,
            pointsTotal: finalPoints,
            breakdownJson: finalBreakdown
          });

          // Add to batch
          const pointsRef = this.db
            .collection('player_match_points')
            .doc(points.getCompositeKey());

          batch.set(pointsRef, {
            ...points.toFirestore(),
            bpsScore: player.bpsScore,
            bpsBonus: player.bpsBonus || 0,
            computedAt: admin.firestore.FieldValue.serverTimestamp()
          });

          results.push({
            playerId: player.playerId,
            pointsTotal: finalPoints,
            breakdown: finalBreakdown,
            bpsScore: player.bpsScore,
            bpsBonus: player.bpsBonus || 0
          });
        } catch (error) {
          console.error(`Error preparing batch for player ${player.playerId}:`, error);
          errorCount++;
        }
      }

      // Commit batch write
      await batch.commit();

      const endTime = Date.now();
      const duration = endTime - startTime;

      console.log(`[SUCCESS] Match points with BPS computed: ${successCount} successful, ${errorCount} errors, ${duration}ms`);

      return {
        success: true,
        data: {
          matchId,
          rulesetId: ruleset.id,
          results,
          summary: {
            totalPlayers: statsSnapshot.size,
            successful: successCount,
            errors: errorCount,
            playersWithBonus: rankedPlayers.filter(p => p.bpsBonus > 0).length,
            duration
          }
        }
      };
    } catch (error) {
      console.error('Error computing match points with BPS:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Get player statistics with fantasy points
   * @param {String} playerId - Player ID
   * @param {String} season - Season identifier
   * @returns {Object} Player stats with fantasy points
   */
  async getPlayerStatistics(playerId, season = '2025/26') {
    try {
      // First priority: Use enhanced mock data service
      let playerWithStats = await this.mockDataService.getPlayerWithStats(playerId);

      // Second priority: If not in mock data, try real data from PremierLeagueService
      if (!playerWithStats) {
        console.log(`[SCORING] Player ${playerId} not found in mock data, trying PremierLeagueService...`);
        const realPlayer = await this.premierLeagueService.getPlayerDetails(playerId);

        if (realPlayer && realPlayer.name !== 'Player Not Found') {
          // Transform real player data into the structure expected by the engine
          playerWithStats = {
            id: realPlayer.id,
            name: realPlayer.name,
            position: realPlayer.position,
            teamShortName: realPlayer.teamShortName,
            photoUrl: realPlayer.photoUrl,
            stats: realPlayer.stats,
            seasonStats: realPlayer.stats // Map to same stats for consistency
          };
        }
      }

      if (!playerWithStats) {
        return {
          success: false,
          error: 'Player statistics not found in any source'
        };
      }

      // Convert mock data to PlayerMatchStats format for scoring
      const stats = new PlayerMatchStats({
        playerId: playerId,
        matchId: 'mock_match',
        minutes: playerWithStats.stats.minutes,
        goals: playerWithStats.stats.goals,
        assists: playerWithStats.stats.assists,
        shotsOnTarget: playerWithStats.stats.shotsOnTarget,
        keyPasses: playerWithStats.stats.keyPasses,
        cleanSheet: playerWithStats.stats.cleanSheet,
        tackles: playerWithStats.stats.tackles,
        blocks: playerWithStats.stats.blocks,
        interceptions: playerWithStats.stats.interceptions,
        clearances: playerWithStats.stats.clearances,
        saves: playerWithStats.stats.saves,
        penaltySaves: playerWithStats.stats.penaltySaves,
        goalsAgainst: playerWithStats.stats.goalsAgainst,
        yellowCards: playerWithStats.stats.yellowCards,
        redCards: playerWithStats.stats.redCards
      });

      const ruleset = await this.getActiveRuleset(season);
      const { pointsTotal, breakdown } = this.scorePlayer(
        stats.getStatsForScoring(),
        playerWithStats.position,
        ruleset
      );

      // Convert photoUrl to full URL for proper image loading
      const fullPhotoUrl = this.convertToFullPhotoUrl(playerWithStats.photoUrl);
      const playerWithFullPhotoUrl = {
        ...playerWithStats,
        photoUrl: fullPhotoUrl
      };

      return {
        success: true,
        data: {
          playerId,
          season,
          player: playerWithFullPhotoUrl,
          stats: playerWithStats.stats,
          seasonStats: playerWithStats.seasonStats,
          fantasy: {
            rulesetId: ruleset.id,
            pointsTotal,
            breakdown
          }
        }
      };
    } catch (error) {
      console.error('Error getting player statistics:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Get all players with fantasy points
   * @param {Object} filters - Optional filters (teamId, position, q)
   * @param {String} season - Season identifier
   * @returns {Object} All players with fantasy points
   */
  async getAllPlayersWithPoints(filters = {}, season = '2025/26') {
    try {
      // Get all players with stats from mock data service
      const playersWithStats = await this.mockDataService.getAllPlayersWithStats(filters);
      const ruleset = await this.getActiveRuleset(season);

      // Calculate fantasy points for each player
      const playersWithPoints = playersWithStats.map(player => {
        // Convert to PlayerMatchStats format
        const stats = new PlayerMatchStats({
          playerId: player.id,
          matchId: 'mock_match',
          minutes: player.stats.minutes,
          goals: player.stats.goals,
          assists: player.stats.assists,
          shotsOnTarget: player.stats.shotsOnTarget,
          keyPasses: player.stats.keyPasses,
          cleanSheet: player.stats.cleanSheet,
          tackles: player.stats.tackles,
          blocks: player.stats.blocks,
          interceptions: player.stats.interceptions,
          clearances: player.stats.clearances,
          saves: player.stats.saves,
          penaltySaves: player.stats.penaltySaves,
          goalsAgainst: player.stats.goalsAgainst,
          yellowCards: player.stats.yellowCards,
          redCards: player.stats.redCards
        });

        // Calculate fantasy points
        const { pointsTotal, breakdown, bpsScore } = this.scorePlayer(
          stats.getStatsForScoring(),
          player.position,
          ruleset
        );

        // Convert photoUrl to full URL for proper image loading
        console.log(`[SCORING] Converting photoUrl for ${player.name}: ${player.photoUrl}`);
        const fullPhotoUrl = this.convertToFullPhotoUrl(player.photoUrl);
        console.log(`[SCORING] Converted to: ${fullPhotoUrl}`);

        return {
          ...player,
          photoUrl: fullPhotoUrl, // Replace with full URL
          fantasy: {
            rulesetId: ruleset.id,
            pointsTotal,
            breakdown,
            bpsScore
          }
        };
      });

      return {
        success: true,
        data: {
          players: playersWithPoints,
          total: playersWithPoints.length,
          filters,
          season
        }
      };
    } catch (error) {
      console.error('Error getting all players with points:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Convert relative photoUrl to full URL for proper image loading
   * @param {String} photoUrl - Relative or absolute photo URL
   * @returns {String} Full photo URL
   */
  convertToFullPhotoUrl(photoUrl) {
    return appConfig.convertToFullImageUrl(photoUrl);
  }

  /**
   * Calculate BPS (Bonus Points System) score for a player
   * @param {Object} stats - Player match statistics
   * @param {String} position - Player position (GK, DEF, MID, FWD)
   * @returns {Number} BPS score
   */
  calculateBPS(stats, position) {
    let bpsScore = 0;

    // Goals and assists (high impact)
    bpsScore += (stats.goals || 0) * 24;
    bpsScore += (stats.assists || 0) * 18;

    // Clean sheets (position dependent)
    if (stats.cleanSheet && stats.minutes >= 60) {
      if (position === 'GK' || position === 'DEF') {
        bpsScore += 12;
      } else if (position === 'MID') {
        bpsScore += 6;
      }
    }

    // Saves (goalkeepers only)
    if (position === 'GK') {
      bpsScore += (stats.saves || 0) * 2;
    }

    // Penalty saves
    bpsScore += (stats.penaltySaves || 0) * 15;

    // Key passes
    bpsScore += (stats.keyPasses || 0) * 3;

    // Tackles
    bpsScore += (stats.tackles || 0) * 2;

    // Interceptions
    bpsScore += (stats.interceptions || 0) * 1;

    // Clearances
    bpsScore += (stats.clearances || 0) * 1;

    // Blocks
    bpsScore += (stats.blocks || 0) * 1;

    // Shots on target
    bpsScore += (stats.sot || 0) * 1;

    // Negative actions
    bpsScore -= (stats.yellowCards || 0) * 3;
    bpsScore -= (stats.redCards || 0) * 9;
    bpsScore -= (stats.ownGoals || 0) * 6;
    bpsScore -= (stats.penaltyMisses || 0) * 6;

    // Goals conceded (for defenders and goalkeepers)
    if (position === 'GK' || position === 'DEF') {
      bpsScore -= (stats.goalsAgainst || 0) * 2;
    }

    return Math.max(0, bpsScore); // BPS cannot be negative
  }

  /**
   * Rank players by BPS score and award bonus points
   * @param {Array} players - Array of player objects with BPS scores
   * @returns {Array} Players with bonus points added
   */
  rankPlayersForBPS(players) {
    // Sort players by BPS score (descending)
    const sortedPlayers = players.sort((a, b) => b.bpsScore - a.bpsScore);

    // Award bonus points to top 3 players
    sortedPlayers.forEach((player, index) => {
      if (index === 0) {
        player.bpsBonus = 3; // 1st place
      } else if (index === 1) {
        player.bpsBonus = 2; // 2nd place
      } else if (index === 2) {
        player.bpsBonus = 1; // 3rd place
      } else {
        player.bpsBonus = 0; // No bonus
      }
    });

    return sortedPlayers;
  }


  /**
   * Clear ruleset cache
   */
  clearCache() {
    this.rulesetCache.clear();
    console.log('[SCORING] Scoring ruleset cache cleared');
  }
}

module.exports = ScoringEngineService;
