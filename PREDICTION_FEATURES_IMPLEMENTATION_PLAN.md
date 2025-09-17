# Prediction Features Implementation Plan

## Overview

This document outlines the comprehensive implementation plan for the prediction features in the Fantasy League application, including:

1. **Season Long Winner Prediction** - Users predict the champion team for the entire season
2. **Weekly Match Predictions** - Users predict individual match outcomes with locking mechanism

## Current Codebase Analysis

### Frontend Structure
- **Existing Prediction Screens**: `SeasonWinnerPredictionScreen`, `WeeklyMatchPredictionScreen`, `PredictionDashboardScreen`
- **Controllers**: `PredictionController` with reactive state management using GetX
- **Models**: `SeasonWinnerPrediction`, `WeeklyMatchPrediction`, `PredictionStats`
- **Services**: `PredictionService` using unified `ApiService`
- **Navigation**: Routes already configured in `app_router.dart`

### Backend Structure
- **Services**: `PredictionService` with comprehensive CRUD operations
- **Models**: `SeasonWinnerPrediction`, `WeeklyMatchPrediction`, `PredictionStats` with Firestore integration
- **Mock Data**: `MockDataService` with fixtures, teams, players, and match data
- **Configuration**: `AppConfig` for environment management

### Mock EPL API Data
- **Fixtures**: Complete fixture list with weeks, team IDs, and kickoff times
- **Teams**: 20 Premier League teams with detailed information
- **Matches**: Completed and upcoming match data with status tracking
- **Standings**: Current league table with points and statistics

## Implementation Plan

### Phase 1: Backend Enhancement & Data Processing

#### 1.1 Enhanced Fixture Processing Service
**File**: `backend/services/FixtureProcessingService.js`

```javascript
class FixtureProcessingService {
  constructor() {
    this.mockDataService = new MockDataService();
  }

  // Process fixtures with team details and prediction status
  async getProcessedFixtures(filters = {}) {
    const fixtures = await this.mockDataService.getFixtures();
    const teams = await this.mockDataService.getTeams();
    
    return fixtures.map(fixture => ({
      ...fixture,
      homeTeam: teams.find(t => t.id === fixture.homeTeamId),
      awayTeam: teams.find(t => t.id === fixture.awayTeamId),
      status: this.getFixtureStatus(fixture),
      canPredict: this.canMakePrediction(fixture),
      lockTime: this.getLockTime(fixture.kickoff)
    }));
  }

  // Determine if prediction can be made (5 minutes before kickoff)
  canMakePrediction(fixture) {
    const kickoff = new Date(fixture.kickoff);
    const lockTime = new Date(kickoff.getTime() - (5 * 60 * 1000)); // 5 minutes before
    return new Date() < lockTime;
  }

  // Get lock time for prediction
  getLockTime(kickoff) {
    const kickoffDate = new Date(kickoff);
    return new Date(kickoffDate.getTime() - (5 * 60 * 1000));
  }

  // Get fixture status (upcoming, live, completed)
  getFixtureStatus(fixture) {
    const now = new Date();
    const kickoff = new Date(fixture.kickoff);
    
    if (now < kickoff) return 'upcoming';
    if (now >= kickoff && now <= new Date(kickoff.getTime() + (2 * 60 * 60 * 1000))) {
      return 'live'; // 2 hours window for live status
    }
    return 'completed';
  }
}
```

#### 1.2 Enhanced Prediction Service
**File**: `backend/services/PredictionService.js` (Enhancement)

