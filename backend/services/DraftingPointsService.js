const admin = require('firebase-admin');

class DraftingPointsService {
  constructor() {
    this.db = admin.firestore();
  }

  /**
   * Use drafting points for team building
   * @param {string} userId - User ID
   * @param {number} points - Points to use
   * @param {string} playerId - Player ID being added
   * @param {string} reason - Reason for using points
   * @returns {Promise<Object>} Result object
   */
  async useDraftingPoints(userId, points, playerId, reason = 'Team Building') {
    try {
      console.log(`DraftingPointsService: Using ${points} drafting points for user ${userId}, player ${playerId}`);
      
      // Get current user data
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error('User not found');
      }

      const userData = userDoc.data();
      const availablePoints = userData.draftingPoints - userData.usedDraftingPoints;
      
      // Validate sufficient points
      if (availablePoints < points) {
        throw new Error(`Insufficient drafting points. Available: ${availablePoints}, Required: ${points}`);
      }

      // Update user's used drafting points
      await this.db.collection('users').doc(userId).update({
        usedDraftingPoints: admin.firestore.FieldValue.increment(points),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create drafting transaction record
      await this.createDraftingTransaction(userId, -points, reason, playerId);

      console.log(`DraftingPointsService: Successfully used ${points} drafting points for user ${userId}`);
      
      return {
        success: true,
        remainingPoints: availablePoints - points,
        usedPoints: userData.usedDraftingPoints + points
      };
    } catch (error) {
      console.error(`DraftingPointsService: Error using drafting points:`, error);
      throw error;
    }
  }

  /**
   * Refund drafting points when removing players
   * @param {string} userId - User ID
   * @param {number} points - Points to refund
   * @param {string} playerId - Player ID being removed
   * @param {string} reason - Reason for refund
   * @returns {Promise<Object>} Result object
   */
  async refundDraftingPoints(userId, points, playerId, reason = 'Player Removed') {
    try {
      console.log(`DraftingPointsService: Refunding ${points} drafting points for user ${userId}, player ${playerId}`);
      
      // Get current user data
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error('User not found');
      }

      const userData = userDoc.data();
      
      // Validate refund doesn't exceed used points
      if (userData.usedDraftingPoints < points) {
        throw new Error(`Cannot refund more points than used. Used: ${userData.usedDraftingPoints}, Refund: ${points}`);
      }

      // Update user's used drafting points (decrease)
      await this.db.collection('users').doc(userId).update({
        usedDraftingPoints: admin.firestore.FieldValue.increment(-points),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create drafting transaction record
      await this.createDraftingTransaction(userId, points, reason, playerId);

      console.log(`DraftingPointsService: Successfully refunded ${points} drafting points for user ${userId}`);
      
      // Calculate the correct values after the refund
      const newUsedPoints = userData.usedDraftingPoints - points;
      const newRemainingPoints = userData.draftingPoints - newUsedPoints;
      
      return {
        success: true,
        remainingPoints: newRemainingPoints,
        usedPoints: newUsedPoints
      };
    } catch (error) {
      console.error(`DraftingPointsService: Error refunding drafting points:`, error);
      throw error;
    }
  }

  /**
   * Get user's drafting points status
   * @param {string} userId - User ID
   * @returns {Promise<Object>} Drafting points status
   */
  async getDraftingPointsStatus(userId) {
    try {
      console.log(`DraftingPointsService: Getting drafting points status for user ${userId}`);
      
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error('User not found');
      }

      const userData = userDoc.data();
      const availablePoints = userData.draftingPoints - userData.usedDraftingPoints;
      
      return {
        success: true,
        totalPoints: userData.draftingPoints || 0,
        usedPoints: userData.usedDraftingPoints || 0,
        availablePoints: availablePoints,
        hasReceivedTeamDraftingPoints: userData.hasReceivedTeamDraftingPoints || false
      };
    } catch (error) {
      console.error(`DraftingPointsService: Error getting drafting points status:`, error);
      throw error;
    }
  }

  /**
   * Create drafting transaction record
   * @param {string} userId - User ID
   * @param {number} points - Points (positive for refund, negative for usage)
   * @param {string} reason - Transaction reason
   * @param {string} playerId - Player ID (optional)
   */
  async createDraftingTransaction(userId, points, reason, playerId = null) {
    try {
      const transactionId = this.db.collection('userPointsTransactions').doc().id;
      
      const transactionData = {
        id: transactionId,
        userId: userId,
        source: 'drafting',
        points: points,
        metadata: {
          type: points > 0 ? 'refund' : 'usage',
          reason: reason,
          playerId: playerId,
          source: 'drafting_system'
        },
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await this.db.collection('userPointsTransactions').doc(transactionId).set(transactionData);
      console.log(`DraftingPointsService: Created unified drafting transaction ${transactionId} for user ${userId}`);
    } catch (error) {
      console.error(`DraftingPointsService: Error creating drafting transaction:`, error);
      throw error;
    }
  }

  /**
   * Get user's drafting transaction history
   * @param {string} userId - User ID
   * @param {number} limit - Number of transactions to retrieve
   * @returns {Promise<Array>} Transaction history
   */
  async getDraftingTransactionHistory(userId, limit = 20) {
    try {
      console.log(`DraftingPointsService: Getting transaction history for user ${userId}`);
      
      const transactionsQuery = await this.db
        .collection('userPointsTransactions')
        .where('userId', '==', userId)
        .where('source', '==', 'drafting')
        .orderBy('createdAt', 'desc')
        .limit(limit)
        .get();

      const transactions = [];
      transactionsQuery.forEach(doc => {
        transactions.push({
          id: doc.id,
          ...doc.data(),
          createdAt: doc.data().createdAt?.toDate?.() || new Date()
        });
      });

      return {
        success: true,
        transactions: transactions
      };
    } catch (error) {
      console.error(`DraftingPointsService: Error getting transaction history:`, error);
      throw error;
    }
  }

  /**
   * Award drafting points to user (for new users or bonuses)
   * @param {string} userId - User ID
   * @param {number} points - Points to award
   * @param {string} reason - Reason for award
   * @returns {Promise<Object>} Result object
   */
  async awardDraftingPoints(userId, points, reason = 'Welcome Bonus') {
    try {
      console.log(`DraftingPointsService: Awarding ${points} drafting points to user ${userId}`);
      
      // Get current user data to check current drafting points
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error('User not found');
      }

      const userData = userDoc.data();
      const currentDraftingPoints = userData.draftingPoints || 0;
      const newDraftingPoints = currentDraftingPoints + points;
      
      // Cap drafting points at 50 maximum
      const cappedPoints = Math.min(newDraftingPoints, 50);
      const actualPointsAwarded = cappedPoints - currentDraftingPoints;
      
      if (actualPointsAwarded <= 0) {
        console.log(`DraftingPointsService: User ${userId} already has maximum drafting points (${currentDraftingPoints}/50)`);
        return {
          success: true,
          pointsAwarded: 0,
          message: 'Already at maximum drafting points (50)'
        };
      }
      
      // Update user's total drafting points
      await this.db.collection('users').doc(userId).update({
        draftingPoints: cappedPoints,
        hasReceivedTeamDraftingPoints: true,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create transaction record only if points were actually awarded
      if (actualPointsAwarded > 0) {
        await this.createDraftingTransaction(userId, actualPointsAwarded, reason, null);
      }

      console.log(`DraftingPointsService: Successfully awarded ${actualPointsAwarded} drafting points to user ${userId} (capped at 50)`);
      
      return {
        success: true,
        pointsAwarded: actualPointsAwarded,
        totalDraftingPoints: cappedPoints
      };
    } catch (error) {
      console.error(`DraftingPointsService: Error awarding drafting points:`, error);
      throw error;
    }
  }

  /**
   * Refund drafting points for multiple players in a single transaction
   * @param {string} userId - User ID
   * @param {Array} players - Array of player objects with playerId, playerName, and cost
   * @returns {Promise<Object>} Result object
   */
  async refundAllDraftingPoints(userId, players) {
    try {
      console.log(`DraftingPointsService: Bulk refunding drafting points for user ${userId}, ${players.length} players`);
      
      // Calculate total points to refund
      const totalPointsToRefund = players.reduce((sum, player) => sum + player.cost, 0);
      console.log(`DraftingPointsService: Total points to refund: ${totalPointsToRefund}`);
      
      // Use a transaction to ensure atomicity
      const result = await this.db.runTransaction(async (transaction) => {
        // Get current user data
        const userRef = this.db.collection('users').doc(userId);
        const userDoc = await transaction.get(userRef);
        
        if (!userDoc.exists) {
          throw new Error('User not found');
        }

        const userData = userDoc.data();
        const currentUsedPoints = userData.usedDraftingPoints || 0;
        
        // Validate refund doesn't exceed used points
        console.log(`DraftingPointsService: Current used points: ${currentUsedPoints}, Points to refund: ${totalPointsToRefund}`);
        if (currentUsedPoints < totalPointsToRefund) {
          console.log(`DraftingPointsService: Validation failed - cannot refund more points than used`);
          // If user has no used points, return success without refunding
          if (currentUsedPoints === 0) {
            console.log(`DraftingPointsService: User has no used points, returning success without refund`);
            return {
              success: true,
              totalRefunded: 0,
              remainingPoints: userData.draftingPoints || 50,
              usedPoints: 0
            };
          }
          throw new Error(`Cannot refund more points than used. Used: ${currentUsedPoints}, Refund: ${totalPointsToRefund}`);
        }

        // Calculate new values
        const newUsedPoints = currentUsedPoints - totalPointsToRefund;
        const newRemainingPoints = userData.draftingPoints - newUsedPoints;

        // Update user's used drafting points
        transaction.update(userRef, {
          usedDraftingPoints: newUsedPoints,
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

        // Create transaction records for each player
        for (const player of players) {
          const transactionId = this.db.collection('draftingTransactions').doc().id;
          const transactionData = {
            id: transactionId,
            userId: userId,
            type: 'refund',
            points: player.cost,
            reason: 'Bulk Refund - Team Cleared',
            playerId: player.playerId,
            createdAt: admin.firestore.FieldValue.serverTimestamp()
          };

          transaction.set(this.db.collection('draftingTransactions').doc(transactionId), transactionData);
        }

        return {
          success: true,
          totalRefunded: totalPointsToRefund,
          remainingPoints: newRemainingPoints,
          usedPoints: newUsedPoints
        };
      });

      console.log(`DraftingPointsService: Successfully bulk refunded ${totalPointsToRefund} drafting points for user ${userId}`);
      return result;
      
    } catch (error) {
      console.error(`DraftingPointsService: Error in bulk refund:`, error);
      throw error;
    }
  }

  /**
   * Validate and fix drafting points if they exceed the maximum
   * @param {string} userId - User ID
   * @returns {Promise<Object>} Result object
   */
  async validateAndFixDraftingPoints(userId) {
    try {
      console.log(`DraftingPointsService: Validating drafting points for user ${userId}`);
      
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error('User not found');
      }

      const userData = userDoc.data();
      const currentDraftingPoints = userData.draftingPoints || 0;
      const currentUsedPoints = userData.usedDraftingPoints || 0;
      
      if (currentDraftingPoints > 50) {
        console.log(`DraftingPointsService: User ${userId} has ${currentDraftingPoints} drafting points, capping at 50`);
        
        await this.db.collection('users').doc(userId).update({
          draftingPoints: 50,
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });

        // Create transaction record for the correction
        await this.createDraftingTransaction(userId, 50 - currentDraftingPoints, 'System Correction - Capped at Maximum', null);

        return {
          success: true,
          corrected: true,
          oldPoints: currentDraftingPoints,
          newPoints: 50,
          availablePoints: 50 - currentUsedPoints
        };
      }

      return {
        success: true,
        corrected: false,
        currentPoints: currentDraftingPoints,
        availablePoints: currentDraftingPoints - currentUsedPoints
      };
    } catch (error) {
      console.error(`DraftingPointsService: Error validating drafting points:`, error);
      throw error;
    }
  }
}

module.exports = DraftingPointsService;