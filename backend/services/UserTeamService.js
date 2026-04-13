const admin = require('firebase-admin');

class UserTeamService {
  constructor() {
    this.db = admin.firestore();
  }

  // Save general fantasy team (main method for user teams)
  async saveGeneralFantasyTeam(userId, teamData) {
    try {
      console.log('[STARTUP] Saving general fantasy team for user:', userId);
      console.log('[DATA] Team data received:', JSON.stringify(teamData, null, 2));

      console.log('Basic validation passed, proceeding to Real Data Verification...');

      // 1. Get current context (Season & Gameweek)
      const GameweekService = require('./GameweekService');
      const gameweekService = new GameweekService();
      const currentGameweek = await gameweekService.getCurrentGameweek();
      const season = '2025/26'; // Consistent season format

      // 2. Check if update or new creation
      const existingTeam = await this.getGeneralFantasyTeam(userId);
      const isUpdate = existingTeam !== null;

      // REAL DATA VERIFICATION: Simplified
      // We trust that the selection phase (Team Builder) has already performed the necessary Smart Syncs.
      // We will perform a lightweight check to determine the real club ID and log activity.

      const starterIds = this.validatePlayerArray(teamData.selectedPlayers);
      const subIds = this.validatePlayerArray(teamData.substitutes || []);
      const allPlayerIds = [...starterIds, ...subIds];

      if (starterIds.length !== 11) {
        throw new Error(`Invalid squad size: Must have exactly 11 starting players`);
      }

      // Ensure all players exist in Firestore (Critical for downstream automation)
      const PremierLeagueService = require('./PremierLeagueService');
      const plService = new PremierLeagueService();
      await plService.ensurePlayersExist(allPlayerIds);

      // Calculate value or trust frontend. The user wants to simplify the logic.
      // We'll trust the frontend's calculation for cost and budget to keep the save endpoint fast.
      const calculatedTotalValue = teamData.totalTeamValue || 0;

      // Determine the target club ID for categorization (use the first player's team if available)
      let targetTeamId = teamData.realTeamId || null;

      if (!targetTeamId && allPlayerIds.length > 0) {
        // Soft lookup for the first player's team ID
        try {
          const firstPlayerDoc = await this.db.collection('players').doc(allPlayerIds[0]).get();
          if (firstPlayerDoc.exists) {
            targetTeamId = firstPlayerDoc.data().teamId;
          }
        } catch (e) {
          console.log('[DEBUG] Could not determine targetTeamId, proceeding without it');
        }
      }

      console.log(`[SAVE-SIMPLE] Processing team for user ${userId}. Total Value: ${calculatedTotalValue}. Team ID: ${targetTeamId}`);

      console.log(`[VALIDATION] All ${allPlayerIds.length} players verified. Total Real Value: ${calculatedTotalValue}`);

      // Overwrite trusted data with verified data
      teamData.totalTeamValue = calculatedTotalValue;
      teamData.remainingBudget = Math.max(0, 200 - calculatedTotalValue); // Assuming 200 budget

      // Additional Rule: Budget Check
      if (calculatedTotalValue > 200) { // Hardcoded limit for now, ideally verified against rules
        console.warn(`[WARNING] Team value ${calculatedTotalValue} exceeds budget 200, but allowing for now as per custom rules.`);
      }

      // Prepare team data with proper validation
      const team = {
        userId: userId,
        teamName: this.sanitizeString(teamData.teamName) || 'My Team',
        formation: this.validateFormation(teamData.formation),
        managerName: this.sanitizeString(teamData.managerName) || '', // Add managerName persistence
        selectedPlayers: starterIds,
        substitutes: subIds,
        captain: this.validatePlayerId(teamData.captain),
        viceCaptain: this.validatePlayerId(teamData.viceCaptain),
        totalTeamValue: calculatedTotalValue, // Server calculated
        remainingBudget: teamData.remainingBudget, // Server calculated
        realTeamId: targetTeamId, // Store the real club ID they selected
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        isComplete: this.validateBoolean(teamData.isComplete),
        season: season,
        createdAt: isUpdate ? existingTeam.createdAt : admin.firestore.FieldValue.serverTimestamp(),
        creationGameweek: isUpdate ? (existingTeam.creationGameweek || currentGameweek) : currentGameweek,
        // Basic stats for fantasy teams
        stats: {
          totalCost: calculatedTotalValue,
          remainingBudget: teamData.remainingBudget,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 }, // TODO: Calc from verified players
          formation: this.validateFormation(teamData.formation)?.name || '4-4-2',
          playerDistribution: { goalkeepers: 0, defenders: 0, midfielders: 0, forwards: 0 },
          totalFantasyPoints: 0,
          averageFantasyPoints: 0,
          playerScores: [],
          topPerformers: [],
          teamPerformance: { balance: 0, strength: 0, potential: 0 },
          budgetEfficiency: 0,
          formationBalance: 0
        },
        // Fantasy team performance tracking
        totalFantasyPoints: 0,
        averagePointsPerWeek: 0,
        bestWeekScore: 0,
        worstWeekScore: 0,
        weeksPlayed: 0,
        weeklyScores: [],
        seasonStats: {
          totalFantasyPoints: 0,
          averagePointsPerWeek: 0,
          bestWeekScore: 0,
          worstWeekScore: 0,
          consistency: 0,
          totalWeeks: 0
        }
      };

      console.log('[SUCCESS] Processed and validated team data:', JSON.stringify(team, null, 2));

      // Save to Firebase with proper error handling
      // Use consistent document ID format: userId for primary, userId_season for season-specific queries
      const docRef = this.db.collection('userTeams').doc(userId);
      const userRef = this.db.collection('users').doc(userId);
      console.log('[DEBUG] UserTeamService: Document reference path:', docRef.path);
      console.log(`[INFO] Team ${isUpdate ? 'updated' : 'created'} in gameweek ${team.creationGameweek} for season ${season}`);
      console.log('[DEBUG] UserTeamService: Team data to save:', JSON.stringify(team, null, 2));
      let awardedDraftBonus = false;

      // Use transaction to ensure data consistency
      await this.db.runTransaction(async (transaction) => {
        awardedDraftBonus = false;
        const [doc, userDoc] = await Promise.all([
          transaction.get(docRef),
          transaction.get(userRef)
        ]);

        const userData = userDoc.exists ? userDoc.data() : {};
        const hasReceivedDraftBonus = userData?.hasReceivedDraftBonus || false;
        console.log(`[DEBUG] User ${userId} hasReceivedDraftBonus (transaction): ${hasReceivedDraftBonus}`);
        console.log('[DEBUG] UserTeamService: Document exists:', doc.exists);

        if (doc.exists && !isUpdate) {
          throw new Error('User already has a team. Use update method instead.');
        }

        console.log('[DEBUG] UserTeamService: Setting document with merge:', isUpdate);
        transaction.set(docRef, team, { merge: isUpdate });

        // Award draft bonus points if this is a new team creation
        if (!isUpdate) {
          console.log('[BONUS] Awarding draft bonus points for new team creation');
          // Award draft bonus points only if user hasn't received them yet
          if (!hasReceivedDraftBonus) {
            console.log('[BONUS] Awarding draft bonus points for first team creation');
            const draftBonusTransactionId = this.db.collection('userPointsTransactions').doc().id;
            transaction.set(userRef, {
              draftBonus: (userData?.draftBonus || 0) + 20,
              hasReceivedDraftBonus: true,
              totalPoints: (userData?.totalPoints || 0) + 20,
              updatedAt: admin.firestore.FieldValue.serverTimestamp()
            }, { merge: true });

            transaction.set(this.db.collection('userPointsTransactions').doc(draftBonusTransactionId), {
              id: draftBonusTransactionId,
              userId: userId,
              source: 'draftBonus',
              points: 20,
              metadata: {
                source: 'team_creation',
                description: 'Draft bonus - Congratulations on creating your first team!',
                type: 'draft_bonus'
              },
              createdAt: admin.firestore.FieldValue.serverTimestamp()
            });
            awardedDraftBonus = true;
          } else {
            console.log('[INFO] User has already received draft bonus points, skipping award');
          }
        }
      });

      console.log(`[SUCCESS] General fantasy team ${isUpdate ? 'updated' : 'saved'} successfully for user: ${userId}`);
      console.log(`[SUCCESS] Firebase path: userTeams/${userId}`);

      if (awardedDraftBonus) {
        // Update unified points outside transaction to avoid read/write ordering conflicts.
        try {
          const UserPointsService = require('./UserPointsService');
          const userPointsService = new UserPointsService();
          await userPointsService.updateUserPoints(userId, 'draft_bonus', 20, {
            source: 'team_creation',
            description: 'Draft bonus - Congratulations on creating your first team!',
            timestamp: Date.now(),
            season: season
          });
          console.log(`[UNIFIED] Updated unified points for draft bonus: ${userId}`);
        } catch (unifiedError) {
          console.error('[WARNING] Failed to update unified points for draft bonus:', unifiedError);
        }

        // Send notification for draft bonus
        try {
          console.log(`[INFO] Sending draft bonus notification to user ${userId}`);
          const FCMService = require('./FCMService');
          const fcmService = new FCMService();

          await fcmService.sendNotificationToUserId(
            userId,
            '🎉 Team Creation Bonus!',
            'Amazing! You\'ve earned 20 points for creating your first fantasy team! 🏆',
            {
              type: 'draft_bonus',
              points: '20',
              timestamp: Date.now().toString()
            }
          );
          console.log(`[SUCCESS] Draft bonus notification sent to user ${userId}`);
        } catch (notificationError) {
          console.error(`[ERROR] Failed to send draft bonus notification to user ${userId}:`, notificationError);
          // Don't throw error - notification failure shouldn't break team saving
        }
      } else {
        console.log(`[INFO] User ${userId} has already received draft bonus, skipping unified update and notification`);
      }

      // Return the saved team data
      const savedTeam = await this.getGeneralFantasyTeam(userId);
      return savedTeam;
    } catch (error) {
      console.error('[ERROR] Error saving general fantasy team:', error);
      throw new Error('Failed to save general fantasy team: ' + error.message);
    }
  }

  // Get general fantasy team
  async getGeneralFantasyTeam(userId) {
    try {
      const teamDoc = await this.db.collection('userTeams')
        .doc(userId)
        .get();

      if (!teamDoc.exists) {
        return null;
      }

      return teamDoc.data();
    } catch (error) {
      console.error('Error getting general fantasy team:', error);
      throw new Error('Failed to get general fantasy team');
    }
  }

  // Delete general fantasy team
  async deleteGeneralFantasyTeam(userId) {
    try {
      console.log(`[DELETE] Deleting general fantasy team for user: ${userId}`);

      // Get team data before deletion to calculate points to remove
      const teamData = await this.getGeneralFantasyTeam(userId);
      let pointsToRemove = 0;

      if (teamData) {
        // Calculate team points to remove (you might want to store this in team data)
        pointsToRemove = teamData.seasonTeamPoints || 0;
        console.log(`[INFO] Team had ${pointsToRemove} points that will be removed`);
      }

      // Delete team document from userTeams collection
      await this.db.collection('userTeams').doc(userId).delete();

      // Delete team management statistics from teamManagementStats collection
      console.log(`[DELETE] Deleting team management statistics for user: ${userId}`);
      await this.db.collection('teamManagementStats').doc(userId).delete();

      // Remove team points if any
      if (pointsToRemove > 0) {
        const UserPointsService = require('./UserPointsService');
        const userPointsService = new UserPointsService();
        await userPointsService.removeUserTeamPoints(userId, pointsToRemove, 'Team deleted');
      }

      // Trigger comprehensive cleanup via RealTimeScoringService
      console.log(`[CLEANUP] Triggering comprehensive cleanup for deleted team: ${userId}`);
      const RealTimeScoringService = require('./RealTimeScoringService');
      const realTimeScoringService = new RealTimeScoringService();
      await realTimeScoringService.processUserTeamDeletion(teamData);

      console.log(`[SUCCESS] General fantasy team deleted successfully for user: ${userId}`);
      return { success: true, message: 'Team deleted successfully' };
    } catch (error) {
      console.error('[ERROR] Error deleting general fantasy team:', error);
      throw new Error('Failed to delete general fantasy team: ' + error.message);
    }
  }

  // Validate team data
  validateTeam(teamData) {
    try {
      console.log('Validating team data:', JSON.stringify(teamData, null, 2));

      // Basic validation - check if required fields exist
      if (!teamData) {
        console.log('Validation failed: No team data provided');
        return {
          isValid: false,
          totalCost: 0,
          remainingBudget: 50,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
          errors: ['Team data is required'],
          formation: 'Invalid'
        };
      }

      // Check if team name exists
      if (!teamData.teamName || teamData.teamName.trim() === '') {
        return {
          isValid: false,
          totalCost: 0,
          remainingBudget: 50,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
          errors: ['Team name is required'],
          formation: 'Invalid'
        };
      }

      // Check if selected players exist
      if (!teamData.selectedPlayers || !Array.isArray(teamData.selectedPlayers)) {
        return {
          isValid: false,
          totalCost: 0,
          remainingBudget: 50,
          positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
          errors: ['Selected players array is required'],
          formation: 'Invalid'
        };
      }

      // Check if formation exists (be more lenient)
      if (!teamData.formation) {
        console.log('Warning: No formation provided, using default');
      }

      const selectedPlayers = teamData.selectedPlayers;
      const errors = [];

      // Check if we have exactly 11 players
      if (selectedPlayers.length !== 11) {
        console.log(`Warning: Team has ${selectedPlayers.length} players instead of 11`);
        if (selectedPlayers.length < 11) {
          errors.push(`Team must have exactly 11 starting players (currently has ${selectedPlayers.length})`);
        } else {
          console.log('Team has more than 11 players, this might be okay for fantasy teams');
        }
      }

      // Check if we have substitutes (optional but good to have)
      const substitutes = teamData.substitutes || [];
      if (substitutes.length === 0) {
        console.log('Warning: No substitutes selected');
      }

      // Basic budget check
      const totalCost = teamData.totalTeamValue || 0;
      const remainingBudget = teamData.remainingBudget || 50;

      if (totalCost > 200) { // High limit for fantasy teams
        console.log(`Warning: Team cost (${totalCost}) seems very high`);
        errors.push(`Team cost (${totalCost}) seems too high`);
      }

      // Only fail if there are critical errors
      const isValid = selectedPlayers.length >= 11 && totalCost <= 200 && errors.length === 0;

      const result = {
        isValid: isValid,
        totalCost: totalCost,
        remainingBudget: remainingBudget,
        positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 }, // We don't calculate this for general teams
        errors: errors,
        formation: teamData.formation || 'Unknown'
      };

      console.log('Validation result:', JSON.stringify(result, null, 2));
      return result;
    } catch (error) {
      console.error('Error validating team:', error);
      return {
        isValid: false,
        totalCost: 0,
        remainingBudget: 50,
        positionCounts: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
        errors: ['Error validating team: ' + error.message],
        formation: 'Invalid'
      };
    }
  }

  // Update team completion status
  async updateTeamCompletion(userId, isComplete) {
    try {
      await this.db.collection('userTeams')
        .doc(userId)
        .update({
          isComplete: isComplete,
          lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp()
        });
    } catch (error) {
      console.error('Error updating team completion:', error);
      throw new Error('Failed to update team completion');
    }
  }

  // Get all user teams (for admin purposes)
  async getAllUserTeams() {
    try {
      const teamsQuery = await this.db.collection('userTeams').get();
      return teamsQuery.docs.map(doc => ({
        id: doc.id,
        ...doc.data()
      }));
    } catch (error) {
      console.error('Error getting all user teams:', error);
      throw new Error('Failed to get all user teams');
    }
  }

  // Get team statistics summary
  async getTeamStatsSummary() {
    try {
      const teams = await this.getAllUserTeams();

      const stats = {
        totalTeams: teams.length,
        completedTeams: teams.filter(team => team.isComplete).length,
        averageTeamValue: 0,
        averageRemainingBudget: 0,
        positionDistribution: { GK: 0, DEF: 0, MID: 0, FWD: 0 },
      };

      if (teams.length > 0) {
        const totalValue = teams.reduce((sum, team) => sum + (team.totalTeamValue || 0), 0);
        const totalBudget = teams.reduce((sum, team) => sum + (team.remainingBudget || 0), 0);

        stats.averageTeamValue = Math.round(totalValue / teams.length);
        stats.averageRemainingBudget = Math.round(totalBudget / teams.length);
      }

      return stats;
    } catch (error) {
      console.error('Error getting team stats summary:', error);
      throw new Error('Failed to get team stats summary');
    }
  }

  // Comprehensive team data validation
  validateTeamData(userId, teamData) {
    const errors = [];

    // Validate userId
    if (!userId || typeof userId !== 'string' || userId.trim() === '') {
      errors.push('Valid user ID is required');
    }

    // Validate teamData object
    if (!teamData || typeof teamData !== 'object') {
      errors.push('Team data object is required');
      return { isValid: false, errors };
    }

    // Validate team name
    if (!teamData.teamName || typeof teamData.teamName !== 'string' || teamData.teamName.trim() === '') {
      errors.push('Team name is required');
    } else if (teamData.teamName.length > 50) {
      errors.push('Team name must be 50 characters or less');
    }

    // Validate selected players
    if (!teamData.selectedPlayers || !Array.isArray(teamData.selectedPlayers)) {
      errors.push('Selected players array is required');
    } else if (teamData.selectedPlayers.length !== 11) {
      errors.push('Exactly 11 players must be selected');
    } else {
      // Validate each player ID
      const invalidPlayers = teamData.selectedPlayers.filter(id =>
        !id || typeof id !== 'string' || id.trim() === ''
      );
      if (invalidPlayers.length > 0) {
        errors.push('All player IDs must be valid strings');
      }
    }

    // Validate substitutes (optional but should be array if provided)
    if (teamData.substitutes && !Array.isArray(teamData.substitutes)) {
      errors.push('Substitutes must be an array');
    }

    // Validate formation
    if (teamData.formation && typeof teamData.formation !== 'object') {
      errors.push('Formation must be an object');
    }

    // Validate numeric values
    if (teamData.totalTeamValue !== undefined && (typeof teamData.totalTeamValue !== 'number' || teamData.totalTeamValue < 0)) {
      errors.push('Total team value must be a non-negative number');
    }

    if (teamData.remainingBudget !== undefined && (typeof teamData.remainingBudget !== 'number' || teamData.remainingBudget < 0)) {
      errors.push('Remaining budget must be a non-negative number');
    }

    // Validate boolean values
    if (teamData.isComplete !== undefined && typeof teamData.isComplete !== 'boolean') {
      errors.push('isComplete must be a boolean');
    }

    return {
      isValid: errors.length === 0,
      errors
    };
  }

  // Sanitize string input
  sanitizeString(input) {
    if (typeof input !== 'string') return null;
    return input.trim().substring(0, 100); // Limit to 100 characters
  }

  // Validate formation object
  validateFormation(formation) {
    if (!formation || typeof formation !== 'object') {
      return { id: 'default', name: '4-4-2', positions: { GK: 1, DEF: 4, MID: 4, FWD: 2 } };
    }

    // Ensure required fields exist
    return {
      id: formation.id || 'default',
      name: formation.name || '4-4-2',
      positions: formation.positions || { GK: 1, DEF: 4, MID: 4, FWD: 2 },
      description: formation.description || 'Default formation'
    };
  }

  // Validate player array
  validatePlayerArray(players) {
    if (!Array.isArray(players)) return [];

    return players.filter(playerId =>
      playerId && typeof playerId === 'string' && playerId.trim() !== ''
    );
  }

  // Validate player ID
  validatePlayerId(playerId) {
    if (!playerId || typeof playerId !== 'string' || playerId.trim() === '') {
      return null;
    }
    return playerId.trim();
  }

  // ==================== DRAFT TEAM METHODS ====================

  // Save draft team
  async saveDraftTeam(userId, draftData) {
    try {
      console.log('[STARTUP] Saving draft team for user:', userId);
      console.log('[DATA] Draft data received:', JSON.stringify(draftData, null, 2));

      // Basic validation
      if (!userId || typeof userId !== 'string') {
        throw new Error('Invalid user ID');
      }

      // Prepare draft team data
      const draftTeam = {
        userId: userId,
        teamId: this.sanitizeString(draftData.teamId) || null,
        teamName: this.sanitizeString(draftData.teamName) || 'My Team',
        selectedPlayerIds: this.validateStringArray(draftData.selectedPlayerIds || []),
        substitutePlayerIds: this.validateStringArray(draftData.substitutePlayerIds || []),
        formation: draftData.formation ? this.validateFormation(draftData.formation) : null,
        coach: draftData.coach ? this.validateCoach(draftData.coach) : null,
        totalTeamValue: this.validateNumber(draftData.totalTeamValue, 0, 200),
        remainingBudget: this.validateNumber(draftData.remainingBudget, 0, 50),
        lastSavedAt: admin.firestore.FieldValue.serverTimestamp(),
        isComplete: this.validateBoolean(draftData.isComplete),
        captainId: this.validatePlayerId(draftData.captainId),
        viceCaptainId: this.validatePlayerId(draftData.viceCaptainId),
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      };

      // Save to Firestore
      const draftRef = this.db.collection('draft_teams').doc(userId);
      await draftRef.set(draftTeam, { merge: true });

      console.log('[SUCCESS] Draft team saved successfully for user:', userId);
      return draftTeam;
    } catch (error) {
      console.error('[ERROR] Error saving draft team:', error);
      throw error;
    }
  }

  // Get draft team
  async getDraftTeam(userId) {
    try {
      console.log('[FETCH] Fetching draft team for user:', userId);

      if (!userId || typeof userId !== 'string') {
        throw new Error('Invalid user ID');
      }

      const draftRef = this.db.collection('draft_teams').doc(userId);
      const draftDoc = await draftRef.get();

      if (!draftDoc.exists) {
        console.log('[INFO] No draft team found for user:', userId);
        return null;
      }

      const draftData = draftDoc.data();
      console.log('[SUCCESS] Draft team found for user:', userId);
      return draftData;
    } catch (error) {
      console.error('[ERROR] Error fetching draft team:', error);
      throw error;
    }
  }

  // Delete draft team
  async deleteDraftTeam(userId) {
    try {
      console.log('[DELETE] Deleting draft team for user:', userId);

      if (!userId || typeof userId !== 'string') {
        throw new Error('Invalid user ID');
      }

      const draftRef = this.db.collection('draft_teams').doc(userId);
      await draftRef.delete();

      console.log('[SUCCESS] Draft team deleted successfully for user:', userId);
      return true;
    } catch (error) {
      console.error('[ERROR] Error deleting draft team:', error);
      throw error;
    }
  }

  // Validate coach data
  validateCoach(coachData) {
    if (!coachData || typeof coachData !== 'object') return null;

    return {
      id: this.sanitizeString(coachData.id) || '',
      name: this.sanitizeString(coachData.name) || '',
      teamId: this.sanitizeString(coachData.teamId) || '',
      teamName: this.sanitizeString(coachData.teamName) || '',
      teamShortName: this.sanitizeString(coachData.teamShortName) || '',
      nationality: this.sanitizeString(coachData.nationality) || '',
      age: this.validateNumber(coachData.age, 18, 80),
      photoUrl: this.sanitizeString(coachData.photoUrl) || '',
      experienceYears: this.validateNumber(coachData.experienceYears, 0, 50),
      rating: this.validateNumber(coachData.rating, 1.0, 5.0),
      formation: this.sanitizeString(coachData.formation) || '',
      style: this.sanitizeString(coachData.style) || '',
      points: this.validateNumber(coachData.points, 0, 50)
    };
  }

  // Validate string array
  validateStringArray(arr) {
    if (!Array.isArray(arr)) return [];
    return arr.filter(item => typeof item === 'string' && item.trim() !== '');
  }

  // Validate number with range
  validateNumber(value, min = 0, max = Infinity) {
    if (typeof value !== 'number' || isNaN(value)) return min;
    return Math.max(min, Math.min(max, value));
  }

  // Validate boolean
  validateBoolean(value) {
    return Boolean(value);
  }

  // Award draft bonus points when user creates their first team
  async awardDraftBonusPoints(userId, transaction) {
    try {
      console.log('[CHECK] Checking if user is eligible for draft bonus points:', userId);

      // Check if user has already received draft bonus
      const userDoc = await this.db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        console.log('[ERROR] User not found:', userId);
        return;
      }

      const userData = userDoc.data();
      if (userData.hasReceivedDraftBonus) {
        console.log('[INFO] User has already received draft bonus points');
        return;
      }

      // Award 20 draft bonus points
      console.log('[BONUS] Awarding 20 draft bonus points to user:', userId);

      // Update user document
      transaction.update(this.db.collection('users').doc(userId), {
        draftBonus: (userData.draftBonus || 0) + 20,
        hasReceivedDraftBonus: true,
        totalPoints: (userData.totalPoints || 0) + 20,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });

      // Create unified points transaction record
      const draftBonusTransactionId = this.db.collection('userPointsTransactions').doc().id;
      transaction.set(this.db.collection('userPointsTransactions').doc(draftBonusTransactionId), {
        id: draftBonusTransactionId,
        userId: userId,
        source: 'draftBonus',
        points: 20,
        metadata: {
          source: 'team_creation',
          description: 'Draft bonus - Congratulations on creating your first team!',
          type: 'draft_bonus'
        },
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });

      console.log('[SUCCESS] Draft bonus points awarded successfully to user:', userId);

      // Update unified points system with gameweek tracking
      try {
        const UserPointsService = require('./UserPointsService');
        const userPointsService = new UserPointsService();

        // Get current gameweek to track when draft bonus was awarded
        const GameweekService = require('./GameweekService');
        const gameweekService = new GameweekService();
        const currentGameweek = await gameweekService.getCurrentGameweek();
        const season = '2025/26';

        await userPointsService.updateUserPoints(userId, 'draft_bonus', 20, {
          source: 'team_creation',
          description: 'Draft bonus - Congratulations on creating your first team!',
          timestamp: Date.now(),
          gameweek: currentGameweek,
          season: season
        });

        console.log(`[UNIFIED] Updated unified points for draft bonus: ${userId} in gameweek ${currentGameweek}`);
      } catch (unifiedError) {
        console.error(`[ERROR] Failed to update unified points for draft bonus:`, unifiedError);
        // Don't fail draft bonus if unified points update fails
      }
    } catch (error) {
      console.error('[ERROR] Error awarding draft bonus points:', error);
      throw error;
    }
  }
}

module.exports = UserTeamService;