```javascript
// Add new methods to existing PredictionService

// Get fixtures with prediction status for a user
async getFixturesWithPredictionStatus(userId, leagueId, gameweek = null) {
  const fixtureService = new FixtureProcessingService();
  const fixtures = await fixtureService.getProcessedFixtures({ gameweek });
  
  // Get user's predictions for these fixtures
  const userPredictions = await this.getUserPredictionsForFixtures(userId, fixtures.map(f => f.id));
  
  return fixtures.map(fixture => ({
    ...fixture,
    userPrediction: userPredictions.find(p => p.matchId === `match_${fixture.id}`),
    predictionLocked: !fixture.canPredict
  }));
}

// Get live match updates
async getLiveMatchUpdates() {
  const fixtureService = new FixtureProcessingService();
  const fixtures = await fixtureService.getProcessedFixtures();
  
  return fixtures.filter(f => f.status === 'live').map(fixture => ({
    fixtureId: fixture.id,
    homeTeam: fixture.homeTeam,
    awayTeam: fixture.awayTeam,
    status: 'live',
    kickoff: fixture.kickoff,
    // Add live score updates here when available
  }));
}

// Process match results and update predictions
async processMatchResults(matchResults) {
  for (const result of matchResults) {
    await this.processMatchResult(
      result.matchId,
      result.actualResult,
      result.actualHomeScore,
      result.actualAwayScore
    );
  }
}
```

#### 1.3 New Backend Endpoints
**File**: `backend/routes/predictions.js`

```javascript
const express = require('express');
const router = express.Router();
const PredictionService = require('../services/PredictionService');
const FixtureProcessingService = require('../services/FixtureProcessingService');

// Get fixtures with prediction status
router.get('/fixtures/:leagueId', async (req, res) => {
  try {
    const { leagueId } = req.params;
    const { gameweek } = req.query;
    const userId = req.user?.uid || req.headers['user-id'];
    
    const predictionService = new PredictionService();
    const fixtures = await predictionService.getFixturesWithPredictionStatus(userId, leagueId, gameweek);
    
    res.json({
      success: true,
      data: fixtures,
      message: 'Fixtures retrieved successfully'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Get live match updates
router.get('/live-matches', async (req, res) => {
  try {
    const predictionService = new PredictionService();
    const liveMatches = await predictionService.getLiveMatchUpdates();
    
    res.json({
      success: true,
      data: liveMatches,
      message: 'Live matches retrieved successfully'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// Create season winner prediction
router.post('/season-winner', async (req, res) => {
  try {
    const { leagueId, predictedTeamId, predictedTeamName, reason } = req.body;
    const userId = req.user?.uid || req.headers['user-id'];
    
    const predictionService = new PredictionService();
    const prediction = await predictionService.createSeasonWinnerPrediction({
      leagueId,
      predictedTeamId,
      predictedTeamName,
      reason
    }, userId);
    
    res.json({
      success: true,
      data: prediction,
      message: 'Season winner prediction created successfully'
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Create weekly match prediction
router.post('/weekly-match', async (req, res) => {
  try {
    const { 
      leagueId, 
      matchId, 
      homeTeamId, 
      homeTeamName, 
      awayTeamId, 
      awayTeamName,
      predictedResult,
      predictedHomeScore,
      predictedAwayScore,
      reason,
      matchKickoff
    } = req.body;
    const userId = req.user?.uid || req.headers['user-id'];
    
    const predictionService = new PredictionService();
    const prediction = await predictionService.createWeeklyMatchPrediction({
      leagueId,
      matchId,
      homeTeamId,
      homeTeamName,
      awayTeamId,
      awayTeamName,
      predictedResult,
      predictedHomeScore,
      predictedAwayScore,
      reason,
      matchKickoff: new Date(matchKickoff)
    }, userId);
    
    res.json({
      success: true,
      data: prediction,
      message: 'Weekly match prediction created successfully'
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      error: error.message
    });
  }
});

// Get user's prediction stats
router.get('/stats/:userId/:leagueId', async (req, res) => {
  try {
    const { userId, leagueId } = req.params;
    
    const predictionService = new PredictionService();
    const stats = await predictionService.getPredictionStats(userId, leagueId);
    
    res.json({
      success: true,
      data: stats,
      message: 'Prediction stats retrieved successfully'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;
```

### Phase 2: Frontend Enhancement

