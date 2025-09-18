const admin = require('firebase-admin');

class UserAccountService {
  constructor() {
    this.db = admin.firestore();
    this.storage = admin.storage();
  }

  // Delete all user data from Firestore and Firebase Auth
  async deleteUserAccount(userId) {
    try {
      console.log(`[DELETE]  UserAccountService: Starting account deletion for user ${userId}`);
      
      // Get user data first to check what needs to be deleted
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw new Error('User document not found');
      }
      
      const userData = userDoc.data();
      console.log(`📋 UserAccountService: User data found:`, {
        email: userData.email,
        displayName: userData.displayName,
        inviteCode: userData.inviteCode,
        totalReferrals: userData.totalReferrals
      });

      // Delete all user-related data in parallel
      await Promise.all([
        this.deleteUserDocument(userId),
        this.deleteUserReferrals(userId),
        this.deleteUserInviteCodes(userId),
        this.deleteUserReferralHierarchy(userId),
        this.deleteUserPointsTransactions(userId),
        this.deleteUserTeams(userId),
        this.deleteUserLeagueMemberships(userId),
        this.deleteUserProfilePicture(userData.photoURL),
        this.deleteUserLeagues(userId),
        this.deleteUserPredictions(userId)
      ]);

      // Delete Firebase Auth user (this should be done last)
      await admin.auth().deleteUser(userId);
      console.log(`[SUCCESS] UserAccountService: Successfully deleted Firebase Auth user ${userId}`);

      return {
        success: true,
        message: 'Account and all associated data deleted successfully',
        deletedCollections: [
          'users',
          'referrals', 
          'inviteCodes',
          'referralHierarchy',
          'pointsTransactions',
          'userTeams',
          'leagueMembers',
          'leagues (owned)',
          'predictions'
        ]
      };

    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting user account ${userId}:`, error);
      throw new Error(`Failed to delete user account: ${error.message}`);
    }
  }

  // Delete user document from users collection
  async deleteUserDocument(userId) {
    try {
      await this.db.collection('users').doc(userId).delete();
      console.log(`[SUCCESS] UserAccountService: Deleted user document for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting user document:`, error);
      throw error;
    }
  }

  // Delete all referrals where user is referrer or referred
  async deleteUserReferrals(userId) {
    try {
      const referralsQuery = this.db.collection('referrals')
        .where('referrerId', '==', userId);
      
      const referredQuery = this.db.collection('referrals')
        .where('referredUserId', '==', userId);

      const [referralsSnapshot, referredSnapshot] = await Promise.all([
        referralsQuery.get(),
        referredQuery.get()
      ]);

      const deletePromises = [];
      
      // Delete referrals where user is the referrer
      referralsSnapshot.forEach(doc => {
        deletePromises.push(doc.ref.delete());
      });

      // Delete referrals where user was referred
      referredSnapshot.forEach(doc => {
        deletePromises.push(doc.ref.delete());
      });

      await Promise.all(deletePromises);
      console.log(`[SUCCESS] UserAccountService: Deleted ${deletePromises.length} referral records for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting referrals:`, error);
      throw error;
    }
  }

  // Delete user's invite codes
  async deleteUserInviteCodes(userId) {
    try {
      const inviteCodesQuery = this.db.collection('inviteCodes')
        .where('userId', '==', userId);
      
      const snapshot = await inviteCodesQuery.get();
      const deletePromises = snapshot.docs.map(doc => doc.ref.delete());
      
      await Promise.all(deletePromises);
      console.log(`[SUCCESS] UserAccountService: Deleted ${deletePromises.length} invite codes for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting invite codes:`, error);
      throw error;
    }
  }

  // Delete user's referral hierarchy
  async deleteUserReferralHierarchy(userId) {
    try {
      await this.db.collection('referralHierarchy').doc(userId).delete();
      console.log(`[SUCCESS] UserAccountService: Deleted referral hierarchy for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting referral hierarchy:`, error);
      throw error;
    }
  }

  // Delete user's points transactions
  async deleteUserPointsTransactions(userId) {
    try {
      const transactionsQuery = this.db.collection('pointsTransactions')
        .where('userId', '==', userId);
      
      const snapshot = await transactionsQuery.get();
      const deletePromises = snapshot.docs.map(doc => doc.ref.delete());
      
      await Promise.all(deletePromises);
      console.log(`[SUCCESS] UserAccountService: Deleted ${deletePromises.length} points transactions for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting points transactions:`, error);
      throw error;
    }
  }

  // Delete user's teams
  async deleteUserTeams(userId) {
    try {
      const teamsQuery = this.db.collection('userTeams')
        .where('userId', '==', userId);
      
      const snapshot = await teamsQuery.get();
      const deletePromises = snapshot.docs.map(doc => doc.ref.delete());
      
      await Promise.all(deletePromises);
      console.log(`[SUCCESS] UserAccountService: Deleted ${deletePromises.length} user teams for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting user teams:`, error);
      throw error;
    }
  }

  // Delete user's league memberships
  async deleteUserLeagueMemberships(userId) {
    try {
      const membershipsQuery = this.db.collection('leagueMembers')
        .where('userId', '==', userId);
      
      const snapshot = await membershipsQuery.get();
      const deletePromises = snapshot.docs.map(doc => doc.ref.delete());
      
      await Promise.all(deletePromises);
      console.log(`[SUCCESS] UserAccountService: Deleted ${deletePromises.length} league memberships for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting league memberships:`, error);
      throw error;
    }
  }

  // Delete user's profile picture from storage
  async deleteUserProfilePicture(photoURL) {
    try {
      if (!photoURL) {
        console.log(`[INFO]  UserAccountService: No profile picture to delete`);
        return;
      }

      // Extract the storage path from the photoURL
      const urlParts = photoURL.split('/');
      const fileName = urlParts[urlParts.length - 1];
      const storagePath = `profile_pictures/${fileName}`;

      const storageRef = this.storage.bucket().file(storagePath);
      await storageRef.delete();
      console.log(`[SUCCESS] UserAccountService: Deleted profile picture: ${storagePath}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting profile picture:`, error);
      // Don't throw error for profile picture deletion failure
      console.log(`[WARNING]  UserAccountService: Continuing without profile picture deletion`);
    }
  }

  // Delete leagues owned by user
  async deleteUserLeagues(userId) {
    try {
      const leaguesQuery = this.db.collection('leagues')
        .where('createdBy', '==', userId);
      
      const snapshot = await leaguesQuery.get();
      const deletePromises = snapshot.docs.map(doc => doc.ref.delete());
      
      await Promise.all(deletePromises);
      console.log(`[SUCCESS] UserAccountService: Deleted ${deletePromises.length} leagues owned by ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting user leagues:`, error);
      throw error;
    }
  }

  // Delete user's predictions
  async deleteUserPredictions(userId) {
    try {
      const predictionsQuery = this.db.collection('predictions')
        .where('userId', '==', userId);
      
      const snapshot = await predictionsQuery.get();
      const deletePromises = snapshot.docs.map(doc => doc.ref.delete());
      
      await Promise.all(deletePromises);
      console.log(`[SUCCESS] UserAccountService: Deleted ${deletePromises.length} predictions for ${userId}`);
    } catch (error) {
      console.error(`[ERROR] UserAccountService: Error deleting predictions:`, error);
      throw error;
    }
  }
}

module.exports = UserAccountService;
