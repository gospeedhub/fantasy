const admin = require('firebase-admin');

class DraftReminderService {
  constructor() {
    this.db = admin.firestore();
    this.fcmService = null; // Will be initialized when needed
  }

  /**
   * Check for incomplete draft teams and send reminder notifications
   * This method is called by the cron job every 15 minutes
   */
  async checkIncompleteDrafts() {
    try {
      console.log('🕐 [DraftReminderService] Starting draft reminder check...');

      // Calculate timestamp for 15 minutes ago (production frequency)
      const fifteenMinutesAgo = admin.firestore.Timestamp.fromDate(new Date(Date.now() - 15 * 60 * 1000));
      console.log('🕐 [DraftReminderService] Checking for drafts older than:', fifteenMinutesAgo.toDate().toISOString());

      // Query only incomplete draft teams to avoid fetching all documents
      // This significantly reduces reads (fetching 500 incomplete vs 10,000 total)
      const incompleteDraftsQuery = await this.db.collection('draft_teams')
        .where('isComplete', '==', false)
        .get();

      console.log(`[DEBUG] [DraftReminderService] Found ${incompleteDraftsQuery.docs.length} incomplete draft teams to check`);

      let remindersSent = 0;
      let remindersSkipped = 0;
      let remindersFiltered = 0;

      for (const doc of incompleteDraftsQuery.docs) {
        const userId = doc.id;
        const draftData = doc.data();

        console.log(`[DEBUG] [DraftReminderService] Processing incomplete draft for user ${userId}:`);
        console.log(`   - Players: ${draftData.selectedPlayerIds?.length || 0}`);
        console.log(`   - Last saved: ${draftData.lastSavedAt?.toDate?.()?.toISOString() || 'Unknown'}`);


        try {
          // Check if the draft is older than 15 minutes
          if (draftData.lastSavedAt && draftData.lastSavedAt.toDate() < fifteenMinutesAgo.toDate()) {
            const playerCount = draftData.selectedPlayerIds ? draftData.selectedPlayerIds.length : 0;

            // Check if we already sent a reminder recently (within last 30 minutes)
            const lastReminderSent = draftData.lastReminderSent;
            const thirtyMinutesAgo = new Date(Date.now() - 30 * 60 * 1000);

            if (lastReminderSent && lastReminderSent.toDate() > thirtyMinutesAgo) {
              console.log(`[SKIP] [DraftReminderService] Skipping user ${userId} - reminder already sent recently`);
              remindersFiltered++;
              continue;
            }

            // Only send reminders for incomplete teams (1-10 players, not 0 or 11)
            if (playerCount > 0 && playerCount < 11) {
              console.log(`[INFO] [DraftReminderService] Sending reminder to user ${userId} (${playerCount} players - incomplete team)`);

              await this.sendReminderNotification(userId, draftData);
              remindersSent++;
            } else if (playerCount === 0) {
              console.log(`[SKIP] [DraftReminderService] Skipping user ${userId} - no players selected`);
              remindersSkipped++;
            } else if (playerCount === 11) {
              console.log(`[SUCCESS] [DraftReminderService] Skipping user ${userId} - team is complete (11 players)`);
              remindersSkipped++;
            } else {
              console.log(`[WARNING] [DraftReminderService] Skipping user ${userId} - invalid player count: ${playerCount}`);
              remindersSkipped++;
            }
          } else {
            console.log(`[SKIP] [DraftReminderService] Skipping user ${userId} - draft too recent`);
            remindersFiltered++;
          }
        } catch (error) {
          console.error(`[ERROR] [DraftReminderService] Error processing user ${userId}:`, error);
        }
      }

      console.log(`[SUCCESS] [DraftReminderService] Reminder check completed:`);
      console.log(`   [INFO] Reminders sent: ${remindersSent}`);
      console.log(`   [SKIP] Reminders skipped: ${remindersSkipped}`);
      console.log(`   🕐 Reminders filtered (too recent): ${remindersFiltered}`);
      console.log(`   [INFO] Total processed: ${incompleteDraftsQuery.docs.length}`);

    } catch (error) {
      console.error('[ERROR] [DraftReminderService] Error in checkIncompleteDrafts:', error);
    }
  }

