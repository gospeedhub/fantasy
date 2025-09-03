const express = require('express');
const router = express.Router();
const LeagueService = require('../services/LeagueService');
const UserTeamService = require('../services/UserTeamService');

// Import the serialization function from utils
const { serializeFirestoreData } = require('../utils/serialization');

const leagueService = new LeagueService();
const userTeamService = new UserTeamService();

// Create league
router.post('/create', async (req, res) => {
  try {
    console.log('🔍 Create league request received:', {
      body: req.body,
      user: req.user,
      headers: req.headers
    });
    
    const leagueData = req.body;
    const userId = req.user.uid;
    
    console.log('📝 Processing league creation for user:', userId);
    
    // Validate required fields
    if (!leagueData.name || leagueData.name.trim().length === 0) {
      console.log('❌ Validation failed: League name is required');
      return res.status(400).json({
        success: false,
        error: 'League name is required'
      });
    }

    if (leagueData.name.length > 50) {
      return res.status(400).json({
        success: false,
        error: 'League name must be 50 characters or less'
      });
    }

    if (leagueData.maxParticipants && (leagueData.maxParticipants < 2 || leagueData.maxParticipants > 50)) {
      return res.status(400).json({
        success: false,
        error: 'Maximum participants must be between 2 and 50'
      });
    }
    
    const league = await leagueService.createLeague(leagueData, userId);
    
    console.log('✅ Route: League created successfully, sending response');
    
    // Serialize the league data before sending
    const serializedLeague = serializeFirestoreData(league);
    console.log('📤 Route: Serialized league data:', serializedLeague);
    
    res.json({
      success: true,
      data: serializedLeague,
      message: 'League created successfully'
    });
  } catch (error) {
    console.error('❌ Route: Error creating league:', error);
    console.error('❌ Route: Error stack:', error.stack);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to create league'
    });
  }
});

// Join league by invite code
router.post('/join', async (req, res) => {
  try {
    const { inviteCode } = req.body;
    const userId = req.user.uid;
    
    // Validate invite code
    if (!inviteCode || inviteCode.trim().length === 0) {
      return res.status(400).json({
        success: false,
        error: 'Invite code is required'
      });
    }

    if (inviteCode.length !== 6) {
      return res.status(400).json({
        success: false,
        error: 'Invalid invite code format'
      });
    }
    
    const userData = {
      displayName: req.user.displayName || 'Unknown User',
      photoURL: req.user.photoURL || '',
    };
    
    const league = await leagueService.joinLeagueByCode(inviteCode.toUpperCase(), userId, userData);
    
    // Serialize the league data before sending
    const serializedLeague = serializeFirestoreData(league);
    
    res.json({
      success: true,
      data: serializedLeague,
      message: 'Successfully joined league'
    });
  } catch (error) {
    console.error('Error joining league:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to join league'
    });
  }
});

// Get user's leagues
router.get('/my-leagues', async (req, res) => {
  try {
    const userId = req.user.uid;
    const leagues = await leagueService.getUserLeagues(userId);
    
    // Serialize the leagues data before sending
    const serializedLeagues = leagues.map(league => serializeFirestoreData(league));
    
    res.json({
      success: true,
      data: serializedLeagues
    });
  } catch (error) {
    console.error('Error getting user leagues:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get leagues'
    });
  }
});

// Get league details
router.get('/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    
    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: 'League ID is required'
      });
    }
    
    const leagueDetails = await leagueService.getLeagueDetails(leagueId);
    
    // Serialize the league details before sending
    const serializedLeagueDetails = serializeFirestoreData(leagueDetails);
    
    res.json({
      success: true,
      data: serializedLeagueDetails
    });
  } catch (error) {
    console.error('Error getting league details:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get league details'
    });
  }
});

// Save user team
router.post('/:leagueId/team', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const userId = req.user.uid;
    const teamData = req.body;
    
    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: 'League ID is required'
      });
    }

    if (!teamData) {
      return res.status(400).json({
        success: false,
        error: 'Team data is required'
      });
    }
    
    // Validate team
    const validation = userTeamService.validateTeam(teamData);
    if (!validation.isValid) {
      return res.status(400).json({
        success: false,
        error: 'Invalid team configuration',
        details: validation.errors
      });
    }
    
    const team = await userTeamService.saveUserTeam(userId, leagueId, teamData);
    
    // Serialize the team data before sending
    const serializedTeam = serializeFirestoreData(team);
    
    res.json({
      success: true,
      data: serializedTeam,
      message: 'Team saved successfully'
    });
  } catch (error) {
    console.error('Error saving team:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to save team'
    });
  }
});

// Get user team
router.get('/:leagueId/team', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const userId = req.user.uid;
    
    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: 'League ID is required'
      });
    }
    
    const team = await userTeamService.getUserTeam(userId, leagueId);
    
    // Serialize the team data before sending
    const serializedTeam = team ? serializeFirestoreData(team) : null;
    
    res.json({
      success: true,
      data: serializedTeam
    });
  } catch (error) {
    console.error('Error getting team:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get team'
    });
  }
});

// Get league teams (for admin/owner)
router.get('/:leagueId/teams', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const userId = req.user.uid;
    
    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: 'League ID is required'
      });
    }
    
    // Check if user is league owner or admin
    const leagueDetails = await leagueService.getLeagueDetails(leagueId);
    const userMember = leagueDetails.members.find(member => member.userId === userId);
    
    if (!userMember || (!userMember.isOwner && !userMember.isAdmin)) {
      return res.status(403).json({
        success: false,
        error: 'Access denied. Only league owners and admins can view all teams.'
      });
    }
    
    const teams = await userTeamService.getLeagueTeams(leagueId);
    
    // Serialize the teams data before sending
    const serializedTeams = teams.map(team => serializeFirestoreData(team));
    
    res.json({
      success: true,
      data: serializedTeams
    });
  } catch (error) {
    console.error('Error getting league teams:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to get league teams'
    });
  }
});

// Update league status (owner only)
router.patch('/:leagueId/status', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const { status } = req.body;
    const userId = req.user.uid;
    
    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: 'League ID is required'
      });
    }

    if (!status || !['drafting', 'active', 'completed'].includes(status)) {
      return res.status(400).json({
        success: false,
        error: 'Valid status is required (drafting, active, completed)'
      });
    }
    
    // Check if user is league owner
    const leagueDetails = await leagueService.getLeagueDetails(leagueId);
    const userMember = leagueDetails.members.find(member => member.userId === userId);
    
    if (!userMember || !userMember.isOwner) {
      return res.status(403).json({
        success: false,
        error: 'Access denied. Only league owners can update league status.'
      });
    }
    
    await leagueService.updateLeagueStatus(leagueId, status);
    
    res.json({
      success: true,
      message: 'League status updated successfully'
    });
  } catch (error) {
    console.error('Error updating league status:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to update league status'
    });
  }
});

// Delete league (owner only)
router.delete('/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const userId = req.user.uid;
    
    if (!leagueId) {
      return res.status(400).json({
        success: false,
        error: 'League ID is required'
      });
    }
    
    await leagueService.deleteLeague(leagueId, userId);
    
    res.json({
      success: true,
      message: 'League deleted successfully'
    });
  } catch (error) {
    console.error('Error deleting league:', error);
    res.status(400).json({
      success: false,
      error: error.message || 'Failed to delete league'
    });
  }
});

module.exports = router;
