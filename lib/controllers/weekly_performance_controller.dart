import 'package:get/get.dart';
import '../services/api_service.dart';
import 'auto_refresh_controller.dart';

class WeeklyPerformanceController extends GetxController {
  final ApiService _apiService = ApiService();

  // Observable variables
  final RxList<Map<String, dynamic>> weeklyStandings = <Map<String, dynamic>>[].obs;
  final Rx<Map<String, dynamic>?> userPerformance = Rx<Map<String, dynamic>?>(null);
  final Rx<Map<String, dynamic>?> teamHistory = Rx<Map<String, dynamic>?>(null);
  final RxInt currentGameweek = 0.obs;
  final RxInt selectedGameweek = 1.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxList<int> availableGameweeks = <int>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadCurrentGameweek();
    loadAvailableGameweeks();
    _registerWithAutoRefresh();
  }
  
  /// Register this controller with AutoRefreshController
  void _registerWithAutoRefresh() {
    try {
      final autoRefreshController = Get.find<AutoRefreshController>();
      autoRefreshController.weeklyPerformanceController = this;
      print('✅ WeeklyPerformanceController: Registered with AutoRefreshController');
    } catch (e) {
      print('⚠️ WeeklyPerformanceController: AutoRefreshController not found: $e');
    }
  }
  
  /// Refresh all data (used by AutoRefreshController)
  Future<void> refreshData() async {
    print('🔄 WeeklyPerformanceController: Refreshing all data');
    await Future.wait([
      loadCurrentGameweek(),
      loadAvailableGameweeks(),
    ]);
  }

  /// Load current gameweek
  Future<void> loadCurrentGameweek() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.get('/api/weekly/current-gameweek');
      if (response.success == true) {
        currentGameweek.value = response.data['current'] ?? 1;
        selectedGameweek.value = currentGameweek.value;
      }
    } catch (e) {
      errorMessage.value = 'Failed to load current gameweek: $e';
      print('Error loading current gameweek: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Get seasonal rankings
  Future<ApiResponse> getSeasonalRankings({String season = '2025/26'}) async {
    try {
      print('🏆 WeeklyPerformanceController: Getting seasonal rankings for $season');
      final response = await _apiService.get('/api/weekly/seasonal-rankings?season=$season');
      print('📊 Seasonal rankings response: ${response.success}');
      return response;
    } catch (e) {
      print('❌ Error getting seasonal rankings: $e');
      return ApiResponse(
        success: false,
        data: null,
        message: 'Failed to get seasonal rankings: $e'
      );
    }
  }

  /// Load available gameweeks (only those with standings data)
  Future<void> loadAvailableGameweeks() async {
    try {
      print('🚀 WeeklyPerformanceController: Loading gameweeks with standings');
      final response = await _apiService.get('/api/weekly/gameweeks-with-standings');
      if (response.success == true) {
        print('📊 Raw response data: ${response.data}');
        print('📊 Response data type: ${response.data.runtimeType}');
        
        // Handle different response structures
        dynamic data = response.data;
        if (data is Map<String, dynamic>) {
          // If it's a map, try to extract the array from 'data' field
          data = data['data'];
        }
        
        if (data is List) {
          availableGameweeks.value = List<int>.from(data);
          print('📊 Available gameweeks with standings: ${availableGameweeks.length}');
        } else {
          print('⚠️ Unexpected data format: ${data.runtimeType}');
          availableGameweeks.value = [];
        }
      } else {
        print('⚠️ Failed to load gameweeks with standings: ${response.message}');
        // Fallback to empty list if no standings exist
        availableGameweeks.value = [];
      }
    } catch (e) {
      print('❌ Error loading available gameweeks: $e');
      // Fallback to empty list if error occurs
      availableGameweeks.value = [];
    }
  }

  /// Load weekly standings for a specific gameweek
  Future<void> loadWeeklyStandings(int gameweek, {int? limit}) async {
    try {
      print('🚀 WeeklyPerformanceController: Starting loadWeeklyStandings for gameweek $gameweek');
      isLoading.value = true;
      errorMessage.value = '';

      final queryParams = <String, String>{};
      if (limit != null) queryParams['limit'] = limit.toString();

      print('🚀 WeeklyPerformanceController: Making API call to /api/weekly/standings/$gameweek');
      final response = await _apiService.get(
        '/api/weekly/standings/$gameweek',
        queryParams: queryParams,
      );
      print('🚀 WeeklyPerformanceController: API call completed, response.success = ${response.success}');

      if (response.success == true) {
        print('📊 WeeklyStandings API Response: ${response.data}');
        print('📊 Response data type: ${response.data.runtimeType}');
        
        // The response.data contains the backend response structure
        // We need to access the inner 'data' field which contains the actual standings
        final backendData = response.data['data'];
        print('📊 Backend data: $backendData');
        print('📊 Backend data type: ${backendData.runtimeType}');
        
        if (backendData != null && backendData.containsKey('standings')) {
          final standingsData = backendData['standings'];
          print('📊 Standings data: $standingsData');
          print('📊 Standings data type: ${standingsData.runtimeType}');
          
          weeklyStandings.value = List<Map<String, dynamic>>.from(standingsData ?? []);
          print('📊 Weekly standings loaded: ${weeklyStandings.length} items');
        } else {
          print('⚠️ No standings key found in backend data');
          weeklyStandings.value = [];
        }
      } else {
        print('❌ API returned error: ${response.message}');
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
      print('🔄 WeeklyPerformanceController: Loading team history for user: $userId');
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.get('/api/weekly/history/$userId');
      
      print('📥 WeeklyPerformanceController: Response received - success: ${response.success}');
      print('📥 WeeklyPerformanceController: Response data: ${response.data}');
      print('📥 WeeklyPerformanceController: Response message: ${response.message}');
      
      if (response.success == true) {
        teamHistory.value = response.data;
        print('✅ WeeklyPerformanceController: Team history loaded successfully');
      } else {
        errorMessage.value = response.message;
        teamHistory.value = null;
        print('❌ WeeklyPerformanceController: Failed to load team history: ${response.message}');
      }
    } catch (e) {
      errorMessage.value = 'Failed to load team history: $e';
      print('❌ WeeklyPerformanceController: Error loading team history: $e');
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
}
