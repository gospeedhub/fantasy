const admin = require('firebase-admin');

class InactivityReminderService {
  constructor() {
    this.db = admin.firestore();
  }

  /**
   * Check for users who have been inactive for 7+ days
   * and send them friendly re-engagement notifications
   */
  async checkInactiveUsers() {
    try {
      console.log('[INFO] [InactivityReminderService] Starting inactive users check...');

      // Calculate timestamp for 7 days ago
      const sevenDaysAgo = admin.firestore.Timestamp.fromDate(new Date(Date.now() - 7 * 24 * 60 * 60 * 1000));

      // Find users who haven't been active for 7+ days
      // Note: Using single where clause to avoid composite index requirement
      const inactiveUsersQuery = await this.db.collection('users')
        .where('lastActiveAt', '<', sevenDaysAgo)
        .get();

      console.log(`[INFO] [InactivityReminderService] Found ${inactiveUsersQuery.docs.length} users with old activity`);

      let remindersSent = 0;
      let remindersSkipped = 0;
      let remindersFailed = 0;

      for (const doc of inactiveUsersQuery.docs) {
        const userId = doc.id;
        const userData = doc.data();

        // Skip users who already received a reminder (client-side filter)
        if (userData.lastInactivityReminderSent !== null) {
          console.log(`[SKIP] [InactivityReminderService] Skipping user ${userId} - reminder already sent`);
          remindersSkipped++;
          continue;
        }

        try {
          // Check if user has FCM token for notifications
          if (!userData.fcmToken) {
            console.log(`[SKIP] [InactivityReminderService] Skipping user ${userId} - no FCM token`);
            remindersSkipped++;
            continue;
          }

          // Check if user has notifications enabled
          if (userData.notificationsEnabled === false) {
            console.log(`[SKIP] [InactivityReminderService] Skipping user ${userId} - notifications disabled`);
            remindersSkipped++;
            continue;
          }

          console.log(`[INFO] [InactivityReminderService] Sending inactivity reminder to user ${userId}`);

          // Send inactivity reminder notification
          await this.sendInactivityReminder(userId, userData);

          // Update user document to mark reminder as sent
          await this.db.collection('users').doc(userId).update({
            lastInactivityReminderSent: admin.firestore.FieldValue.serverTimestamp(),
            inactivityReminderCount: admin.firestore.FieldValue.increment(1)
          });

          remindersSent++;
          console.log(`[SUCCESS] [InactivityReminderService] Inactivity reminder sent to user ${userId}`);

        } catch (error) {
          console.error(`[ERROR] [InactivityReminderService] Error processing user ${userId}:`, error);
          remindersFailed++;
        }
      }

      console.log(`[SUCCESS] [InactivityReminderService] Inactivity check completed:`);
      console.log(`   [INFO] Reminders sent: ${remindersSent}`);
      console.log(`   [INFO] Reminders skipped: ${remindersSkipped}`);
      console.log(`   [INFO] Reminders failed: ${remindersFailed}`);
      console.log(`   [INFO] Total processed: ${inactiveUsersQuery.docs.length}`);

      return {
        success: true,
        remindersSent,
        remindersSkipped,
        remindersFailed,
        totalProcessed: inactiveUsersQuery.docs.length
      };

    } catch (error) {
      console.error('[ERROR] [InactivityReminderService] Error in checkInactiveUsers:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * Send inactivity reminder notification to a specific user
   */
  async sendInactivityReminder(userId, userData) {
    try {
      // Initialize FCM service if not already done
      if (!this.fcmService) {
        const FCMService = require('./FCMService');
        this.fcmService = new FCMService();
      }

      // Prepare notification data
      const notificationData = {
        type: 'inactivity_reminder',
        timestamp: Date.now().toString(),
        userId: userId
      };

      // Send notification with friendly message
      await this.fcmService.sendNotificationToUserId(
        userId,
        '😅 It\'s been a while…',
        '👀 7 days is too long! 💪🔥 Let\'s go back out there and earn those rewards 🎁🏆',
        notificationData
      );

      console.log(`[SUCCESS] [InactivityReminderService] Inactivity reminder notification sent to user ${userId}`);

    } catch (error) {
      console.error(`[ERROR] [InactivityReminderService] Error sending inactivity reminder to user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Update user's last active timestamp
   * Called when user opens the app or performs any activity
   */
  async updateUserActivity(userId) {
    try {
      if (!userId) {
        throw new Error('User ID is required');
      }

      await this.db.collection('users').doc(userId).update({
        lastActiveAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      console.log(`[SUCCESS] [InactivityReminderService] Updated activity for user ${userId}`);

    } catch (error) {
      console.error(`[ERROR] [InactivityReminderService] Error updating activity for user ${userId}:`, error);
      throw error;
    }
  }

  /**
   * Get inactivity reminder statistics
   */
  async getInactivityStats() {
    try {
      console.log('[INFO] [InactivityReminderService] Getting inactivity statistics...');

      // Get total users
      const totalUsersQuery = await this.db.collection('users').get();
      const totalUsers = totalUsersQuery.docs.length;

      // Get users who received inactivity reminders
      const remindedUsersQuery = await this.db.collection('users')
        .where('lastInactivityReminderSent', '!=', null)
        .get();
      const remindedUsers = remindedUsersQuery.docs.length;

      // Get currently inactive users (7+ days)
      const sevenDaysAgo = admin.firestore.Timestamp.fromDate(new Date(Date.now() - 7 * 24 * 60 * 60 * 1000));
      const inactiveUsersQuery = await this.db.collection('users')
        .where('lastActiveAt', '<', sevenDaysAgo)
        .get();
      const inactiveUsers = inactiveUsersQuery.docs.length;

      // Get users who returned after reminder (active within last 24 hours)
      const oneDayAgo = admin.firestore.Timestamp.fromDate(new Date(Date.now() - 24 * 60 * 60 * 1000));
      const returnedUsersQuery = await this.db.collection('users')
        .where('lastInactivityReminderSent', '!=', null)
        .where('lastActiveAt', '>', oneDayAgo)
        .get();
      const returnedUsers = returnedUsersQuery.docs.length;

      const stats = {
        totalUsers,
        remindedUsers,
        inactiveUsers,
        returnedUsers,
        returnRate: remindedUsers > 0 ? ((returnedUsers / remindedUsers) * 100).toFixed(2) : 0,
        lastUpdated: new Date().toISOString()
      };

      console.log('[INFO] [InactivityReminderService] Inactivity statistics:', stats);
      return stats;

    } catch (error) {
      console.error('[ERROR] [InactivityReminderService] Error getting inactivity stats:', error);
      return null;
    }
  }

  /**
   * Clean up old inactivity reminder data
   * Remove reminder flags for users who have been active recently
   */
  async cleanupInactivityData() {
    try {
      console.log('[INFO] [InactivityReminderService] Starting cleanup of inactivity data...');

      // Find users who received reminders but are now active (within last 3 days)
      const threeDaysAgo = admin.firestore.Timestamp.fromDate(new Date(Date.now() - 3 * 24 * 60 * 60 * 1000));
      
      const activeAfterReminderQuery = await this.db.collection('users')
        .where('lastInactivityReminderSent', '!=', null)
        .where('lastActiveAt', '>', threeDaysAgo)
        .get();

      console.log(`[INFO] [InactivityReminderService] Found ${activeAfterReminderQuery.docs.length} users active after reminder`);

      let cleanedUp = 0;
      const batch = this.db.batch();

      for (const doc of activeAfterReminderQuery.docs) {
        // Reset reminder flag for users who returned
        batch.update(doc.ref, {
          lastInactivityReminderSent: admin.firestore.FieldValue.delete(),
          inactivityReminderCount: 0
        });
        cleanedUp++;
      }

      if (cleanedUp > 0) {
        await batch.commit();
        console.log(`[SUCCESS] [InactivityReminderService] Cleanup completed: ${cleanedUp} users reset`);
      } else {
        console.log(`[INFO] [InactivityReminderService] No cleanup needed`);
      }

      return {
        success: true,
        cleanedUp
      };

    } catch (error) {
      console.error('[ERROR] [InactivityReminderService] Error in cleanupInactivityData:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }
}

module.exports = InactivityReminderService;
