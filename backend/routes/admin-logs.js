const express = require('express');
const router = express.Router();
const admin = require('firebase-admin');

const { authenticateUser, requireAdmin } = require('../middleware/auth');

router.use(authenticateUser, requireAdmin);

/**
 * @route GET /api/admin/logs/usage
 * @desc Get application usage logs with proper pagination
 */
router.get('/usage', async (req, res) => {
  try {
    const { 
      limit = 50, 
      userId, 
      activityType, 
      startDate, 
      endDate,
      startAfter // Cursor for pagination
    } = req.query;
    const db = admin.firestore();
    
    // Limit max page size to prevent overload
    const pageSize = Math.min(parseInt(limit, 10), 100);
    
    let query = db.collection('usageLogs');
    
    // Apply date range filter first (most selective)
    if (startDate && endDate) {
      const start = admin.firestore.Timestamp.fromDate(new Date(startDate));
      const end = admin.firestore.Timestamp.fromDate(new Date(endDate));
      query = query
        .where('timestamp', '>=', start)
        .where('timestamp', '<=', end);
    }
    
    // Apply other filters
    if (userId && activityType) {
      // Both filters - need composite index
      query = query
        .where('userId', '==', userId)
        .where('activityType', '==', activityType);
    } else if (userId) {
      query = query.where('userId', '==', userId);
    } else if (activityType) {
      query = query.where('activityType', '==', activityType);
    }
    
    // Always order by timestamp
    query = query.orderBy('timestamp', 'desc');
    
    // Cursor-based pagination
    if (startAfter) {
      try {
        const startAfterDoc = await db.collection('usageLogs').doc(startAfter).get();
        if (startAfterDoc.exists) {
          query = query.startAfter(startAfterDoc);
        }
      } catch (e) {
        console.warn('[ADMIN LOGS] Invalid startAfter cursor:', e);
      }
    }
    
    query = query.limit(pageSize);
    
    const snapshot = await query.get();
    const logs = snapshot.docs.map(doc => {
      const data = doc.data();
      // Convert Firestore Timestamp to ISO string
      let timestamp = data.timestamp;
      if (timestamp && typeof timestamp.toDate === 'function') {
        timestamp = timestamp.toDate().toISOString();
      } else if (timestamp && timestamp.toDate) {
        timestamp = timestamp.toDate().toISOString();
      } else if (timestamp instanceof Date) {
        timestamp = timestamp.toISOString();
      }
      
      return {
        id: doc.id,
        ...data,
        timestamp: timestamp,
      };
    });
    
    // Get last document ID for pagination cursor
    const lastDocId = snapshot.docs.length > 0 
      ? snapshot.docs[snapshot.docs.length - 1].id 
      : null;
    
    res.json({
      success: true,
      data: logs,
      count: logs.length,
      hasMore: logs.length === pageSize,
      lastDocId: lastDocId,
    });
  } catch (error) {
    console.error('[ADMIN LOGS] Error fetching usage logs:', error);
    
    // Check if it's an index error
    if (error.message && (error.message.includes('index') || error.message.includes('requires an index'))) {
      // Generate index creation link based on the query
      const projectId = process.env.FIREBASE_PROJECT_ID || 'fantasy-league-b583f';
      let indexLink = null;
      
      // Extract query parameters for error handling
      const { userId, activityType, startDate, endDate } = req.query;
      
      // Determine which index is needed based on the query parameters
      if (userId && activityType) {
        // Index: userId + activityType + timestamp (desc)
        indexLink = `https://console.firebase.google.com/project/${projectId}/firestore/indexes?create_composite=Clhwcm9qZWN0cy9mYW50YXN5LWxlYWd1ZS1iNTgzZi9kYXRhYmFzZXMvKGRlZmF1bHQpL2NvbGxlY3Rpb25Hcm91cHMvdXNhZ2VMb2dzL2luZGV4ZXMvXxABGhIKCHVzZXJJZCoIBggBEAEYARoSCgxhY3Rpdml0eVR5cGUqCAYIAhABGAEaEgoKdGltZXN0YW1wKggGCAQQARgB`;
      } else if (startDate && endDate && userId) {
        // Index: timestamp range + userId + timestamp (desc)
        indexLink = `https://console.firebase.google.com/project/${projectId}/firestore/indexes?create_composite=Clhwcm9qZWN0cy9mYW50YXN5LWxlYWd1ZS1iNTgzZi9kYXRhYmFzZXMvKGRlZmF1bHQpL2NvbGxlY3Rpb25Hcm91cHMvdXNhZ2VMb2dzL2luZGV4ZXMvXxABGhIKCnRpbWVzdGFtcCoIBggBEAEYARoSCgh1c2VySWQqCAYIAhABGAEaEgoKdGltZXN0YW1wKggGCAQQARgB`;
      } else if (startDate && endDate && activityType) {
        // Index: timestamp range + activityType + timestamp (desc)
        indexLink = `https://console.firebase.google.com/project/${projectId}/firestore/indexes?create_composite=Clhwcm9qZWN0cy9mYW50YXN5LWxlYWd1ZS1iNTgzZi9kYXRhYmFzZXMvKGRlZmF1bHQpL2NvbGxlY3Rpb25Hcm91cHMvdXNhZ2VMb2dzL2luZGV4ZXMvXxABGhIKCnRpbWVzdGFtcCoIBggBEAEYARoSCgxhY3Rpdml0eVR5cGUqCAYIAhABGAEaEgoKdGltZXN0YW1wKggGCAQQARgB`;
      } else if (userId) {
        // Index: userId + timestamp (desc)
        indexLink = `https://console.firebase.google.com/project/${projectId}/firestore/indexes?create_composite=Clhwcm9qZWN0cy9mYW50YXN5LWxlYWd1ZS1iNTgzZi9kYXRhYmFzZXMvKGRlZmF1bHQpL2NvbGxlY3Rpb25Hcm91cHMvdXNhZ2VMb2dzL2luZGV4ZXMvXxABGhIKCHVzZXJJZCoIBggBEAEYARoSCgp0aW1lc3RhbXAqCAYIAhABGAE`;
      } else if (startDate && endDate) {
        // Index: timestamp range + timestamp (desc) - basic date range
        indexLink = `https://console.firebase.google.com/project/${projectId}/firestore/indexes?create_composite=Clhwcm9qZWN0cy9mYW50YXN5LWxlYWd1ZS1iNTgzZi9kYXRhYmFzZXMvKGRlZmF1bHQpL2NvbGxlY3Rpb25Hcm91cHMvdXNhZ2VMb2dzL2luZGV4ZXMvXxABGhIKCnRpbWVzdGFtcCoIBggBEAEYARoSCgp0aW1lc3RhbXAqCAYIAhABGAE`;
      }
      
      return res.status(400).json({
        success: false,
        error: 'Query requires a composite index. Click the link below to create it.',
        indexRequired: true,
        indexLink: indexLink || `https://console.firebase.google.com/project/${projectId}/firestore/indexes`,
        collectionId: 'usageLogs',
      });
    }
    
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch usage logs',
    });
  }
});