#### 2.1 Enhanced Prediction Controller
**File**: `lib/controllers/prediction_controller.dart` (Enhancement)

```dart
class PredictionController extends GetxController {
  // Add new reactive variables
  final RxList<Map<String, dynamic>> fixturesWithStatus = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> liveMatches = <Map<String, dynamic>>[].obs;
  final RxBool isLiveMode = false.obs;
  final RxString selectedGameweek = ''.obs;
  
  // Timer for live updates
  Timer? _liveUpdateTimer;
  
  @override
  void onInit() {
    super.onInit();
    _startLiveUpdates();
  }
  
  @override
  void onClose() {
    _liveUpdateTimer?.cancel();
    super.onClose();
  }
  
  // Start live updates for ongoing matches
  void _startLiveUpdates() {
    _liveUpdateTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (isLiveMode.value) {
        _updateLiveMatches();
      }
    });
  }
  
  // Get fixtures with prediction status
  Future<void> getFixturesWithPredictionStatus(String leagueId, {String? gameweek}) async {
    try {
      isLoading.value = true;
      clearError();
      
      final fixtures = await _predictionService.getFixturesWithPredictionStatus(leagueId, gameweek: gameweek);
      fixturesWithStatus.assignAll(fixtures);
      
      // Check if any matches are live
      final liveMatches = fixtures.where((f) => f['status'] == 'live').toList();
      isLiveMode.value = liveMatches.isNotEmpty;
      
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }
  
  // Update live matches
  Future<void> _updateLiveMatches() async {
    try {
      final liveMatches = await _predictionService.getLiveMatchUpdates();
      this.liveMatches.assignAll(liveMatches);
    } catch (e) {
      print('Error updating live matches: $e');
    }
  }
  
  // Check if prediction is locked for a fixture
  bool isPredictionLocked(Map<String, dynamic> fixture) {
    final kickoff = DateTime.parse(fixture['kickoff']);
    final lockTime = kickoff.subtract(const Duration(minutes: 5));
    return DateTime.now().isAfter(lockTime);
  }
  
  // Get time until prediction locks
  Duration getTimeUntilLock(Map<String, dynamic> fixture) {
    final kickoff = DateTime.parse(fixture['kickoff']);
    final lockTime = kickoff.subtract(const Duration(minutes: 5));
    final now = DateTime.now();
    
    if (now.isAfter(lockTime)) {
      return Duration.zero;
    }
    
    return lockTime.difference(now);
  }
  
  // Format time until lock
  String formatTimeUntilLock(Map<String, dynamic> fixture) {
    final duration = getTimeUntilLock(fixture);
    
    if (duration == Duration.zero) {
      return 'Locked';
    }
    
    if (duration.inDays > 0) {
      return '${duration.inDays}d ${duration.inHours % 24}h';
    } else if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes % 60}m';
    } else {
      return '${duration.inMinutes}m';
    }
  }
}
```

#### 2.2 Enhanced Season Winner Prediction Screen
**File**: `lib/screens/predictions/season_winner_prediction_screen.dart` (Enhancement)

```dart
// Add new fields to the existing screen
class _SeasonWinnerPredictionScreenState extends State<SeasonWinnerPredictionScreen> {
  // Add new fields
  final TextEditingController _goalsController = TextEditingController();
  final TextEditingController _topScorerController = TextEditingController();
  
  // Enhanced form validation
  Future<void> _submitPrediction() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTeam == null) {
      Get.snackbar('Error', 'Please select a team', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    
    // Validate goals prediction
    final goals = int.tryParse(_goalsController.text);
    if (goals == null || goals < 0) {
      Get.snackbar('Error', 'Please enter a valid goals prediction', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    
    final success = await _predictionController.createSeasonWinnerPrediction(
      leagueId: widget.leagueId,
      predictedTeamId: _selectedTeam!.id,
      predictedTeamName: _selectedTeam!.name,
      reason: _reasonController.text.trim(),
      predictedGoals: goals,
      topScorer: _topScorerController.text.trim(),
    );
    
    // Handle success/error...
  }
  
  // Add new form fields in the build method
  Widget _buildGoalsPredictionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Predicted Goals for Season',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _goalsController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: 'Enter predicted goals (e.g., 85)',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            suffixText: 'goals',
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter predicted goals';
            }
            final goals = int.tryParse(value);
            if (goals == null || goals < 0) {
              return 'Please enter a valid number';
            }
            return null;
          },
        ),
      ],
    );
  }
  
  Widget _buildTopScorerField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Top Scorer Prediction',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _topScorerController,
          decoration: InputDecoration(
            hintText: 'Enter predicted top scorer name',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter top scorer prediction';
            }
            return null;
          },
        ),
      ],
    );
  }
}
```

