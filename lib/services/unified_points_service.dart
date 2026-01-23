import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'api_service.dart';
import '../models/unified_points_model.dart';

/// Unified Points Service with API-based data fetching
/// Data is loaded on-demand and refreshed via pull-to-refresh (no real-time listeners)
class UnifiedPointsService extends GetxService {
  final ApiService _apiService = ApiService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Observable data with real-time updates
  final Rx<UnifiedUserPoints?> currentUserPoints = Rx<UnifiedUserPoints?>(null);
  final RxList<SeasonalRanking> seasonalRankings = <SeasonalRanking>[].obs;
  final RxList<GameweekRanking> gameweekRankings = <GameweekRanking>[].obs;
  final RxList<UnifiedPointsTransaction> userTransactions = <UnifiedPointsTransaction>[].obs;
  
  // State management
  final RxBool isLoading = false.obs;
  final RxBool isConnected = true.obs;
  final RxString errorMessage = ''.obs;
  final RxInt currentGameweek = 1.obs;
  final RxString currentSeason = '2025/26'.obs;

  // No real-time listeners - all data loaded via API on demand

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  void onInit() {
    super.onInit();
    debugPrint('[INFO] UnifiedPointsService: Initializing - no real-time listeners, data loads on demand');
    
    // Clear data when user signs out
    _auth.authStateChanges().listen((User? user) {
      if (user == null) {
        debugPrint('[INFO] UnifiedPointsService: User signed out, clearing data');
        _clearAllData();
      }
    });
  }

  @override
  void onClose() {
    _clearAllData();
    super.onClose();
  }

