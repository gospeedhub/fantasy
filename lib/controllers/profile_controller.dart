import 'package:get/get.dart';
import '../services/auth_service.dart';
import '../controllers/unified_points_controller.dart';
import '../services/unified_points_service.dart';
import '../models/unified_points_model.dart';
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
  final RxString selectedLeagueTeam = 'Not Selected'.obs;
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
        print(
          '[DEBUG]    - Initialized: ${_unifiedPointsController.isInitialized.value}',
        );
        print(
          '[DEBUG]    - Has User Points: ${_unifiedPointsController.hasUserPoints}',
        );
      } catch (e) {
        print(
          '[DEBUG] ⚠️  UnifiedPointsController not found, creating new instance...',
        );
        _unifiedPointsController = Get.put(UnifiedPointsController());
        print('[DEBUG] ✅ UnifiedPointsController created');
      }

      print(
        '[INFO] ProfileController: All controllers initialized successfully',
      );

      // Set up reactive listener for UnifiedPointsController data changes
      _setupUnifiedPointsListener();

      //  Load existing data synchronously first (from already-loaded sources)
      _loadExistingDataSynchronously();

      // Then load/refresh data asynchronously if needed
      _loadExistingDataImmediately().then((_) {
        // After loading existing data, wait for services and load fresh if needed
        _waitForServicesAndLoad();
      });
    } catch (e, stackTrace) {
      print(
        '[ERROR] ╔════════════════════════════════════════════════════════╗',
      );
      print(
        '[ERROR] ║  PROFILE CONTROLLER INITIALIZATION FAILED              ║',
      );
      print(
        '[ERROR] ╠════════════════════════════════════════════════════════╣',
      );
      print('[ERROR] ║  Error: $e');
      print('[ERROR] ║  Stack Trace: $stackTrace');
      print('[ERROR] ║  Available Services:');
      print('[ERROR] ║    - AuthService: ${Get.isRegistered<AuthService>()}');
      print(
        '[ERROR] ║    - DirectFirestoreService: ${Get.isRegistered<DirectFirestoreService>()}',
      );
      print(
        '[ERROR] ║    - WeeklyPerformanceController: ${Get.isRegistered<WeeklyPerformanceController>()}',
      );
      print(
        '[ERROR] ║    - UnifiedPointsController: ${Get.isRegistered<UnifiedPointsController>()}',
      );
      print(
        '[ERROR] ╚════════════════════════════════════════════════════════╝',
      );

      // Don't set error message - use default values instead
      errorMessage.value = '';
      // Set default values
      gamesPlayed.value = 0;
      totalPoints.value = 0;
      winRate.value = '0';
      selectedLeagueTeam.value = 'Not Selected';
      currentGameweek.value = 1;

      // Still try to load data asynchronously
      Future.microtask(() => _waitForServicesAndLoad());
    }
  }

  /// Load all gameplay statistics for the profile screen
  Future<void> loadGameplayStats() async {
    try {
      print(
        '[DEBUG] ╔════════════════════════════════════════════════════════╗',
      );
      print(
        '[DEBUG] ║  PROFILE CONTROLLER: Loading Gameplay Statistics      ║',
      );
      print(
        '[DEBUG] ╚════════════════════════════════════════════════════════╝',
      );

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

      // Load gameweek first (needed by other methods)
      await _loadCurrentGameweek();

      // Load all other stats in parallel (gameweek already loaded)
      await Future.wait([
        _loadGamesPlayed(),
        _loadTotalPoints(),
        _loadSelectedEplTeam(user.uid),
        _loadWinRate(user.uid),
      ]);

      print(
        '[SUCCESS] ╔════════════════════════════════════════════════════════╗',
      );
      print(
        '[SUCCESS] ║  PROFILE STATS LOADED SUCCESSFULLY                     ║',
      );
      print(
        '[SUCCESS] ╠════════════════════════════════════════════════════════╣',
      );
      print('[SUCCESS] ║  Games Played: ${gamesPlayed.value}');
      print('[SUCCESS] ║  Total Points: ${totalPoints.value}');
      print('[SUCCESS] ║  Current Gameweek: ${currentGameweek.value}');
      print('[SUCCESS] ║  Win Rate: ${winRate.value}');
      print('[SUCCESS] ║  Selected Team: ${selectedLeagueTeam.value}');
      print(
        '[SUCCESS] ╚════════════════════════════════════════════════════════╝',
      );
    } catch (e, stackTrace) {
      print(
        '[ERROR] ╔════════════════════════════════════════════════════════╗',
      );
      print(
        '[ERROR] ║  FAILED TO LOAD GAMEPLAY STATS                         ║',
      );
      print(
        '[ERROR] ╠════════════════════════════════════════════════════════╣',
      );
      print('[ERROR] ║  Error: $e');
      print('[ERROR] ║  Stack Trace: $stackTrace');
      print(
        '[ERROR] ╚════════════════════════════════════════════════════════╝',
      );

      // Always clear error message - show default values instead
      errorMessage.value = '';

      // Ensure we have default values displayed
      if (gamesPlayed.value == 0) gamesPlayed.value = 0;
      if (totalPoints.value == 0) totalPoints.value = 0;
      if (winRate.value.isEmpty) winRate.value = '0';
      if (selectedLeagueTeam.value.isEmpty) selectedLeagueTeam.value = 'Not Selected';
      if (currentGameweek.value == 0) currentGameweek.value = 1;

      print('[INFO] ProfileController: Using default values after error');
    } finally {
      isLoading.value = false;
    }
  }

  /// Load games played using same method as home screen
  Future<void> _loadGamesPlayed() async {
    try {
      print(
        '[DEBUG] ProfileController: Loading games played using home screen method...',
      );

      // Use current gameweek that was already loaded (don't call _loadCurrentGameweek() again)
      final gameweek = currentGameweek.value;

      // Use current gameweek as games played (same logic as home screen)
      final played = gameweek > 0 ? gameweek.clamp(0, 38) : 0;
      gamesPlayed.value = played;

      print(
        '[INFO] ProfileController: Games played: $played (current gameweek: $gameweek)',
      );
    } catch (e) {
      print('[ERROR] ProfileController: Error loading games played: $e');
      gamesPlayed.value = 0;
    }
  }

  /// Load total points using UnifiedPointsController (same as HomeController)
  Future<void> _loadTotalPoints() async {
    try {
      print(
        '[DEBUG] ProfileController: Loading total points from UnifiedPointsController...',
      );

      // Use UnifiedPointsController (same as HomeController)
      if (_unifiedPointsController.hasUserPoints) {
        final userPoints = _unifiedPointsController.currentUserPoints;
        if (userPoints != null) {
          totalPoints.value = userPoints.totalPoints;
          print(
            '[SUCCESS] ProfileController: Total points loaded: ${totalPoints.value}',
          );
          return;
        }
      }

      // If not available yet, check UnifiedPointsService directly
      try {
        final unifiedService = Get.find<UnifiedPointsService>();
        if (unifiedService.hasUserPoints) {
          final serviceUserPoints = unifiedService.currentUserPoints.value;
          if (serviceUserPoints != null && serviceUserPoints.totalPoints > 0) {
            totalPoints.value = serviceUserPoints.totalPoints;
            print(
              '[SUCCESS] ProfileController: Total points loaded from UnifiedPointsService: ${totalPoints.value}',
            );
            return;
          }
        }
      } catch (e) {
        print(
          '[DEBUG] ProfileController: UnifiedPointsService not available: $e',
        );
      }

      print(
        '[INFO] ProfileController: Points not available yet, will update reactively',
      );
    } catch (e) {
      print('[ERROR] ProfileController: Error loading total points: $e');
      totalPoints.value = 0;
    }
  }

  /// Load user's selected EPL team
  Future<void> _loadSelectedEplTeam(String userId) async {
    try {
      print(
        '[DEBUG] ProfileController: Loading selected EPL team for user: $userId',
      );

      // Check if DirectFirestoreService is available
      if (!Get.isRegistered<DirectFirestoreService>()) {
        print(
          '[WARNING] ProfileController: DirectFirestoreService not registered',
        );
        selectedLeagueTeam.value = 'Not Selected';
        return;
      }

      final userTeam = await _directFirestoreService.getUserTeam(userId);
      if (userTeam != null && userTeam['teamName'] != null) {
        selectedLeagueTeam.value = userTeam['teamName'] as String;
        print(
          '[INFO] ProfileController: Selected EPL team: ${userTeam['teamName']}',
        );
      } else {
        selectedLeagueTeam.value = 'Not Selected';
        print(
          '[WARNING] ProfileController: No EPL team selected or team data is null',
        );
      }
    } catch (e, stackTrace) {
      print('[ERROR] ProfileController: Error loading selected EPL team: $e');
      print('[ERROR] ProfileController: Stack trace: $stackTrace');
      selectedLeagueTeam.value = 'Not Selected';
      // Don't throw - this is not critical, just use default value
    }
  }

  /// Load current gameweek using WeeklyPerformanceController (same as HomeController)
  Future<void> _loadCurrentGameweek() async {
    try {
      print(
        '[DEBUG] ProfileController: Loading current gameweek from WeeklyPerformanceController...',
      );

      // Use WeeklyPerformanceController (same as HomeController)
      await _weeklyPerformanceController.loadCurrentGameweek();

      if (_weeklyPerformanceController.currentGameweek.value > 0) {
        currentGameweek.value =
            _weeklyPerformanceController.currentGameweek.value;
        print(
          '[SUCCESS] ProfileController: Current gameweek loaded: ${currentGameweek.value}',
        );
      } else {
        print(
          '[WARNING] ProfileController: WeeklyPerformanceController gameweek not available',
        );
        currentGameweek.value = 1;
      }
    } catch (e) {
      print('[ERROR] ProfileController: Error loading current gameweek: $e');
      currentGameweek.value = 1;
    }
  }

  /// Load win rate based on EPL team performance (placeholder for now)
  Future<void> _loadWinRate(String userId) async {
    try {
      // TODO: Implement actual EPL team win rate calculation
      // For now, we'll skip this as requested by user
      winRate.value = '0';
      print(
        '[INFO] ProfileController: Win rate calculation skipped (not available)',
      );
    } catch (e) {
      print('[ERROR] ProfileController: Error loading win rate: $e');
      winRate.value = '0';
    }
  }

  /// Load existing data synchronously from already-loaded sources (no async calls)
  void _loadExistingDataSynchronously() {
    try {
      print('[INFO] ProfileController: Loading existing data synchronously...');

      final user = _authService.currentUser;
      if (user == null) {
        print('[INFO] ProfileController: No user authenticated');
        return;
      }

      // Load points from UnifiedPointsController (same as HomeController)
      if (_unifiedPointsController.hasUserPoints) {
        final userPoints = _unifiedPointsController.currentUserPoints;
        if (userPoints != null && userPoints.totalPoints > 0) {
          totalPoints.value = userPoints.totalPoints;
          print(
            '[SUCCESS] ProfileController: Points loaded synchronously: ${totalPoints.value}',
          );
        }
      }

      // Load gameweek from WeeklyPerformanceController (same as HomeController)
      if (_weeklyPerformanceController.currentGameweek.value > 0) {
        currentGameweek.value =
            _weeklyPerformanceController.currentGameweek.value;
        gamesPlayed.value = currentGameweek.value.clamp(0, 38);
        print(
          '[SUCCESS] ProfileController: Gameweek loaded synchronously: ${currentGameweek.value}',
        );
      }

      // Set win rate
      winRate.value = '0';

      print(
        '[SUCCESS] ProfileController: Synchronous data load complete - Points: ${totalPoints.value}, Gameweek: ${currentGameweek.value}',
      );
    } catch (e) {
      print(
        '[WARNING] ProfileController: Error loading existing data synchronously: $e',
      );
    }
  }

  /// Load existing data immediately if already available (async for Firestore calls)
  Future<void> _loadExistingDataImmediately() async {
    try {
      print('[INFO] ProfileController: Loading existing data immediately...');

      final user = _authService.currentUser;
      if (user == null) {
        print(
          '[INFO] ProfileController: No user authenticated, skipping immediate load',
        );
        return;
      }

      // Load gameweek from WeeklyPerformanceController (same as HomeController)
      await _weeklyPerformanceController.loadCurrentGameweek();
      if (_weeklyPerformanceController.currentGameweek.value > 0) {
        currentGameweek.value =
            _weeklyPerformanceController.currentGameweek.value;
        gamesPlayed.value = currentGameweek.value.clamp(0, 38);
        print(
          '[INFO] ProfileController: Gameweek loaded: ${currentGameweek.value}',
        );
      }

      // Load points from UnifiedPointsController (same as HomeController)
      if (_unifiedPointsController.hasUserPoints) {
        final userPoints = _unifiedPointsController.currentUserPoints;
        if (userPoints != null && userPoints.totalPoints > 0) {
          totalPoints.value = userPoints.totalPoints;
          print(
            '[INFO] ProfileController: Points loaded: ${totalPoints.value}',
          );
        }
      }

      // Load EPL team
      try {
        final userTeam = await _directFirestoreService.getUserTeam(user.uid);
        if (userTeam != null && userTeam['teamName'] != null) {
          selectedLeagueTeam.value = userTeam['teamName'] as String;
          print(
            '[INFO] ProfileController: League team loaded: ${selectedLeagueTeam.value}',
          );
        }
      } catch (e) {
        print('[DEBUG] ProfileController: Could not load EPL team: $e');
      }

      // Set win rate
      winRate.value = '0';

      print(
        '[SUCCESS] ProfileController: Existing data loaded - Points: ${totalPoints.value}, Gameweek: ${currentGameweek.value}',
      );
    } catch (e) {
      print(
        '[WARNING] ProfileController: Error loading existing data immediately: $e',
      );
    }
  }

  /// Wait for authentication and services to be ready before loading data
  Future<void> _waitForServicesAndLoad() async {
    try {
      print(
        '[INFO] ProfileController: Waiting for authentication and services to be ready...',
      );

      // Wait for user to be authenticated
      int retries = 0;
      const maxRetries = 10;

      while (retries < maxRetries) {
        final user = _authService.currentUser;
        if (user != null) {
          print('[INFO] ProfileController: User authenticated: ${user.uid}');
          break;
        }

        // Wait 200ms before retrying
        await Future.delayed(const Duration(milliseconds: 200));
        retries++;
      }

      // Check if user is authenticated
      final user = _authService.currentUser;
      if (user == null) {
        print(
          '[WARNING] ProfileController: User not authenticated after waiting',
        );
        // Don't set error - just use default values
        errorMessage.value = '';
        isLoading.value = false;
        // Set default values and return
        gamesPlayed.value = 0;
        totalPoints.value = 0;
        winRate.value = '0';
        selectedLeagueTeam.value = 'Not Selected';
        currentGameweek.value = 1;
        return;
      }

      // Wait for UnifiedPointsController to be initialized (but don't fail if it takes time)
      retries = 0;
      bool unifiedPointsReady = false;
      while (retries < maxRetries) {
        try {
          if (_unifiedPointsController.isInitialized.value) {
            print(
              '[INFO] ProfileController: UnifiedPointsController is initialized',
            );
            unifiedPointsReady = true;
            break;
          }
        } catch (e) {
          print(
            '[WARNING] ProfileController: Error checking UnifiedPointsController: $e',
          );
        }

        await Future.delayed(const Duration(milliseconds: 200));
        retries++;
      }

      if (!unifiedPointsReady) {
        print(
          '[WARNING] ProfileController: UnifiedPointsController not ready after waiting, proceeding anyway',
        );
      }

      // Wait a bit more for data to load
      await Future.delayed(const Duration(milliseconds: 300));

      // Wait for UnifiedPointsService to load data (user is already checked above)
      print(
        '[INFO] ProfileController: Waiting for UnifiedPointsService to load data...',
      );

      // Wait for UnifiedPointsService to have data (it loads via listeners)
      int waitRetries = 0;
      while (waitRetries < 30) {
        final unifiedService = Get.find<UnifiedPointsService>();
        if (unifiedService.hasUserPoints) {
          final userPoints = unifiedService.currentUserPoints.value;
          if (userPoints != null && userPoints.totalPoints > 0) {
            totalPoints.value = userPoints.totalPoints;
            print(
              '[SUCCESS] ProfileController: Points loaded from UnifiedPointsService: ${totalPoints.value}',
            );
            break;
          }
        }
        await Future.delayed(const Duration(milliseconds: 100));
        waitRetries++;
      }

      print(
        '[INFO] ProfileController: UnifiedPointsService data check complete',
      );

      // Now load gameplay statistics - always load to ensure all data is fresh
      print(
        '[INFO] ProfileController: Services ready, loading fresh gameplay statistics...',
      );
      await loadGameplayStats();
    } catch (e, stackTrace) {
      print('[ERROR] ProfileController: Error waiting for services: $e');
      print('[ERROR] ProfileController: Stack trace: $stackTrace');

      // Try to load stats anyway with error handling - never show error, just defaults
      try {
        await loadGameplayStats();
      } catch (loadError) {
        print('[ERROR] ProfileController: Failed to load stats: $loadError');
        // Don't set error message - use default values
        errorMessage.value = '';
        // Set default values
        gamesPlayed.value = 0;
        totalPoints.value = 0;
        winRate.value = '0';
        selectedLeagueTeam.value = 'Not Selected';
        currentGameweek.value = 1;
      }
    }
  }

  /// Set up reactive listener for UnifiedPointsController data changes
  void _setupUnifiedPointsListener() {
    try {
      // Get the UnifiedPointsService to listen to its reactive variables
      final unifiedPointsService = Get.find<UnifiedPointsService>();

      // Listen for changes in UnifiedPointsService's currentUserPoints
      ever(unifiedPointsService.currentUserPoints, (
        UnifiedUserPoints? userPoints,
      ) {
        if (userPoints != null) {
          print(
            '[INFO] ProfileController: UnifiedPointsController data updated, refreshing points...',
          );
          print(
            '[INFO] ProfileController: New total points: ${userPoints.totalPoints}',
          );

          // Update the total points immediately when data becomes available
          totalPoints.value = userPoints.totalPoints;

          print(
            '[SUCCESS] ProfileController: Points updated reactively to: ${totalPoints.value}',
          );
        }
      });

      print(
        '[SUCCESS] ProfileController: UnifiedPointsController listener set up',
      );
    } catch (e) {
      print(
        '[ERROR] ProfileController: Failed to set up UnifiedPointsController listener: $e',
      );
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

  /// Get formatted selected team
  String get formattedSelectedTeam {
    return selectedLeagueTeam.value;
  }
}
