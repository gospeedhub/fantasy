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
import 'team_controller.dart';
import '../services/unified_points_service.dart';
import 'unified_points_controller.dart';
import 'prediction_controller.dart';

/// Controller responsible for managing home screen business logic
/// Separates business logic from UI concerns
class HomeController extends GetxController with WidgetsBindingObserver {
  // Services
  final HomeService _homeService = Get.find<HomeService>();
  final GetStorage _storage = GetStorage();

  // Unified points service for real-time data
  UnifiedPointsService? _unifiedService;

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
  final RxBool isPointsLoading = true.obs; // Start as true
  final RxBool isRankLoading = false.obs;
  final RxBool isFixturesLoading = false.obs;
  final RxBool isTeamLoading =
      true.obs; // Start as true to prevent "no team" flash
  final RxBool isWeekLoading = false.obs;

  // Cached data for instant display
  final RxString cachedUserPoints = '--'.obs;
  final RxString cachedUserRank = '--'.obs;
  final RxString cachedUserSeasonRank = '--'.obs;
  final RxString cachedCurrentWeek = ''.obs;
  final RxMap<String, dynamic> cachedTeamConfig = <String, dynamic>{}.obs;

  // Reactive state
  final RxString errorMessage = ''.obs;
  final RxInt currentCarouselPage = 0.obs;
  final RxBool carouselInitialized = false.obs;
  late CarouselSliderController carouselController;
  Timer? _timer;
  Timer? _backgroundRefreshTimer;
  bool _isRefreshingTeamConfig = false;
  String? _lastUserId = null;
  bool _isReinitializing = false;

  // Track last force refresh to prevent loops
  DateTime? _lastForceRefreshTime;

  /// Check if we should force refresh (debounce: 30 seconds)
  bool get _shouldForceRefresh {
    if (_lastForceRefreshTime == null) return true;
    return DateTime.now().difference(_lastForceRefreshTime!) >
        const Duration(seconds: 30);
  }

  /// Trigger a force refresh if conditions are met
  Future<void> _triggerSmartRefresh({String reason = 'unknown'}) async {
    if (_shouldForceRefresh && _unifiedService != null) {
      print('[INFO] HomeController: Triggering smart refresh due to $reason');
      _lastForceRefreshTime = DateTime.now();
      // Don't await this to keep UI responsive
      _unifiedService!.forceRefreshData();
    }
  }

  // Computed properties - always return cached values for instant display
  String get userPoints => cachedUserPoints.value;
  String get userRank => cachedUserRank.value;
  String get userSeasonRank => cachedUserSeasonRank.value;
  String get currentWeek => cachedCurrentWeek.value;
  String get userDisplayName => _getUserDisplayName();

  @override
  void onInit() {
    super.onInit();
    // Register lifecycle observer
    WidgetsBinding.instance.addObserver(this);

    carouselController = CarouselSliderController();

    // Restore cached data safely (only if user is authenticated)
    _restoreCachedDataSafely();

    // Initialize controllers
    _initializeControllers();

    // Setup Unified Points Bindings
    _setupUnifiedBindings();

    // Start listening to team state changes immediately
    _startListeningToTeamChanges();

    // Check initial team loading state
    final teamController = _safeFind<TeamController>();
    if (teamController != null) {
      isTeamLoading.value = teamController.isTeamDataLoading.value;
    }

    // Wait for authentication before starting data refresh
    _waitForAuthenticationAndLoad();

    // Start carousel auto-slide
    startAutoSlide();

    print('[INFO] HomeController: Initialized with unified points bindings');
  }

