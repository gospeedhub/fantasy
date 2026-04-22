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

/// Manage home screen business logic
/// Home screen controller
class HomeController extends GetxController with WidgetsBindingObserver {
  // Services
  final HomeService _homeService = Get.find<HomeService>();
  final GetStorage _storage = GetStorage();

  // Unified points service
  UnifiedPointsService? _unifiedService;

  // Unified points controller
  UnifiedPointsController? _unifiedPointsController;

  // Auth service access
  AuthService? get _authService {
    try {
      return Get.find<AuthService>();
    } catch (e) {
      print('[WARNING] HomeController: AuthService not available: $e');
      return null;
    }
  }

  // Loading states
  final RxBool isPointsLoading = true.obs; // Start as true
  final RxBool isRankLoading = false.obs;
  final RxBool isFixturesLoading = false.obs;
  final RxBool isTeamLoading = true.obs; // Synchronize team state
  final RxBool isWeekLoading = false.obs;

  // High-Scale Cached Data (Stability-First)
  final RxString cachedUserPoints = '--'.obs;
  final RxString cachedUserRank = '--'.obs;
  final RxString cachedUserSeasonRank = '--'.obs;
  final RxMap<String, dynamic> cachedTeamConfig = <String, dynamic>{}.obs;

  // Reactive state
  final RxString errorMessage = ''.obs;
  final RxInt currentCarouselPage = 0.obs;
  final RxBool carouselInitialized = false.obs;
  late CarouselSliderController carouselController;
  Timer? _timer;
  Timer? _backgroundRefreshTimer;
  StreamSubscription? _authSubscription;
  bool _isRefreshingTeamConfig = false;
  String? _lastUserId = null;
  bool _isReinitializing = false;

  // Track last force refresh to prevent loops
  DateTime? _lastForceRefreshTime;

  /// Freshness check (30 seconds)
  bool get _shouldForceRefresh {
    if (_lastForceRefreshTime == null) return true;
    return DateTime.now().difference(_lastForceRefreshTime!) >
        const Duration(seconds: 30);
  }

  /// Trigger manual refresh
  Future<void> _triggerSmartRefresh({String reason = 'unknown'}) async {
    if (_shouldForceRefresh && _unifiedService != null) {
      print('[INFO] HomeController: Triggering smart refresh due to $reason');
      _lastForceRefreshTime = DateTime.now();
      // Don't await this to keep UI responsive
      _unifiedService!.forceRefreshData();
    }
  }

  // Computed properties
  String get userPoints => cachedUserPoints.value;
  String get userRank => cachedUserRank.value;
  String get userSeasonRank => cachedUserSeasonRank.value;
  String get userDisplayName => _getUserDisplayName();

  // Single Source of Truth for Gameweek
  RxInt get currentGameweek => _unifiedService?.currentGameweek ?? 0.obs;
  String get currentWeek => currentGameweek.value > 0 ? 'Week ${currentGameweek.value}' : '';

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
    _authSubscription?.cancel();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      print('[INFO] HomeController: App resumed - refreshing data');

      // Update cached values
      _updateCachedValues();

      // Background refresh
      _refreshDataInBackground();

