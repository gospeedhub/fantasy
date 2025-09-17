const admin = require('firebase-admin');
const PlayerMatchStats = require('../models/PlayerMatchStats');
const PlayerMatchPoints = require('../models/PlayerMatchPoints');
const ScoringRuleset = require('../models/ScoringRuleset');
const MockDataService = require('./MockDataService');
const appConfig = require('../config/app_config');

class ScoringEngineService {
  constructor() {
    this.db = admin.firestore();
    this.mockDataService = new MockDataService();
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
    breakdown.goals = goalPoints;
    
    const assistPoints = P.assist * (stats.assists || 0);
    breakdown.assists = assistPoints;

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
        breakdown.cleanSheet = P.cleanSheet[position];
      } else if (position === 'MID') {
        breakdown.cleanSheet = P.cleanSheet.MID;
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

    // Cards
    breakdown.yellow = (stats.yellowCards || 0) * P.yellow;
    breakdown.red = (stats.redCards || 0) * P.red;

    // Optional defensive granular stats
    if (rules.optional) {
      const defensiveStats = ['tackle', 'block', 'interception', 'clearance'];
      defensiveStats.forEach(stat => {
        if (rules.optional[stat]) {
          const value = stats[stat + 's'] || 0;
          breakdown[stat] = value * rules.optional[stat];
        }
      });
    }

    // Calculate total
    const pointsTotal = Object.values(breakdown).reduce((sum, value) => sum + value, 0);

    return {
      pointsTotal,
      breakdown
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
      const statsSnapshot = await this.db
        .collection('player_match_stats')
        .where('playerId', '==', parseInt(playerId))
        .where('matchId', '==', parseInt(matchId))
        .limit(1)
        .get();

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
      console.log(`[SCORING] Computing points for match: ${matchId}`);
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
      const results = [];
      let successCount = 0;
      let errorCount = 0;

      // Process each player's stats
      for (const doc of statsSnapshot.docs) {
        try {
          const stats = PlayerMatchStats.fromFirestore(doc);
          
          // Get player position (you might need to fetch this from players collection)
          const playerDoc = await this.db
            .collection('players')
            .doc(stats.playerId)
            .get();
          
          const position = playerDoc.exists ? playerDoc.data().position : 'MID';
          
          // Compute points
          const { pointsTotal, breakdown } = this.scorePlayer(
            stats.getStatsForScoring(),
            position,
            ruleset
          );

          // Save points
          const points = new PlayerMatchPoints({
            playerId: stats.playerId,
            matchId: stats.matchId,
            rulesetId: ruleset.id,
            pointsTotal,
            breakdownJson: breakdown
          });

          await this.db
            .collection('player_match_points')
            .doc(points.getCompositeKey())
            .set(points.toFirestore());

          results.push({
            playerId: stats.playerId,
            pointsTotal,
            breakdown
          });

          successCount++;
        } catch (error) {
          console.error(`Error processing player ${doc.id}:`, error);
          errorCount++;
        }
      }

      const endTime = Date.now();
      const duration = endTime - startTime;

      console.log(`[SUCCESS] Match points computed: ${successCount} successful, ${errorCount} errors, ${duration}ms`);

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
            duration
          }
        }
      };
    } catch (error) {
      console.error('Error computing match points:', error);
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
      // Use enhanced mock data service
      const playerWithStats = await this.mockDataService.getPlayerWithStats(playerId);
      
      if (!playerWithStats) {
        return {
          success: false,
          error: 'Player statistics not found'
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
        const { pointsTotal, breakdown } = this.scorePlayer(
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
            breakdown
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
   * Clear ruleset cache
   */
  clearCache() {
    this.rulesetCache.clear();
    console.log('[SCORING] Scoring ruleset cache cleared');
  }
}

module.exports = ScoringEngineService;