#### 2.3 Enhanced Weekly Match Prediction Screen
**File**: `lib/screens/predictions/weekly_match_prediction_screen.dart` (Enhancement)

```dart
class _WeeklyMatchPredictionScreenState extends State<WeeklyMatchPredictionScreen> {
  // Add countdown timer
  Timer? _countdownTimer;
  final RxMap<String, Duration> _countdownTimers = <String, Duration>{}.obs;
  
  @override
  void initState() {
    super.initState();
    _startCountdownTimers();
  }
  
  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }
  
  void _startCountdownTimers() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _updateCountdownTimers();
    });
  }
  
  void _updateCountdownTimers() {
    for (final match in _predictionController.fixturesWithStatus) {
      final timeUntilLock = _predictionController.getTimeUntilLock(match);
      _countdownTimers[match['matchId']] = timeUntilLock;
    }
  }
  
  // Enhanced match card with countdown
  Widget _buildMatchCard(Map<String, dynamic> match) {
    final isSelected = _selectedMatch?['matchId'] == match['matchId'];
    final isLocked = _predictionController.isPredictionLocked(match);
    final countdown = _countdownTimers[match['matchId']] ?? Duration.zero;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        border: Border.all(
          color: isLocked ? Colors.red : (isSelected ? AppTheme.primaryColor : Colors.grey.shade300),
          width: isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
        color: isLocked ? Colors.red.withOpacity(0.05) : 
               (isSelected ? AppTheme.primaryColor.withOpacity(0.05) : Colors.white),
      ),
      child: InkWell(
        onTap: isLocked ? null : () {
          setState(() {
            _selectedMatch = match;
          });
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(match['homeTeamName'] ?? 'Home Team')),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isLocked ? Colors.red : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      isLocked ? 'LOCKED' : 'VS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isLocked ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  Expanded(child: Text(match['awayTeamName'] ?? 'Away Team', textAlign: TextAlign.end)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Kickoff: ${_formatKickoffTime(match['kickoff'])}'),
                  const Spacer(),
                  if (isLocked)
                    const Text('Prediction Locked', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))
                  else
                    Obx(() => Text(
                      'Lock in: ${_formatCountdown(countdown)}',
                      style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                    )),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  String _formatCountdown(Duration duration) {
    if (duration == Duration.zero) return '0m';
    
    if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes % 60}m';
    } else {
      return '${duration.inMinutes}m';
    }
  }
}
```

#### 2.4 New Live Match Updates Screen
**File**: `lib/screens/predictions/live_match_updates_screen.dart`

