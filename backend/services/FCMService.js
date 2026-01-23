const admin = require('firebase-admin');

class FCMService {
  constructor() {
    this.db = admin.firestore();
    this.messaging = admin.messaging();
  }

  /**
   * Send notification to a specific user by their FCM token
   * @param {string} fcmToken - User's FCM token
   * @param {string} title - Notification title
   * @param {string} body - Notification body
   * @param {object} data - Additional data payload
   * @param {string} imageUrl - Optional image URL
   */
  async sendNotificationToUser(fcmToken, title, body, data = {}, imageUrl = null) {
    try {
      console.log(`[INFO] FCMService: Sending notification to user with token: ${fcmToken.substring(0, 20)}...`);
      
      const message = {
        token: fcmToken,
        notification: {
          title: title,
          body: body,
          ...(imageUrl && { imageUrl: imageUrl })
        },
        data: {
          ...data,
          timestamp: Date.now().toString()
        },
        android: {
          priority: 'high',
          notification: {
            sound: 'default',
            channelId: 'fantasy_league_default'
          }
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
              badge: 1
            }
          }
        }
      };

      const response = await this.messaging.send(message);
      console.log(`[SUCCESS] FCMService: Successfully sent notification. Message ID: ${response}`);
      
      // Log notification in database
      await this.logNotification(fcmToken, title, body, data, 'success', response);
      
