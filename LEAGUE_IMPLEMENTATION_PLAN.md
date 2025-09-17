# 🏆 Fantasy League Implementation Plan

## 📋 Executive Summary

This document outlines the comprehensive implementation plan for enhancing the Fantasy League application with:
1. **League Management System** (Create/Join Public/Private Leagues)
2. **Enhanced Team Draft System** with new point cost rules
3. **Database Integration** for leagues and teams
4. **Frontend & Backend Implementation**

## 🎯 Current State Analysis

### [SUCCESS] **What's Already Implemented:**
- **Team Controller**: Advanced team management with points system (1000 base budget)
- **Player Models**: Complete Premier League player data structure
- **Scoring System**: Unified points system with position-based multipliers
- **Formation System**: Formation validation and management
- **League Onboarding**: Basic league join/create UI
- **Firestore Integration**: User management and referral system
- **Backend Services**: Premier League API integration

### [REFRESHING] **What Needs Enhancement:**
- **League Database Schema**: Missing proper league collections
- **Team Draft Flow**: Needs integration with league system
- **Point Cost Rules**: Update to new 50-point system with position-based costs
- **League Management**: Complete CRUD operations for leagues

## 🏗️ Implementation Plan

### **Phase 1: Database Schema & Models**

#### 1.1 Enhanced Firestore Collections

```javascript
// 1. leagues collection
leagues/{leagueId}
{
  id: string,
  name: string,
  description: string,
  isPublic: boolean,
  inviteCode: string,           // Unique 6-character code
  maxParticipants: number,      // Default: 20
  currentParticipants: number,
  status: string,              // "drafting", "active", "completed"
  season: string,              // "2024/25"
  createdAt: timestamp,
  createdBy: string,           // User ID
  updatedAt: timestamp,
  settings: {
    allowTransfers: boolean,
    transferDeadline: timestamp,
    scoringSystem: string,     // "standard", "custom"
    formationRules: object,
    budgetRules: object
  }
}

// 2. leagueMembers collection
leagueMembers/{leagueId}/{userId}
{
  leagueId: string,
  userId: string,
  displayName: string,
  photoURL: string,
  joinedAt: timestamp,
  role: string,                // "owner", "admin", "member"
  status: string,              // "active", "inactive", "banned"
  teamName: string,            // User's team name in this league
  totalPoints: number,         // Points earned in this league
  rank: number,                // Current rank in league
  lastActiveAt: timestamp
}

// 3. userTeams collection
userTeams/{userId}/{leagueId}
{
  userId: string,
  leagueId: string,
  teamName: string,
  formation: object,           // Selected formation
  selectedPlayers: array,      // Array of player IDs in starting XI
  substitutes: array,          // Array of player IDs on bench
  captain: string,             // Captain player ID
  viceCaptain: string,         // Vice-captain player ID
  totalTeamValue: number,      // Total points spent
  remainingBudget: number,     // Remaining points (50 - spent)
  lastUpdatedAt: timestamp,
  isComplete: boolean          // Whether team is fully drafted
}

// 4. leagueStandings collection
leagueStandings/{leagueId}
{
  leagueId: string,
  season: string,
  standings: array,            // Array of member standings
  lastUpdatedAt: timestamp,
  gameweek: number
}
```

#### 1.2 New Dart Models

```dart
// lib/models/league_model.dart
class League {
  final String id;
  final String name;
  final String description;
  final bool isPublic;
  final String inviteCode;
  final int maxParticipants;
  final int currentParticipants;
  final String status;
  final String season;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;
  final LeagueSettings settings;

  const League({
    required this.id,
    required this.name,
    required this.description,
    required this.isPublic,
    required this.inviteCode,
    required this.maxParticipants,
    required this.currentParticipants,
    required this.status,
    required this.season,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    required this.settings,
  });

  factory League.fromJson(Map<String, dynamic> json) {
    return League(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      isPublic: json['isPublic'] as bool,
      inviteCode: json['inviteCode'] as String,
      maxParticipants: json['maxParticipants'] as int,
      currentParticipants: json['currentParticipants'] as int,
      status: json['status'] as String,
      season: json['season'] as String,
      createdAt: (json['createdAt'] as Timestamp).toDate(),
      createdBy: json['createdBy'] as String,
      updatedAt: (json['updatedAt'] as Timestamp).toDate(),
      settings: LeagueSettings.fromJson(json['settings']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'isPublic': isPublic,
      'inviteCode': inviteCode,
      'maxParticipants': maxParticipants,
      'currentParticipants': currentParticipants,
      'status': status,
      'season': season,
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
      'updatedAt': Timestamp.fromDate(updatedAt),
      'settings': settings.toJson(),
    };
  }
}
```

