import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../services/gameweek_firestore_service.dart';
import '../constants/firestore_collections.dart';

/// Ranking change data model for tracking position changes
class RankingChange {
  final String userId;
  final String userDisplayName;
  final String teamName;
  final int oldRank;
  final int newRank;
  final int oldPoints;
  final int newPoints;
  final DateTime timestamp;
  final String changeType; // 'weekly' or 'seasonal'
  final String direction; // 'up', 'down', or 'same'

  RankingChange({
    required this.userId,
    required this.userDisplayName,
    required this.teamName,
    required this.oldRank,
    required this.newRank,
    required this.oldPoints,
    required this.newPoints,
    required this.timestamp,
    required this.changeType,
    required this.direction,
  });

  int get rankChange => newRank - oldRank;
  int get pointsChange => newPoints - oldPoints;
  bool get isImprovement => rankChange < 0; // Lower rank number is better
  bool get isUp => direction == 'up';
  bool get isDown => direction == 'down';
}

class WeeklyPerformanceController extends GetxController {
  final ApiService _apiService = ApiService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Observable variables (existing)
  final RxList<Map<String, dynamic>> weeklyStandings = <Map<String, dynamic>>[].obs;
  final Rx<Map<String, dynamic>?> userPerformance = Rx<Map<String, dynamic>?>(null);
  final Rx<Map<String, dynamic>?> teamHistory = Rx<Map<String, dynamic>?>(null);
  final RxInt currentGameweek = 0.obs;
  final RxInt selectedGameweek = 1.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxList<int> availableGameweeks = <int>[].obs;

  // NEW: Firebase real-time features
  final RxBool isConnected = false.obs;
  final RxString lastUpdateTime = ''.obs;
  final RxList<RankingChange> recentChanges = <RankingChange>[].obs;
  final RxInt totalUpdates = 0.obs;
  final RxList<Map<String, dynamic>> seasonalRankings = <Map<String, dynamic>>[].obs;
  
  // Firebase streams
  StreamSubscription? _weeklyStream;
  StreamSubscription? _seasonalStream;
  
  // Previous data for change tracking
  Map<String, Map<String, dynamic>> _previousWeeklyData = {};
  Map<String, Map<String, dynamic>> _previousSeasonalData = {};

  @override
  void onInit() {
    super.onInit();
    loadCurrentGameweek();
    loadAvailableGameweeks();
    _initializeFirebaseStreams();
  }

  @override
  void onClose() {
    _weeklyStream?.cancel();
    _seasonalStream?.cancel();
    super.onClose();
  }
  

  /// Load current gameweek with development override
  Future<void> loadCurrentGameweek() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      // Load current gameweek from GameweekFirestoreService
      try {
        final gameweekService = Get.find<GameweekFirestoreService>();
        final firestoreGameweek = await gameweekService.loadCurrentGameweek();
        
        if (firestoreGameweek > 0) {
          currentGameweek.value = firestoreGameweek;
          selectedGameweek.value = currentGameweek.value;
          debugPrint('[SUCCESS] WeeklyPerformanceController: Current gameweek loaded from Firestore: ${currentGameweek.value}');
          return;
        }
      } catch (e) {
        debugPrint('[WARNING] WeeklyPerformanceController: GameweekFirestoreService failed: $e');
      }
      