  @override
  void onClose() {
    // Unregister lifecycle observer
    WidgetsBinding.instance.removeObserver(this);

    _stopAutoSlide();
    _stopBackgroundRefresh();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      print(
        '[INFO] HomeController: App resumed - refreshing data to fix pending state',
      );

      // Force update of cached values from service
      _updateCachedValues();

      // Also trigger a background refresh to ensure we have latest data
      _refreshDataInBackground();

      // If we have connection issues, try to reconnect
      if (_unifiedService != null && !_unifiedService!.isConnected.value) {
        print(
          '[INFO] HomeController: App resumed - attempting to reconnect unified service',
        );
        // We can trigger a manual refresh on the service to force reconnection logic
        _unifiedService!.refreshData();
      }
    }
  }

  /// Internal method to refresh all data in background (called on resume)
  Future<void> _refreshDataInBackground() async {
    await _refreshPointsInBackground();
    await _refreshRankInBackground();
    await _refreshWeekInBackground();
    await _refreshTeamConfigInBackground();
  }

  void _setupUnifiedBindings() {
    try {
      if (!Get.isRegistered<UnifiedPointsService>()) {
        Get.put(UnifiedPointsService(), permanent: true);
      }
      _unifiedService = Get.find<UnifiedPointsService>();

      // Bind Points
      // Sync initial value first
      if (_unifiedService!.currentUserPoints.value != null) {
        final pts = _calculateUserPoints();
        if (pts != null) cachedUserPoints.value = pts;

        final rank = _calculateUserRank();
        if (rank != null) cachedUserRank.value = rank;

        final sRank = _calculateUserSeasonRank();
        if (sRank != null) cachedUserSeasonRank.value = sRank;
      }

      ever(_unifiedService!.currentUserPoints, (points) {
        if (points != null) {
          _updateCachedValues();
        }
      });

      ever(_unifiedService!.isLoading, (loading) {
        if (!loading) {
          _updateCachedValues();
        }
      });

      // Bind Gameweek
      // Sync initial value first
      if (_unifiedService!.currentGameweek.value > 0) {
        cachedCurrentWeek.value =
            'Week ${_unifiedService!.currentGameweek.value}';
      }

      // Update Week AND Rank when gameweek changes
      ever(_unifiedService!.currentGameweek, (gw) {
        cachedCurrentWeek.value = 'Week $gw';
        // CRITICAL: Recalculate rank when gameweek changes (as rank depends on gameweek)
        final newRank = _calculateUserRank();
        if (newRank != null) cachedUserRank.value = newRank;
      });

      // CRITICAL: Update Rank when gameweek rankings list updates
      // This handles the fallback scenario where rank comes from the global list
      ever(_unifiedService!.gameweekRankings, (_) {
        final newRank = _calculateUserRank();
        if (newRank != null) cachedUserRank.value = newRank;
      });
    } catch (e) {
      print('[ERROR] HomeController: Failed to setup unified bindings: $e');
    }
  }

  /// Helper to update all cached values from unified service
  void _updateCachedValues({bool force = false}) {
    final pts = _calculateUserPoints();
    if (pts != null) cachedUserPoints.value = pts;

    final rank = _calculateUserRank();
    if (rank != null) cachedUserRank.value = rank;

    final sRank = _calculateUserSeasonRank();
    if (sRank != null) cachedUserSeasonRank.value = sRank;

    // Only stop loading if we are NOT in the middle of a re-initialization
    // AND we have all values OR we are forcing completion (e.g., initial sync done)
    if (!_isReinitializing &&
        ((pts != null && rank != null && sRank != null) || force)) {
      isPointsLoading.value = false;

      // Persistence: save UID along with data to prevent stale flash for other users
      final currentUser = _authService?.currentUser;
      if (currentUser != null) {
        _storage.write('cached_user_id', currentUser.uid);
      }
    }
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
        print(
          '[INFO] HomeController: User already authenticated, reinitializing...',
        );
        reinitializeForNewUser();
        return;
      }

      // Wait for authentication
      print(
        '[INFO] HomeController: Waiting for authentication before reinitializing...',
      );
      authService.user.listen((user) {
        if (user != null) {
          print('[INFO] HomeController: User authenticated, reinitializing...');
          reinitializeForNewUser();
        } else {
          print('[INFO] HomeController: User logged out, clearing state...');
          clearAllCachedData();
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
      // Find TeamController immediately - no delay to avoid race conditions
      final teamController = _safeFind<TeamController>();

      if (teamController != null) {
        print(
          '[INFO] HomeController: Starting to listen to team state changes...',
        );

        // SYNC INITIAL STATE IMMEDIATELY
        // If data is already loaded (isTeamDataLoading is false), update our state immediately
        if (!teamController.isTeamDataLoading.value) {
          isTeamLoading.value = false;
        } else if (cachedTeamConfig.isEmpty) {
          // Only show loading if we don't have config yet
          isTeamLoading.value = true;
        }

        // Listen to isTeamDataLoading changes
        ever(teamController.isTeamDataLoading, (bool isLoading) {
          // Only show loading if we don't have any team data yet
          if (isLoading && cachedTeamConfig.isEmpty) {
            isTeamLoading.value = true;
          } else if (!isLoading) {
            isTeamLoading.value = false;
          }
        });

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

        print('[SUCCESS] HomeController: Now listening to team state changes');
      } else {
        print(
          '[WARNING] HomeController: TeamController not available for listening',
        );
      }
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

      // CRITICAL: Only restore if the cached data belongs to this specific user
      final cachedUserId = _storage.read('cached_user_id');
      if (cachedUserId != null && cachedUserId != currentUser.uid) {
        print(
          '[WARNING] HomeController: Cached data belongs to another user ($cachedUserId), skipping restoration',
        );
        return;
      }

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
      cachedUserRank.value = 'Pending';
      cachedUserSeasonRank.value = 'Pending';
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
      cachedUserRank.value = 'Pending';
      cachedUserSeasonRank.value = 'Pending';
      cachedCurrentWeek.value = 'Week 1';
    }
  }

  /// Load essential data with optimized parallel processing
  Future<void> _loadEssentialDataOptimized() async {
    try {
      // Check authentication before loading
      final authService = _authService;
      if (authService == null || authService.currentUser == null) {
        print(
          '[WARNING] HomeController: User not authenticated, skipping data load',
        );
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
      if (newPoints != null) {
        cachedUserPoints.value = newPoints;
        _storage.write('cached_user_points', newPoints);
        // Force UI update
        cachedUserPoints.refresh();
        print(
          '[SUCCESS] HomeController: Points refreshed immediately: $newPoints',
        );
      } else {
        print(
          '[INFO] HomeController: Points data not ready, keeping cached value',
        );
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh points immediately: $e');
      // Only set output to 0 if we really have an error and no cache
      if (cachedUserPoints.value == '0') {
        cachedUserPoints.value = '0';
      }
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

      // Load data in parallel including a forced refresh of unified points
      final List<Future> initialTasks = [
        referralController.loadReferralStats(),
        Future(() => pointsController.onInit()),
      ];

      // CRITICAL FIX: Add force refresh of unified points to get Ranks and Week immediately
      if (_unifiedService != null) {
        initialTasks.add(_unifiedService!.forceRefreshData());
      }

      await Future.wait(initialTasks);

      // Update current week FIRST
      final weekStr = await _calculateCurrentWeek();
      if (weekStr.isNotEmpty) {
        cachedCurrentWeek.value = weekStr;
        _storage.write('cached_current_week', weekStr);
      }

      // Update all cached values from unified service (Points, Weekly Rank, Season Rank)
      // Force completion here as the initial sync is done
      _updateCachedValues(force: true);

      // Persist values to storage
      if (cachedUserPoints.value != '0') {
        _storage.write('cached_user_points', cachedUserPoints.value);
      }
      if (cachedUserRank.value != 'Pending') {
        _storage.write('cached_user_rank', cachedUserRank.value);
      }
      if (cachedUserSeasonRank.value != 'Pending') {
        _storage.write('cached_user_season_rank', cachedUserSeasonRank.value);
      }

      print(
        '[SUCCESS] HomeController: All points card data (Points/Ranks/Week) loaded synchronously',
      );
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to load points data synchronously: $e',
      );
    }
  }

  /// Refresh points in background without UI changes
  Future<void> _refreshPointsInBackground() async {
    try {
      if (_unifiedService != null) {
        // Use force refresh to ensure we get actual data
        await _triggerSmartRefresh(reason: 'background_points_refresh');

        final newPoints = _calculateUserPoints();
        if (newPoints != null && newPoints != cachedUserPoints.value) {
          cachedUserPoints.value = newPoints;
          _storage.write('cached_user_points', newPoints);
          print(
            '[INFO] HomeController: User points updated silently: $newPoints',
          );
        }
      } // Close the _unifiedService check
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh points: $e');
    }
  }

  /// Refresh rank immediately for fresh display (OPTIMIZED)
  Future<void> _refreshRankImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing rank immediately...');

      final newRank = _calculateUserRank();
      if (newRank != null) {
        cachedUserRank.value = newRank;
        _storage.write('cached_user_rank', newRank);
        // Force UI update
        cachedUserRank.refresh();
        print('[SUCCESS] HomeController: Rank refreshed immediately: $newRank');
      } else {
        print(
          '[INFO] HomeController: Rank data not ready, keeping cached value',
        );
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh rank immediately: $e');
    }
  }

  /// Refresh rank in background without UI changes
  Future<void> _refreshRankInBackground() async {
    try {
      if (_unifiedService != null) {
        // Triggers smart refresh if needed
        if (_shouldForceRefresh) {
          await _triggerSmartRefresh(reason: 'background_rank_refresh');
        }

        final newRank = _calculateUserRank();
        if (newRank != null && newRank != cachedUserRank.value) {
          cachedUserRank.value = newRank;
          _storage.write('cached_user_rank', newRank);
          print('[INFO] HomeController: User rank updated silently: $newRank');
        }

        final newSeasonRank = _calculateUserSeasonRank();
        if (newSeasonRank != null &&
            newSeasonRank != cachedUserSeasonRank.value) {
          cachedUserSeasonRank.value = newSeasonRank;
          _storage.write('cached_user_season_rank', newSeasonRank);
          print(
            '[INFO] HomeController: User season rank updated silently: $newSeasonRank',
          );
        }
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh rank: $e');
    }
  }

  /// Refresh week immediately for fresh display (OPTIMIZED)
  Future<void> _refreshWeekImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing week immediately...');
      final newWeek = await _calculateCurrentWeek();
      cachedCurrentWeek.value = newWeek;
      _storage.write('cached_current_week', newWeek);
      cachedCurrentWeek.refresh();
      print('[SUCCESS] HomeController: Week refreshed immediately: $newWeek');
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh week immediately: $e');
      cachedCurrentWeek.value = 'Week 1';
    }
  }

  /// Refresh week in background without UI changes
  Future<void> _refreshWeekInBackground() async {
    try {
      if (_unifiedService != null) {
        if (_shouldForceRefresh && cachedCurrentWeek.value == 'Week 1') {
          await _triggerSmartRefresh(reason: 'background_week_refresh');
        }

        final newWeek = await _calculateCurrentWeek();
        if (newWeek != cachedCurrentWeek.value) {
          cachedCurrentWeek.value = newWeek;
          _storage.write('cached_current_week', newWeek);
          print('[INFO] HomeController: Week updated silently: $newWeek');
        }
      }
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh week: $e');
    }
  }

  /// Refresh team config in background without UI changes
  Future<void> _refreshTeamConfigInBackground() async {
    // Prevent multiple simultaneous refreshes
    if (_isRefreshingTeamConfig) return;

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
      final currentUid = _authService?.currentUser?.uid;

      // If same user, don't clear everything to avoid flickering
      if (_lastUserId != null && _lastUserId == currentUid) {
        print(
          '[INFO] HomeController: Re-auth for same user ($currentUid), skipping full clear',
        );
        _startBackgroundRefresh();
        return;
      }

      _isReinitializing = true;
      _lastUserId = currentUid;
      print(
        '[INFO] HomeController: Reinitializing for new user ($currentUid)...',
      );

      // Clear all cached data first
      clearAllCachedData();

      // Restore default values with proper format
      cachedUserPoints.value = '--';
      cachedUserRank.value = 'Pending';
      cachedUserSeasonRank.value = 'Pending';
      cachedCurrentWeek.value = ''; // Set to empty to show loading state
      cachedTeamConfig.clear();

      // Ensure loading states are active for the new user
      isPointsLoading.value = true;
      isTeamLoading.value = true;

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
    } finally {
      _isReinitializing = false;
      // Trigger one last update to ensure loading state is resolved
      _updateCachedValues(force: true);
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

        // EXPLICIT SYNC: Ensure we update isTeamLoading if controller is already loaded
        // This fixes the issue where reinitializeForNewUser sets isTeamLoading=true
        // but the listener doesn't fire because state didn't change (was already loaded)
        if (!teamController.isTeamDataLoading.value) {
          isTeamLoading.value = false;
        }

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
        print(
          '[WARNING] HomeController: User not authenticated, skipping fixtures load',
        );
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
      cachedUserRank.value = 'Pending';
      cachedUserSeasonRank.value = 'Pending';
      cachedCurrentWeek.value = 'Week 1'; // Fixed: proper format
      cachedTeamConfig.clear();

      // Reset loading states to show shimmers refresh
      isPointsLoading.value = true;
      isTeamLoading.value = true;

      // Clear local storage
      _storage.remove('cached_user_points');
      _storage.remove('cached_user_rank');
      _storage.remove('cached_user_season_rank');
      _storage.remove('cached_current_week');
      _storage.remove('cached_team_config');
      _storage.remove('cached_user_id');

      // Reset user tracking to allow re-initialization even for same user
      _lastUserId = null;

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
        if (predictionController.upcomingMatches.isEmpty &&
            !predictionController.isLoading.value) {
          await predictionController.getUpcomingMatchesForPrediction(
            filterWithin24Hours: false,
          );
          print('[INFO] HomeController: Prediction matches loaded on login');
        }
      }
    } catch (e) {
      print(
        '[WARNING] HomeController: Failed to load prediction matches on login: $e',
      );
    }
  }

  /// Calculate user points from multiple sources (prioritizing unified system)
  /// Returns null if data is not yet available (to preserve cache)
  String? _calculateUserPoints() {
    // Try unified points system first (real-time data)
    // Use controller if available, otherwise service directly

    if (_unifiedPointsController != null &&
        _unifiedPointsController!.hasUserPoints) {
      final totalPoints = _unifiedPointsController!.totalPoints;
      print(
        '[INFO] HomeController: Using unified points system - Total: $totalPoints',
      );
      return '$totalPoints';
    }

    // Check service directly if controller not set
    if (_unifiedService != null &&
        _unifiedService!.currentUserPoints.value != null) {
      final totalPoints = _unifiedService!.currentUserPoints.value!.totalPoints;
      return '$totalPoints';
    }

    // If we have no data source connected yet, return null to keep cache
    // Do NOT return '0' as default, as that overwrites valid cached data
    return null;
  }

  /// Calculate user weekly rank from multiple sources (prioritizing userPoints collection)
  /// Returns null if data is not yet available (to preserve cache)
  String? _calculateUserRank() {
    // Try unified points system first (gameweek rank from userPoints collection)
    if (_unifiedPointsController != null &&
        _unifiedPointsController!.hasUserPoints) {
      final currentGameweek = _getCurrentGameweekNumber();
      if (currentGameweek > 0) {
        final gameweekRank = _unifiedPointsController!.getGameweekRank(
          currentGameweek,
        );
        if (gameweekRank > 0) {
          print(
            '[INFO] HomeController: Using unified points system - Gameweek Rank: $gameweekRank',
          );
          return '${gameweekRank}${_getOrdinalSuffix(gameweekRank)}';
        }
      }
      // We have points/data, but no rank for this gameweek yet -> Return 'Pending' if we have data to stop infinite loading
      return 'Pending';
    }

    // Check service directly
    if (_unifiedService != null &&
        _unifiedService!.currentUserPoints.value != null) {
      final currentGameweek = _unifiedService!.currentGameweek.value;
      final gameweekRank = _unifiedService!.getGameweekRank(currentGameweek);
      if (gameweekRank > 0) {
        return '${gameweekRank}${_getOrdinalSuffix(gameweekRank)}';
      }
      return 'Pending';
    }

    // No data source -> Return null to keep cache
    return null;
  }

  /// Calculate user season rank from seasonal rankings
  /// Returns null if data is not yet available (to preserve cache)
  String? _calculateUserSeasonRank() {
    // Try unified points system first (seasonal rankings)
    if (_unifiedPointsController != null &&
        _unifiedPointsController!.hasUserPoints) {
      final rank = _unifiedPointsController!.rank;
      if (rank > 0) {
        print(
          '[INFO] HomeController: Using unified points system - Seasonal Rank: $rank',
        );
        return '${rank}${_getOrdinalSuffix(rank)}';
      }
      // We have data but rank is 0 -> Return 'Pending' to stop infinite loading
      return 'Pending';
    }

    // Check service directly
    if (_unifiedService != null &&
        _unifiedService!.currentUserPoints.value != null) {
      final rank = _unifiedService!.rank;
      if (rank > 0) {
        return '${rank}${_getOrdinalSuffix(rank)}';
      }
      return 'Pending';
    }

    // No data source -> Return null to keep cache
    return null;
  }

  /// Calculate current week from unified service
  Future<String> _calculateCurrentWeek() async {
    if (_unifiedService != null) {
      final gw = _unifiedService!.currentGameweek.value;
      if (gw > 0) return 'Week $gw';
    }
    return ''; // Return empty to trigger loading UI instead of "Week 1"
  }

  /// Get current gameweek number for rank calculations
  int _getCurrentGameweekNumber() {
    if (_unifiedService != null) {
      return _unifiedService!.currentGameweek.value;
    }
    return 1;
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