### **Phase 2: Enhanced Point Cost System**

#### 2.1 Update Scoring System Model

```dart
// lib/models/scoring_system_model.dart (Updated)
class ScoringSystem {
  // New point cost system
  static const int leagueBudget = 50; // New league budget
  static const int maxTeamSize = 11;
  static const int maxSubstitutes = 6;
  static const int totalMaxTeamSize = maxTeamSize + maxSubstitutes;
  
  // Position-based point costs
  static const Map<String, int> positionCosts = {
    'GK': 1,    // Goalkeepers: 1 point
    'DEF': 2,   // Defenders: 2 points
    'MID': 3,   // Midfielders: 3 points
    'FWD': 5,   // Forwards: 5 points
  };

  // Get cost for player position
  static int getPlayerCost(String position) {
    return positionCosts[position] ?? 1;
  }

  // Calculate total team cost
  static int calculateTeamCost(List<PremierLeaguePlayer> players) {
    return players.fold(0, (sum, player) => sum + getPlayerCost(player.position));
  }

  // Check if can add player to team
  static bool canAddPlayerToTeam({
    required List<PremierLeaguePlayer> currentTeam,
    required PremierLeaguePlayer newPlayer,
    required int remainingBudget,
  }) {
    final newPlayerCost = getPlayerCost(newPlayer.position);
    return remainingBudget >= newPlayerCost;
  }

  // Validate team formation with new cost system
  static bool isValidTeamFormation({
    required List<PremierLeaguePlayer> selectedPlayers,
    required int remainingBudget,
  }) {
    // Check if we have exactly 11 players
    if (selectedPlayers.length != maxTeamSize) return false;
    
    // Check if budget is sufficient
    final totalCost = calculateTeamCost(selectedPlayers);
    if (totalCost > leagueBudget) return false;
    
    // Check formation validity
    final gkCount = selectedPlayers.where((p) => p.position == 'GK').length;
    final defCount = selectedPlayers.where((p) => p.position == 'DEF').length;
    final midCount = selectedPlayers.where((p) => p.position == 'MID').length;
    final fwdCount = selectedPlayers.where((p) => p.position == 'FWD').length;
    
    return isValidFormation(
      goalkeeperCount: gkCount,
      defenderCount: defCount,
      midfielderCount: midCount,
      forwardCount: fwdCount,
    );
  }
}
```

#### 2.2 Update Team Controller

```dart
// lib/controllers/team_controller.dart (Updated)
class TeamController extends GetxController {
  // Update budget to new league system
  static const int totalBudget = ScoringSystem.leagueBudget; // 50 points

  // Updated budget calculations
  int get usedBudget => selected.fold(0, (sum, p) => sum + ScoringSystem.getPlayerCost(p.position));
  int get remainingBudget => (totalBudget - usedBudget).clamp(0, totalBudget);

  // Updated add player method
  void addPlayer(PremierLeaguePlayer player) {
    if (isInTeam(player.id) || isInSubstitutes(player.id)) return;
    
    // Check if we already have 11 players in starting XI
    if (selected.length >= ScoringSystem.maxTeamSize) {
      Get.snackbar(
        'Starting XI Full', 
        'You can only have ${ScoringSystem.maxTeamSize} players in your starting lineup.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }
    
    // Check budget using new cost system
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    if (remainingBudget < playerCost) {
      Get.snackbar(
        'Budget Limit', 
        'Adding ${player.name} (${playerCost} points) exceeds your remaining budget.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }
    
    selected.add(player);
    
    Get.snackbar(
      'Player Added', 
      '${player.name} (${playerCost} points) added to your starting XI!',
      duration: const Duration(seconds: 3),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }
}
```

