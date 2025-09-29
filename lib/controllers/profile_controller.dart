import 'package:get/get.dart';
import '../services/auth_service.dart';
import '../controllers/unified_points_controller.dart';
import '../controllers/firebase_fantasy_rankings_controller.dart';
import '../services/direct_firestore_service.dart';
import '../controllers/weekly_performance_controller.dart';

class ProfileController extends GetxController {
  late final AuthService _authService;
  late final UnifiedPointsController _unifiedPointsController;
  late final DirectFirestoreService _directFirestoreService;
  late final WeeklyPerformanceController _weeklyPerformanceController;

  // Observable gameplay statistics
  final RxInt gamesPlayed = 0.obs;
  final RxString winRate = '0%'.obs;
  final RxInt totalPoints = 0.obs;
  final RxString selectedEplTeam = 'Not Selected'.obs;
  final RxInt currentGameweek = 1.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    try {
      _authService = Get.find<AuthService>();
      _unifiedPointsController = Get.find<UnifiedPointsController>();
      _directFirestoreService = Get.find<DirectFirestoreService>();
      _weeklyPerformanceController = Get.find<WeeklyPerformanceController>();
      
      // Load gameplay statistics with a small delay to ensure other controllers are ready
      Future.delayed(const Duration(milliseconds: 500), () {
        loadGameplayStats();
      });
    } catch (e) {
      print('[ERROR] ProfileController initialization: $e');
    }
  }

  /// Load all gameplay statistics for the profile screen
  Future<void> loadGameplayStats() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final user = _authService.currentUser;
      if (user == null) {
        errorMessage.value = 'User not authenticated';
        return;
      }

      print('[INFO] ProfileController: Loading gameplay stats for user: ${user.uid}');

      // Load all stats in parallel
      await Future.wait([
        _loadGamesPlayed(),
        _loadTotalPoints(),
        _loadSelectedEplTeam(user.uid),
        _loadCurrentGameweek(),
        _loadWinRate(user.uid),
      ]);

      print('[SUCCESS] ProfileController: All gameplay stats loaded successfully');
    } catch (e) {
      print('[ERROR] ProfileController: Error loading gameplay stats: $e');
      errorMessage.value = 'Failed to load gameplay statistics';
    } finally {
      isLoading.value = false;
    }
  }

  /// Load games played (finished gameweeks up to current gameweek)
  Future<void> _loadGamesPlayed() async {
    try {
      // Get current gameweek first
      await _loadCurrentGameweek();
      
      // Try to get actual games played from user's gameweek data
      final user = _authService.currentUser;
      print('[DEBUG] ProfileController: Current user: ${user?.uid}');
      if (user != null) {
        try {
          final userPoints = _unifiedPointsController.currentUserPoints;
          print('[DEBUG] ProfileController: userPoints is null: ${userPoints == null}');
          if (userPoints != null) {
            print('[DEBUG] ProfileController: gameweekBreakdown keys: ${userPoints.gameweekBreakdown.keys.toList()}');
            // Count gameweeks where user has data (indicating they participated)
            final gameweeksWithData = userPoints.gameweekBreakdown.keys
                .where((gameweek) => gameweek.isNotEmpty)
                .length;
            gamesPlayed.value = gameweeksWithData;
            print('[INFO] ProfileController: Games played from user data: $gameweeksWithData');
            return;
          }
        } catch (e) {
          print('[WARNING] ProfileController: Could not get games played from user data: $e');
        }
      }
      
      // Fallback: Games played = current gameweek - 1 (since current gameweek is ongoing)
      final played = (currentGameweek.value - 1).clamp(0, 38);
      gamesPlayed.value = played;
      
      print('[INFO] ProfileController: Games played calculated from gameweek: $played (current gameweek: ${currentGameweek.value})');
    } catch (e) {
      print('[ERROR] ProfileController: Error loading games played: $e');
      gamesPlayed.value = 0;
    }
  }

  /// Load total points from unified points system
  Future<void> _loadTotalPoints() async {
    try {
      print('[DEBUG] ProfileController: Checking UnifiedPointsController...');
      
      final userPoints = _unifiedPointsController.currentUserPoints;
      print('[DEBUG] ProfileController: currentUserPoints is null: ${userPoints == null}');
      
      if (userPoints != null) {
        totalPoints.value = userPoints.totalPoints;
        print('[INFO] ProfileController: Total points loaded: ${userPoints.totalPoints}');
      } else {
        totalPoints.value = 0;
        print('[WARNING] ProfileController: No unified points data available');
        print('[DEBUG] ProfileController: UnifiedPointsController status: ${_unifiedPointsController.hasUserPoints}');
      }
    } catch (e) {
      print('[ERROR] ProfileController: Error loading total points: $e');
      totalPoints.value = 0;
    }
  }

  /// Load user's selected EPL team
  Future<void> _loadSelectedEplTeam(String userId) async {
    try {
      final userTeam = await _directFirestoreService.getUserTeam(userId);
      if (userTeam != null && userTeam['teamName'] != null) {
        selectedEplTeam.value = userTeam['teamName'];
        print('[INFO] ProfileController: Selected EPL team: ${userTeam['teamName']}');
      } else {
        selectedEplTeam.value = 'Not Selected';
        print('[WARNING] ProfileController: No EPL team selected');
      }
    } catch (e) {
      print('[ERROR] ProfileController: Error loading selected EPL team: $e');
      selectedEplTeam.value = 'Not Selected';
    }
  }

  /// Load current gameweek
  Future<void> _loadCurrentGameweek() async {
    try {
      // Try to get current gameweek from FirebaseFantasyRankingsController first
      try {
        final rankingsController = Get.find<FirebaseFantasyRankingsController>();
        currentGameweek.value = rankingsController.currentGameweek;
        print('[INFO] ProfileController: Current gameweek from rankings controller: ${currentGameweek.value}');
      } catch (e) {
        print('[WARNING] ProfileController: Rankings controller not available, using weekly controller');
        currentGameweek.value = _weeklyPerformanceController.currentGameweek.value;
      }
      
      if (currentGameweek.value <= 0) {
        // Fallback: use available gameweeks to determine current gameweek
        try {
          final rankingsController = Get.find<FirebaseFantasyRankingsController>();
          final availableWeeks = rankingsController.availableGameweeks;
          if (availableWeeks.isNotEmpty) {
            currentGameweek.value = availableWeeks.last;
            print('[INFO] ProfileController: Using latest available gameweek: ${currentGameweek.value}');
          } else {
            currentGameweek.value = 7; // Default to week 7 since we have data up to week 7
            print('[INFO] ProfileController: Using default gameweek: ${currentGameweek.value}');
          }
        } catch (e) {
          currentGameweek.value = 7; // Fallback to week 7
          print('[WARNING] ProfileController: Using fallback gameweek: ${currentGameweek.value}');
        }
      }
      
      print('[INFO] ProfileController: Final current gameweek: ${currentGameweek.value}');
    } catch (e) {
      print('[ERROR] ProfileController: Error loading current gameweek: $e');
      currentGameweek.value = 7; // Safe fallback
    }
  }

  /// Load win rate based on EPL team performance (placeholder for now)
  Future<void> _loadWinRate(String userId) async {
    try {
      // TODO: Implement actual EPL team win rate calculation
      // For now, we'll skip this as requested by user
      winRate.value = 'N/A';
      print('[INFO] ProfileController: Win rate calculation skipped (not available)');
    } catch (e) {
      print('[ERROR] ProfileController: Error loading win rate: $e');
      winRate.value = 'N/A';
    }
  }


  /// Refresh all gameplay statistics
  Future<void> refreshStats() async {
    await loadGameplayStats();
  }

  /// Get formatted total points
  String get formattedTotalPoints {
    final points = totalPoints.value;
    if (points >= 1000000) {
      return '${(points / 1000000).toStringAsFixed(1)}M';
    } else if (points >= 1000) {
      return '${(points / 1000).toStringAsFixed(1)}K';
    } else {
      return points.toString();
    }
  }

  /// Get formatted games played
  String get formattedGamesPlayed {
    return gamesPlayed.value.toString();
  }

  /// Get formatted win rate
  String get formattedWinRate {
    return winRate.value;
  }

  /// Get formatted selected EPL team
  String get formattedSelectedEplTeam {
    return selectedEplTeam.value;
  }
}
