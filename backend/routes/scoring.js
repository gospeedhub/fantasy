const express = require('express');
const router = express.Router();
const ScoringEngineService = require('../services/ScoringEngineService');
const PlayerMatchStats = require('../models/PlayerMatchStats');
const ScoringRuleset = require('../models/ScoringRuleset');
const { serializeFirestoreData } = require('../utils/serialization');

const scoringService = new ScoringEngineService();

// GET /api/scoring/config - Get active scoring ruleset
router.get('/config', async (req, res) => {
  try {
    const season = req.query.season || '2025/26';
    const ruleset = await scoringService.getActiveRuleset(season);
    
    res.json({
      success: true,
      data: {
        rulesetId: ruleset.id,
        season,
        config: ruleset
      }
    });
  } catch (error) {
    console.error('Error fetching scoring config:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fetch scoring configuration'
    });
  }
});

// PUT /api/scoring/config - Update scoring ruleset (admin only)
router.put('/config', async (req, res) => {
  try {
    const { rulesetId, season, config, isActive } = req.body;
    
    if (!rulesetId || !season || !config) {
      return res.status(400).json({
        success: false,
        error: 'Ruleset ID, season, and config are required'
      });
    }

    const ruleset = new ScoringRuleset({
      rulesetId,
      season,
      configJson: config,
      isActive: isActive || false
    });

    const validationErrors = ruleset.validate();
    if (validationErrors.length > 0) {
      return res.status(400).json({
        success: false,
        error: 'Invalid ruleset configuration',
        details: validationErrors
      });
    }

    // Save to Firestore
    const db = require('firebase-admin').firestore();
    await db
      .collection('scoring_rulesets')
      .doc(rulesetId)
      .set(ruleset.toFirestore());

    // Clear cache to ensure new ruleset is used
    scoringService.clearCache();

    res.json({
      success: true,
      data: {
        rulesetId,
        season,
        config: ruleset.configJson,
        isActive: ruleset.isActive
      },
      message: 'Scoring ruleset updated successfully'
    });
  } catch (error) {
    console.error('Error updating scoring config:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to update scoring configuration'
    });
  }
});

// GET /api/scoring/players/:playerId/statistics - Get player statistics with fantasy points
router.get('/players/:playerId/statistics', async (req, res) => {
  try {
    const { playerId } = req.params;
    const season = req.query.season || '2025/26';
    
    const result = await scoringService.getPlayerStatistics(playerId, season);
    
    if (!result.success) {
      return res.status(404).json({
        success: false,
        error: result.error
      });
    }

    res.json({
      success: true,
      data: serializeFirestoreData(result.data)
    });
  } catch (error) {
    console.error('Error fetching player statistics:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fetch player statistics'
    });
  }
});

// GET /api/scoring/players - Get all players with fantasy points
router.get('/players', async (req, res) => {
  try {
    const { teamId, position, q, season } = req.query;
    const filters = {};
    
    if (teamId) filters.teamId = teamId;
    if (position) filters.position = position;
    if (q) filters.q = q;
    
    const result = await scoringService.getAllPlayersWithPoints(filters, season || '2025/26');
    
    if (!result.success) {
      return res.status(500).json({
        success: false,
        error: result.error
      });
    }

    res.json({
      success: true,
      data: serializeFirestoreData(result.data)
    });
  } catch (error) {
    console.error('Error fetching all players with points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fetch players with points'
    });
  }
});

// POST /api/scoring/ingest/events - Ingest match events/stats (admin/batch)
router.post('/ingest/events', async (req, res) => {
  try {
    const { events } = req.body;
    
    if (!events || !Array.isArray(events)) {
      return res.status(400).json({
        success: false,
        error: 'Events array is required'
      });
    }

    const db = require('firebase-admin').firestore();
    const results = [];
    let successCount = 0;
    let errorCount = 0;

    for (const event of events) {
      try {
        const stats = new PlayerMatchStats(event);
        const validationErrors = stats.validate();
        
        if (validationErrors.length > 0) {
          results.push({
            playerId: event.playerId,
            matchId: event.matchId,
            success: false,
            error: validationErrors.join(', ')
          });
          errorCount++;
          continue;
        }

        // Check for duplicate using source hash
        const existingDoc = await db
          .collection('player_match_stats')
          .doc(stats.getCompositeKey())
          .get();

        if (existingDoc.exists) {
          const existingStats = PlayerMatchStats.fromFirestore(existingDoc);
          if (existingStats.sourceHash === stats.sourceHash) {
            results.push({
              playerId: event.playerId,
              matchId: event.matchId,
              success: true,
              message: 'Duplicate event, skipped'
            });
            successCount++;
            continue;
          }
        }

        // Save stats
        await db
          .collection('player_match_stats')
          .doc(stats.getCompositeKey())
          .set(stats.toFirestore());

        results.push({
          playerId: event.playerId,
          matchId: event.matchId,
          success: true,
          message: 'Event ingested successfully'
        });
        successCount++;
      } catch (error) {
        console.error(`Error processing event for ${event.playerId}:`, error);
        results.push({
          playerId: event.playerId,
          matchId: event.matchId,
          success: false,
          error: error.message
        });
        errorCount++;
      }
    }

    res.json({
      success: true,
      data: {
        summary: {
          total: events.length,
          successful: successCount,
          errors: errorCount
        },
        results
      },
      message: `Ingested ${successCount} events, ${errorCount} errors`
    });
  } catch (error) {
    console.error('Error ingesting events:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to ingest events'
    });
  }
});

