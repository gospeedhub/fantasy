import 'dart:async';

import 'package:get/get.dart';
import '../../services/admin/users_admin_service.dart';
import '../../services/admin/cron_jobs_service.dart';
import '../../services/admin/api_football_service.dart';
import '../../services/admin/server_metrics_service.dart';
import '../../services/admin/analytics_service.dart';
import '../../services/admin/firestore_admin_service.dart';
import '../../models/admin/analytics_model.dart';
import '../../models/admin/api_usage_model.dart';

/// Main admin dashboard controller
/// Manages dashboard state and aggregates data from various services
/// Uses Firestore directly for reads to reduce App Engine costs
class AdminDashboardController extends GetxController {
  // AdminAuthService available if needed
  final UsersAdminService _usersService = Get.find<UsersAdminService>();
  final CronJobsService _cronJobsService = Get.find<CronJobsService>();
  final ApiFootballService _apiFootballService = Get.find<ApiFootballService>();
  final ServerMetricsService _serverMetricsService = Get.find<ServerMetricsService>();
  final AnalyticsService _analyticsService = Get.find<AnalyticsService>();
  FirestoreAdminService? _firestoreService;

  final RxBool isLoading = false.obs;
  final RxBool isAnalyticsLoading = false.obs;
  final RxBool isTopUsersLoading = false.obs;
  final RxBool hasTopUsersLoaded = false.obs; // Track if data has been loaded at least once
  final RxString topUsersCategory = 'season'.obs;
  StreamSubscription<List<Map<String, dynamic>>>? _onlineUsersSubscription;
  final RxInt totalUsers = 0.obs;
  final RxInt onlineUsers = 0.obs;
  final RxInt totalTeams = 0.obs;
  final RxInt activeCronJobs = 0.obs;
  final RxInt totalCronJobs = 0.obs;
  final RxDouble apiQuotaUsage = 0.0.obs;
  final Rx<ApiAccountStatus?> apiAccountStatus = Rx<ApiAccountStatus?>(null);
  final RxBool serverHealthy = true.obs;

  // Analytics data
  final RxList<UserActivityData> userActivityData = <UserActivityData>[].obs;
  final RxList<TopUser> topUsersGameweek = <TopUser>[].obs;
  final RxList<TopUser> topUsersSeason = <TopUser>[].obs;
  final Rx<GameweekInfo?> currentGameweek = Rx<GameweekInfo?>(null);
  final RxString selectedActivityRange = 'weekly'.obs; // 'hourly', 'daily', 'weekly', 'monthly', 'custom'
  final Rx<DateTime?> customActivityStartDate = Rx<DateTime?>(null);
  final Rx<DateTime?> customActivityEndDate = Rx<DateTime?>(null);

  // Navigation callback set by the parent state widget
  void Function(int)? navigateToScreen;

  @override
  void onInit() {
    super.onInit();
    // Get FirestoreAdminService for cached stats
    try {
      _firestoreService = Get.find<FirestoreAdminService>();
    } catch (e) {
      // Service not registered yet, will use direct service calls
    }
    
    loadDashboardData(isInitialLoad: true);
    _listenToOnlineUsers();
    // No automatic polling - use manual refresh or Firestore snapshots for real-time updates
  }

  @override
  void onClose() {
    _onlineUsersSubscription?.cancel();
    super.onClose();
  }

