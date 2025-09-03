const admin = require('firebase-admin');
const { v4: uuidv4 } = require('uuid');

class LeagueService {
  constructor() {
    this.db = admin.firestore();
  }

  // Generate unique invite code
  generateInviteCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    let result = '';
    for (let i = 0; i < 6; i++) {
      result += chars.charAt(Math.floor(Math.random() * chars.length));
    }
    return result;
  }

  // Create new league
  async createLeague(leagueData, userId) {
    try {
      console.log('🏗️  LeagueService: Creating league with data:', leagueData);
      console.log('👤 LeagueService: User ID:', userId);
      
      const leagueId = uuidv4();
      const inviteCode = this.generateInviteCode();
      
      console.log('🆔 LeagueService: Generated league ID:', leagueId);
      console.log('🔑 LeagueService: Generated invite code:', inviteCode);
      
      const league = {
        id: leagueId,
        name: leagueData.name,
        description: leagueData.description || '',
        isPublic: leagueData.isPublic,
        inviteCode: inviteCode,
        maxParticipants: leagueData.maxParticipants || 20,
        currentParticipants: 1,
        status: 'drafting',
        season: '2024/25',
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        createdBy: userId,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        settings: {
          allowTransfers: true,
          transferDeadline: null,
          scoringSystem: 'standard',
          formationRules: {
            minDefenders: 3,
            maxDefenders: 5,
            minMidfielders: 3,
            maxMidfielders: 6,
            minForwards: 1,
            maxForwards: 3,
          },
          budgetRules: {
            totalBudget: 50,
            positionCosts: {
              GK: 1,
              DEF: 2,
              MID: 3,
              FWD: 5,
            }
          }
        }
      };

      // Create league document
      console.log('💾 LeagueService: Saving league to Firestore...');
      await this.db.collection('leagues').doc(leagueId).set(league);
      console.log('✅ LeagueService: League saved successfully');
      
      // Add creator as league member
      console.log('👥 LeagueService: Adding creator as league member...');
      await this.addLeagueMember(leagueId, userId, 'owner');
      console.log('✅ LeagueService: Creator added as member successfully');
      
      console.log('🎉 LeagueService: League creation completed successfully');
      return league;
    } catch (error) {
      console.error('❌ LeagueService: Error creating league:', error);
      console.error('❌ LeagueService: Error stack:', error.stack);
      throw new Error('Failed to create league');
    }
  }

  // Join league by invite code
  async joinLeagueByCode(inviteCode, userId, userData) {
    try {
      const leagueQuery = await this.db.collection('leagues')
        .where('inviteCode', '==', inviteCode)
        .where('status', '==', 'drafting')
        .limit(1)
        .get();

      if (leagueQuery.empty) {
        throw new Error('Invalid invite code or league is not accepting members');
      }

      const leagueDoc = leagueQuery.docs[0];
      const league = leagueDoc.data();

      // Check if user is already a member
      const existingMember = await this.db.collection('leagueMembers')
        .doc(league.id)
        .collection('members')
        .doc(userId)
        .get();

      if (existingMember.exists) {
        throw new Error('You are already a member of this league');
      }

      // Check if league is full
      if (league.currentParticipants >= league.maxParticipants) {
        throw new Error('League is full');
      }

      // Add user as member
      await this.addLeagueMember(league.id, userId, 'member', userData);

      // Update league participant count
      await this.db.collection('leagues').doc(league.id).update({
        currentParticipants: admin.firestore.FieldValue.increment(1)
      });

      return league;
    } catch (error) {
      console.error('Error joining league:', error);
      throw error;
    }
  }

  // Add league member
  async addLeagueMember(leagueId, userId, role, userData = null) {
    try {
      const member = {
        leagueId: leagueId,
        userId: userId,
        displayName: userData?.displayName || 'Unknown User',
        photoURL: userData?.photoURL || '',
        joinedAt: admin.firestore.FieldValue.serverTimestamp(),
        role: role,
        status: 'active',
        teamName: userData?.displayName ? `${userData.displayName}'s Team` : 'My Team',
        totalPoints: 0,
        rank: 0,
        lastActiveAt: admin.firestore.FieldValue.serverTimestamp(),
      };

      await this.db.collection('leagueMembers')
        .doc(leagueId)
        .collection('members')
        .doc(userId)
        .set(member);

      return member;
    } catch (error) {
      console.error('Error adding league member:', error);
      throw new Error('Failed to add league member');
    }
  }

  // Get user's leagues
  async getUserLeagues(userId) {
    try {
      const memberQuery = await this.db.collectionGroup('members')
        .where('userId', '==', userId)
        .where('status', '==', 'active')
        .get();

      const leagueIds = memberQuery.docs.map(doc => doc.data().leagueId);
      
      if (leagueIds.length === 0) return [];

      const leaguesQuery = await this.db.collection('leagues')
        .where(admin.firestore.FieldPath.documentId(), 'in', leagueIds)
        .get();

      return leaguesQuery.docs.map(doc => doc.data());
    } catch (error) {
      console.error('Error getting user leagues:', error);
      throw new Error('Failed to get user leagues');
    }
  }

  // Get league details with members
  async getLeagueDetails(leagueId) {
    try {
      const leagueDoc = await this.db.collection('leagues').doc(leagueId).get();
      if (!leagueDoc.exists) {
        throw new Error('League not found');
      }

      const league = leagueDoc.data();
      
      // Get members
      const membersQuery = await this.db.collection('leagueMembers')
        .doc(leagueId)
        .collection('members')
        .where('status', '==', 'active')
        .orderBy('totalPoints', 'desc')
        .get();

      const members = membersQuery.docs.map(doc => doc.data());

      return {
        ...league,
        members: members
      };
    } catch (error) {
      console.error('Error getting league details:', error);
      throw error;
    }
  }

  // Update league status
  async updateLeagueStatus(leagueId, status) {
    try {
      await this.db.collection('leagues').doc(leagueId).update({
        status: status,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    } catch (error) {
      console.error('Error updating league status:', error);
      throw new Error('Failed to update league status');
    }
  }

  // Delete league (only by owner)
  async deleteLeague(leagueId, userId) {
    try {
      const leagueDoc = await this.db.collection('leagues').doc(leagueId).get();
      if (!leagueDoc.exists) {
        throw new Error('League not found');
      }

      const league = leagueDoc.data();
      if (league.createdBy !== userId) {
        throw new Error('Only the league owner can delete the league');
      }

      // Delete league members
      const membersQuery = await this.db.collection('leagueMembers')
        .doc(leagueId)
        .collection('members')
        .get();

      const batch = this.db.batch();
      membersQuery.docs.forEach(doc => {
        batch.delete(doc.ref);
      });

      // Delete league
      batch.delete(this.db.collection('leagues').doc(leagueId));

      await batch.commit();
    } catch (error) {
      console.error('Error deleting league:', error);
      throw error;
    }
  }
}

module.exports = LeagueService;