// POST /api/scoring/recompute - Force recompute points for a match
router.post('/recompute', async (req, res) => {
  try {
    const { matchId, season } = req.body;
    
    if (!matchId) {
      return res.status(400).json({
        success: false,
        error: 'Match ID is required'
      });
    }

    const result = await scoringService.computeMatchPoints(matchId, season || '2025/26');
    
    if (!result.success) {
      return res.status(404).json({
        success: false,
        error: result.error
      });
    }

    res.json({
      success: true,
      data: serializeFirestoreData(result.data),
      message: 'Match points recomputed successfully'
    });
  } catch (error) {
    console.error('Error recomputing match points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to recompute match points'
    });
  }
});

// GET /api/scoring/points - Get current points for players
router.get('/points', async (req, res) => {
  try {
    const { playerIds, matchId, season } = req.query;
    
    if (!playerIds && !matchId) {
      return res.status(400).json({
        success: false,
        error: 'Either playerIds or matchId is required'
      });
    }

    const db = require('firebase-admin').firestore();
    const results = [];

    if (playerIds) {
      // Get points for specific players
      const playerIdArray = playerIds.split(',');
      
      for (const playerId of playerIdArray) {
        try {
          const result = await scoringService.getPlayerStatistics(playerId, season || '2025/26');
          if (result.success) {
            results.push(result.data);
          }
        } catch (error) {
          console.error(`Error fetching points for player ${playerId}:`, error);
        }
      }
    } else if (matchId) {
      // Get points for all players in a match
      const pointsSnapshot = await db
        .collection('player_match_points')
        .where('matchId', '==', matchId)
        .get();

      for (const doc of pointsSnapshot.docs) {
        const points = require('../models/PlayerMatchPoints').fromFirestore(doc);
        results.push(points);
      }
    }

    res.json({
      success: true,
      data: serializeFirestoreData(results)
    });
  } catch (error) {
    console.error('Error fetching points:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fetch points'
    });
  }
});

// GET /api/scoring/leaderboard - Get leaderboard
router.get('/leaderboard', async (req, res) => {
  try {
    const { scope = 'weekly', key, season } = req.query;
    
    if (!key) {
      return res.status(400).json({
        success: false,
        error: 'Leaderboard key is required'
      });
    }

    const db = require('firebase-admin').firestore();
    
    // Get leaderboard data
    const leaderboardSnapshot = await db
      .collection('leaderboards')
      .where('scope', '==', scope)
      .where('scopeKey', '==', key)
      .orderBy('pointsTotal', 'desc')
      .limit(100)
      .get();

    const leaderboard = [];
    for (const doc of leaderboardSnapshot.docs) {
      const data = doc.data();
      leaderboard.push({
        userId: data.userId,
        pointsTotal: data.pointsTotal,
        rank: data.rank,
        breakdown: data.breakdown || {}
      });
    }

    res.json({
      success: true,
      data: {
        scope,
        key,
        season: season || '2025/26',
        leaderboard: serializeFirestoreData(leaderboard)
      }
    });
  } catch (error) {
    console.error('Error fetching leaderboard:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fetch leaderboard'
    });
  }
});

// POST /api/scoring/test - Test scoring function with sample data
router.post('/test', async (req, res) => {
  try {
    const { stats, position, ruleset } = req.body;
    
    if (!stats || !position) {
      return res.status(400).json({
        success: false,
        error: 'Stats and position are required'
      });
    }

    // Use provided ruleset or get active one
    const rules = ruleset || await scoringService.getActiveRuleset();
    
    const result = scoringService.scorePlayer(stats, position, rules);
    
    res.json({
      success: true,
      data: {
        stats,
        position,
        rulesetId: rules.id,
        result
      }
    });
  } catch (error) {
    console.error('Error testing scoring function:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to test scoring function'
    });
  }
});

module.exports = router;