      // If we have connection issues, try to reconnect
      if (_unifiedService != null && !_unifiedService!.isConnected.value) {
        print(
          '[INFO] HomeController: App resumed - reconnecting unified service',
        );
        // We can trigger a manual refresh on the service to force reconnection logic
        _unifiedService!.refreshData();
      }
    }
  }

  /// Background data refresh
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

      // Bind Points (Silent initial sync)
      _updateCachedValues();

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
      // Sync initial data values immediately (Data-First)
      _updateCachedValues(force: true);

      // Persistence Worker: Save Gameweek to storage whenever it changes (Silent)
      ever(_unifiedService!.currentGameweek, (gw) {
        if (gw > 0) {
          _storage.write('cached_current_week_int', gw);
          _updateCachedValues(); // Re-sync ranks if week changed
        }
      });

      // Update rank on rankings update
      ever(_unifiedService!.gameweekRankings, (_) {
        _updateCachedValues(); // Use centralized stability logic
      });
    } catch (e) {
      print('[ERROR] HomeController: Failed to setup unified bindings: $e');
    }
  }

  /// Update cached values with  stability logic
  void _updateCachedValues({bool force = false}) {
    // Stability Check: Is the service currently in a final state?
    final bool isServiceFinal = _unifiedService != null && !_unifiedService!.isLoading.value;

    // 1. Points Stability
    final String? newPoints = _calculateUserPoints();
    if (newPoints != null && newPoints != '--') {
      // If we have points and the new ones are 'Pending', only accept if service is final
      final bool isStable = newPoints != 'Pending' || isServiceFinal || cachedUserPoints.value == '--';
      if (isStable) {
        cachedUserPoints.value = newPoints;
      }
    }

    // 2. Weekly Rank Stability
    final String? newRank = _calculateUserRank();
    if (newRank != null && newRank != 'Pending') {
      // Numerical stability for rank (e.g. don't flip back to 'Pending' if we already have '10th')
      cachedUserRank.value = newRank;
    } else if (newRank == 'Pending') {
      // Only set Pending if we have absolutely no previous numeric rank OR if service is final
      if (cachedUserRank.value == '--' || cachedUserRank.value == 'Pending' || isServiceFinal) {
        cachedUserRank.value = 'Pending';
      }
    }

    // 3. Season Rank Stability
    final String? newSeasonRank = _calculateUserSeasonRank();
    if (newSeasonRank != null && newSeasonRank != 'Pending') {
      cachedUserSeasonRank.value = newSeasonRank;
    } else if (newSeasonRank == 'Pending') {
      if (cachedUserSeasonRank.value == '--' || cachedUserSeasonRank.value == 'Pending' || isServiceFinal) {
        cachedUserSeasonRank.value = 'Pending';
      }
    }

    // Never Go Backwards: Once loading is resolved, it stays resolved.
    // We only resolve if we have minimal valid data OR forced.
    if (!_isReinitializing) {
      // Only hide the shimmer when we have both points AND some form of rank (numeric or Pending)
      final bool hasPoints = cachedUserPoints.value != '--';
      final bool hasRank = cachedUserRank.value != '--' && cachedUserRank.value != 'Pending';
      final bool hasMinimumData = hasPoints || hasRank || force;
      
      if (hasMinimumData && isPointsLoading.value) {
        isPointsLoading.value = false;
        print('[SUCCESS] HomeController: Points loading resolved silently via unified state');
      }

      // Silent storage of valid UID
      final currentUser = _authService?.currentUser;
      if (currentUser != null && _storage.read('cached_user_id') == null) {
        _storage.write('cached_user_id', currentUser.uid);
      }
    }
  }

  /// Auth-aware data load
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
      // Redundant listener removed - AuthService handles global reinitialization
      // via StateClearService for all registered controllers.
      /*
      _authSubscription = authService.user.listen((user) {
        if (user != null) {
          print('[INFO] HomeController: User authenticated, reinitializing...');
          reinitializeForNewUser();
        } else {
          print('[INFO] HomeController: User logged out, clearing state...');
          clearAllCachedData();
        }
      });
      */

      // Start refresh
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
    // Refresh team config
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

  /// Refresh team config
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

  /// Restore cached data
  void _restoreCachedDataSafely() {
    try {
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

      final cachedUserId = _storage.read('cached_user_id');
      if (cachedUserId != null) {
        _lastUserId = cachedUserId.toString();

        if (cachedUserId != currentUser.uid) {
          print(
            '[WARNING] HomeController: Cached data belongs to another user ($cachedUserId), skipping restoration',
          );
          return;
        }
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

      // Restore cached week directly into persistence storage if needed
      // Note: We don't update cachedCurrentWeek here as it's been removed.
      // UnifiedPointsService handles its own cache restoration.

      // Restore cached team config
      final cachedTeam = _storage.read('cached_team_config');
      if (cachedTeam != null && cachedTeam is Map) {
        cachedTeamConfig.value = Map<String, dynamic>.from(cachedTeam);
        print('[INFO] HomeController: Restored cached team config');
      }

      // Silent Cache Restoration: Resolve loading immediately if we have valid points
      final bool hasPoints = cachedUserPoints.value != '--' && cachedUserPoints.value != '0';
      final bool hasRank = cachedUserRank.value != '--' && cachedUserRank.value != 'Pending';

      if (hasPoints || hasRank) {
        isPointsLoading.value = false;
        print(
          '[INFO] HomeController: Points loading resolved via cache (Pts: $hasPoints, Rank: $hasRank)',
        );
      }

      print('[SUCCESS] HomeController: Cached data restored safely');
    } catch (e) {
      print('[ERROR] HomeController: Failed to restore cached data safely: $e');
      // Set default values on error
      cachedUserPoints.value = '0';
      cachedUserRank.value = 'Pending';
      cachedUserSeasonRank.value = 'Pending';
      cachedTeamConfig.clear();
      isPointsLoading.value = true;
    }
  }

  /// Refresh data
  Future<void> _refreshDataImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing data...');

      // Load essential data
      await _loadEssentialDataOptimized();

      // Then load remaining data in background
      Future.microtask(() => _loadRemainingDataInBackground());

      print('[SUCCESS] HomeController: Essential data loaded');
    } catch (e) {
      print('[ERROR] HomeController: Immediate data refresh failed: $e');
      // Set fallback values on error
      cachedUserPoints.value = '0';
      cachedUserRank.value = 'Pending';
      cachedUserSeasonRank.value = 'Pending';
    }
  }

  /// Load essential data
  Future<void> _loadEssentialDataOptimized() async {
    try {
      final authService = _authService;
      if (authService == null || authService.currentUser == null) {
        print(
          '[WARNING] HomeController: User not authenticated, skipping data load',
        );
        return;
      }

      print('[INFO] HomeController: Loading essential data...');

      final criticalTasks = [
        _refreshPointsImmediately(),
        if (_unifiedService != null) _unifiedService!.forceRefreshData(),
      ];

      final backgroundTasks = [_refreshRankImmediately()];

      // Load critical data first
      await Future.wait(criticalTasks);

      // Then load background data
      await Future.wait(backgroundTasks);

      print('[SUCCESS] HomeController: Essential data loaded');
    } catch (e) {
      print(
        '[ERROR] HomeController: Failed to load essential data with optimization: $e',
      );
      rethrow;
    }
  }

  /// Load remaining data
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
  void _startBackgroundRefresh() {
    // Refresh disabled
  }

  /// Stop background refresh timer
  void _stopBackgroundRefresh() {
    _backgroundRefreshTimer?.cancel();
    _backgroundRefreshTimer = null;
  }

  /// Initialize controllers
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

  /// Refresh points
  Future<void> _refreshPointsImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing points immediately...');

      final referralController = _safeFind<ReferralController>();
      final pointsController = _safeFind<PointsController>();

      // Load stats
      await Future.wait([
        if (referralController != null) referralController.loadReferralStats(),
        if (pointsController != null) Future(() => pointsController.onInit()),
      ]);

      // Trigger centralized update logic to apply stability checks (Never Go Backwards)
      _updateCachedValues();
      
      // Update storage with whatever won the stability check
      if (cachedUserPoints.value != '--' && cachedUserPoints.value != 'Pending') {
        _storage.write('cached_user_points', cachedUserPoints.value);
      }
      
      print(
        '[SUCCESS] HomeController: Points refreshed immediately: ${cachedUserPoints.value}',
      );
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh points immediately: $e');
      rethrow;
    }
  }

  /// Background points refresh
  Future<void> _refreshPointsInBackground() async {
    try {
      if (_unifiedService != null) {
        // Use force refresh to ensure we get actual data
        await _triggerSmartRefresh(reason: 'background_points_refresh');

        // Trigger centralized update logic to apply stability checks (Keep numeric data)
        _updateCachedValues();
        
        if (cachedUserPoints.value != '--' && cachedUserPoints.value != 'Pending') {
          _storage.write('cached_user_points', cachedUserPoints.value);
        }
      } // Close the _unifiedService check
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh points: $e');
    }
  }

  /// Refresh rank
  Future<void> _refreshRankImmediately() async {
    try {
      print('[INFO] HomeController: Refreshing rank immediately...');

      // Trigger centralized update logic to apply stability checks (Never Go Backwards)
      _updateCachedValues();
      
      if (cachedUserRank.value != '--' && cachedUserRank.value != 'Pending') {
        _storage.write('cached_user_rank', cachedUserRank.value);
      }

      print('[SUCCESS] HomeController: Rank refreshed immediately: ${cachedUserRank.value}');
    } catch (e) {
      print('[ERROR] HomeController: Failed to refresh rank immediately: $e');
      rethrow;
    }
  }

  /// Background rank refresh
  Future<void> _refreshRankInBackground() async {
    try {
      if (_unifiedService != null) {
        // Triggers smart refresh if needed
        if (_shouldForceRefresh) {
          await _triggerSmartRefresh(reason: 'background_rank_refresh');
        }

        // Trigger centralized update logic to apply stability checks
        _updateCachedValues();
        
        if (cachedUserRank.value != '--' && cachedUserRank.value != 'Pending') {
          _storage.write('cached_user_rank', cachedUserRank.value);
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

  /// Refresh week (Handled by UnifiedPointsService stream)
  Future<void> _refreshWeekImmediately() async {
    // Week is now reactive via UnifiedPointsService stream
  }

  /// Background week refresh (Handled by UnifiedPointsService stream)
  Future<void> _refreshWeekInBackground() async {
    // Week is now reactive via UnifiedPointsService stream
  }

  /// Background team config refresh
  Future<void> _refreshTeamConfigInBackground() async {
    // Prevent multiple simultaneous refreshes
    if (_isRefreshingTeamConfig) return;

    try {
      _isRefreshingTeamConfig = true;

      // Update team state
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

  /// Get team card configuration
  Map<String, dynamic> getTeamCardConfig() {
    return cachedTeamConfig.isNotEmpty
        ? cachedTeamConfig
        : _homeService.getTeamCardConfig();
  }

  /// Manual refresh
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

  /// User re-initialization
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
      print(
        '[INFO] HomeController: Reinitializing for new user ($currentUid)...',
      );

      final currentUser = _authService?.currentUser;
      final bool isSameUser = currentUser?.uid == _lastUserId;

      if (!isSameUser) {
        print('[INFO] HomeController: New user detected, checking for pre-fetched data...');
        
        // Data-Aware Silence: If the background service already has data for the NEW user, 
        // we don't need to trigger a shimmer (Silent Context Switch).
        final bool alreadyHasNewUserData = _unifiedService != null && 
                                          _unifiedService!.currentUserPoints.value != null &&
                                          _unifiedService!.currentUserPoints.value!.userId == currentUid;

        if (!alreadyHasNewUserData) {
          print('[INFO] HomeController: No data for new user yet, resetting for shimmer revelation');
          // Restore default values ONLY for new users if we don't have their data yet
          cachedUserPoints.value = '--';
          cachedUserRank.value = 'Pending';
          cachedUserSeasonRank.value = 'Pending';
          cachedTeamConfig.clear();
          
          isPointsLoading.value = true;
          isTeamLoading.value = true;
        } else {
          print('[SUCCESS] HomeController: Data for new user already found, skipping shimmer');
          // We have data, but we still need to sync local config (silent)
          _updateCachedValues(force: true); 
        }
      } else {
        print('[INFO] HomeController: Same user detected, performing silent refresh...');
        // Zero-Reload model: Keep isPointsLoading = false if we already have data
        final bool hasCachedData = cachedUserPoints.value != '--' && cachedUserRank.value != 'Pending';
        if (!hasCachedData) {
          isPointsLoading.value = true;
        }
      }

      // Store the new user ID AFTER clearing
      _lastUserId = currentUser?.uid;

      //  Load team state synchronously before showing UI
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

  /// Synchronous team state load
  Future<void> _loadTeamStateSynchronously() async {
    try {
      print('[INFO] HomeController: Loading team state synchronously...');

      // Initialize team controller if not already done
      final teamController = _safeFind<TeamController>();
      if (teamController != null) {
        // Force synchronous team state initialization
        await teamController.initializeTeamStateSynchronously();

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

      await _initializeFixturesController();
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

  /// Initialize fixtures controller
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

  /// Clear cached data
  void clearAllCachedData() {
    try {
      print('[INFO] HomeController: Clearing all cached data...');

      // Clear reactive variables with proper default values
      cachedUserPoints.value = '0';
      cachedUserRank.value = 'Pending';
      cachedUserSeasonRank.value = 'Pending';
      cachedTeamConfig.clear();

      // Reset loading states to show shimmers refresh
      isPointsLoading.value = true;
      isTeamLoading.value = true;

      // Clear local storage
      _storage.remove('cached_user_points');
      _storage.remove('cached_user_rank');
      _storage.remove('cached_user_season_rank');
      _storage.remove('cached_current_week'); // Cleanup old string key
      _storage.remove('cached_current_week_int');
      _storage.remove('cached_current_season');
      _storage.remove('cached_max_results_week');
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

  /// Refresh data on login
  Future<void> refreshDataOnLogin() async {
    await _refreshDataImmediately();

    // Load prediction matches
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

  /// Calculate user points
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

  /// Calculate user rank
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

  /// Calculate seasonal rank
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

  /// Calculate current week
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