  /// Load all dashboard data
  Future<void> loadDashboardData({bool isInitialLoad = false}) async {
    try {
      isLoading.value = true;
      await Future.wait([
        _loadUserStats(),
        _loadCronJobStats(),
        _loadApiStats(),
        _loadServerHealth(),
        _loadAnalyticsData(),
        _loadTopUsers(isInitialLoad: isInitialLoad),
        _loadGameweekInfo(),
      ]);
    } catch (e) {
      print('Error loading dashboard data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Load analytics data
  Future<void> _loadAnalyticsData() async {
    try {
      isAnalyticsLoading.value = true;
      final activityData = await _analyticsService.getUserActivityData(
        range: selectedActivityRange.value,
        customStartDate: customActivityStartDate.value,
        customEndDate: customActivityEndDate.value,
      );
      userActivityData.value = activityData;
    } catch (e) {
      print('Error loading analytics data: $e');
    } finally {
      isAnalyticsLoading.value = false;
    }
  }

  /// Load top users
  Future<void> _loadTopUsers({bool isInitialLoad = false}) async {
    try {
      // Only show loading skeleton on initial load, not on refreshes
      if (isInitialLoad || !hasTopUsersLoaded.value) {
        isTopUsersLoading.value = true;
      }
      
      final gameweek = await _analyticsService.getTopUsers(category: 'gameweek', limit: 10);
      final season = await _analyticsService.getTopUsers(category: 'season', limit: 10);
      
      topUsersGameweek.value = gameweek;
      topUsersSeason.value = season;
      
      // Mark as loaded after first successful load
      hasTopUsersLoaded.value = true;
    } catch (e) {
      print('Error loading top users: $e');
    } finally {
      isTopUsersLoading.value = false;
    }
  }

  /// Load gameweek info
  Future<void> _loadGameweekInfo() async {
    try {
      final gameweekInfo = await _analyticsService.getCurrentGameweekInfo();
      currentGameweek.value = gameweekInfo;
    } catch (e) {
      print('Error loading gameweek info: $e');
    }
  }

  /// Set activity range and reload data with debouncing
  void setActivityRange(String range) {
    if (selectedActivityRange.value == range) return; // Prevent duplicate calls
    
    selectedActivityRange.value = range;
    
    // Debounce the data loading to avoid multiple rapid calls
    Future.delayed(const Duration(milliseconds: 200), () {
      if (selectedActivityRange.value == range) {
        _loadAnalyticsData();
      }
    });
  }

  /// Set custom date range for activity data
  void setCustomActivityRange(DateTime startDate, DateTime endDate) {
    // Normalize dates to ensure proper boundaries
    // Start date should be at beginning of day (00:00:00)
    customActivityStartDate.value = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    );
    // End date should be at end of day (23:59:59)
    customActivityEndDate.value = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
    );
    selectedActivityRange.value = 'custom';
    _loadAnalyticsData();
  }

  /// Update selected top users category without resetting on refresh
  void setTopUsersCategory(String category) {
    if (topUsersCategory.value == category) return;
    topUsersCategory.value = category;
  }

  /// Load user statistics (using cached Firestore queries when available)
  Future<void> _loadUserStats() async {
    try {
      // Use the service method which handles de-duplication of users vs admins
      final counts = await _usersService.getUserCounts();
      totalUsers.value = counts['total'] ?? 0;
      
      // Get total teams count
      await _loadTeamsCount();
    } catch (e) {
      print('Error loading user stats: $e');
    }
  }

  void _listenToOnlineUsers() {
    _onlineUsersSubscription?.cancel();
    _onlineUsersSubscription =
        _usersService.onlineUsersStream().listen((onlineList) {
      onlineUsers.value = onlineList.length;
    }, onError: (error) {
      print('Error listening to online users: $error');
    });
  }

  /// Load total teams count from Firestore (using cached query when available)
  Future<void> _loadTeamsCount() async {
    try {
      if (_firestoreService != null) {
        // Use cached Firestore query (faster, free)
        totalTeams.value = await _firestoreService!.getTotalTeamsCount();
      } else {
        // Fallback to service method
        final teamsSnapshot = await _usersService.getTeamsCount();
        totalTeams.value = teamsSnapshot;
      }
    } catch (e) {
      print('Error loading teams count: $e');
      totalTeams.value = 0;
    }
  }

  /// Load cron job statistics (using cached Firestore queries when available)
  Future<void> _loadCronJobStats() async {
    try {
      if (_firestoreService != null) {
        // Use cached Firestore queries (faster, free)
        final counts = await Future.wait([
          _firestoreService!.getTotalCronJobsCount(),
          _firestoreService!.getActiveCronJobsCount(),
        ]);
        totalCronJobs.value = counts[0];
        activeCronJobs.value = counts[1];
      } else {
        // Fallback to service method
        final jobs = await _cronJobsService.getCronJobs();
        totalCronJobs.value = jobs.length;
        activeCronJobs.value = jobs.where((j) => j.isActive).length;
      }
    } catch (e) {
      // Silently handle errors - these are non-critical stats
      if (!e.toString().contains('NotInitializedError') && 
          !e.toString().contains('Network error')) {
        print('Error loading cron job stats: $e');
      }
      // Set default values on error
      totalCronJobs.value = 0;
      activeCronJobs.value = 0;
    }
  }

  /// Load API statistics
  Future<void> _loadApiStats() async {
    try {
      // Fetch authoritative status first to discover the real daily limit
      final status = await _apiFootballService.getAccountStatus();
      apiAccountStatus.value = status;
      
      print('[AdminDashboard] API Status Discovered: Plan=${status.plan}, Used=${status.requestsUsed}, Limit=${status.dailyLimit}');

      // Now fetch usage stats using the discovered daily limit for accurate KPI percentage
      final stats = await _apiFootballService.getUsageStats(
        dailyLimit: status.dailyLimit,
      );
      apiQuotaUsage.value = stats.quotaUsagePercentage;
      
      print('[AdminDashboard] API KPI Updated: 30-Day Requests=${stats.totalRequests}, Percentage=${apiQuotaUsage.value.toStringAsFixed(2)}%');
    } catch (e) {
      // Silently handle errors - these are non-critical stats
      if (!e.toString().contains('NotInitializedError') &&
          !e.toString().contains('Network error')) {
        print('Error loading API stats: $e');
      }
      // Set default value on error
      apiQuotaUsage.value = 0.0;
      apiAccountStatus.value = null;
    }
  }

  /// Load server health from backend (metrics are in-memory only)
  Future<void> _loadServerHealth() async {
    try {
      // Server metrics are stored in-memory only, must use backend API
      final health = await _serverMetricsService.getServerHealth();
      serverHealthy.value = health.isHealthy;
    } catch (e) {
      // Silently handle errors - these are non-critical stats
      if (!e.toString().contains('NotInitializedError') && 
          !e.toString().contains('Network error')) {
        print('Error loading server health: $e');
      }
      // Set default value on error (assume healthy)
      serverHealthy.value = true;
    }
  }

  /// Manual refresh - call this when admin wants to refresh data
  Future<void> refresh() async {
    await loadDashboardData(isInitialLoad: false);
  }
}