/**
 * @route GET /api/admin/logs/usage/user/:userId
 * @desc Get usage logs for specific user
 */
router.get('/usage/user/:userId', async (req, res) => {
  try {
    const { userId } = req.params;
    const { limit = 100 } = req.query;
    const db = admin.firestore();
    
    const snapshot = await db.collection('usageLogs')
      .where('userId', '==', userId)
      .orderBy('timestamp', 'desc')
      .limit(parseInt(limit, 10))
      .get();
    
    const logs = snapshot.docs.map(doc => {
      const data = doc.data();
      // Convert Firestore Timestamp to ISO string
      let timestamp = data.timestamp;
      if (timestamp && typeof timestamp.toDate === 'function') {
        timestamp = timestamp.toDate().toISOString();
      } else if (timestamp && timestamp.toDate) {
        timestamp = timestamp.toDate().toISOString();
      } else if (timestamp instanceof Date) {
        timestamp = timestamp.toISOString();
      }
      
      return {
        id: doc.id,
        ...data,
        timestamp: timestamp,
      };
    });
    
    res.json({
      success: true,
      data: logs,
      count: logs.length,
    });
  } catch (error) {
    console.error('[ADMIN LOGS] Error fetching user usage logs:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch user usage logs',
    });
  }
});

/**
 * @route GET /api/admin/logs/usage/analytics
 * @desc Get usage logs analytics and insights
 * @note For production: Consider using Firestore aggregation queries or 
 *       scheduled Cloud Functions for better performance with large datasets
 */
