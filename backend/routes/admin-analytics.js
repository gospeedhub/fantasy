const express = require('express');
const router = express.Router();

const { authenticateUser, requireAdmin } = require('../middleware/auth');
const UserSessionService = require('../services/UserSessionService');

const sessionService = new UserSessionService();

router.use(authenticateUser, requireAdmin);

const resolveRange = (range = '7d', startParam, endParam) => {
  const now = new Date();
  let endDate = endParam ? new Date(endParam) : now;
  let startDate;

  switch (range) {
    // New semantic format (preferred)
    case 'hourly':
      startDate = new Date(endDate.getTime() - 24 * 60 * 60 * 1000); // Last 24 hours
      break;
    case 'daily':
      startDate = new Date(endDate.getTime() - 1 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    case 'weekly':
      // Last 7 days including today - subtract 6 days to get 7 days total
      startDate = new Date(endDate.getTime() - 6 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    case 'monthly':
      // Last 30 days including today - subtract 29 days to get 30 days total
      startDate = new Date(endDate.getTime() - 29 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    // Legacy format (backward compatibility)
    case '1d':
      startDate = new Date(endDate.getTime() - 1 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    case '1h':
      startDate = new Date(endDate.getTime() - 1 * 60 * 60 * 1000);
      break;
    case '6h':
      startDate = new Date(endDate.getTime() - 6 * 60 * 60 * 1000);
      break;
    case '12h':
      startDate = new Date(endDate.getTime() - 12 * 60 * 60 * 1000);
      break;
    case '24h':
      startDate = new Date(endDate.getTime() - 24 * 60 * 60 * 1000);
      break;
    case 'today': {
      startDate = new Date(endDate);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    }
    case '7d':
      startDate = new Date(endDate.getTime() - 7 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    case '30d':
      startDate = new Date(endDate.getTime() - 30 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    case '90d':
      startDate = new Date(endDate.getTime() - 90 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
    case 'month':
      // Start of current month
      startDate = new Date(endDate.getFullYear(), endDate.getMonth(), 1);
      startDate.setHours(0, 0, 0, 0);
      // End of current month
      endDate = new Date(endDate.getFullYear(), endDate.getMonth() + 1, 0, 23, 59, 59);
      break;
    case 'custom':
      if (!startParam || !endParam) {
        // Fallback to last 7 days if custom dates not provided
        startDate = new Date(endDate.getTime() - 7 * 24 * 60 * 60 * 1000);
        startDate.setHours(0, 0, 0, 0);
        endDate.setHours(23, 59, 59, 999);
      } else {
        startDate = new Date(startParam);
        endDate = new Date(endParam);
        // Ensure proper time boundaries
        if (!startDate.getHours() && !startDate.getMinutes()) {
          startDate.setHours(0, 0, 0, 0);
        }
        if (endDate.getHours() === 23 && endDate.getMinutes() === 59) {
          endDate.setHours(23, 59, 59, 999);
        } else {
          endDate.setHours(23, 59, 59, 999);
        }
      }
      break;
    default:
      // Default to weekly (7 days) for unknown ranges
      startDate = new Date(endDate.getTime() - 7 * 24 * 60 * 60 * 1000);
      startDate.setHours(0, 0, 0, 0);
      endDate.setHours(23, 59, 59, 999);
      break;
  }

  startDate = new Date(startDate);
  // Only reset hours for day-based ranges, not hour-based
  if (!range.startsWith('custom') && !['1h', '6h', '12h', '24h'].includes(range)) {
    if (startDate.getHours() === 0 && startDate.getMinutes() === 0) {
      // Already set, keep it
    } else {
      startDate.setHours(0, 0, 0, 0);
    }
  }

  if (startDate > endDate) {
    const temp = startDate;
    startDate = endDate;
    endDate = temp;
  }

  return { startDate, endDate };
};

router.get('/sessions/overview', async (req, res) => {
  try {
    const { range = '7d', groupBy = 'day', startDate, endDate } = req.query;
    const parsedRange = resolveRange(range, startDate, endDate);

    const result = await sessionService.getSessionOverview({
      startDate: parsedRange.startDate,
      endDate: parsedRange.endDate,
      groupBy,
    });

    res.json({
      success: true,
      data: result,
    });
  } catch (error) {
    console.error('[ADMIN ANALYTICS] overview error:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to load analytics overview',
    });
  }
});

router.get('/sessions/heavy-users', async (req, res) => {
  try {
    const {
      range = '30d',
      metric = 'duration',
      startDate,
      endDate,
      limit = 10,
    } = req.query;

    const parsedRange = resolveRange(range, startDate, endDate);

    const users = await sessionService.getHeavyUsers({
      startDate: parsedRange.startDate,
      endDate: parsedRange.endDate,
      metric,
      limit: Math.min(parseInt(limit, 10) || 10, 50),
    });

    res.json({
      success: true,
      data: users,
    });
  } catch (error) {
    console.error('[ADMIN ANALYTICS] heavy users error:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to load heavy users',
    });
  }
});

router.get('/sessions/list', async (req, res) => {
  try {
    const { range = '7d', limit = 50, startDate, endDate } = req.query;
    const parsedRange = resolveRange(range, startDate, endDate);

    const sessions = await sessionService.listSessions({
      startDate: parsedRange.startDate,
      endDate: parsedRange.endDate,
      limit: Math.min(parseInt(limit, 10) || 50, 200),
    });

    res.json({
      success: true,
      data: sessions,
    });
  } catch (error) {
    console.error('[ADMIN ANALYTICS] session list error:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to load session list',
    });
  }
});

router.get('/devices', async (req, res) => {
  try {
    const { range = '30d', startDate, endDate, platform } = req.query;
    const parsedRange = resolveRange(range, startDate, endDate);

    const result = await sessionService.getDeviceAnalytics({
      startDate: parsedRange.startDate,
      endDate: parsedRange.endDate,
      platform: platform || null,
    });

    res.json({
      success: true,
      data: result,
    });
  } catch (error) {
    console.error('[ADMIN ANALYTICS] device analytics error:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to load device analytics',
    });
  }
});

module.exports = router;