### **Phase 3: Backend Implementation**

#### 3.1 League Service

```javascript
// backend/services/LeagueService.js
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
    const leagueId = uuidv4();
    const inviteCode = this.generateInviteCode();
    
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
    await this.db.collection('leagues').doc(leagueId).set(league);
    
    // Add creator as league member
    await this.addLeagueMember(leagueId, userId, 'owner');
    
    return league;
  }

  // Join league by invite code
  async joinLeagueByCode(inviteCode, userId, userData) {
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
  }
}

module.exports = LeagueService;
```

#### 3.2 Backend API Routes

```javascript
// backend/routes/league.js
const express = require('express');
const router = express.Router();
const LeagueService = require('../services/LeagueService');
const UserTeamService = require('../services/UserTeamService');
const auth = require('../middleware/auth');

const leagueService = new LeagueService();
const userTeamService = new UserTeamService();

// Create league
router.post('/create', auth, async (req, res) => {
  try {
    const leagueData = req.body;
    const userId = req.user.uid;
    
    const league = await leagueService.createLeague(leagueData, userId);
    
    res.json({
      success: true,
      data: league,
      message: 'League created successfully'
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Join league by invite code
router.post('/join', auth, async (req, res) => {
  try {
    const { inviteCode } = req.body;
    const userId = req.user.uid;
    const userData = {
      displayName: req.user.displayName,
      photoURL: req.user.photoURL,
    };
    
    const league = await leagueService.joinLeagueByCode(inviteCode, userId, userData);
    
    res.json({
      success: true,
      data: league,
      message: 'Successfully joined league'
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Get user's leagues
router.get('/my-leagues', auth, async (req, res) => {
  try {
    const userId = req.user.uid;
    const leagues = await leagueService.getUserLeagues(userId);
    
    res.json({
      success: true,
      data: leagues
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;
```

### **Phase 4: Frontend Implementation**

#### 4.1 League Service (Frontend)

```dart
// lib/services/league_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/league_model.dart';
import '../models/league_member_model.dart';
import '../models/user_team_model.dart';
import '../utils/network_config.dart';

class LeagueService {
  static const String _baseUrl = '/api/league';
  
  // Create league
  Future<League> createLeague({
    required String name,
    required String description,
    required bool isPublic,
    int maxParticipants = 20,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/create'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'description': description,
          'isPublic': isPublic,
          'maxParticipants': maxParticipants,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return League.fromJson(data['data']);
        }
      }
      
      throw Exception('Failed to create league');
    } catch (e) {
      throw Exception('Failed to create league: $e');
    }
  }

  // Join league by invite code
  Future<League> joinLeagueByCode(String inviteCode) async {
    try {
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/join'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'inviteCode': inviteCode}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return League.fromJson(data['data']);
        }
      }
      
      throw Exception('Failed to join league');
    } catch (e) {
      throw Exception('Failed to join league: $e');
    }
  }

  // Get user's leagues
  Future<List<League>> getUserLeagues() async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/my-leagues'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return (data['data'] as List)
              .map((league) => League.fromJson(league))
              .toList();
        }
      }
      
      throw Exception('Failed to fetch leagues');
    } catch (e) {
      throw Exception('Failed to fetch leagues: $e');
    }
  }
}
```

#### 4.2 League Controller

