import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:get_storage/get_storage.dart';
import 'dart:async';
import '../services/auth_service.dart';
import '../services/home_service.dart';
import 'points_controller.dart';
import 'referral_controller.dart';
import 'fixtures_controller.dart';
import 'scoring_controller.dart';
import 'weekly_performance_controller.dart';
import 'team_controller.dart';
import 'unified_points_controller.dart';
import 'firebase_fantasy_rankings_controller.dart';
import 'prediction_controller.dart';

/// Controller responsible for managing home screen business logic
/// Separates business logic from UI concerns
class HomeController extends GetxController {
  // Services
  final HomeService _homeService = Get.find<HomeService>();
  final GetStorage _storage = GetStorage();

  // Unified points controller for real-time data
  UnifiedPointsController? _unifiedPointsController;

  // Safe auth service access
  AuthService? get _authService {
    try {
      return Get.find<AuthService>();
    } catch (e) {
      print('[WARNING] HomeController: AuthService not available: $e');
      return null;
    }
  }

  // Individual loading states for progressive loading
  final RxBool isPointsLoading = false.obs;
  final RxBool isRankLoading = false.obs;
  final RxBool isFixturesLoading = false.obs;
  final RxBool isTeamLoading = false.obs;
  final RxBool isWeekLoading = false.obs;

  // Cached data for instant display
  final RxString cachedUserPoints = '0'.obs;
  final RxString cachedUserRank = '--'.obs;
  final RxString cachedUserSeasonRank = '--'.obs;
  final RxString cachedCurrentWeek = 'Week 12'.obs;
  final RxMap<String, dynamic> cachedTeamConfig = <String, dynamic>{}.obs;

  // Reactive state
  final RxString errorMessage = ''.obs;
  final RxInt currentCarouselPage = 0.obs;
  final RxBool carouselInitialized = false.obs;
  late CarouselSliderController carouselController;
  Timer? _timer;
  Timer? _backgroundRefreshTimer;
  bool _isRefreshingTeamConfig = false;

  // Computed properties - always return cached values for instant display
  String get userPoints => cachedUserPoints.value;
  String get userRank => cachedUserRank.value;
  String get userSeasonRank => cachedUserSeasonRank.value;
  String get currentWeek => cachedCurrentWeek.value;
  String get userDisplayName => _getUserDisplayName();

  @override
  void onInit() {
    super.onInit();
    carouselController = CarouselSliderController();

    // Restore cached data safely (only if user is authenticated)
    _restoreCachedDataSafely();

    // Initialize controllers
    _initializeControllers();

    // Start listening to team state changes immediately
    _startListeningToTeamChanges();

    // Wait for authentication before starting data refresh
    _waitForAuthenticationAndLoad();

    // Start carousel auto-slide
    startAutoSlide();

    print(
      '[INFO] HomeController: Initialized with safe cached data restoration',
    );
  }
  
  /// Wait for authentication before loading data
  Future<void> _waitForAuthenticationAndLoad() async {
    try {
      final authService = _authService;
      if (authService == null) {
        print('[WARNING] HomeController: AuthService not available');
        // Retry after delay
        Future.delayed(const Duration(milliseconds: 500), () {
          _waitForAuthenticationAndLoad();
        });
        return;
      }

      // Check if user is already authenticated
      final currentUser = authService.currentUser;
      if (currentUser != null) {
        print('[INFO] HomeController: User already authenticated, starting data refresh...');
        // Start background refresh after authentication is confirmed
        _startBackgroundRefresh();
        // Load initial data immediately
        Future.microtask(() => _refreshDataImmediately());
        return;
      }

      // Wait for authentication
      print('[INFO] HomeController: Waiting for authentication before loading data...');
      authService.user.listen((user) {
        if (user != null) {
          print('[INFO] HomeController: User authenticated, starting data refresh...');
          // Start background refresh after authentication
          _startBackgroundRefresh();
          // Load initial data
          Future.microtask(() => _refreshDataImmediately());
        } else {
          print('[INFO] HomeController: User logged out, stopping background refresh');
          _stopBackgroundRefresh();
        }
      });

      // Start background refresh without blocking UI (will wait for auth in refresh methods)
      _startBackgroundRefresh();
    } catch (e) {
      print('[ERROR] HomeController: Error waiting for authentication: $e');
      // Retry after delay
      Future.delayed(const Duration(milliseconds: 500), () {
        _waitForAuthenticationAndLoad();
      });
    }
  }

  @override
  void onReady() {
    super.onReady();
    // Refresh team config when screen is ready (called when navigating back)
    _refreshTeamConfigOnReady();
  }

  /// Public method to refresh team config (can be called from UI)
  void refreshTeamConfig() {
    _refreshTeamConfigOnReady();
  }