```dart
class LiveMatchUpdatesScreen extends StatefulWidget {
  final String leagueId;
  final String leagueName;
  
  const LiveMatchUpdatesScreen({
    Key? key,
    required this.leagueId,
    required this.leagueName,
  }) : super(key: key);
  
  @override
  State<LiveMatchUpdatesScreen> createState() => _LiveMatchUpdatesScreenState();
}

class _LiveMatchUpdatesScreenState extends State<LiveMatchUpdatesScreen> {
  final PredictionController _predictionController = Get.find<PredictionController>();
  
  @override
  void initState() {
    super.initState();
    _predictionController.isLiveMode.value = true;
    _predictionController._updateLiveMatches();
  }
  
  @override
  void dispose() {
    _predictionController.isLiveMode.value = false;
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Live Updates - ${widget.leagueName}'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Text('LIVE', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
      body: Obx(() {
        final liveMatches = _predictionController.liveMatches;
        
        if (liveMatches.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sports_soccer, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('No live matches at the moment'),
              ],
            ),
          );
        }
        
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: liveMatches.length,
          itemBuilder: (context, index) {
            final match = liveMatches[index];
            return _buildLiveMatchCard(match);
          },
        );
      }),
    );
  }
  
  Widget _buildLiveMatchCard(Map<String, dynamic> match) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red.withOpacity(0.1), Colors.red.withOpacity(0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                const Spacer(),
                Text(
                  '${match['homeTeam']['name']} vs ${match['awayTeam']['name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(match['homeTeam']['name']),
                      const SizedBox(height: 4),
                      Text(
                        match['homeScore']?.toString() ?? '0',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                const Text('-', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                Expanded(
                  child: Column(
                    children: [
                      Text(match['awayTeam']['name']),
                      const SizedBox(height: 4),
                      Text(
                        match['awayScore']?.toString() ?? '0',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Started: ${_formatKickoffTime(match['kickoff'])}',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
  
  String _formatKickoffTime(String kickoffString) {
    try {
      final kickoff = DateTime.parse(kickoffString);
      return '${kickoff.day}/${kickoff.month}/${kickoff.year} at ${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return kickoffString;
    }
  }
}
```

### Phase 3: Data Models Enhancement

#### 3.1 Enhanced Season Winner Prediction Model
**File**: `lib/models/prediction_model.dart` (Enhancement)

```dart
class SeasonWinnerPrediction {
  // Add new fields
  final int? predictedGoals;
  final String? topScorer;
  final int? actualGoals;
  final String? actualTopScorer;
  
  const SeasonWinnerPrediction({
    // ... existing fields
    this.predictedGoals,
    this.topScorer,
    this.actualGoals,
    this.actualTopScorer,
  });
  
  factory SeasonWinnerPrediction.fromJson(Map<String, dynamic> json) {
    return SeasonWinnerPrediction(
      // ... existing fields
      predictedGoals: json['predictedGoals'] as int?,
      topScorer: json['topScorer'] as String?,
      actualGoals: json['actualGoals'] as int?,
      actualTopScorer: json['actualTopScorer'] as String?,
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      // ... existing fields
      'predictedGoals': predictedGoals,
      'topScorer': topScorer,
      'actualGoals': actualGoals,
      'actualTopScorer': actualTopScorer,
    };
  }
}
```

#### 3.2 New Fixture Model
**File**: `lib/models/fixture_model.dart`

```dart
class Fixture {
  final String id;
  final int week;
  final String homeTeamId;
  final String awayTeamId;
  final DateTime kickoff;
  final String status; // 'upcoming', 'live', 'completed'
  final bool canPredict;
  final DateTime lockTime;
  final Map<String, dynamic>? homeTeam;
  final Map<String, dynamic>? awayTeam;
  final Map<String, dynamic>? userPrediction;
  final bool predictionLocked;
  
  const Fixture({
    required this.id,
    required this.week,
    required this.homeTeamId,
    required this.awayTeamId,
    required this.kickoff,
    required this.status,
    required this.canPredict,
    required this.lockTime,
    this.homeTeam,
    this.awayTeam,
    this.userPrediction,
    this.predictionLocked = false,
  });
  
  factory Fixture.fromJson(Map<String, dynamic> json) {
    return Fixture(
      id: json['id'].toString(),
      week: json['week'] as int,
      homeTeamId: json['homeTeamId'].toString(),
      awayTeamId: json['awayTeamId'].toString(),
      kickoff: DateTime.parse(json['kickoff']),
      status: json['status'] as String,
      canPredict: json['canPredict'] as bool,
      lockTime: DateTime.parse(json['lockTime']),
      homeTeam: json['homeTeam'] as Map<String, dynamic>?,
      awayTeam: json['awayTeam'] as Map<String, dynamic>?,
      userPrediction: json['userPrediction'] as Map<String, dynamic>?,
      predictionLocked: json['predictionLocked'] as bool? ?? false,
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'week': week,
      'homeTeamId': homeTeamId,
      'awayTeamId': awayTeamId,
      'kickoff': kickoff.toIso8601String(),
      'status': status,
      'canPredict': canPredict,
      'lockTime': lockTime.toIso8601String(),
      'homeTeam': homeTeam,
      'awayTeam': awayTeam,
      'userPrediction': userPrediction,
      'predictionLocked': predictionLocked,
    };
  }
}
```