      // Fallback to safe default
      currentGameweek.value = 7;
      selectedGameweek.value = currentGameweek.value;
      debugPrint('[INFO] WeeklyPerformanceController: Using safe fallback gameweek: ${currentGameweek.value}');
      return;
    } catch (e) {
      errorMessage.value = 'Failed to load current gameweek: $e';
      print('Error loading current gameweek: $e');
      
      // Fallback to safe default
      currentGameweek.value = 7;
      selectedGameweek.value = currentGameweek.value;
      debugPrint('[WARNING] WeeklyPerformanceController: Using safe fallback gameweek after error: ${currentGameweek.value}');
    } finally {
      isLoading.value = false;
    }
  }


  /// Get seasonal rankings
  Future<ApiResponse> getSeasonalRankings({String season = '2025/26'}) async {
    try {
      print('[INFO] WeeklyPerformanceController: Getting seasonal rankings for $season');
      final response = await _apiService.get('/api/weekly/seasonal-rankings?season=$season');
      print('[STATUS] Seasonal rankings response: ${response.success}');
      return response;
    } catch (e) {
      print('[ERROR] Error getting seasonal rankings: $e');
      return ApiResponse(
        success: false,
        data: null,
        message: 'Failed to get seasonal rankings: $e'
      );
    }
  }

  bool _isLoadingGameweeks = false;
  DateTime? _lastGameweeksLoad;
  
  /// Load available gameweeks (only those with standings data)
  /// 
  /// **CENTRALIZED ENDPOINT CALL**: This is the ONLY place that should call
  /// `/api/weekly/gameweeks-with-standings`. Other controllers should observe
  /// `availableGameweeks` instead of calling this method directly.
  /// 
  /// This method is automatically called on controller initialization and
  /// has a 2-minute debounce to prevent excessive API calls.
  Future<void> loadAvailableGameweeks() async {
    // Prevent multiple simultaneous calls
    if (_isLoadingGameweeks) {
      print('[DEBUG] WeeklyPerformanceController: Already loading gameweeks, skipping');
      return;
    }
    
    // Debounce: Don't load more than once every 2 minutes (120 seconds)
    // This data doesn't change frequently, so we can cache it longer
    final now = DateTime.now();
    if (_lastGameweeksLoad != null) {
      final timeSinceLastLoad = now.difference(_lastGameweeksLoad!);
      if (timeSinceLastLoad.inSeconds < 120) {
        print('[DEBUG] WeeklyPerformanceController: Gameweeks load debounced (last load ${timeSinceLastLoad.inSeconds}s ago, cache valid for 120s)');
        return;
      }
    }
    
    try {
      _isLoadingGameweeks = true;
      _lastGameweeksLoad = now;
      print('[INFO] WeeklyPerformanceController: Loading gameweeks with standings');
      final response = await _apiService.get('/api/weekly/gameweeks-with-standings');
      if (response.success == true) {
        print('[STATUS] Raw response data: ${response.data}');
        print('[STATUS] Response data type: ${response.data.runtimeType}');
        
        // Handle different response structures
        dynamic data = response.data;
        if (data is Map<String, dynamic>) {
          // If it's a map, try to extract the array from 'data' field
          data = data['data'];
        }
        
        if (data is List) {
          availableGameweeks.value = List<int>.from(data);
          print('[STATUS] Available gameweeks with standings: ${availableGameweeks.length}');
        } else {
          print('[WARNING] Unexpected data format: ${data.runtimeType}');
          availableGameweeks.value = [];
        }
      } else {
        print('[WARNING] Failed to load gameweeks with standings: ${response.message}');
        // Fallback to empty list if no standings exist
        availableGameweeks.value = [];
      }
    } catch (e) {
      print('[ERROR] Error loading available gameweeks: $e');
      // Fallback to empty list if error occurs
      availableGameweeks.value = [];
    } finally {
      // Ensure loading state is reset
      isLoading.value = false;
      _isLoadingGameweeks = false;
    }
  }

  /// Load weekly standings for a specific gameweek
  Future<void> loadWeeklyStandings(int gameweek, {int? limit}) async {
    try {
      print('[INFO] WeeklyPerformanceController: Starting loadWeeklyStandings for gameweek $gameweek');
      isLoading.value = true;
      errorMessage.value = '';

      final queryParams = <String, String>{};
      if (limit != null) queryParams['limit'] = limit.toString();

      print('[INFO] WeeklyPerformanceController: Making API call to /api/weekly/standings/$gameweek');
      final response = await _apiService.get(
        '/api/weekly/standings/$gameweek',
        queryParams: queryParams,
      );
      print('[INFO] WeeklyPerformanceController: API call completed, response.success = ${response.success}');

      if (response.success == true) {
        print('[STATUS] WeeklyStandings API Response: ${response.data}');
        print('[STATUS] Response data type: ${response.data.runtimeType}');
        
        // The response.data contains the backend response structure
        // We need to access the inner 'data' field which contains the actual standings
        final backendData = response.data['data'];
        print('[STATUS] Backend data: $backendData');
        print('[STATUS] Backend data type: ${backendData.runtimeType}');
        
        if (backendData != null && backendData.containsKey('standings')) {
          final standingsData = backendData['standings'];
          print('[STATUS] Standings data: $standingsData');
          print('[STATUS] Standings data type: ${standingsData.runtimeType}');
          
          // Ensure all standings have required fields with null safety
          final safeStandings = (standingsData as List).map((standing) {
            final Map<String, dynamic> safeStanding = Map<String, dynamic>.from(standing);
            // Ensure required fields are not null
            safeStanding['userDisplayName'] = safeStanding['userDisplayName']?.toString() ?? 'Unknown';
            safeStanding['teamName'] = safeStanding['teamName']?.toString() ?? 'Unknown Team';
            return safeStanding;
          }).toList();
          
          // Use incremental update instead of complete replacement
          _updateStandingsIncrementally(safeStandings);
          print('[STATUS] Weekly standings loaded: ${weeklyStandings.length} items');
        } else {
          print('[WARNING] No standings key found in backend data');
          weeklyStandings.value = [];
        }
      } else {
        print('[ERROR] API returned error: ${response.message}');
        errorMessage.value = response.message;
        // Clear standings when there's an error (e.g., standings not found for this week)
        weeklyStandings.value = [];
      }
    } catch (e) {
      errorMessage.value = 'Failed to load weekly standings: $e';
      print('Error loading weekly standings: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Load user's weekly performance
  Future<void> loadUserPerformance(String userId, int gameweek) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.get('/api/weekly/performance/$userId/$gameweek');
      
      if (response.success == true) {
        userPerformance.value = response.data;
      } else {
        errorMessage.value = response.message;
        userPerformance.value = null;
      }
    } catch (e) {
      errorMessage.value = 'Failed to load user performance: $e';
      print('Error loading user performance: $e');
      userPerformance.value = null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Load team performance history
  Future<void> loadTeamHistory(String userId) async {
    try {
      print('[REFRESHING] WeeklyPerformanceController: Loading team history for user: $userId');
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.get('/api/weekly/history/$userId');
      
      print('[INFO] WeeklyPerformanceController: Response received - success: ${response.success}');
      print('[INFO] WeeklyPerformanceController: Response data: ${response.data}');
      print('[INFO] WeeklyPerformanceController: Response message: ${response.message}');
      
      if (response.success == true) {
        teamHistory.value = response.data;
        print('[SUCCESS] WeeklyPerformanceController: Team history loaded successfully');
      } else {
        errorMessage.value = response.message;
        teamHistory.value = null;
        print('[ERROR] WeeklyPerformanceController: Failed to load team history: ${response.message}');
      }
    } catch (e) {
      errorMessage.value = 'Failed to load team history: $e';
      print('[ERROR] WeeklyPerformanceController: Error loading team history: $e');
      teamHistory.value = null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Get gameweek status
  Future<Map<String, dynamic>?> getGameweekStatus(int gameweek) async {
    try {
      final response = await _apiService.get('/api/weekly/gameweek/$gameweek/status');
      
      if (response.success == true) {
        return response.data;
      }
      return null;
    } catch (e) {
      print('Error getting gameweek status: $e');
      return null;
    }
  }

  /// Update standings incrementally instead of complete replacement
  void _updateStandingsIncrementally(List<Map<String, dynamic>> newStandings) {
    final currentStandings = weeklyStandings.toList();
    bool hasChanges = false;

    // Check if we need to do a complete replacement (different length or major changes)
    if (currentStandings.length != newStandings.length) {
      weeklyStandings.value = newStandings;
      print('[UPDATE] Complete standings replacement due to length change');
      return;
    }

    // Update existing standings incrementally
    for (int i = 0; i < newStandings.length; i++) {
      final newStanding = newStandings[i];
      final userId = newStanding['userId']?.toString();
      
      if (userId == null) continue;

      // Find existing standing by userId
      final existingIndex = currentStandings.indexWhere(
        (standing) => standing['userId']?.toString() == userId
      );

      if (existingIndex != -1) {
        final existingStanding = currentStandings[existingIndex];
        
        // Check if this standing has meaningful changes
        if (_hasStandingChanged(existingStanding, newStanding)) {
          currentStandings[existingIndex] = newStanding;
          hasChanges = true;
          print('[UPDATE] Updated standing for user: ${newStanding['userDisplayName']}');
        }
      } else {
        // New user added
        currentStandings.add(newStanding);
        hasChanges = true;
        print('[UPDATE] Added new user: ${newStanding['userDisplayName']}');
      }
    }

    // Only update if there were changes
    if (hasChanges) {
      weeklyStandings.value = currentStandings;
      print('[UPDATE] Incremental standings update completed');
    } else {
      print('[UPDATE] No changes detected, skipping update');
    }
  }

  /// Check if a standing has meaningful changes
  bool _hasStandingChanged(Map<String, dynamic> oldStanding, Map<String, dynamic> newStanding) {
    // Compare key fields that matter for UI updates
    final keyFields = ['rank', 'totalPoints', 'userDisplayName', 'teamName', 'gameweekPoints'];
    
    for (final field in keyFields) {
      if (oldStanding[field] != newStanding[field]) {
        return true;
      }
    }
    
    return false;
  }

  /// Update a single standing incrementally
  void updateStanding(Map<String, dynamic> updatedStanding) {
    final userId = updatedStanding['userId']?.toString();
    if (userId == null) return;

    final currentStandings = weeklyStandings.toList();
    final index = currentStandings.indexWhere(
      (standing) => standing['userId']?.toString() == userId
    );

    if (index != -1) {
      currentStandings[index] = updatedStanding;
      weeklyStandings.value = currentStandings;
      print('[UPDATE] Single standing updated for user: ${updatedStanding['userDisplayName']}');
    } else {
      // Add new standing
      currentStandings.add(updatedStanding);
      weeklyStandings.value = currentStandings;
      print('[UPDATE] New standing added for user: ${updatedStanding['userDisplayName']}');
    }
  }

  /// Update seasonal rankings incrementally
  void updateSeasonalRanking(Map<String, dynamic> updatedRanking) {
    final userId = updatedRanking['userId']?.toString();
    if (userId == null) return;

    final currentRankings = seasonalRankings.toList();
    final index = currentRankings.indexWhere(
      (ranking) => ranking['userId']?.toString() == userId
    );

    if (index != -1) {
      currentRankings[index] = updatedRanking;
      seasonalRankings.value = currentRankings;
      print('[UPDATE] Single seasonal ranking updated for user: ${updatedRanking['userDisplayName']}');
    } else {
      // Add new ranking
      currentRankings.add(updatedRanking);
      seasonalRankings.value = currentRankings;
      print('[UPDATE] New seasonal ranking added for user: ${updatedRanking['userDisplayName']}');
    }
  }

  /// Update seasonal rankings incrementally instead of complete replacement
  void _updateSeasonalRankingsIncrementally(List<Map<String, dynamic>> newRankings) {
    final currentRankings = seasonalRankings.toList();
    bool hasChanges = false;

    // Check if we need to do a complete replacement (different length or major changes)
    if (currentRankings.length != newRankings.length) {
      seasonalRankings.value = newRankings;
      print('[UPDATE] Complete seasonal rankings replacement due to length change');
      return;
    }

    // Update existing rankings incrementally
    for (int i = 0; i < newRankings.length; i++) {
      final newRanking = newRankings[i];
      final userId = newRanking['userId']?.toString();
      
      if (userId == null) continue;

      // Find existing ranking by userId
      final existingIndex = currentRankings.indexWhere(
        (ranking) => ranking['userId']?.toString() == userId
      );

      if (existingIndex != -1) {
        final existingRanking = currentRankings[existingIndex];
        
        // Check if this ranking has meaningful changes
        if (_hasRankingChanged(existingRanking, newRanking)) {
          currentRankings[existingIndex] = newRanking;
          hasChanges = true;
          print('[UPDATE] Updated seasonal ranking for user: ${newRanking['userDisplayName']}');
        }
      } else {
        // New user added
        currentRankings.add(newRanking);
        hasChanges = true;
        print('[UPDATE] Added new user to seasonal rankings: ${newRanking['userDisplayName']}');
      }
    }

    // Only update if there were changes
    if (hasChanges) {
      seasonalRankings.value = currentRankings;
      print('[UPDATE] Incremental seasonal rankings update completed');
    } else {
      print('[UPDATE] No seasonal ranking changes detected, skipping update');
    }
  }

  /// Check if a seasonal ranking has meaningful changes
  bool _hasRankingChanged(Map<String, dynamic> oldRanking, Map<String, dynamic> newRanking) {
    // Compare key fields that matter for UI updates
    final keyFields = ['rank', 'totalPoints', 'userDisplayName', 'teamName', 'seasonPoints'];
    
    for (final field in keyFields) {
      if (oldRanking[field] != newRanking[field]) {
        return true;
      }
    }
    
    return false;
  }

  /// Get gameweek fixtures
  Future<List<Map<String, dynamic>>> getGameweekFixtures(int gameweek) async {
    try {
      final response = await _apiService.get('/api/weekly/gameweek/$gameweek/fixtures');
      
      if (response.success == true) {
        return List<Map<String, dynamic>>.from(response.data ?? []);
      }
      return [];
    } catch (e) {
      print('Error getting gameweek fixtures: $e');
      return [];
    }
  }

  /// Get season schedule
  Future<List<Map<String, dynamic>>> getSeasonSchedule() async {
    try {
      final response = await _apiService.get('/api/weekly/schedule');
      
      if (response.success == true) {
        return List<Map<String, dynamic>>.from(response.data ?? []);
      }
      return [];
    } catch (e) {
      print('Error getting season schedule: $e');
      return [];
    }
  }

  /// Change selected gameweek
  void changeGameweek(int gameweek) {
    selectedGameweek.value = gameweek;
    // Trigger data reload for the new gameweek
    loadWeeklyStandings(gameweek);
  }

  /// Change view type and reload appropriate data
  void changeViewType(String viewType) {
    if (viewType == 'weekly') {
      loadWeeklyStandings(selectedGameweek.value);
    } else {
      // For seasonal view, just ensure loading is false since Firebase stream handles the data
      isLoading.value = false;
      debugPrint('[INFO] Switched to seasonal view - Firebase stream will handle data updates');
    }
  }

  /// Get user's rank in current standings
  int? getUserRank(String userId) {
    final userIndex = weeklyStandings.indexWhere((standing) => standing['userId'] == userId);
    return userIndex != -1 ? weeklyStandings[userIndex]['rank'] : null;
  }

  /// Get user's points in current standings
  int? getUserPoints(String userId) {
    final userIndex = weeklyStandings.indexWhere((standing) => standing['userId'] == userId);
    return userIndex != -1 ? weeklyStandings[userIndex]['points'] : null;
  }

  /// Get user's team name in current standings
  String? getUserTeamName(String userId) {
    final userIndex = weeklyStandings.indexWhere((standing) => standing['userId'] == userId);
    return userIndex != -1 ? weeklyStandings[userIndex]['teamName'] : null;
  }

  /// Check if user is in top performers
  bool isUserInTopPerformers(String userId, int topCount) {
    final userRank = getUserRank(userId);
    return userRank != null && userRank <= topCount;
  }

  /// Get performance trend (improving, declining, stable)
  String getPerformanceTrend(String userId) {
    if (teamHistory.value == null || teamHistory.value!['gameweekHistory'] == null) {
      return 'stable';
    }

    final gameweekHistory = List<Map<String, dynamic>>.from(teamHistory.value!['gameweekHistory']);
    if (gameweekHistory.length < 3) {
      return 'stable';
    }

    // Get last 3 gameweeks
    final recentWeeks = gameweekHistory.length > 3 
        ? gameweekHistory.sublist(gameweekHistory.length - 3)
        : gameweekHistory;
    final points = recentWeeks.map((week) => week['points'] as int).toList();

    // Calculate trend
    int improvements = 0;
    int declines = 0;

    for (int i = 1; i < points.length; i++) {
      if (points[i] > points[i - 1]) {
        improvements++;
      } else if (points[i] < points[i - 1]) {
        declines++;
      }
    }

    if (improvements > declines) {
      return 'improving';
    } else if (declines > improvements) {
      return 'declining';
    } else {
      return 'stable';
    }
  }

  /// Get best gameweek performance
  Map<String, dynamic>? getBestGameweek() {
    if (teamHistory.value == null) {
      return null;
    }
    return teamHistory.value!['bestGameweek'];
  }

  /// Get worst gameweek performance
  Map<String, dynamic>? getWorstGameweek() {
    if (teamHistory.value == null) {
      return null;
    }
    return teamHistory.value!['worstGameweek'];
  }

  /// Get average points per gameweek
  double getAveragePoints() {
    if (teamHistory.value == null) {
      return 0.0;
    }
    return (teamHistory.value!['averagePoints'] ?? 0).toDouble();
  }

  /// Get total points
  int getTotalPoints() {
    if (teamHistory.value == null) {
      return 0;
    }
    return teamHistory.value!['totalPoints'] ?? 0;
  }

  /// Get current rank
  int getCurrentRank() {
    if (teamHistory.value == null) {
      return 0;
    }
    return teamHistory.value!['currentRank'] ?? 0;
  }

  /// Get highest rank achieved
  int getHighestRank() {
    if (teamHistory.value == null) {
      return 0;
    }
    return teamHistory.value!['highestRank'] ?? 0;
  }

  /// Get lowest rank achieved
  int getLowestRank() {
    if (teamHistory.value == null) {
      return 0;
    }
    return teamHistory.value!['lowestRank'] ?? 0;
  }

  /// Get gameweek history for charts
  List<Map<String, dynamic>> getGameweekHistoryForChart() {
    if (teamHistory.value == null || teamHistory.value!['gameweekHistory'] == null) {
      return [];
    }
    return List<Map<String, dynamic>>.from(teamHistory.value!['gameweekHistory']);
  }

  /// Clear error message
  void clearError() {
    errorMessage.value = '';
  }

  /// Load seasonal rankings from Firebase
  Future<void> loadSeasonalRankings() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      debugPrint('[INFO] WeeklyPerformanceController: Loading seasonal rankings from Firebase stream');
      
      // Check if we already have data from Firebase stream
      if (seasonalRankings.isNotEmpty) {
        debugPrint('[INFO] Seasonal rankings already available from Firebase stream: ${seasonalRankings.length} entries');
        isLoading.value = false;
        return;
      }
      
      // If no data, wait a bit for Firebase stream to populate
      int attempts = 0;
      while (seasonalRankings.isEmpty && attempts < 10) {
        await Future.delayed(const Duration(milliseconds: 200));
        attempts++;
        debugPrint('[DEBUG] Waiting for seasonal rankings data... attempt $attempts');
      }
      
      isLoading.value = false;
      
      if (seasonalRankings.isEmpty) {
        debugPrint('[WARNING] No seasonal rankings data available after waiting');
        // Don't set error message, just show empty state
      } else {
        debugPrint('[SUCCESS] Seasonal rankings loaded: ${seasonalRankings.length} entries');
      }
    } catch (e) {
      errorMessage.value = 'Failed to load seasonal rankings: $e';
      debugPrint('[ERROR] WeeklyPerformanceController: Failed to load seasonal rankings - $e');
      isLoading.value = false;
    }
  }

  /// Refresh all data
  Future<void> refreshAllData(String userId) async {
    await Future.wait([
      loadCurrentGameweek(),
      loadAvailableGameweeks(),
      loadWeeklyStandings(selectedGameweek.value),
      loadUserPerformance(userId, selectedGameweek.value),
      loadTeamHistory(userId),
    ]);
  }

  /// Force re-rank weekly standings by triggering a fresh data load
  Future<void> rerankWeeklyStandings() async {
    try {
      print('[INFO] WeeklyPerformanceController: Manually triggering weekly re-ranking...');
      
      // Force a fresh load of weekly standings
      await loadWeeklyStandings(selectedGameweek.value);
      
      print('[SUCCESS] WeeklyPerformanceController: Weekly re-ranking completed');
    } catch (e) {
      print('[ERROR] WeeklyPerformanceController: Failed to re-rank weekly standings: $e');
      errorMessage.value = 'Failed to re-rank weekly standings: $e';
    }
  }

  // =============================================================================
  // NEW: Firebase Real-time Methods
  // =============================================================================

  /// Initialize Firebase streams for real-time updates
  void _initializeFirebaseStreams() {
    print('[INFO] WeeklyPerformanceController: Initializing Firebase streams');
    
    // Set initial connection status
    isConnected.value = true; // Assume connected initially
    lastUpdateTime.value = 'Connecting...';
    
    // Add a small delay to ensure Firebase is ready
    Future.delayed(const Duration(milliseconds: 1000), () {
      _setupWeeklyStream();
      _setupSeasonalStream();
    });
  }

  /// Setup weekly standings Firebase stream
  void _setupWeeklyStream() {
    _weeklyStream = _firestore
        .collection(FirestoreCollections.gameweekStandings)
        .snapshots()
        .listen(
          _onWeeklyStandingsUpdate,
          onError: _onWeeklyStandingsError,
        );
  }

  /// Setup seasonal rankings Firebase stream
  void _setupSeasonalStream() {
    debugPrint('[INFO] WeeklyPerformanceController: Setting up seasonal rankings Firebase stream');
    _seasonalStream = _firestore
        .collection(FirestoreCollections.seasonalRankings)
        .snapshots()
        .listen(
          _onSeasonalRankingsUpdate,
          onError: _onSeasonalRankingsError,
        );
    debugPrint('[SUCCESS] WeeklyPerformanceController: Seasonal rankings Firebase stream set up');
  }

  /// Handle weekly standings updates from Firebase
  void _onWeeklyStandingsUpdate(QuerySnapshot snapshot) {
    try {
      print('[INFO] WeeklyPerformanceController: Weekly standings update received');
      
      if (snapshot.docs.isEmpty) {
        print('[WARNING] No weekly standings documents found');
        return;
      }

      // Find the document for the current selected gameweek
      QueryDocumentSnapshot<Map<String, dynamic>>? currentGameweekDoc;
      
      try {
        currentGameweekDoc = snapshot.docs.firstWhere(
          (doc) {
            final data = doc.data() as Map<String, dynamic>;
            return data['gameweek'] == selectedGameweek.value;
          },
        ) as QueryDocumentSnapshot<Map<String, dynamic>>;
      } catch (e) {
        // If no document found for current gameweek, use the first document
        if (snapshot.docs.isNotEmpty) {
          currentGameweekDoc = snapshot.docs.first as QueryDocumentSnapshot<Map<String, dynamic>>;
        }
      }
      
      if (currentGameweekDoc == null) {
        print('[WARNING] No documents found in gameweekStandings collection');
        return;
      }

      final data = currentGameweekDoc.data();
      final rawStandings = List<Map<String, dynamic>>.from(data['standings'] ?? []);
      
      // Ensure all standings have required fields with null safety
      final standings = rawStandings.map((standing) {
        final Map<String, dynamic> safeStanding = Map<String, dynamic>.from(standing);
        // Ensure required fields are not null
        safeStanding['userDisplayName'] = safeStanding['userDisplayName']?.toString() ?? 'Unknown';
        safeStanding['teamName'] = safeStanding['teamName']?.toString() ?? 'Unknown Team';
        return safeStanding;
      }).toList();

      // Track changes before updating
      _trackWeeklyChanges(standings);

      // Update observables
      weeklyStandings.value = standings;
      isConnected.value = true;
      lastUpdateTime.value = _formatTimeAgo(DateTime.now());
      totalUpdates.value++;

      print('[SUCCESS] Weekly standings updated: ${standings.length} entries');
      print('[DEBUG] Standings data: ${standings.map((s) => '${s['userDisplayName']?.toString() ?? 'Unknown'}: ${s['totalPoints']} pts (rank ${s['rank']})').join(', ')}');
    } catch (e) {
      print('[ERROR] WeeklyPerformanceController: Error processing weekly standings update: $e');
      errorMessage.value = 'Failed to process weekly standings update: $e';
    }
  }

  /// Handle seasonal rankings updates from Firebase
  void _onSeasonalRankingsUpdate(QuerySnapshot snapshot) {
    try {
      print('[INFO] WeeklyPerformanceController: Seasonal rankings update received - ${snapshot.docs.length} documents');
      
      if (snapshot.docs.isEmpty) {
        print('[WARNING] No seasonal rankings documents found');
        // Set loading to false if no data
        isLoading.value = false;
        return;
      }

      // Get the first document (should be current season)
      final data = snapshot.docs.first.data() as Map<String, dynamic>;
      final rawRankings = List<Map<String, dynamic>>.from(data['rankings'] ?? []);
      
      // Ensure all rankings have required fields with null safety
      final rankings = rawRankings.map((ranking) {
        final Map<String, dynamic> safeRanking = Map<String, dynamic>.from(ranking);
        // Ensure required fields are not null
        safeRanking['userDisplayName'] = safeRanking['userDisplayName']?.toString() ?? 'Unknown';
        safeRanking['teamName'] = safeRanking['teamName']?.toString() ?? 'Unknown Team';
        return safeRanking;
      }).toList();

      // Track changes before updating
      _trackSeasonalChanges(rankings);

      // Use incremental update instead of complete replacement
      _updateSeasonalRankingsIncrementally(rankings);
      isConnected.value = true;
      lastUpdateTime.value = _formatTimeAgo(DateTime.now());
      isLoading.value = false; // Ensure loading is false when data is received

      print('[SUCCESS] Seasonal rankings updated: ${rankings.length} entries');
    } catch (e) {
      print('[ERROR] WeeklyPerformanceController: Error processing seasonal rankings update: $e');
      errorMessage.value = 'Failed to process seasonal rankings update: $e';
      isLoading.value = false; // Ensure loading is false on error
    }
  }

  /// Handle weekly standings stream errors
  void _onWeeklyStandingsError(Object error) {
    print('[ERROR] WeeklyPerformanceController: Weekly standings stream error: $error');
    isConnected.value = false;
    errorMessage.value = 'Connection error: $error';
    
    // Try to reconnect after a delay
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        print('[INFO] WeeklyPerformanceController: Attempting to reconnect weekly stream...');
        _setupWeeklyStream();
      }
    });
  }

  /// Handle seasonal rankings stream errors
  void _onSeasonalRankingsError(Object error) {
    print('[ERROR] WeeklyPerformanceController: Seasonal rankings stream error: $error');
    isConnected.value = false;
    errorMessage.value = 'Connection error: $error';
    
    // Try to reconnect after a delay
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        print('[INFO] WeeklyPerformanceController: Attempting to reconnect seasonal stream...');
        _setupSeasonalStream();
      }
    });
  }

  /// Track changes in weekly standings
  void _trackWeeklyChanges(List<Map<String, dynamic>> newStandings) {
    if (_previousWeeklyData.isEmpty) {
      // First load - store current data as previous
      for (final standing in newStandings) {
        _previousWeeklyData[standing['userId']] = Map<String, dynamic>.from(standing);
      }
      return;
    }

    // Check if this is a complete recalculation by looking for recalculatedAt timestamp
    final hasRecalculationTimestamp = newStandings.any((standing) => 
        standing.containsKey('recalculatedAt') && standing['recalculatedAt'] != null);
    
    if (hasRecalculationTimestamp) {
      print('[INFO] Complete standings recalculation detected - clearing previous change tracking');
      // This is a complete recalculation, clear previous data and don't track individual changes
      _previousWeeklyData.clear();
      for (final standing in newStandings) {
        _previousWeeklyData[standing['userId']] = Map<String, dynamic>.from(standing);
      }
      
      // Add a general recalculation change
      final change = RankingChange(
        userId: 'system',
        userDisplayName: 'System',
        teamName: 'All Teams',
        oldRank: 0,
        newRank: 0,
        oldPoints: 0,
        newPoints: 0,
        timestamp: DateTime.now(),
        changeType: 'recalculation',
        direction: 'same',
      );
      
      recentChanges.insert(0, change);
      if (recentChanges.length > 10) {
        recentChanges.removeLast();
      }
      
      print('[CHANGE] Complete standings recalculation detected');
      return;
    }

    // Create a map of new standings for efficient lookup
    final newStandingsMap = <String, Map<String, dynamic>>{};
    for (final standing in newStandings) {
      newStandingsMap[standing['userId']] = standing;
    }

    // Check for removed users
    final removedUsers = <String>[];
    for (final userId in _previousWeeklyData.keys) {
      if (!newStandingsMap.containsKey(userId)) {
        removedUsers.add(userId);
      }
    }

    // Remove deleted users from previous data
    for (final userId in removedUsers) {
      _previousWeeklyData.remove(userId);
      print('[CHANGE] User removed from weekly standings: $userId');
    }

    // Compare with previous data for existing users
    for (final standing in newStandings) {
      final userId = standing['userId'];
      final previousData = _previousWeeklyData[userId];

      if (previousData != null) {
        final oldRank = previousData['rank'] ?? 0;
        final newRank = standing['rank'] ?? 0;
        final oldPoints = previousData['totalPoints'] ?? 0;
        final newPoints = standing['totalPoints'] ?? 0;

        if (oldRank != newRank || oldPoints != newPoints) {
          // Calculate direction based on rank change
          String direction = 'same';
          if (oldRank != newRank) {
            direction = newRank < oldRank ? 'up' : 'down'; // Lower rank number is better (up)
          }
          
          final change = RankingChange(
            userId: userId,
            userDisplayName: standing['userDisplayName']?.toString() ?? 'Unknown',
            teamName: standing['teamName']?.toString() ?? 'Unknown Team',
            oldRank: oldRank,
            newRank: newRank,
            oldPoints: oldPoints,
            newPoints: newPoints,
            timestamp: DateTime.now(),
            changeType: 'weekly',
            direction: direction,
          );

          recentChanges.insert(0, change);
          
          // Keep only last 10 changes
          if (recentChanges.length > 10) {
            recentChanges.removeLast();
          }

          print('[CHANGE] Weekly ranking change: ${change.userDisplayName} moved from rank $oldRank to $newRank (points: $oldPoints → $newPoints)');
        }
      } else {
        // New user added
        print('[CHANGE] New user added to weekly standings: ${standing['userDisplayName']?.toString() ?? 'Unknown'} (rank: ${standing['rank']})');
      }

      // Update previous data
      _previousWeeklyData[userId] = Map<String, dynamic>.from(standing);
    }
  }

  /// Track changes in seasonal rankings
  void _trackSeasonalChanges(List<Map<String, dynamic>> newRankings) {
    if (_previousSeasonalData.isEmpty) {
      // First load - store current data as previous
      for (final ranking in newRankings) {
        _previousSeasonalData[ranking['userId']] = Map<String, dynamic>.from(ranking);
      }
      return;
    }

    // Check if this is a complete recalculation by looking for recalculatedAt timestamp
    final hasRecalculationTimestamp = newRankings.any((ranking) => 
        ranking.containsKey('recalculatedAt') && ranking['recalculatedAt'] != null);
    
    if (hasRecalculationTimestamp) {
      print('[INFO] Complete seasonal rankings recalculation detected - clearing previous change tracking');
      // This is a complete recalculation, clear previous data and don't track individual changes
      _previousSeasonalData.clear();
      for (final ranking in newRankings) {
        _previousSeasonalData[ranking['userId']] = Map<String, dynamic>.from(ranking);
      }
      
      // Add a general recalculation change
      final change = RankingChange(
        userId: 'system',
        userDisplayName: 'System',
        teamName: 'All Teams',
        oldRank: 0,
        newRank: 0,
        oldPoints: 0,
        newPoints: 0,
        timestamp: DateTime.now(),
        changeType: 'recalculation',
        direction: 'same',
      );
      
      recentChanges.insert(0, change);
      if (recentChanges.length > 10) {
        recentChanges.removeLast();
      }
      
      print('[CHANGE] Complete seasonal rankings recalculation detected');
      return;
    }

    // Compare with previous data
    for (final ranking in newRankings) {
      final userId = ranking['userId'];
      final previousData = _previousSeasonalData[userId];

      if (previousData != null) {
        final oldRank = previousData['rank'] ?? 0;
        final newRank = ranking['rank'] ?? 0;
        final oldPoints = previousData['totalSeasonPoints'] ?? 0;
        final newPoints = ranking['totalSeasonPoints'] ?? 0;

        if (oldRank != newRank || oldPoints != newPoints) {
          // Calculate direction based on rank change
          String direction = 'same';
          if (oldRank != newRank) {
            direction = newRank < oldRank ? 'up' : 'down'; // Lower rank number is better (up)
          }
          
          final change = RankingChange(
            userId: userId,
            userDisplayName: ranking['userDisplayName']?.toString() ?? 'Unknown',
            teamName: ranking['teamName']?.toString() ?? 'Unknown Team',
            oldRank: oldRank,
            newRank: newRank,
            oldPoints: oldPoints,
            newPoints: newPoints,
            timestamp: DateTime.now(),
            changeType: 'seasonal',
            direction: direction,
          );

          recentChanges.insert(0, change);
          
          // Keep only last 10 changes
          if (recentChanges.length > 10) {
            recentChanges.removeLast();
          }

          print('[CHANGE] Seasonal ranking change: ${change.userDisplayName} moved from rank $oldRank to $newRank');
        }
      } else {
        // New user added
        print('[CHANGE] New user added to seasonal rankings: ${ranking['userDisplayName']?.toString() ?? 'Unknown'} (rank: ${ranking['rank']})');
      }

      // Update previous data
      _previousSeasonalData[userId] = Map<String, dynamic>.from(ranking);
    }
  }

  /// Format time ago for display
  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  /// Get recent changes for a specific user
  List<RankingChange> getUserRecentChanges(String userId) {
    return recentChanges.where((change) => change.userId == userId).toList();
  }

  /// Clear recent changes
  void clearRecentChanges() {
    recentChanges.clear();
  }

  /// Get connection status
  bool get isFirebaseConnected => isConnected.value;

  /// Get last update time
  String get lastUpdateTimeFormatted => lastUpdateTime.value;

  /// Get recent changes count
  int get recentChangesCount => recentChanges.length;

  /// Check if controller is still mounted
  bool get mounted => !isClosed;
}