  /**
   * Send reminder notification to a specific user
   * @param {string} userId - User ID
   * @param {object} draftData - Draft team data
   */
  async sendReminderNotification(userId, draftData) {
    try {
      // Initialize FCM service if not already done
      if (!this.fcmService) {
        const FCMService = require('./FCMService');
        this.fcmService = new FCMService();
      }

      // Prepare notification data (all values must be strings for FCM)
      const notificationData = {
        type: 'draft_reminder',
        action: 'complete_team',
        teamName: draftData.teamName || 'Your Team',
        playerCount: (draftData.selectedPlayerIds ? draftData.selectedPlayerIds.length : 0).toString(),
        timestamp: Date.now().toString()
      };

      // Send notification
      await this.fcmService.sendNotificationToUserId(
        userId,
        '🚨 Your Fantasy Team Needs You!',
        '⚽ Complete your fantasy squad to compete for amazing prizes, rewards and glory! 🏆👏',
        notificationData
      );

      console.log(`[SUCCESS] [DraftReminderService] Reminder notification sent to user ${userId}`);

      // Optional: Update draft data to track reminder sent
      await this.updateReminderSent(userId);

    } catch (error) {
      console.error(`[ERROR] [DraftReminderService] Error sending reminder to user ${userId}:`, error);
    }
  }

  /**
   * Update draft data to track that reminder was sent
   * This helps prevent duplicate reminders
   * @param {string} userId - User ID
   */
  async updateReminderSent(userId) {
    try {
      const draftRef = this.db.collection('draft_teams').doc(userId);
      await draftRef.update({
        lastReminderSent: admin.firestore.FieldValue.serverTimestamp(),
        reminderCount: admin.firestore.FieldValue.increment(1)
      });

      console.log(`[INFO] [DraftReminderService] Updated reminder tracking for user ${userId}`);
    } catch (error) {
      console.error(`[ERROR] [DraftReminderService] Error updating reminder tracking for user ${userId}:`, error);
    }
  }

  /**
   * Get statistics about draft reminders
   * Useful for monitoring and analytics
   */
  async getReminderStats() {
    try {
      console.log('[INFO] [DraftReminderService] Getting reminder statistics...');

      // Get all incomplete drafts
      const incompleteDrafts = await this.db.collection('draft_teams')
        .where('isComplete', '==', false)
        .get();

      // Get drafts that have received reminders
      const remindedDrafts = await this.db.collection('draft_teams')
        .where('isComplete', '==', false)
        .where('lastReminderSent', '>', new Date(0))
        .get();

      const stats = {
        totalIncompleteDrafts: incompleteDrafts.docs.length,
        draftsWithReminders: remindedDrafts.docs.length,
        draftsWithoutReminders: incompleteDrafts.docs.length - remindedDrafts.docs.length,
        timestamp: new Date().toISOString()
      };

      console.log('[INFO] [DraftReminderService] Reminder statistics:', stats);
      return stats;

    } catch (error) {
      console.error('[ERROR] [DraftReminderService] Error getting reminder stats:', error);
      return null;
    }
  }

  /**
   * Clean up old draft data
   * Remove draft teams that are older than 7 days and incomplete
   */
  async cleanupOldDrafts() {
    try {
      console.log('[INFO] [DraftReminderService] Starting cleanup of old drafts...');

      const sevenDaysAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);

      const oldDraftsQuery = await this.db.collection('draft_teams')
        .where('isComplete', '==', false)
        .where('lastSavedAt', '<', sevenDaysAgo)
        .get();

      console.log(`[INFO] [DraftReminderService] Found ${oldDraftsQuery.docs.length} old drafts to clean up`);

      let cleanedUp = 0;
      for (const doc of oldDraftsQuery.docs) {
        try {
          await doc.ref.delete();
          cleanedUp++;
          console.log(`[DELETE] [DraftReminderService] Cleaned up old draft for user: ${doc.id}`);
        } catch (error) {
          console.error(`[ERROR] [DraftReminderService] Error cleaning up draft for user ${doc.id}:`, error);
        }
      }

      console.log(`[SUCCESS] [DraftReminderService] Cleanup completed: ${cleanedUp} drafts removed`);

    } catch (error) {
      console.error('[ERROR] [DraftReminderService] Error in cleanupOldDrafts:', error);
    }
  }
}

module.exports = DraftReminderService;