```dart
// lib/controllers/league_controller.dart
import 'package:get/get.dart';
import '../models/league_model.dart';
import '../models/league_member_model.dart';
import '../models/user_team_model.dart';
import '../services/league_service.dart';

class LeagueController extends GetxController {
  final LeagueService _leagueService = LeagueService();
  
  final RxList<League> userLeagues = <League>[].obs;
  final Rx<League?> currentLeague = Rx<League?>(null);
  final Rx<UserTeam?> currentTeam = Rx<UserTeam?>(null);
  final RxBool isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadUserLeagues();
  }

  // Load user's leagues
  Future<void> loadUserLeagues() async {
    try {
      isLoading.value = true;
      final leagues = await _leagueService.getUserLeagues();
      userLeagues.assignAll(leagues);
    } catch (e) {
      Get.snackbar('Error', 'Failed to load leagues: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Create new league
  Future<void> createLeague({
    required String name,
    required String description,
    required bool isPublic,
    int maxParticipants = 20,
  }) async {
    try {
      isLoading.value = true;
      final league = await _leagueService.createLeague(
        name: name,
        description: description,
        isPublic: isPublic,
        maxParticipants: maxParticipants,
      );
      
      userLeagues.add(league);
      currentLeague.value = league;
      
      Get.snackbar('Success', 'League created successfully!');
    } catch (e) {
      Get.snackbar('Error', 'Failed to create league: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Join league by invite code
  Future<void> joinLeagueByCode(String inviteCode) async {
    try {
      isLoading.value = true;
      final league = await _leagueService.joinLeagueByCode(inviteCode);
      
      userLeagues.add(league);
      currentLeague.value = league;
      
      Get.snackbar('Success', 'Successfully joined league!');
    } catch (e) {
      Get.snackbar('Error', 'Failed to join league: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
```

### **Phase 5: New Screens Implementation**

#### 5.1 League Creation Screen

```dart
// lib/screens/league/league_creation_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/league_controller.dart';
import '../../theme/theme.dart';

class LeagueCreationScreen extends StatefulWidget {
  const LeagueCreationScreen({super.key});

  @override
  State<LeagueCreationScreen> createState() => _LeagueCreationScreenState();
}

class _LeagueCreationScreenState extends State<LeagueCreationScreen> {
  final LeagueController _leagueController = Get.find<LeagueController>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  bool _isPublic = true;
  int _maxParticipants = 20;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create League'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Create Your League',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'League Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description (Optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            
            SwitchListTile(
              title: const Text('Public League'),
              subtitle: const Text('Anyone can join with the invite code'),
              value: _isPublic,
              onChanged: (value) => setState(() => _isPublic = value),
            ),
            
            const SizedBox(height: 16),
            
            DropdownButtonFormField<int>(
              value: _maxParticipants,
              decoration: const InputDecoration(
                labelText: 'Maximum Participants',
                border: OutlineInputBorder(),
              ),
              items: [10, 15, 20, 25, 30].map((count) {
                return DropdownMenuItem(
                  value: count,
                  child: Text('$count players'),
                );
              }).toList(),
              onChanged: (value) => setState(() => _maxParticipants = value!),
            ),
            
            const Spacer(),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _createLeague,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Create League'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _createLeague() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      Get.snackbar('Error', 'Please enter a league name');
      return;
    }

    _leagueController.createLeague(
      name: name,
      description: _descriptionController.text.trim(),
      isPublic: _isPublic,
      maxParticipants: _maxParticipants,
    );
  }
}
```

#### 5.2 League Team Draft Screen