router.get('/usage/analytics', async (req, res) => {
  try {
    const { startDate, endDate } = req.query;
    const db = admin.firestore();
    
    let query = db.collection('usageLogs');
    
    // Apply date range filter if provided
    if (startDate && endDate) {
      const start = admin.firestore.Timestamp.fromDate(new Date(startDate));
      const end = admin.firestore.Timestamp.fromDate(new Date(endDate));
      query = query
        .where('timestamp', '>=', start)
        .where('timestamp', '<=', end);
    }
    
    // Limit analytics query to prevent overload - use reasonable default if no date range
    const maxAnalyticsLimit = 5000; // Reduced from 10000
    const analyticsLimit = startDate && endDate ? maxAnalyticsLimit : 1000; // Smaller default
    
    const snapshot = await query.limit(analyticsLimit).get();
    
    const logs = snapshot.docs.map(doc => doc.data());
    
    // Calculate analytics efficiently
    let totalLogs = 0;
    let screenViews = 0;
    let actions = 0;
    let errors = 0;
    let successful = 0;
    let failed = 0;
    
    // Single pass through logs for better performance
    logs.forEach(log => {
      totalLogs++;
      if (log.activityType === 'screen_view') screenViews++;
      else if (log.activityType === 'action') actions++;
      else if (log.activityType === 'error') errors++;
      
      if (log.success === true) successful++;
      else if (log.success === false) failed++;
    });
    
    // Top screens
    const screenCounts = {};
    logs.forEach(log => {
      if (log.screen) {
        screenCounts[log.screen] = (screenCounts[log.screen] || 0) + 1;
      }
    });
    const topScreens = Object.entries(screenCounts)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 10)
      .map(([screen, count]) => ({ screen, count }));
    
    // Top actions
    const actionCounts = {};
    logs.forEach(log => {
      if (log.action) {
        actionCounts[log.action] = (actionCounts[log.action] || 0) + 1;
      }
    });
    const topActions = Object.entries(actionCounts)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 10)
      .map(([action, count]) => ({ action, count }));
    
    // Unique users
    const uniqueUsers = new Set(logs.map(log => log.userId).filter(Boolean));
    
    // Activity by hour
    const hourlyActivity = {};
    logs.forEach(log => {
      if (log.timestamp) {
        let timestamp = log.timestamp;
        if (timestamp && typeof timestamp.toDate === 'function') {
          timestamp = timestamp.toDate();
        } else if (timestamp && timestamp.toDate) {
          timestamp = timestamp.toDate();
        } else if (typeof timestamp === 'string') {
          timestamp = new Date(timestamp);
        }
        if (timestamp instanceof Date) {
          const hour = timestamp.getHours();
          hourlyActivity[hour] = (hourlyActivity[hour] || 0) + 1;
        }
      }
    });
    
    res.json({
      success: true,
      data: {
        summary: {
          totalLogs,
          screenViews,
          actions,
          errors,
          successful,
          failed,
          uniqueUsers: uniqueUsers.size,
        },
        topScreens,
        topActions,
        hourlyActivity,
      },
    });
  } catch (error) {
    console.error('[ADMIN LOGS] Error fetching usage analytics:', error);
    res.status(500).json({
      success: false,
      error: error.message || 'Unable to fetch usage analytics',
    });
  }
});

module.exports = router;