  /// Start listening to team state changes for immediate updates
  void _startListeningToTeamChanges() {
    try {
      // Wait a bit for TeamController to be initialized
      Future.delayed(const Duration(milliseconds: 100), () {
        final teamController = _safeFind<TeamController>();
        if (teamController != null) {
          print(
            '[INFO] HomeController: Starting to listen to team state changes...',
          );

          // Listen to hasTeam changes
          ever(teamController.hasTeam, (bool hasTeam) {
            print(
              '[INFO] HomeController: hasTeam changed to $hasTeam - refreshing team config',
            );
            _refreshTeamConfigImmediately();
          });

          // Listen to hasDraftTeam changes
          ever(teamController.hasDraftTeam, (bool hasDraftTeam) {
            print(
              '[INFO] HomeController: hasDraftTeam changed to $hasDraftTeam - refreshing team config',
            );
            _refreshTeamConfigImmediately();
          });

          // Listen to isViewMode changes
          ever(teamController.isViewMode, (bool isViewMode) {
            print(
              '[INFO] HomeController: isViewMode changed to $isViewMode - refreshing team config',
            );
            _refreshTeamConfigImmediately();
          });

          // Listen to draftTeamInfo changes (for player count updates)
          ever(teamController.draftTeamInfo, (Map<String, dynamic>? draftInfo) {
            print(
              '[INFO] HomeController: draftTeamInfo changed - refreshing team config',
            );
            _refreshTeamConfigImmediately();
          });

          print(
            '[SUCCESS] HomeController: Now listening to team state changes',
          );
        } else {
          print(
            '[WARNING] HomeController: TeamController not available for listening',
          );
        }
      });
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to start listening to team changes: $e',
      );
    }
  }

  /// Refresh team config immediately (no delays)
  void _refreshTeamConfigImmediately() {
    try {
      print('[INFO] HomeController: Refreshing team config immediately...');

      // Get fresh team config from HomeService
      final newConfig = _homeService.getTeamCardConfig();
      cachedTeamConfig.assignAll(newConfig);

      // Force immediate UI update
      cachedTeamConfig.refresh();

      print(
        '[SUCCESS] HomeController: Team config refreshed immediately - showCard: ${newConfig['showCard']}',
      );
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to refresh team config immediately: $e',
      );
    }
  }

  /// Refresh team config when screen becomes ready (e.g., navigating back from team builder)
  void _refreshTeamConfigOnReady() {
    try {
      print('[INFO] HomeController: Refreshing team config on screen ready...');

      // Get fresh team config from HomeService
      final newConfig = _homeService.getTeamCardConfig();
      cachedTeamConfig.assignAll(newConfig);

      print(
        '[SUCCESS] HomeController: Team config refreshed - showCard: ${newConfig['showCard']}',
      );
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to refresh team config on ready: $e',
      );
    }
  }

  @override
  void onClose() {
    _stopAutoSlide();
    _stopBackgroundRefresh();
    super.onClose();
  }

  /// Restore cached data safely (only if user is authenticated and data is valid)
  void _restoreCachedDataSafely() {
    try {
      // Only restore cached data if user is authenticated
      final authService = _authService;
      if (authService == null) {
        print(
          '[INFO] HomeController: AuthService not available, skipping cached data restoration',
        );
        return;
      }

      final currentUser = authService.currentUser;
      if (currentUser == null) {
        print(
          '[INFO] HomeController: No authenticated user, skipping cached data restoration',
        );
        return;
      }

      print(
        '[INFO] HomeController: Restoring cached data for user: ${currentUser.email}',
      );

      // Restore cached points
      final cachedPoints = _storage.read('cached_user_points');
      if (cachedPoints != null && cachedPoints.toString().isNotEmpty) {
        cachedUserPoints.value = cachedPoints.toString();
        print('[INFO] HomeController: Restored cached points: $cachedPoints');
      }

      // Restore cached rank
      final cachedRank = _storage.read('cached_user_rank');
      if (cachedRank != null && cachedRank.toString().isNotEmpty) {
        cachedUserRank.value = cachedRank.toString();
        print('[INFO] HomeController: Restored cached rank: $cachedRank');
      }

      // Restore cached season rank
      final cachedSeasonRank = _storage.read('cached_user_season_rank');
      if (cachedSeasonRank != null && cachedSeasonRank.toString().isNotEmpty) {
        cachedUserSeasonRank.value = cachedSeasonRank.toString();
        print(
          '[INFO] HomeController: Restored cached season rank: $cachedSeasonRank',
        );
      }

      // Restore cached week
      final cachedWeek = _storage.read('cached_current_week');
      if (cachedWeek != null && cachedWeek.toString().isNotEmpty) {
        cachedCurrentWeek.value = cachedWeek.toString();
        print('[INFO] HomeController: Restored cached week: $cachedWeek');
      }

      // Restore cached team config
      final cachedTeam = _storage.read('cached_team_config');
      if (cachedTeam != null && cachedTeam is Map) {
        cachedTeamConfig.value = Map<String, dynamic>.from(cachedTeam);
        print('[INFO] HomeController: Restored cached team config');
      }

      print('[SUCCESS] HomeController: Cached data restored safely');
    } catch (e) {
      print('[ERROR] HomeController: Failed to restore cached data safely: $e');
      // Set default values on error
      cachedUserPoints.value = '0';
      cachedUserRank.value = 'N/A';
      cachedUserSeasonRank.value = 'N/A';
      cachedCurrentWeek.value = 'Week 1';
      cachedTeamConfig.clear();
    }
  }

  /// Restore cached data for instant display (REMOVED - prevents data leakage)
  // void _restoreCachedData() {
  //   try {
  //     // Restore cached points
  //     final cachedPoints = _storage.read('cached_user_points');
  //     if (cachedPoints != null) {
  //       cachedUserPoints.value = cachedPoints.toString();
  //     }

  //     // Restore cached rank
  //     final cachedRank = _storage.read('cached_user_rank');
  //     if (cachedRank != null) {
  //       cachedUserRank.value = cachedRank.toString();
  //     }

  //     // Restore cached week
  //     final cachedWeek = _storage.read('cached_current_week');
  //     if (cachedWeek != null) {
  //       cachedCurrentWeek.value = cachedWeek.toString();
  //     }

  //     // Restore cached team config
  //     final cachedTeam = _storage.read('cached_team_config');
  //     if (cachedTeam != null) {
  //       cachedTeamConfig.value = Map<String, dynamic>.from(cachedTeam);
  //     }

  //     print('[SUCCESS] HomeController: Cached data restored for instant display');
  //   } catch (e) {
  //     print('[ERROR] HomeController: Failed to restore cached data: $e');
  //   }
  // }

  /// Refresh data immediately for fresh display (called on login/init) with parallel processing
  Future<void> _refreshDataImmediately() async {
    try {
      print(
        '[INFO] HomeController: Starting optimized immediate data refresh with parallel processing...',
      );

      // Load only essential data first for fastest display with parallel processing
      await _loadEssentialDataOptimized();

      // Then load remaining data in background
      Future.microtask(() => _loadRemainingDataInBackground());

      print(
        '[SUCCESS] HomeController: Essential data loaded immediately with parallel processing',
      );
    } catch (e) {
      print('[ERROR] HomeController: Immediate data refresh failed: $e');
      // Set fallback values on error
      cachedUserPoints.value = '0';
      cachedUserRank.value = 'N/A';
      cachedUserSeasonRank.value = 'N/A';
      cachedCurrentWeek.value = 'Week 1';
    }
  }

  /// Load essential data with optimized parallel processing
  Future<void> _loadEssentialDataOptimized() async {
    try {
      // Check authentication before loading
      final authService = _authService;
      if (authService == null || authService.currentUser == null) {
        print('[WARNING] HomeController: User not authenticated, skipping data load');
        return;
      }

      print(
        '[INFO] HomeController: Loading essential data with optimized parallel processing...',
      );

      // Create parallel tasks with different priorities
      final criticalTasks = [
        _refreshPointsImmediately(),
        _refreshWeekImmediately(),
      ];

      final backgroundTasks = [_refreshRankImmediately()];

      // Load critical data first
      await Future.wait(criticalTasks);

      // Then load background data
      await Future.wait(backgroundTasks);

      print(
        '[SUCCESS] HomeController: Essential data loaded with optimized parallel processing',
      );
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to load essential data with optimization: $e',
      );
    }
  }

  /// Load remaining data in background (team config, etc.)
  Future<void> _loadRemainingDataInBackground() async {
    try {
      print('[INFO] HomeController: Loading remaining data in background...');

      _refreshTeamConfigImmediately();

      print('[SUCCESS] HomeController: Remaining data loaded in background');
    } catch (e) {
      print('[ERROR] HomeController: Failed to load remaining data: $e');
    }
  }

  /// Start background refresh timer
  /// NOTE: Background refresh is disabled to reduce Firestore reads
  /// Data is only refreshed on login/init and manual refresh
  void _startBackgroundRefresh() {
    // Background refresh disabled - only refresh on login/init and manual refresh
    // This reduces Firestore read operations
    // _backgroundRefreshTimer = Timer.periodic(const Duration(seconds: 30), (
    //   timer,
    // ) {
    //   _refreshDataInBackground();
    // });

    // Only refresh immediately on login/init, not periodically
    // _refreshDataInBackground();
  }

  /// Stop background refresh timer
  void _stopBackgroundRefresh() {
    _backgroundRefreshTimer?.cancel();
    _backgroundRefreshTimer = null;
  }

  /// Initialize required controllers
  void _initializeControllers() {
    // Initialize fixtures controller
    if (!Get.isRegistered<FixturesController>()) {
      Get.put(FixturesController(), permanent: true);
    }

    // Initialize WeeklyPerformanceController
    if (!Get.isRegistered<WeeklyPerformanceController>()) {
      Get.put(WeeklyPerformanceController(), permanent: true);
    }

    // Initialize UnifiedPointsController for real-time points data
    try {
      if (!Get.isRegistered<UnifiedPointsController>()) {
        _unifiedPointsController = Get.put(
          UnifiedPointsController(),
          permanent: true,
        );
        print('[SUCCESS] HomeController: UnifiedPointsController initialized');
      } else {
        _unifiedPointsController = Get.find<UnifiedPointsController>();
        print('[INFO] HomeController: Using existing UnifiedPointsController');
      }
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to initialize UnifiedPointsController: $e',
      );
    }
  }

  /// Refresh points immediately for fresh display (OPTIMIZED)
  Future<void> _refreshPointsImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing points immediately...');

      // Load referral stats in parallel with points controller init
      final referralController = _safeFind<ReferralController>();
      final pointsController = _safeFind<PointsController>();

      // Run both operations in parallel for faster response
      await Future.wait([
        if (referralController != null) referralController.loadReferralStats(),
        if (pointsController != null) Future(() => pointsController.onInit()),
      ]);

      // Calculate and update points immediately
      final newPoints = _calculateUserPoints();
      cachedUserPoints.value = newPoints;
      _storage.write('cached_user_points', newPoints);

      // Force UI update
      cachedUserPoints.refresh();

      print(
        '[SUCCESS] HomeController: Points refreshed immediately: $newPoints',
      );
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh points immediately: $e');
      // Set fallback value
      cachedUserPoints.value = '0';
    }
  }

  /// Load points data synchronously for immediate display
  Future<void> _loadPointsDataSynchronously() async {
    try {
      print('[INFO] HomeController: Loading points data synchronously...');

      // Ensure PointsController is registered
      if (!Get.isRegistered<PointsController>()) {
        Get.put(PointsController(), permanent: true);
      }

      // Ensure ReferralController is registered
      if (!Get.isRegistered<ReferralController>()) {
        Get.put(ReferralController(), permanent: true);
      }

      final pointsController = Get.find<PointsController>();
      final referralController = Get.find<ReferralController>();

      // Load data in parallel
      await Future.wait([
        referralController.loadReferralStats(),
        Future(() => pointsController.onInit()),
      ]);

      // Calculate and update points immediately
      final newPoints = _calculateUserPoints();
      cachedUserPoints.value = newPoints;
      _storage.write('cached_user_points', newPoints);

      print(
        '[SUCCESS] HomeController: Points data loaded synchronously: $newPoints',
      );
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to load points data synchronously: $e',
      );
      cachedUserPoints.value = '0';
    }
  }

  /// Refresh points in background without UI changes
  /// NOTE: This method is now only called on login/init and manual refresh
  /// Periodic refresh is disabled to reduce Firestore reads
  Future<void> _refreshPointsInBackground() async {
    try {
      // Force refresh referral stats first (only on explicit refresh, not periodically)
      final referralController = _safeFind<ReferralController>();
      if (referralController != null) {
        await referralController.loadReferralStats();
      }

      // Force refresh points controller (only on explicit refresh, not periodically)
      final pointsController = _safeFind<PointsController>();
      if (pointsController != null) {
        pointsController.onInit();
      }

      final newPoints = _calculateUserPoints();
      if (newPoints != cachedUserPoints.value) {
        cachedUserPoints.value = newPoints;
        _storage.write('cached_user_points', newPoints);
        print('[INFO] HomeController: Points updated silently: $newPoints');
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh points: $e');
    }
  }

  /// Refresh rank immediately for fresh display (OPTIMIZED)
  Future<void> _refreshRankImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing rank immediately...');

      // Load weekly performance data in parallel
      // Note: availableGameweeks is loaded automatically by WeeklyPerformanceController
      // We just need to ensure currentGameweek is loaded
      final weeklyController = _safeFind<WeeklyPerformanceController>();
      if (weeklyController != null) {
        await weeklyController.loadCurrentGameweek();
        // availableGameweeks is automatically loaded by WeeklyPerformanceController on init
        // and refreshed as needed - no need to call it directly
      }

      final newRank = _calculateUserRank();
      cachedUserRank.value = newRank;
      _storage.write('cached_user_rank', newRank);

      // Force UI update
      cachedUserRank.refresh();

      print('[SUCCESS] HomeController: Rank refreshed immediately: $newRank');
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh rank immediately: $e');
      // Set fallback value
      cachedUserRank.value = 'N/A';
      cachedUserSeasonRank.value = 'N/A';
    }
  }

  /// Refresh rank in background without UI changes
  /// NOTE: This method is now only called on login/init and manual refresh
  /// Periodic refresh is disabled to reduce Firestore reads
  Future<void> _refreshRankInBackground() async {
    try {
      // Force refresh weekly performance controller for rankings
      // Note: availableGameweeks is loaded automatically by WeeklyPerformanceController
      // Only called on explicit refresh, not periodically
      final weeklyController = _safeFind<WeeklyPerformanceController>();
      if (weeklyController != null) {
        await weeklyController.loadCurrentGameweek();
        // availableGameweeks is automatically loaded by WeeklyPerformanceController
        // and refreshed as needed - no need to call it directly
        await weeklyController.loadSeasonalRankings();
      }

      final newRank = _calculateUserRank();
      if (newRank != cachedUserRank.value) {
        cachedUserRank.value = newRank;
        _storage.write('cached_user_rank', newRank);
        print('[INFO] HomeController: Rank updated silently: $newRank');
      }

      // Also refresh season rank
      final newSeasonRank = _calculateUserSeasonRank();
      if (newSeasonRank != cachedUserSeasonRank.value) {
        cachedUserSeasonRank.value = newSeasonRank;
        _storage.write('cached_user_season_rank', newSeasonRank);
        print(
          '[INFO] HomeController: Season rank updated silently: $newSeasonRank',
        );
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh rank: $e');
    }
  }

  /// Refresh week immediately for fresh display (OPTIMIZED)
  Future<void> _refreshWeekImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing week immediately...');

      // Load current gameweek
      final weeklyController = _safeFind<WeeklyPerformanceController>();
      if (weeklyController != null) {
        await weeklyController.loadCurrentGameweek();
        await weeklyController.loadSeasonalRankings();
      }

      final newWeek = await _calculateCurrentWeek();
      cachedCurrentWeek.value = newWeek;
      _storage.write('cached_current_week', newWeek);

      // Force UI update
      cachedCurrentWeek.refresh();

      print('[SUCCESS] HomeController: Week refreshed immediately: $newWeek');
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh week immediately: $e');
      // Set fallback value
      cachedCurrentWeek.value = 'Week 1';
    }
  }

  /// Refresh week in background without UI changes
  /// NOTE: This method is now only called on login/init and manual refresh
  /// Periodic refresh is disabled to reduce Firestore reads
  Future<void> _refreshWeekInBackground() async {
    try {
      // Force refresh weekly performance controller for current week
      // Only called on explicit refresh, not periodically
      final weeklyController = _safeFind<WeeklyPerformanceController>();
      if (weeklyController != null) {
        await weeklyController.loadCurrentGameweek();
      }

      final newWeek = await _calculateCurrentWeek();
      if (newWeek != cachedCurrentWeek.value) {
        cachedCurrentWeek.value = newWeek;
        _storage.write('cached_current_week', newWeek);
        print('[INFO] HomeController: Week updated silently: $newWeek');
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh week: $e');
    }
  }


  /// Refresh team config in background without UI changes
  /// NOTE: This method is now only called on login/init and manual refresh
  /// Periodic refresh is disabled to reduce Firestore reads
  Future<void> _refreshTeamConfigInBackground() async {
    // Prevent multiple simultaneous refreshes
    if (_isRefreshingTeamConfig) {
      print('[DEBUG] HomeController: Team config refresh already in progress, skipping');
      return;
    }

    // No debounce needed - only called on login/init and manual refresh now
    // Periodic refresh is disabled to reduce Firestore reads

    try {
      _isRefreshingTeamConfig = true;

      // Only refresh if team controller is available and not already loading
      final teamController = _safeFind<TeamController>();
      if (teamController != null && !teamController.isTeamDataLoading.value) {
        // Only call initializeTeamState - don't call forceRefresh() as it resets 
        // initialization and can cause infinite loops
        // The Firestore listeners will handle real-time updates
        await teamController.initializeTeamState();
      }

      final newConfig = _homeService.getTeamCardConfig();
      if (newConfig.toString() != cachedTeamConfig.toString()) {
        cachedTeamConfig.assignAll(newConfig);
        _storage.write('cached_team_config', newConfig);
        print('[INFO] HomeController: Team config updated silently');
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh team config: $e');
    } finally {
      _isRefreshingTeamConfig = false;
    }
  }

  /// Get team card configuration (always returns cached data for instant display)
  Map<String, dynamic> getTeamCardConfig() {
    return cachedTeamConfig.isNotEmpty
        ? cachedTeamConfig
        : _homeService.getTeamCardConfig();
  }

  /// Manual refresh for pull-to-refresh (updates cache and UI silently)
  Future<void> refreshAllData() async {
    try {
      print('[INFO] HomeController: Starting manual refresh...');

      // Refresh all data silently without triggering loading states
      await _refreshPointsInBackground();
      await _refreshRankInBackground();
      await _refreshWeekInBackground();
      await _refreshTeamConfigInBackground();

      // Refresh fixtures silently (without showing loading indicators)
      final fixturesController = _safeFind<FixturesController>();
      if (fixturesController != null) {
        // Refresh fixtures without triggering loading state
        await fixturesController.loadUpcomingFixtures();
      }

      print('[SUCCESS] HomeController: Manual refresh completed silently');
    } catch (e) {
      print('[ERROR] HomeController: Manual refresh failed: $e');
    }
  }

  /// Reinitialize for new user (called during login)
  Future<void> reinitializeForNewUser() async {
    try {
      print('[INFO] HomeController: Reinitializing for new user...');

      // Clear all cached data first
      clearAllCachedData();

      // Restore default values with proper format
      cachedUserPoints.value = '0';
      cachedUserRank.value = 'N/A';
      cachedUserSeasonRank.value = 'N/A';
      cachedCurrentWeek.value = 'Week 1'; // Fixed: proper format
      cachedTeamConfig.clear();

      // CRITICAL FIX: Load team state synchronously before showing UI
      await _loadTeamStateSynchronously();

      // Start background refresh for remaining data
      _startBackgroundRefresh();

      print(
        '[SUCCESS] HomeController: Reinitialized for new user with team state loaded',
      );
    } catch (e) {
      print('[ERROR] HomeController: Failed to reinitialize for new user: $e');
      // Set fallback team config on error
      cachedTeamConfig.assignAll({
        'showCard': true,
        'color': 'purple',
        'title': 'Draft Team',
        'subtitle': 'Choose an EPL team and draft your players',
        'icon': 'edit',
        'buttonText': 'Start',
        'action': 'start_draft',
      });
    }
  }

  /// Load team state synchronously to ensure correct team card display
  Future<void> _loadTeamStateSynchronously() async {
    try {
      print('[INFO] HomeController: Loading team state synchronously...');

      // Initialize team controller if not already done
      final teamController = _safeFind<TeamController>();
      if (teamController != null) {
        // Force synchronous team state initialization
        await teamController.initializeTeamStateSynchronously();

        // Get fresh team config immediately
        final newConfig = _homeService.getTeamCardConfig();
        cachedTeamConfig.assignAll(newConfig);

        print(
          '[SUCCESS] HomeController: Team state loaded synchronously - showCard: ${newConfig['showCard']}',
        );

        // Force UI update
        cachedTeamConfig.refresh();
      } else {
        print(
          '[WARNING] HomeController: TeamController not available, using default config',
        );
        // Set default config if team controller not available
        cachedTeamConfig.assignAll({
          'showCard': true,
          'color': 'purple',
          'title': 'Draft Team',
          'subtitle': 'Choose an EPL team and draft your players',
          'icon': 'edit',
          'buttonText': 'Start',
          'action': 'start_draft',
        });
      }

      // CRITICAL FIX: Initialize fixtures controller and load fixtures immediately
      await _initializeFixturesController();

      // CRITICAL FIX: Load points data synchronously for immediate display
      await _loadPointsDataSynchronously();
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to load team state synchronously: $e',
      );
      // Set fallback config on error
      cachedTeamConfig.assignAll({
        'showCard': true,
        'color': 'purple',
        'title': 'Draft Team',
        'subtitle': 'Choose an EPL team and draft your players',
        'icon': 'edit',
        'buttonText': 'Start',
        'action': 'start_draft',
      });
    }
  }

  /// Initialize fixtures controller and load fixtures immediately
  Future<void> _initializeFixturesController() async {
    try {
      // Check authentication before loading fixtures
      final authService = _authService;
      if (authService == null || authService.currentUser == null) {
        print('[WARNING] HomeController: User not authenticated, skipping fixtures load');
        return;
      }

      print('[INFO] HomeController: Initializing fixtures controller...');

      // Ensure FixturesController is registered
      if (!Get.isRegistered<FixturesController>()) {
        Get.put(FixturesController(), permanent: true);
      }

      final fixturesController = Get.find<FixturesController>();

      // Load fixtures immediately (FixturesController will check auth itself, but we check here too)
      await fixturesController.loadUpcomingFixtures();

      print(
        '[SUCCESS] HomeController: Fixtures controller initialized and fixtures loaded',
      );
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to initialize fixtures controller: $e',
      );
    }
  }

  /// Clear all cached data (called during logout)
  void clearAllCachedData() {
    try {
      print('[INFO] HomeController: Clearing all cached data...');

      // Clear reactive variables with proper default values
      cachedUserPoints.value = '0';
      cachedUserRank.value = 'N/A';
      cachedUserSeasonRank.value = 'N/A';
      cachedCurrentWeek.value = 'Week 1'; // Fixed: proper format
      cachedTeamConfig.clear();

      // Clear local storage
      _storage.remove('cached_user_points');
      _storage.remove('cached_user_rank');
      _storage.remove('cached_user_season_rank');
      _storage.remove('cached_current_week');
      _storage.remove('cached_team_config');

      // Stop background refresh
      _stopBackgroundRefresh();

      print('[SUCCESS] HomeController: All cached data cleared');
    } catch (e) {
      print('[ERROR] HomeController: Failed to clear cached data: $e');
    }
  }

  /// Public method to refresh data immediately (called on user login)
  Future<void> refreshDataOnLogin() async {
    await _refreshDataImmediately();
    
    // Load prediction matches once on login (for banner)
    // This is done once on login, not periodically, to reduce Firestore reads
    try {
      if (Get.isRegistered<PredictionController>()) {
        final predictionController = Get.find<PredictionController>();
        // Load matches without 24-hour filter for banner countdown
        if (predictionController.upcomingMatches.isEmpty && !predictionController.isLoading.value) {
          await predictionController.getUpcomingMatchesForPrediction(filterWithin24Hours: false);
          print('[INFO] HomeController: Prediction matches loaded on login');
        }
      }
    } catch (e) {
      print('[WARNING] HomeController: Failed to load prediction matches on login: $e');
    }
  }

  /// Calculate user points from multiple sources (prioritizing unified system)
  String _calculateUserPoints() {
    // Try unified points system first (real-time data)
    if (_unifiedPointsController != null &&
        _unifiedPointsController!.hasUserPoints) {
      final totalPoints = _unifiedPointsController!.totalPoints;
      print(
        '[INFO] HomeController: Using unified points system - Total: $totalPoints',
      );
      return '$totalPoints';
    }

    // Fallback to referral system
    final referralController = _safeFind<ReferralController>();
    if (referralController != null) {
      final stats = referralController.stats.value;
      if (stats != null) {
        print(
          '[INFO] HomeController: Using referral system - Total: ${stats.totalPoints}',
        );
        return '${stats.totalPoints}';
      }
    }

    // Fallback to legacy points controller
    final pointsController = _safeFind<PointsController>();
    if (pointsController != null) {
      print(
        '[INFO] HomeController: Using legacy points system - Total: ${pointsController.totalPoints.value}',
      );
      return '${pointsController.totalPoints.value}';
    }

    print('[WARNING] HomeController: No points data available, using default');
    return '0';
  }

  /// Calculate user weekly rank from multiple sources (prioritizing userPoints collection)
  String _calculateUserRank() {

    // Try unified points system first (gameweek rank from userPoints collection)
    if (_unifiedPointsController != null && _unifiedPointsController!.hasUserPoints) {
      final currentGameweek = _getCurrentGameweekNumber();
      if (currentGameweek > 0) {
        final gameweekRank = _unifiedPointsController!.getGameweekRank(currentGameweek);
        if (gameweekRank > 0) {
          print('[INFO] HomeController: Using unified points system - Gameweek Rank: $gameweekRank');
          return '${gameweekRank}${_getOrdinalSuffix(gameweekRank)}';
        }

      }
    }

    // Try to get weekly rank from WeeklyPerformanceController (weekly standings)
    final weeklyController = _safeFind<WeeklyPerformanceController>();
    if (weeklyController != null &&
        weeklyController.weeklyStandings.isNotEmpty) {
      final authService = _authService;
      if (authService != null) {
        final currentUser = authService.currentUser;
        if (currentUser != null) {
          for (final standing in weeklyController.weeklyStandings) {
            if (standing['userId'] == currentUser.uid) {
              final rank = standing['rank'] ?? 0;
              if (rank > 0) {
                print('[INFO] HomeController: Using weekly performance system - Weekly Rank: $rank');
                return '${rank}${_getOrdinalSuffix(rank)}';
              }
            }
          }
        }
      }
    }


    // Try to get weekly rank from FirebaseFantasyRankingsController (weekly rankings)
    try {
      final firebaseController = Get.find<FirebaseFantasyRankingsController>();
      if (firebaseController.weeklyRankings.isNotEmpty) {
        final authService = _authService;
        if (authService != null) {
          final currentUser = authService.currentUser;
          if (currentUser != null) {
            for (int i = 0; i < firebaseController.weeklyRankings.length; i++) {
              final ranking = firebaseController.weeklyRankings[i];
              if (ranking.userId == currentUser.uid) {
                print('[INFO] HomeController: Using Firebase weekly rankings - Weekly Rank: ${i + 1}');
                return '${i + 1}${_getOrdinalSuffix(i + 1)}';

              }
            }
            return '--';
          }
        }
      }
    } catch (e) {
      print('[WARNING] HomeController: FirebaseFantasyRankingsController not available: $e');
    }

    // Try to get rank from scoring controller leaderboard (weekly)
    final scoringController = _safeFind<ScoringController>();
    if (scoringController != null && scoringController.leaderboard.isNotEmpty) {
      final authService = _authService;
      if (authService != null) {
        final currentUser = authService.currentUser;
        if (currentUser != null) {
          for (int i = 0; i < scoringController.leaderboard.length; i++) {
            final entry = scoringController.leaderboard[i];
            if (entry['userId'] == currentUser.uid ||
                entry['userEmail'] == currentUser.email) {
              print('[INFO] HomeController: Using scoring controller - Weekly Rank: ${i + 1}');
              return '${i + 1}${_getOrdinalSuffix(i + 1)}';
            }
          }
        }
      }
    }

    // Fallback to referral-based ranking
    final referralController = _safeFind<ReferralController>();
    if (referralController != null) {
      final stats = referralController.stats.value;
      if (stats != null && stats.referralLevel > 0) {
        print('[INFO] HomeController: Using referral system - Weekly Rank: ${stats.referralLevel}');
        return '${stats.referralLevel}${_getOrdinalSuffix(stats.referralLevel)}';
      }
    }

    print('[WARNING] HomeController: No weekly rank data available');
    return '--';
  }

  /// Calculate user season rank from seasonal rankings
  String _calculateUserSeasonRank() {
    // Try unified points system first (seasonal rankings)
    if (_unifiedPointsController != null && _unifiedPointsController!.hasUserPoints) {
      final rank = _unifiedPointsController!.rank;
      if (rank > 0) {
        print('[INFO] HomeController: Using unified points system - Seasonal Rank: $rank');
        return '${rank}${_getOrdinalSuffix(rank)}';
      }
    }

    // Try to get season rank from FirebaseFantasyRankingsController (seasonal rankings)
    try {
      final firebaseController = Get.find<FirebaseFantasyRankingsController>();
      if (firebaseController.seasonalRankings.isNotEmpty) {
        final authService = _authService;
        if (authService != null) {
          final currentUser = authService.currentUser;
          if (currentUser != null) {
            for (int i = 0; i < firebaseController.seasonalRankings.length; i++) {
              final ranking = firebaseController.seasonalRankings[i];
              if (ranking.userId == currentUser.uid) {
                print('[INFO] HomeController: Using Firebase seasonal rankings - Seasonal Rank: ${i + 1}');
                return '${i + 1}${_getOrdinalSuffix(i + 1)}';
              }
            }
          }
        }
      }
    } catch (e) {
      print('[WARNING] HomeController: FirebaseFantasyRankingsController not available: $e');
    }

    // Try to get season rank from WeeklyPerformanceController (seasonal rankings)
    final weeklyController = _safeFind<WeeklyPerformanceController>();
    if (weeklyController != null &&
        weeklyController.seasonalRankings.isNotEmpty) {
      final authService = _authService;
      if (authService != null) {
        final currentUser = authService.currentUser;
        if (currentUser != null) {
          for (final ranking in weeklyController.seasonalRankings) {
            if (ranking['userId'] == currentUser.uid) {
              final rank = ranking['rank'] ?? 0;
              if (rank > 0) {
                print('[INFO] HomeController: Using weekly performance seasonal rankings - Seasonal Rank: $rank');
                return '${rank}${_getOrdinalSuffix(rank)}';
              }
            }
          }
        }
      }
    }

    print('[WARNING] HomeController: No seasonal rank data available');
    return 'N/A';
  }

  /// Calculate current week from multiple sources
  Future<String> _calculateCurrentWeek() async {
    // Use WeeklyPerformanceController currentGameweek (most reliable)
    final weeklyController = _safeFind<WeeklyPerformanceController>();
    if (weeklyController != null &&
        weeklyController.currentGameweek.value > 0) {
      return 'Week ${weeklyController.currentGameweek.value}';
    }

    // Fallback to fixtures controller
    final fixturesController = _safeFind<FixturesController>();
    if (fixturesController != null &&
        fixturesController.currentGameweek.value > 0) {
      return 'Week ${fixturesController.currentGameweek.value}';
    }

    // Fallback to safe default
    return 'Week 7'; // Safe fallback for current season
  }


  /// Get current gameweek number for rank calculations
  int _getCurrentGameweekNumber() {
    try {
      // Try to get from WeeklyPerformanceController
      final weeklyController = _safeFind<WeeklyPerformanceController>();
      if (weeklyController != null && weeklyController.currentGameweek.value > 0) {
        return weeklyController.currentGameweek.value;
      }

      // Try to get from FixturesController
      final fixturesController = _safeFind<FixturesController>();
      if (fixturesController != null && fixturesController.currentGameweek.value > 0) {
        return fixturesController.currentGameweek.value;
      }

      // Fallback to safe default
      return 7; // Safe fallback for current season
    } catch (e) {
      print('[ERROR] Error getting current gameweek number: $e');
      return 0;
    }
  }

  /// Get user display name
  String _getUserDisplayName() {
    final authService = _authService;
    if (authService == null) {
      return 'Manager';
    }

    final user = authService.currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : 'Manager';
    return name;
  }

  /// Get ordinal suffix for numbers
  String _getOrdinalSuffix(int number) {
    if (number >= 11 && number <= 13) {
      return 'th';
    }
    switch (number % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  /// Update carousel page
  void updateCarouselPage(int page) {
    currentCarouselPage.value = page;
  }

  /// Mark carousel as initialized
  void markCarouselInitialized() {
    carouselInitialized.value = true;
  }

  /// Start auto-sliding for the carousel
  void startAutoSlide() {
    _stopAutoSlide(); // Ensure any existing timer is cancelled
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (carouselInitialized.value) {
        try {
          currentCarouselPage.value = (currentCarouselPage.value + 1) % 3;
          carouselController.nextPage(
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOut,
          );
        } catch (e) {
          print('[WARNING] HomeController: CarouselSlider not ready - $e');
        }
      }
    });
  }

  /// Stop auto-sliding for the carousel
  void stopAutoSlide() {
    _timer?.cancel();
    _timer = null;
  }

  /// Internal method to stop auto-slide
  void _stopAutoSlide() {
    _timer?.cancel();
    _timer = null;
  }

  /// Safe controller finder helper
  T? _safeFind<T>() {
    try {
      return Get.find<T>();
    } catch (_) {
      return null;
    }
  }

  /// Get fixtures controller safely
  FixturesController getFixturesController() {
    try {
      return Get.find<FixturesController>();
    } catch (e) {
      return Get.put(FixturesController(), permanent: true);
    }
  }
}