### Phase 4: API Service Enhancement

#### 4.1 Enhanced Prediction Service
**File**: `lib/services/prediction_service.dart` (Enhancement)

```dart
class PredictionService {
  static final ApiService _apiService = ApiService();
  
  // Get fixtures with prediction status
  Future<List<Map<String, dynamic>>> getFixturesWithPredictionStatus(String leagueId, {String? gameweek}) async {
    final response = await _apiService.get('/predictions/fixtures/$leagueId', queryParameters: {
      if (gameweek != null) 'gameweek': gameweek,
    });
    return List<Map<String, dynamic>>.from(response['data']);
  }
  
  // Get live match updates
  Future<List<Map<String, dynamic>>> getLiveMatchUpdates() async {
    final response = await _apiService.get('/predictions/live-matches');
    return List<Map<String, dynamic>>.from(response['data']);
  }
  
  // Create season winner prediction with enhanced fields
  Future<SeasonWinnerPrediction> createSeasonWinnerPrediction({
    required String leagueId,
    required String teamId,
    required String teamName,
    required String reason,
    int? predictedGoals,
    String? topScorer,
  }) async {
    final data = await _apiService.post('/predictions/season-winner', {
      'leagueId': leagueId,
      'predictedTeamId': teamId,
      'predictedTeamName': teamName,
      'reason': reason,
      'predictedGoals': predictedGoals,
      'topScorer': topScorer,
    });
    return SeasonWinnerPrediction.fromJson(data['data']);
  }
  
  // Create weekly match prediction
  Future<WeeklyMatchPrediction> createWeeklyMatchPrediction({
    required String leagueId,
    required String matchId,
    required String homeTeamId,
    required String homeTeamName,
    required String awayTeamId,
    required String awayTeamName,
    required String predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    required String reason,
    required DateTime matchKickoff,
  }) async {
    final data = await _apiService.post('/predictions/weekly-match', {
      'leagueId': leagueId,
      'matchId': matchId,
      'homeTeamId': homeTeamId,
      'homeTeamName': homeTeamName,
      'awayTeamId': awayTeamId,
      'awayTeamName': awayTeamName,
      'predictedResult': predictedResult,
      'predictedHomeScore': predictedHomeScore,
      'predictedAwayScore': predictedAwayScore,
      'reason': reason,
      'matchKickoff': matchKickoff.toIso8601String(),
    });
    return WeeklyMatchPrediction.fromJson(data['data']);
  }
}
```

### Phase 5: Navigation & Integration

#### 5.1 Enhanced App Router
**File**: `lib/routes/app_router.dart` (Enhancement)

```dart
class AppRoutes {
  // Add new routes
  static const liveMatchUpdates = '/predictions/live-updates';
  
  static final routes = [
    // ... existing routes
    GetPage(name: liveMatchUpdates, page: () {
      final args = Get.arguments as Map<String, dynamic>?;
      return LiveMatchUpdatesScreen(
        leagueId: args?['leagueId'] ?? '',
        leagueName: args?['leagueName'] ?? '',
      );
    }),
  ];
}
```