      return {
        success: true,
        messageId: response,
        message: 'Notification sent successfully'
      };
    } catch (error) {
      console.error(`[ERROR] FCMService: Error sending notification:`, error);
      
      // Log failed notification
      await this.logNotification(fcmToken, title, body, data, 'failed', null, error.message);
      
      return {
        success: false,
        error: error.message,
        message: 'Failed to send notification'
      };
    }
  }

  /**
   * Send notification to multiple users by their FCM tokens
   * @param {Array} fcmTokens - Array of FCM tokens
   * @param {string} title - Notification title
   * @param {string} body - Notification body
   * @param {object} data - Additional data payload
   */
  async sendNotificationToMultipleUsers(fcmTokens, title, body, data = {}) {
    try {
      console.log(`[INFO] FCMService: Sending notification to ${fcmTokens.length} users`);
      
      const message = {
        tokens: fcmTokens,
        notification: {
          title: title,
          body: body
        },
        data: {
          ...data,
          timestamp: Date.now().toString()
        },
        android: {
          priority: 'high',
          notification: {
            sound: 'default',
            channelId: 'fantasy_league_default'
          }
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
              badge: 1
            }
          }
        }
      };

      const response = await this.messaging.sendMulticast(message);
      console.log(`[SUCCESS] FCMService: Successfully sent ${response.successCount} notifications, ${response.failureCount} failed`);
      
      // Log batch notification
      await this.logBatchNotification(fcmTokens, title, body, data, response);
      
      return {
        success: true,
        successCount: response.successCount,
        failureCount: response.failureCount,
        responses: response.responses,
        message: `Sent ${response.successCount} notifications successfully`
      };
    } catch (error) {
      console.error(`[ERROR] FCMService: Error sending batch notification:`, error);
      return {
        success: false,
        error: error.message,
        message: 'Failed to send batch notifications'
      };
    }
  }

  /**
   * Send notification to all users subscribed to a topic
   * @param {string} topic - Topic name
   * @param {string} title - Notification title
   * @param {string} body - Notification body
   * @param {object} data - Additional data payload
   */
  async sendNotificationToTopic(topic, title, body, data = {}) {
    try {
      console.log(`[INFO] FCMService: Sending notification to topic: ${topic}`);
      
      const message = {
        topic: topic,
        notification: {
          title: title,
          body: body
        },
        data: {
          ...data,
          timestamp: Date.now().toString()
        },
        android: {
          priority: 'high',
          notification: {
            sound: 'default',
            channelId: 'fantasy_league_default'
          }
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
              badge: 1
            }
          }
        }
      };

      const response = await this.messaging.send(message);
      console.log(`[SUCCESS] FCMService: Successfully sent notification to topic ${topic}. Message ID: ${response}`);
      
      return {
        success: true,
        messageId: response,
        message: `Notification sent to topic ${topic} successfully`
      };
    } catch (error) {
      console.error(`[ERROR] FCMService: Error sending topic notification:`, error);
      return {
        success: false,
        error: error.message,
        message: 'Failed to send topic notification'
      };
    }
  }

  /**
   * Send notification to user by their user ID (looks up FCM token)
   * @param {string} userId - User ID
   * @param {string} title - Notification title
   * @param {string} body - Notification body
   * @param {object} data - Additional data payload
   * @param {number} maxRetries - Maximum number of retries (default: 3)
   * @param {number} retryDelay - Delay between retries in ms (default: 1000)
   */
  async sendNotificationToUserId(userId, title, body, data = {}, maxRetries = 3, retryDelay = 1000) {
    let lastError = null;
    
    for (let attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        console.log(`[DEBUG] FCMService: Looking up FCM token for user: ${userId} (attempt ${attempt}/${maxRetries})`);
        
        // Get user's FCM token from Firestore
        const userDoc = await this.db.collection('users').doc(userId).get();
        if (!userDoc.exists) {
          throw new Error('User not found');
        }
        
        const userData = userDoc.data();
        const fcmToken = userData.fcmToken;
        
        if (!fcmToken) {
          if (attempt < maxRetries) {
            console.log(`[WARNING] FCMService: User ${userId} has no FCM token yet, retrying in ${retryDelay}ms...`);
            await new Promise(resolve => setTimeout(resolve, retryDelay));
            continue;
          } else {
            throw new Error('User has no FCM token after all retries');
          }
        }
        
        console.log(`[SUCCESS] FCMService: Found FCM token for user ${userId}, sending notification...`);
        return await this.sendNotificationToUser(fcmToken, title, body, data);
        
      } catch (error) {
        lastError = error;
        console.error(`[ERROR] FCMService: Attempt ${attempt} failed for user ID ${userId}:`, error.message);
        
        if (attempt < maxRetries) {
          console.log(`🔄 FCMService: Retrying in ${retryDelay}ms...`);
          await new Promise(resolve => setTimeout(resolve, retryDelay));
        }
      }
    }
    
    console.error(`[ERROR] FCMService: All attempts failed for user ID ${userId}`);
    return {
      success: false,
      error: lastError.message,
      message: 'Failed to send notification to user after all retries'
    };
  }

  /**
   * Subscribe user to a topic
   * @param {string} fcmToken - User's FCM token
   * @param {string} topic - Topic name
   */
  async subscribeToTopic(fcmToken, topic) {
    try {
      console.log(`[INFO] FCMService: Subscribing token to topic: ${topic}`);
      
      const response = await this.messaging.subscribeToTopic([fcmToken], topic);
      console.log(`[SUCCESS] FCMService: Successfully subscribed to topic ${topic}`);
      
      return {
        success: true,
        message: `Successfully subscribed to topic ${topic}`
      };
    } catch (error) {
      console.error(`[ERROR] FCMService: Error subscribing to topic:`, error);
      return {
        success: false,
        error: error.message,
        message: 'Failed to subscribe to topic'
      };
    }
  }

  /**
   * Unsubscribe user from a topic
   * @param {string} fcmToken - User's FCM token
   * @param {string} topic - Topic name
   */
  async unsubscribeFromTopic(fcmToken, topic) {
    try {
      console.log(`[INFO] FCMService: Unsubscribing token from topic: ${topic}`);
      
      const response = await this.messaging.unsubscribeFromTopic([fcmToken], topic);
      console.log(`[SUCCESS] FCMService: Successfully unsubscribed from topic ${topic}`);
      
      return {
        success: true,
        message: `Successfully unsubscribed from topic ${topic}`
      };
    } catch (error) {
      console.error(`[ERROR] FCMService: Error unsubscribing from topic:`, error);
      return {
        success: false,
        error: error.message,
        message: 'Failed to unsubscribe from topic'
      };
    }
  }

  /**
   * Log notification in database for analytics
   * @param {string} fcmToken - FCM token
   * @param {string} title - Notification title
   * @param {string} body - Notification body
   * @param {object} data - Data payload
   * @param {string} status - 'success' or 'failed'
   * @param {string} messageId - FCM message ID
   * @param {string} error - Error message if failed
   */
  async logNotification(fcmToken, title, body, data, status, messageId = null, error = null) {
    try {
      const notificationLog = {
        fcmToken: fcmToken.substring(0, 20) + '...', // Truncate for privacy
        title,
        body,
        data,
        status,
        messageId,
        error,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        createdAt: new Date().toISOString()
      };

      await this.db.collection('notification_logs').add(notificationLog);
    } catch (logError) {
      console.error(`[ERROR] FCMService: Error logging notification:`, logError);
    }
  }

  /**
   * Log batch notification in database
   * @param {Array} fcmTokens - Array of FCM tokens
   * @param {string} title - Notification title
   * @param {string} body - Notification body
   * @param {object} data - Data payload
   * @param {object} response - FCM response
   */
  async logBatchNotification(fcmTokens, title, body, data, response) {
    try {
      const batchLog = {
        tokenCount: fcmTokens.length,
        title,
        body,
        data,
        successCount: response.successCount,
        failureCount: response.failureCount,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        createdAt: new Date().toISOString()
      };

      await this.db.collection('notification_batch_logs').add(batchLog);
    } catch (logError) {
      console.error(`[ERROR] FCMService: Error logging batch notification:`, logError);
    }
  }

  /**
   * Get notification statistics
   * @param {number} days - Number of days to look back
   */
  async getNotificationStats(days = 7) {
    try {
      const startDate = new Date();
      startDate.setDate(startDate.getDate() - days);
      
      const logsSnapshot = await this.db.collection('notification_logs')
        .where('timestamp', '>=', startDate)
        .get();
      
      const stats = {
        totalSent: logsSnapshot.size,
        successful: 0,
        failed: 0,
        byDay: {}
      };
      
      logsSnapshot.forEach(doc => {
        const data = doc.data();
        if (data.status === 'success') {
          stats.successful++;
        } else {
          stats.failed++;
        }
        
        const day = data.createdAt.split('T')[0];
        stats.byDay[day] = (stats.byDay[day] || 0) + 1;
      });
      
      return {
        success: true,
        stats,
        message: `Retrieved notification stats for last ${days} days`
      };
    } catch (error) {
      console.error(`[ERROR] FCMService: Error getting notification stats:`, error);
      return {
        success: false,
        error: error.message,
        message: 'Failed to get notification stats'
      };
    }
  }
}

module.exports = FCMService;