  /// Load user points from API
  Future<void> loadUserPoints() async {
    final userId = currentUserId;
    if (userId == null) {
      debugPrint('[WARNING] UnifiedPointsService: No user ID available');
      return;
    }

    try {
      isLoading.value = true;
      errorMessage.value = '';
      debugPrint('[INFO] UnifiedPointsService: Loading user points from API for: $userId');

      final response = await _apiService.get('/api/user-points/user/$userId');
      
      if (response.success && response.data != null) {
        // Backend returns: { success: true, data: userPoints, message: ... }
        // ApiService.get() wraps this in ApiResponse, so response.data is the full JSON object
        final responseData = response.data as Map<String, dynamic>;
        
        // Extract the actual user points data from the nested 'data' field
        final userPointsData = responseData['data'] as Map<String, dynamic>?;
        
        if (userPointsData == null) {
          throw Exception('Invalid response format: missing data field');
        }
        
        final userPoints = UnifiedUserPoints.fromMap(userPointsData);
        currentUserPoints.value = userPoints;
        debugPrint('[SUCCESS] UnifiedPointsService: User points loaded - Total: ${userPoints.totalPoints}, Rank: ${userPoints.rank}');
        isConnected.value = true;
      } else {
        throw Exception('Failed to load user points: ${response.message}');
      }
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to load user points: $e');
      errorMessage.value = e.toString();
      isConnected.value = false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Load seasonal rankings from API
  Future<void> loadSeasonalRankings({int limit = 1000}) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      debugPrint('[INFO] UnifiedPointsService: Loading seasonal rankings from API (limit: $limit)');

      final response = await _apiService.get(
        '/api/user-points/rankings',
        queryParams: {'limit': limit.toString()},
      );
      
      if (response.success && response.data != null) {
        // Backend returns: { success: true, data: { season, rankings, totalUsers }, message: ... }
        final responseData = response.data as Map<String, dynamic>;
        final nestedData = responseData['data'] as Map<String, dynamic>?;
        
        if (nestedData == null) {
          throw Exception('Invalid response format: missing data field');
        }
        
        final rankingsList = nestedData['rankings'] as List<dynamic>? ?? [];
        
        final List<SeasonalRanking> rankings = [];
        for (int i = 0; i < rankingsList.length; i++) {
          final rankingData = rankingsList[i] as Map<String, dynamic>;
          final ranking = SeasonalRanking(
            userId: rankingData['userId'] ?? '',
            displayName: rankingData['displayName'] ?? 'Unknown User',
            teamName: rankingData['teamName'] ?? 'Unknown Team',
            totalPoints: rankingData['totalPoints'] ?? 0,
            rank: rankingData['rank'] ?? (i + 1),
            percentile: rankingData['percentile']?.toDouble() ?? _calculatePercentile(i + 1, rankingsList.length),
            createdAt: DateTime.now(),
          );
          rankings.add(ranking);
        }
        
        seasonalRankings.assignAll(rankings);
        debugPrint('[SUCCESS] UnifiedPointsService: Seasonal rankings loaded - ${rankings.length} users');
        isConnected.value = true;
      } else {
        throw Exception('Failed to load seasonal rankings: ${response.message}');
      }
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to load seasonal rankings: $e');
      errorMessage.value = e.toString();
      isConnected.value = false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Load gameweek rankings from API
  Future<void> loadGameweekRankings(int gameweek, {String? season}) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      final targetSeason = season ?? currentSeason.value.replaceAll('/', '-');
      debugPrint('[INFO] UnifiedPointsService: Loading gameweek rankings from API for gameweek $gameweek, season $targetSeason');

      final response = await _apiService.get('/api/user-points/gameweek-rankings/$gameweek');
      
      if (response.success && response.data != null) {
        // Backend returns: { success: true, data: { gameweek, season, rankings, totalUsers }, message: ... }
        final responseData = response.data as Map<String, dynamic>;
        final nestedData = responseData['data'] as Map<String, dynamic>?;
        
        if (nestedData == null) {
          throw Exception('Invalid response format: missing data field');
        }
        
        final rankingsList = nestedData['rankings'] as List<dynamic>? ?? [];
        
        final List<GameweekRanking> rankings = [];
        for (final rankingData in rankingsList) {
          final ranking = GameweekRanking.fromMap(rankingData as Map<String, dynamic>);
          rankings.add(ranking);
        }
        
        gameweekRankings.assignAll(rankings);
        debugPrint('[SUCCESS] UnifiedPointsService: Gameweek rankings loaded - ${rankings.length} users');
        isConnected.value = true;
      } else {
        throw Exception('Failed to load gameweek rankings: ${response.message}');
      }
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to load gameweek rankings: $e');
      errorMessage.value = e.toString();
      isConnected.value = false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Clear all data
  void _clearAllData() {
    currentUserPoints.value = null;
    seasonalRankings.clear();
    gameweekRankings.clear();
    userTransactions.clear();
  }

  // Removed _loadCurrentGameweek - gameweek is set when loading gameweek rankings

  /// Calculate percentile
  double _calculatePercentile(int rank, int totalUsers) {
    if (totalUsers == 0) return 0.0;
    return ((totalUsers - rank + 1) / totalUsers) * 100;
  }

  /// Get user's gameweek points for a specific gameweek
  Future<GameweekData?> getUserGameweekPoints(int gameweek) async {
    try {
      final userId = currentUserId;
      if (userId == null) return null;

      final userPoints = currentUserPoints.value;
      if (userPoints == null) return null;

      final gameweekData = userPoints.gameweekBreakdown[gameweek.toString()];
      return gameweekData;
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to get gameweek points: $e');
      return null;
    }
  }

  /// Refresh all data manually (for pull-to-refresh)
  Future<void> refreshData() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      debugPrint('[INFO] UnifiedPointsService: Refreshing all data...');
      
      final userId = currentUserId;
      if (userId == null) {
        debugPrint('[WARNING] UnifiedPointsService: No user ID, cannot refresh');
        return;
      }

      // Load all data in parallel
      await Future.wait([
        loadUserPoints(),
        loadSeasonalRankings(),
        if (currentGameweek.value > 0) loadGameweekRankings(currentGameweek.value),
      ]);
      
      debugPrint('[SUCCESS] UnifiedPointsService: All data refreshed successfully');
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to refresh data: $e');
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Get user's current rank from seasonal rankings
  int? getCurrentUserRank() {
    final userId = currentUserId;
    if (userId == null) return null;
    
    final userRanking = seasonalRankings.firstWhereOrNull(
      (ranking) => ranking.userId == userId,
    );
    
    return userRanking?.rank;
  }

  /// Get user's current percentile from seasonal rankings
  double? getCurrentUserPercentile() {
    final userId = currentUserId;
    if (userId == null) return null;
    
    final userRanking = seasonalRankings.firstWhereOrNull(
      (ranking) => ranking.userId == userId,
    );
    
    return userRanking?.percentile;
  }

  /// Get user's gameweek rank for a specific gameweek
  int getGameweekRank(int gameweek) {
    final userPoints = currentUserPoints.value;
    if (userPoints == null) return 0;
    
    // Check if gameweek rank is available in gameweekBreakdown
    final gameweekData = userPoints.gameweekBreakdown[gameweek.toString()];
    if (gameweekData != null) {
      return gameweekData.rank ?? 0;
    }
    
    // Fallback: try to find in gameweek rankings
    final userId = currentUserId;
    if (userId != null) {
      final userRanking = gameweekRankings.firstWhereOrNull(
        (ranking) => ranking.userId == userId,
      );
      return userRanking?.rank ?? 0;
    }
    
    return 0;
  }

  /// Check if user has points data
  bool get hasUserPoints => currentUserPoints.value != null;

  /// Get total points for current user
  int get totalPoints => currentUserPoints.value?.totalPoints ?? 0;

  /// Get rank for current user
  int get rank => currentUserPoints.value?.rank ?? 0;

  /// Get percentile for current user
  double get percentile => currentUserPoints.value?.percentile ?? 0.0;

  /// Get points breakdown for current user
  PointsBreakdown get pointsBreakdown => currentUserPoints.value?.breakdown ?? PointsBreakdown();
}