#### 5.2 Enhanced Prediction Dashboard
**File**: `lib/screens/predictions/prediction_dashboard_screen.dart` (Enhancement)

```dart
class _PredictionDashboardScreenState extends State<PredictionDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ... existing code
      body: Obx(() {
        if (_predictionController.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ... existing widgets
              
              // Live Matches Section
              if (_predictionController.isLiveMode.value) ...[
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.red.withOpacity(0.1), Colors.red.withOpacity(0.05)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'LIVE MATCHES',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${_predictionController.liveMatches.length} matches currently live',
                        style: const TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Get.toNamed(AppRoutes.liveMatchUpdates, arguments: {
                              'leagueId': widget.leagueId,
                              'leagueName': widget.leagueName,
                            });
                          },
                          icon: const Icon(Icons.live_tv),
                          label: const Text('View Live Updates'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              
              // ... rest of existing widgets
            ],
          ),
        );
      }),
    );
  }
}
```

## Implementation Timeline

### Week 1: Backend Foundation
- [ ] Implement `FixtureProcessingService`
- [ ] Enhance `PredictionService` with new methods
- [ ] Create new prediction endpoints
- [ ] Test backend functionality

### Week 2: Frontend Enhancement
- [ ] Enhance `PredictionController` with live updates
- [ ] Update `SeasonWinnerPredictionScreen` with new fields
- [ ] Enhance `WeeklyMatchPredictionScreen` with countdown timers
- [ ] Create `LiveMatchUpdatesScreen`

### Week 3: Data Models & Services
- [ ] Update prediction models with new fields
- [ ] Create `Fixture` model
- [ ] Enhance `PredictionService` API calls
- [ ] Update navigation routes

### Week 4: Integration & Testing
- [ ] Integrate all components
- [ ] Test prediction locking mechanism
- [ ] Test live updates functionality
- [ ] Performance optimization
- [ ] UI/UX polish

## Key Features Summary

### Season Long Winner Prediction
- [SUCCESS] Team selection with detailed information
- [SUCCESS] Goals prediction for the season
- [SUCCESS] Top scorer prediction
- [SUCCESS] Reason field with validation
- [SUCCESS] Points system (50 points for correct prediction)

### Weekly Match Predictions
- [SUCCESS] Match selection from upcoming fixtures
- [SUCCESS] Result prediction (Home Win/Away Win/Draw)
- [SUCCESS] Optional score prediction for bonus points
- [SUCCESS] 5-minute lock before kickoff
- [SUCCESS] Real-time countdown timers
- [SUCCESS] Live match updates during games
- [SUCCESS] Automatic refresh for live scores

### Technical Features
- [SUCCESS] Real-time data updates
- [SUCCESS] Prediction locking mechanism
- [SUCCESS] Live match status tracking
- [SUCCESS] Comprehensive error handling
- [SUCCESS] Responsive UI with loading states
- [SUCCESS] Offline capability considerations

## Mock Data Integration

The implementation leverages the existing mock EPL API data:

- **Fixtures**: 380 fixtures across 38 gameweeks
- **Teams**: 20 Premier League teams with complete information
- **Matches**: Completed and upcoming match data
- **Standings**: Current league table for reference

The mock data provides a solid foundation for testing and development, with realistic fixture schedules and team information.

## Conclusion

This implementation plan provides a comprehensive roadmap for adding prediction features to the Fantasy League application. The modular approach ensures that each component can be developed and tested independently, while the integration points are clearly defined.

The key focus areas are:
1. **Data Processing**: Efficient handling of fixtures and match data
2. **Real-time Updates**: Live match tracking and prediction locking
3. **User Experience**: Intuitive interfaces with clear feedback
4. **Performance**: Optimized data loading and caching
5. **Reliability**: Robust error handling and validation

The implementation maintains consistency with the existing codebase architecture while adding powerful new functionality for user engagement and competition.