```dart
// lib/screens/fantasy/league_team_draft_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/team_controller.dart';
import '../../controllers/league_controller.dart';
import '../../models/scoring_system_model.dart';
import '../../theme/theme.dart';

class LeagueTeamDraftScreen extends StatefulWidget {
  final String leagueId;
  
  const LeagueTeamDraftScreen({
    super.key,
    required this.leagueId,
  });

  @override
  State<LeagueTeamDraftScreen> createState() => _LeagueTeamDraftScreenState();
}

class _LeagueTeamDraftScreenState extends State<LeagueTeamDraftScreen> {
  final TeamController _teamController = Get.find<TeamController>();
  final LeagueController _leagueController = Get.find<LeagueController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Draft Your Team'),
        actions: [
          TextButton(
            onPressed: _saveTeam,
            child: const Text('Save Team'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Budget and formation info
          _BudgetInfoCard(),
          
          // Team builder
          Expanded(
            child: _TeamBuilderSection(),
          ),
          
          // Action buttons
          _ActionButtons(),
        ],
      ),
    );
  }

  Widget _BudgetInfoCard() {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Budget: ${_teamController.remainingBudgetDisplay}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _teamController.budgetStatusColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _teamController.budgetStatus,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _teamController.usedBudgetPercent,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                _teamController.budgetStatusColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Formation: ${_teamController.formationDisplay}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _TeamBuilderSection() {
    return const EnhancedTeamBuilderScreen();
  }

  Widget _ActionButtons() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _clearTeam,
              child: const Text('Clear Team'),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: _saveTeam,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Team'),
            ),
          ),
        ],
      ),
    );
  }

  void _clearTeam() {
    _teamController.clearAllTeamData();
    Get.snackbar('Team Cleared', 'Your team has been reset');
  }

  void _saveTeam() {
    if (!_teamController.isFormationComplete) {
      Get.snackbar('Incomplete Team', 'Please complete your team formation');
      return;
    }

    _leagueController.saveCurrentTeam();
  }
}
```

## 📋 Implementation Checklist

### **Phase 1: Database & Models**
- [ ] Create Firestore collections schema
- [ ] Implement League model
- [ ] Implement LeagueMember model
- [ ] Implement UserTeam model
- [ ] Update Firestore security rules
- [ ] Create database indexes

### **Phase 2: Point System Update**
- [ ] Update ScoringSystem model with new 50-point budget
- [ ] Implement position-based costs (GK:1, DEF:2, MID:3, FWD:5)
- [ ] Update TeamController with new budget calculations
- [ ] Update team validation logic
- [ ] Test budget calculations

### **Phase 3: Backend Implementation**
- [ ] Create LeagueService
- [ ] Create UserTeamService
- [ ] Implement league CRUD operations
- [ ] Implement team validation
- [ ] Create API routes
- [ ] Add authentication middleware
- [ ] Test API endpoints

### **Phase 4: Frontend Implementation**
- [ ] Create LeagueService (frontend)
- [ ] Create LeagueController
- [ ] Implement league creation screen
- [ ] Implement league join screen
- [ ] Implement league dashboard
- [ ] Create league team draft screen
- [ ] Update navigation flow

### **Phase 5: Integration & Testing**
- [ ] Integrate league system with existing team builder
- [ ] Test complete user flow
- [ ] Validate point system
- [ ] Test database operations
- [ ] Performance testing
- [ ] Error handling

## 🚀 Deployment Strategy

### **Step 1: Database Migration**
1. Create new Firestore collections
2. Update security rules
3. Create necessary indexes
4. Test database operations

### **Step 2: Backend Deployment**
1. Deploy updated backend services
2. Test API endpoints
3. Monitor for errors
4. Update environment variables

### **Step 3: Frontend Deployment**
1. Deploy updated Flutter app
2. Test user flows
3. Monitor app performance
4. Gather user feedback

## 🔧 Technical Considerations

### **Performance**
- Implement caching for league data
- Use pagination for large league lists
- Optimize database queries
- Monitor API response times

### **Security**
- Validate all user inputs
- Implement proper authentication
- Secure invite code generation
- Protect against unauthorized access

### **Scalability**
- Design for multiple leagues per user
- Plan for large league sizes
- Consider real-time updates
- Implement proper error handling

## [STATUS] Success Metrics

### **User Engagement**
- League creation rate
- League join rate
- Team completion rate
- User retention in leagues

### **Technical Performance**
- API response times
- Database query performance
- App crash rate
- User session duration

### **Business Metrics**
- Active leagues count
- Average league size
- User satisfaction scores
- Feature adoption rate

## 🎯 Next Steps

1. **Review and approve** this implementation plan
2. **Set up development environment** with new database schema
3. **Begin Phase 1** implementation
4. **Regular progress reviews** and adjustments
5. **User testing** at each phase
6. **Deploy incrementally** to minimize risk

---

**Document Version**: 1.0  
**Last Updated**: December 2024  
**Next Review**: After Phase 1 completion
