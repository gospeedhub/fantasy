import 'package:get/get.dart';
import '../services/auth_service.dart';
import '../controllers/unified_points_controller.dart';
import '../services/unified_points_service.dart';
import '../models/unified_points_model.dart';
import '../services/direct_firestore_service.dart';
import '../services/gameweek_firestore_service.dart';
import '../controllers/weekly_performance_controller.dart';
import '../controllers/fixtures_controller.dart';
import '../controllers/firebase_fantasy_rankings_controller.dart';
import '../controllers/referral_controller.dart';
import '../controllers/points_controller.dart';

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
    print('[DEBUG] ╔════════════════════════════════════════════════════════╗');
    print('[DEBUG] ║  PROFILE CONTROLLER: Initializing...                   ║');
    print('[DEBUG] ╚════════════════════════════════════════════════════════╝');
    
    try {
      _authService = Get.find<AuthService>();
      print('[DEBUG] ✅ AuthService found');
      
      _directFirestoreService = Get.find<DirectFirestoreService>();
      print('[DEBUG] ✅ DirectFirestoreService found');
      
      
      _weeklyPerformanceController = Get.find<WeeklyPerformanceController>();
      print('[DEBUG] ✅ WeeklyPerformanceController found');
      
      // Initialize UnifiedPointsController - the proper controller for UserPoints collection
      try {
        _unifiedPointsController = Get.find<UnifiedPointsController>();
        print('[DEBUG] ✅ UnifiedPointsController found');
        print('[DEBUG]    - Initialized: ${_unifiedPointsController.isInitialized.value}');
        print('[DEBUG]    - Has User Points: ${_unifiedPointsController.hasUserPoints}');
      } catch (e) {
        print('[DEBUG] ⚠️  UnifiedPointsController not found, creating new instance...');
        _unifiedPointsController = Get.put(UnifiedPointsController());
        print('[DEBUG] ✅ UnifiedPointsController created');
      }
      
      print('[INFO] ProfileController: All controllers initialized successfully');
      
      // Set up reactive listener for UnifiedPointsController data changes
      _setupUnifiedPointsListener();
      
      print('[INFO] ProfileController: Scheduling data load in 2000ms to ensure UnifiedPointsController is ready...');
      
      // Load gameplay statistics with a delay to ensure UnifiedPointsController is ready
      Future.delayed(const Duration(milliseconds: 2000), () {
        loadGameplayStats();
      });
    } catch (e, stackTrace) {
      print('[ERROR] ╔════════════════════════════════════════════════════════╗');
      print('[ERROR] ║  PROFILE CONTROLLER INITIALIZATION FAILED              ║');
      print('[ERROR] ╠════════════════════════════════════════════════════════╣');
      print('[ERROR] ║  Error: $e');
      print('[ERROR] ║  Stack Trace: $stackTrace');
      print('[ERROR] ║  Available Services:');
      print('[ERROR] ║    - AuthService: ${Get.isRegistered<AuthService>()}');
      print('[ERROR] ║    - DirectFirestoreService: ${Get.isRegistered<DirectFirestoreService>()}');
      print('[ERROR] ║    - WeeklyPerformanceController: ${Get.isRegistered<WeeklyPerformanceController>()}');
      print('[ERROR] ║    - UnifiedPointsController: ${Get.isRegistered<UnifiedPointsController>()}');
      print('[ERROR] ╚════════════════════════════════════════════════════════╝');
      
      // Set error message for UI
      errorMessage.value = 'Profile initialization failed: $e';
    }
  }

  /// Load all gameplay statistics for the profile screen
  Future<void> loadGameplayStats() async {
    try {
      print('[DEBUG] ╔════════════════════════════════════════════════════════╗');
      print('[DEBUG] ║  PROFILE CONTROLLER: Loading Gameplay Statistics      ║');
      print('[DEBUG] ╚════════════════════════════════════════════════════════╝');
      
      isLoading.value = true;
      errorMessage.value = '';

      final user = _authService.currentUser;
      if (user == null) {
        print('[ERROR] ProfileController: ❌ User not authenticated');
        errorMessage.value = 'User not authenticated';
        return;
      }

      print('[INFO] ProfileController: ✅ User authenticated: ${user.uid}');
      print('[INFO] ProfileController: Loading stats for: ${user.email}');

      // Load all stats in parallel
      await Future.wait([
        _loadGamesPlayed(),
        _loadTotalPoints(),
        _loadSelectedEplTeam(user.uid),
        _loadCurrentGameweek(),
        _loadWinRate(user.uid),
      ]);

      print('[SUCCESS] ╔════════════════════════════════════════════════════════╗');
      print('[SUCCESS] ║  PROFILE STATS LOADED SUCCESSFULLY                     ║');
      print('[SUCCESS] ╠════════════════════════════════════════════════════════╣');
      print('[SUCCESS] ║  Games Played: ${gamesPlayed.value}');
      print('[SUCCESS] ║  Total Points: ${totalPoints.value}');
      print('[SUCCESS] ║  Current Gameweek: ${currentGameweek.value}');
      print('[SUCCESS] ║  Win Rate: ${winRate.value}');
      print('[SUCCESS] ║  Selected Team: ${selectedEplTeam.value}');
      print('[SUCCESS] ╚════════════════════════════════════════════════════════╝');
    } catch (e) {
      print('[ERROR] ╔════════════════════════════════════════════════════════╗');
      print('[ERROR] ║  FAILED TO LOAD GAMEPLAY STATS                         ║');
      print('[ERROR] ╠════════════════════════════════════════════════════════╣');
      print('[ERROR] ║  Error: $e');
      print('[ERROR] ╚════════════════════════════════════════════════════════╝');
      errorMessage.value = 'Failed to load gameplay statistics';
    } finally {
      isLoading.value = false;
    }
  }

  /// Load games played using same method as home screen
  Future<void> _loadGamesPlayed() async {
    try {
      print('[DEBUG] ProfileController: Loading games played using home screen method...');
      
      // Get current gameweek first
      await _loadCurrentGameweek();
      
      // Use current gameweek as games played (same logic as home screen)
      final played = currentGameweek.value.clamp(0, 38);
      gamesPlayed.value = played;
      
      print('[INFO] ProfileController: Games played: $played (current gameweek: ${currentGameweek.value})');
    } catch (e) {
      print('[ERROR] ProfileController: Error loading games played: $e');
      gamesPlayed.value = 0;
    }
  }

  /// Load total points using same method as home screen
  Future<void> _loadTotalPoints() async {
    try {
      print('[DEBUG] ========================================');
      print('[DEBUG] ProfileController: Loading total points...');
      print('[DEBUG] UnifiedPointsController initialized: ${_unifiedPointsController.isInitialized.value}');
      print('[DEBUG] UnifiedPointsController hasUserPoints: ${_unifiedPointsController.hasUserPoints}');
      
      // Check if we have user points data
      final userPoints = _unifiedPointsController.currentUserPoints;
      print('[DEBUG] currentUserPoints is null: ${userPoints == null}');
      
      if (userPoints != null) {
        print('[DEBUG] UserPoints data found:');
        print('[DEBUG]   - userId: ${userPoints.userId}');
        print('[DEBUG]   - totalPoints: ${userPoints.totalPoints}');
        print('[DEBUG]   - rank: ${userPoints.rank}');
        print('[DEBUG]   - percentile: ${userPoints.percentile}');
        print('[DEBUG]   - lastUpdated: ${userPoints.lastUpdated}');
        print('[DEBUG]   - Breakdown:');
        print('[DEBUG]     * teamPerformance: ${userPoints.breakdown.teamPerformance}');
        print('[DEBUG]     * signupBonus: ${userPoints.breakdown.signupBonus}');
        print('[DEBUG]     * draftBonus: ${userPoints.breakdown.draftBonus}');
        print('[DEBUG]     * referralPoints: ${userPoints.breakdown.referralPoints}');
        print('[DEBUG]     * predictionPoints: ${userPoints.breakdown.predictionPoints}');
        
        // Use the actual data from UnifiedPointsController
        totalPoints.value = userPoints.totalPoints;
        print('[SUCCESS] ProfileController: Total points loaded from UnifiedPointsController: ${userPoints.totalPoints}');
      } else {
        print('[WARNING] ProfileController: No user points data found yet, using fallback...');
        print('[INFO] ProfileController: UnifiedPointsController will update points reactively when data loads');
        
        // Use fallback method for immediate display
        final pointsString = _calculateUserPoints();
        final pointsValue = int.tryParse(pointsString) ?? 0;
        totalPoints.value = pointsValue;
        
        print('[INFO] ProfileController: Using fallback points for now: $pointsValue');
        print('[INFO] ProfileController: Points will update automatically when UnifiedPointsController loads data');
      }
      
      print('[INFO] ProfileController: Total points loaded: ${totalPoints.value}');
      print('[DEBUG] ========================================');
    } catch (e) {
      print('[ERROR] ProfileController: Error loading total points: $e');
      print('[ERROR] Stack trace: ${StackTrace.current}');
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

  /// Load current gameweek from Firestore (updated daily by cron job)
  Future<void> _loadCurrentGameweek() async {
    try {
      print('[DEBUG] ProfileController: Loading current gameweek from Firestore...');
      
      // Try GameweekFirestoreService first (most reliable)
      try {
        final gameweekService = Get.find<GameweekFirestoreService>();
        print('[DEBUG] ProfileController: GameweekFirestoreService found, loading gameweek...');
        print('[DEBUG] ProfileController: Service status: ${gameweekService.getServiceStatus()}');
        
        final firestoreGameweek = await gameweekService.loadCurrentGameweek();
        print('[DEBUG] ProfileController: Firestore returned gameweek: $firestoreGameweek');
        
        if (firestoreGameweek > 0) {
          currentGameweek.value = firestoreGameweek;
          print('[SUCCESS] ProfileController: Current gameweek loaded from Firestore: $firestoreGameweek');
          return;
        } else {
          print('[WARNING] ProfileController: Firestore returned invalid gameweek: $firestoreGameweek');
        }
      } catch (e) {
        print('[WARNING] ProfileController: GameweekFirestoreService failed: $e');
        print('[ERROR] ProfileController: Stack trace: ${e.toString()}');
      }
      
      // Fallback to other methods
      final fallbackGameweek = _getCurrentGameweekNumber();
      
      // If the calculated gameweek seems too high (like 38), use a more reasonable fallback
      if (fallbackGameweek >= 30) {
        print('[WARNING] ProfileController: Calculated gameweek ($fallbackGameweek) seems too high, using safe fallback');
        currentGameweek.value = 7; // Safe fallback for current season
      } else {
        currentGameweek.value = fallbackGameweek;
      }
      
      print('[INFO] ProfileController: Current gameweek loaded from fallback: ${currentGameweek.value}');
      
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


  /// Set up reactive listener for UnifiedPointsController data changes
  void _setupUnifiedPointsListener() {
    try {
      // Get the UnifiedPointsService to listen to its reactive variables
      final unifiedPointsService = Get.find<UnifiedPointsService>();
      
      // Listen for changes in UnifiedPointsService's currentUserPoints
      ever(unifiedPointsService.currentUserPoints, (UnifiedUserPoints? userPoints) {
        if (userPoints != null) {
          print('[INFO] ProfileController: UnifiedPointsController data updated, refreshing points...');
          print('[INFO] ProfileController: New total points: ${userPoints.totalPoints}');
          
          // Update the total points immediately when data becomes available
          totalPoints.value = userPoints.totalPoints;
          
          print('[SUCCESS] ProfileController: Points updated reactively to: ${totalPoints.value}');
        }
      });
      
      print('[SUCCESS] ProfileController: UnifiedPointsController listener set up');
    } catch (e) {
      print('[ERROR] ProfileController: Failed to set up UnifiedPointsController listener: $e');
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

  // ============================================================================
  // HELPER METHODS (copied from HomeController for consistency)
  // ============================================================================

  /// Calculate user points from multiple sources (same as HomeController)
  String _calculateUserPoints() {
    print('[DEBUG] _calculateUserPoints: Starting calculation...');
    print('[DEBUG] _calculateUserPoints: hasUserPoints = ${_unifiedPointsController.hasUserPoints}');
    
    // Try unified points system first (real-time data)
    if (_unifiedPointsController.hasUserPoints) {
      final totalPoints = _unifiedPointsController.totalPoints;
      print('[SUCCESS] ProfileController: ✅ Using unified points system - Total: $totalPoints');
      return '$totalPoints';
    }

    // Fallback to referral system (same as HomeController)
    try {
      final referralController = Get.find<ReferralController>();
      final stats = referralController.stats.value;
      if (stats != null) {
        print('[INFO] ProfileController: Using referral system - Total: ${stats.totalPoints}');
        return '${stats.totalPoints}';
      }
    } catch (e) {
      print('[DEBUG] ProfileController: ReferralController not available: $e');
    }

    // Fallback to legacy points controller (same as HomeController)
    try {
      final pointsController = Get.find<PointsController>();
      print('[INFO] ProfileController: Using legacy points system - Total: ${pointsController.totalPoints.value}');
      return '${pointsController.totalPoints.value}';
    } catch (e) {
      print('[DEBUG] ProfileController: PointsController not available: $e');
    }

    print('[WARNING] ProfileController: ❌ No points data available from any source');
    print('[WARNING]   Returning default value: 0');
    return '0';
  }

  /// Get current gameweek number (same as home screen)
  int _getCurrentGameweekNumber() {
    try {
      // Try to get from FirebaseFantasyRankingsController first (most reliable)
      try {
        final rankingsController = Get.find<FirebaseFantasyRankingsController>();
        if (rankingsController.currentGameweek > 0) {
          print('[DEBUG] ProfileController: Using gameweek from FirebaseFantasyRankingsController: ${rankingsController.currentGameweek}');
          return rankingsController.currentGameweek;
        }
      } catch (e) {
        print('[WARNING] ProfileController: FirebaseFantasyRankingsController not available: $e');
      }

      // Try to get from WeeklyPerformanceController
      if (_weeklyPerformanceController.currentGameweek.value > 0) {
        print('[DEBUG] ProfileController: Using gameweek from WeeklyPerformanceController: ${_weeklyPerformanceController.currentGameweek.value}');
        return _weeklyPerformanceController.currentGameweek.value;
      }

      // Try to get from FixturesController
      try {
        final fixturesController = Get.find<FixturesController>();
        if (fixturesController.currentGameweek.value > 0) {
          print('[DEBUG] ProfileController: Using gameweek from FixturesController: ${fixturesController.currentGameweek.value}');
          return fixturesController.currentGameweek.value;
        }
      } catch (e) {
        print('[WARNING] ProfileController: FixturesController not available: $e');
      }

      // Fallback to safe default
      print('[DEBUG] ProfileController: Using safe fallback gameweek: 7');
      return 7; // Safe fallback for current season
    } catch (e) {
      print('[ERROR] ProfileController: Error getting current gameweek number: $e');
      return 0;
    }
  }

}
