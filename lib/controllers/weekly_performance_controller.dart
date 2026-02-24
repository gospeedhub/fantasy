import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../services/gameweek_firestore_service.dart';
import '../services/unified_points_service.dart';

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
  // Using UnifiedPointsService for data to avoid duplicate listeners
  late final UnifiedPointsService _unifiedPointsService;

  // Observable variables
  final RxList<Map<String, dynamic>> weeklyStandings =
      <Map<String, dynamic>>[].obs;
  final Rx<Map<String, dynamic>?> userPerformance = Rx<Map<String, dynamic>?>(
    null,
  );
  final Rx<Map<String, dynamic>?> teamHistory = Rx<Map<String, dynamic>?>(null);
  final RxInt currentGameweek = 0.obs;
  final RxInt selectedGameweek = 1.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxList<int> availableGameweeks = <int>[].obs;

  // NEW: Firebase real-time features
  final RxBool isConnected = true.obs;
  final RxString lastUpdateTime = ''.obs;
  final RxInt totalUpdates = 0.obs;
  final RxList<RankingChange> recentChanges = <RankingChange>[].obs;
  final RxList<Map<String, dynamic>> seasonalRankings =
      <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    // Initialize UnifiedPointsService
    _unifiedPointsService = Get.find<UnifiedPointsService>();

    loadCurrentGameweek();
    loadAvailableGameweeks();
    _setupBindings();
  }

  @override
  void onClose() {
    super.onClose();
  }

  /// Setup bindings to UnifiedPointsService
  void _setupBindings() {
    // Bind seasonal rankings
    ever(_unifiedPointsService.seasonalRankings, (rankings) {
      seasonalRankings.value = rankings.map((r) => r.toMap()).toList();
      _calculateRankingChanges(isSeasonal: true);
    });

    // Bind gameweek rankings
    ever(_unifiedPointsService.gameweekRankings, (rankings) {
      weeklyStandings.value = rankings.map((r) => r.toMap()).toList();
      _calculateRankingChanges(isSeasonal: false);
    });

    // Bind connection status and metadata
    ever(_unifiedPointsService.isConnected, (connected) {
      isConnected.value = connected;
    });
    ever(_unifiedPointsService.lastUpdateTime, (time) {
      lastUpdateTime.value = time;
    });
    ever(_unifiedPointsService.totalUpdates, (updates) {
      totalUpdates.value = updates;
    });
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
          debugPrint(
            '[SUCCESS] WeeklyPerformanceController: Current gameweek loaded from Firestore: ${currentGameweek.value}',
          );
          return;
        }
      } catch (e) {
        debugPrint(
          '[WARNING] WeeklyPerformanceController: GameweekFirestoreService failed: $e',
        );
      }

      // Fallback to safe default
      currentGameweek.value = 7;
      selectedGameweek.value = currentGameweek.value;
      debugPrint(
        '[INFO] WeeklyPerformanceController: Using safe fallback gameweek: ${currentGameweek.value}',
      );
      return;
    } catch (e) {
      errorMessage.value = 'Failed to load current gameweek: $e';
      print('Error loading current gameweek: $e');

      // Fallback to safe default
      currentGameweek.value = 7;
      selectedGameweek.value = currentGameweek.value;
      debugPrint(
        '[WARNING] WeeklyPerformanceController: Using safe fallback gameweek after error: ${currentGameweek.value}',
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Deprecated: API call removed, handled by UnifiedPointsService via _unifiedPointsService.loadSeasonalRankings() if needed,
  // but preferably just listening to the stream as set up in _setupBindings.
  Future<ApiResponse> getSeasonalRankings({String season = '2025/26'}) async {
    // Just returning empty success to avoid breaking callers, or we could redirect to refresh unified service.
    return ApiResponse(
      success: true,
      data: seasonalRankings,
      message: 'Successfully retrieved seasonal rankings',
    );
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
      print(
        '[DEBUG] WeeklyPerformanceController: Already loading gameweeks, skipping',
      );
      return;
    }

    // Debounce: Don't load more than once every 2 minutes (120 seconds)
    // This data doesn't change frequently, so we can cache it longer
    final now = DateTime.now();
    if (_lastGameweeksLoad != null) {
      final timeSinceLastLoad = now.difference(_lastGameweeksLoad!);
      if (timeSinceLastLoad.inSeconds < 120) {
        print(
          '[DEBUG] WeeklyPerformanceController: Gameweeks load debounced (last load ${timeSinceLastLoad.inSeconds}s ago, cache valid for 120s)',
        );
        return;
      }
    }

    try {
      _isLoadingGameweeks = true;
      _lastGameweeksLoad = now;
      print(
        '[INFO] WeeklyPerformanceController: Loading gameweeks with standings',
      );
      final response = await _apiService.get(
        '/api/weekly/gameweeks-with-standings',
      );
      if (response.success == true) {
        // Handle different response structures
        dynamic data = response.data;
        if (data is Map<String, dynamic>) {
          // If it's a map, try to extract the array from 'data' field
          data = data['data'];
        }

        if (data is List) {
          availableGameweeks.value = List<int>.from(data);
          print(
            '[STATUS] Available gameweeks with standings: ${availableGameweeks.length}',
          );
        } else {
          print('[WARNING] Unexpected data format: ${data.runtimeType}');
          availableGameweeks.value = [];
        }
      } else {
        print(
          '[WARNING] Failed to load gameweeks with standings: ${response.message}',
        );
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
    // For specific gameweeks, we delegate to UnifiedPointsService
    try {
      isLoading.value = true;
      await _unifiedPointsService.loadGameweekRankings(gameweek);
    } catch (e) {
      errorMessage.value = 'Failed to load weekly standings: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Load user's weekly performance
  Future<void> loadUserPerformance(String userId, int gameweek) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.get(
        '/api/weekly/performance/$userId/$gameweek',
      );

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
      print(
        '[REFRESHING] WeeklyPerformanceController: Loading team history for user: $userId',
      );
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.get('/api/weekly/history/$userId');

      print(
        '[INFO] WeeklyPerformanceController: Response received - success: ${response.success}',
      );
      print(
        '[INFO] WeeklyPerformanceController: Response data: ${response.data}',
      );
      print(
        '[INFO] WeeklyPerformanceController: Response message: ${response.message}',
      );

      if (response.success == true) {
        teamHistory.value = response.data;
        print(
          '[SUCCESS] WeeklyPerformanceController: Team history loaded successfully',
        );
      } else {
        errorMessage.value = response.message;
        teamHistory.value = null;
        print(
          '[ERROR] WeeklyPerformanceController: Failed to load team history: ${response.message}',
        );
      }
    } catch (e) {
      errorMessage.value = 'Failed to load team history: $e';
      print(
        '[ERROR] WeeklyPerformanceController: Error loading team history: $e',
      );
      teamHistory.value = null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Get gameweek status
  Future<Map<String, dynamic>?> getGameweekStatus(int gameweek) async {
    try {
      final response = await _apiService.get(
        '/api/weekly/gameweek/$gameweek/status',
      );

      if (response.success == true) {
        return response.data;
      }
      return null;
    } catch (e) {
      print('Error getting gameweek status: $e');
      return null;
    }
  }

  /// Get gameweek fixtures
  Future<List<Map<String, dynamic>>> getGameweekFixtures(int gameweek) async {
    try {
      final response = await _apiService.get(
        '/api/weekly/gameweek/$gameweek/fixtures',
      );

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
      // For seasonal view, just ensure loading is false since UnifiedPointsService handles the data
      isLoading.value = false;
      debugPrint(
        '[INFO] Switched to seasonal view - UnifiedPointsService stream will handle data updates',
      );
    }
  }

  /// Get user's rank in current standings
  int? getUserRank(String userId) {
    final userIndex = weeklyStandings.indexWhere(
      (standing) => standing['userId'] == userId,
    );
    return userIndex != -1 ? weeklyStandings[userIndex]['rank'] : null;
  }

  /// Get user's points in current standings
  int? getUserPoints(String userId) {
    final userIndex = weeklyStandings.indexWhere(
      (standing) => standing['userId'] == userId,
    );
    return userIndex != -1 ? weeklyStandings[userIndex]['points'] : null;
  }

  /// Get user's team name in current standings
  String? getUserTeamName(String userId) {
    final userIndex = weeklyStandings.indexWhere(
      (standing) => standing['userId'] == userId,
    );
    return userIndex != -1 ? weeklyStandings[userIndex]['teamName'] : null;
  }

  /// Check if user is in top performers
  bool isUserInTopPerformers(String userId, int topCount) {
    final userRank = getUserRank(userId);
    return userRank != null && userRank <= topCount;
  }

  /// Get performance trend (improving, declining, stable)
  String getPerformanceTrend(String userId) {
    if (teamHistory.value == null ||
        teamHistory.value!['gameweekHistory'] == null) {
      return 'stable';
    }

    final gameweekHistory = List<Map<String, dynamic>>.from(
      teamHistory.value!['gameweekHistory'],
    );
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
    if (teamHistory.value == null ||
        teamHistory.value!['gameweekHistory'] == null) {
      return [];
    }
    return List<Map<String, dynamic>>.from(
      teamHistory.value!['gameweekHistory'],
    );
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

      debugPrint(
        '[INFO] WeeklyPerformanceController: Loading seasonal rankings from Firebase stream',
      );

      // Check if we already have data from Firebase stream
      if (seasonalRankings.isNotEmpty) {
        debugPrint(
          '[INFO] Seasonal rankings already available from Firebase stream: ${seasonalRankings.length} entries',
        );
        isLoading.value = false;
        return;
      }

      // If no data, wait a bit for Firebase stream to populate
      int attempts = 0;
      while (seasonalRankings.isEmpty && attempts < 10) {
        await Future.delayed(const Duration(milliseconds: 200));
        attempts++;
        debugPrint(
          '[DEBUG] Waiting for seasonal rankings data... attempt $attempts',
        );
      }

      isLoading.value = false;

      if (seasonalRankings.isEmpty) {
        debugPrint(
          '[WARNING] No seasonal rankings data available after waiting',
        );
        // Don't set error message, just show empty state
      } else {
        debugPrint(
          '[SUCCESS] Seasonal rankings loaded: ${seasonalRankings.length} entries',
        );
      }
    } catch (e) {
      errorMessage.value = 'Failed to load seasonal rankings: $e';
      debugPrint(
        '[ERROR] WeeklyPerformanceController: Failed to load seasonal rankings - $e',
      );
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
      print(
        '[INFO] WeeklyPerformanceController: Manually triggering weekly re-ranking...',
      );

      // Force a fresh load of weekly standings
      await loadWeeklyStandings(selectedGameweek.value);

      print(
        '[SUCCESS] WeeklyPerformanceController: Weekly re-ranking completed',
      );
    } catch (e) {
      print(
        '[ERROR] WeeklyPerformanceController: Failed to re-rank weekly standings: $e',
      );
      errorMessage.value = 'Failed to re-rank weekly standings: $e';
    }
  }

  // =============================================================================
  // NEW: Firebase Real-time Methods
  // =============================================================================

  // (Removed direct Firestore stream initializations and handlers as we now use UnifiedPointsService)

  /// Calculate ranking changes based on updates
  void _calculateRankingChanges({required bool isSeasonal}) {
    // Stub for future implementation
    // This method is called when rankings update to calculate up/down movement
  }

  /// Get total seasonal points for a user
  int getSeasonalPoints(String userId) {
    // This is now purely based on the seasonalRankings list we maintain sync with
    return seasonalRankings.firstWhereOrNull(
          (r) => r['userId'] == userId,
        )?['totalPoints'] ??
        0;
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
