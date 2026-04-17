import 'dart:async';
import 'package:get/get.dart';

import '../../models/admin/session_analytics_models.dart';
import '../../models/admin/api_usage_model.dart';
import '../../models/admin/server_metric_model.dart';
import '../../services/admin/analytics_service.dart';
import '../../services/admin/users_admin_service.dart';
import '../../services/admin/date_range_filter_service.dart';
import '../../services/admin/api_football_service.dart';
import '../../services/admin/server_metrics_service.dart';
import '../../services/admin/admin_error_handler.dart';

/// Controller responsible for managing admin analytics data and filters.
class AdminAnalyticsController extends GetxController {
  final AnalyticsService _analyticsService = Get.find<AnalyticsService>();
  final UsersAdminService _usersService = Get.find<UsersAdminService>();
  final ApiFootballService _apiFootballService = Get.find<ApiFootballService>();
  final ServerMetricsService _serverMetricsService =
      Get.find<ServerMetricsService>();

  final RxBool isLoading = false.obs;
  final RxBool isLeaderboardLoading = false.obs;
  final RxBool isSessionsLoading = false.obs;
  final RxBool isApiUsageLoading = false.obs;
  final RxBool isServerMetricsLoading = false.obs;

  final RxString selectedRange = 'weekly'.obs;
  final RxString selectedGroup = 'day'.obs;
  final RxString leaderboardMetric = 'duration'.obs;

  // Custom date range support
  final Rx<DateTime?> customStartDate = Rx<DateTime?>(null);
  final Rx<DateTime?> customEndDate = Rx<DateTime?>(null);

  final Rx<SessionAnalyticsOverview?> overview = Rx<SessionAnalyticsOverview?>(
    null,
  );
  final RxList<HeavySessionUser> heavyUsers = <HeavySessionUser>[].obs;
  final RxList<SessionRecord> recentSessions = <SessionRecord>[].obs;
  final RxString errorMessage = ''.obs;

  // API Usage data
  final RxList<ApiUsageLog> apiUsageLogs = <ApiUsageLog>[].obs;
  final Rx<ApiUsageStats?> apiUsageStats = Rx<ApiUsageStats?>(null);

  // Server Metrics data
  final RxList<ServerMetric> serverMetricsHistory = <ServerMetric>[].obs;
  final Rx<ServerMetric?> currentServerMetric = Rx<ServerMetric?>(null);

  // Online users count (from UsersAdminService, same as dashboard)
  final RxInt onlineUsersCount = 0.obs;
  StreamSubscription<List<Map<String, dynamic>>>? _onlineUsersSubscription;

  // Device type counts
  final RxMap<String, int> deviceTypeCounts = <String, int>{}.obs;
  final RxBool isDeviceCountsLoading = false.obs;

  // Device analytics
  final Rx<DeviceAnalytics?> deviceAnalytics = Rx<DeviceAnalytics?>(null);
  final RxBool isDeviceAnalyticsLoading = false.obs;
  final RxString selectedPlatform = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _startOnlineUsersListener();
    loadAllAnalytics();
  }

  @override
  void onClose() {
    _onlineUsersSubscription?.cancel();
    super.onClose();
  }

  /// Start listening to online users stream (same logic as dashboard)
  void _startOnlineUsersListener() {
    _onlineUsersSubscription?.cancel();
    _onlineUsersSubscription = _usersService.onlineUsersStream().listen(
      (onlineList) {
        onlineUsersCount.value = onlineList.length;
      },
      onError: (error) {
        print('Error listening to online users: $error');
      },
    );
  }

  Future<void> loadAllAnalytics() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      // Get date range parameters
      final dateParams = _getDateRangeParams();

      final result = await _analyticsService.getSessionOverviewAnalytics(
        range: selectedRange.value,
        groupBy: selectedGroup.value,
        startDate: dateParams['startDate'],
        endDate: dateParams['endDate'],
      );

      if (result == null) {
        throw Exception('Session overview returned null');
      }

      overview.value = result;

      await Future.wait([
        _loadHeavyUsers(),
        _loadRecentSessions(),
        _loadDeviceTypeCounts(),
        _loadDeviceAnalytics(),
      ]);
    } catch (e) {
      final errorMsg = AdminErrorHandler.getErrorMessage(
        e,
        context: 'load analytics data',
      );
      errorMessage.value = errorMsg;
      AdminErrorHandler.handleError(e, context: 'load analytics data');
      print('AdminAnalyticsController load error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Get date range parameters for API calls
  Map<String, String?> _getDateRangeParams() {
    if (selectedRange.value == 'custom') {
      if (customStartDate.value != null && customEndDate.value != null) {
        final dates = DateRangeFilterService.formatDateRangeForApi(
          range: 'custom',
          customStartDate: customStartDate.value,
          customEndDate: customEndDate.value,
        );
        return {'startDate': dates['startDate'], 'endDate': dates['endDate']};
      }
    }

    // For preset ranges, let backend calculate
    return {'startDate': null, 'endDate': null};
  }

  Future<void> _loadHeavyUsers() async {
    try {
      isLeaderboardLoading.value = true;
      final dateParams = _getDateRangeParams();
      final result = await _analyticsService.getHeavySessionUsers(
        range: selectedRange.value,
        metric: _mapMetricToBackend(leaderboardMetric.value),
        limit: 8,
        startDate: dateParams['startDate'],
        endDate: dateParams['endDate'],
      );
      heavyUsers.assignAll(result);
    } catch (e) {
      print('AdminAnalyticsController leaderboard error: $e');
    } finally {
      isLeaderboardLoading.value = false;
    }
  }

  Future<void> _loadRecentSessions() async {
    try {
      isSessionsLoading.value = true;
      final dateParams = _getDateRangeParams();
      final result = await _analyticsService.getRecentSessions(
        range: selectedRange.value,
        limit: 10,
        startDate: dateParams['startDate'],
        endDate: dateParams['endDate'],
      );
      recentSessions.assignAll(result);
    } catch (e) {
      print('AdminAnalyticsController sessions error: $e');
    } finally {
      isSessionsLoading.value = false;
    }
  }

  void setRange(String value) {
    if (selectedRange.value == value) return;
    selectedRange.value = value;
    // Clear custom dates if switching away from custom
    if (value != 'custom') {
      customStartDate.value = null;
      customEndDate.value = null;
    }
    // Update selectedGroup based on range
    if (value == 'hourly') {
      selectedGroup.value = 'hour';
    } else if (value == 'daily') {
      selectedGroup.value = 'hour';
    } else if (value == 'weekly') {
      selectedGroup.value = 'week';
    } else if (value == 'monthly') {
      selectedGroup.value = 'month';
    } else if (value == 'custom') {
      // Keep current groupBy for custom range
    }
    loadAllAnalytics();
  }

  void setCustomDateRange(DateTime? startDate, DateTime? endDate) {
    customStartDate.value = startDate;
    customEndDate.value = endDate;
    if (startDate != null && endDate != null) {
      selectedRange.value = 'custom';
      // Auto-determine grouping based on custom range duration
      final duration = endDate.difference(startDate);
      if (duration.inDays <= 1) {
        selectedGroup.value = 'hour'; // For 1 day or less, use hourly grouping
      } else if (duration.inDays <= 7) {
        selectedGroup.value = 'day'; // For up to 7 days, use daily grouping
      } else if (duration.inDays <= 30) {
        selectedGroup.value = 'week'; // For up to 30 days, use weekly grouping
      } else {
        selectedGroup.value =
            'month'; // For more than 30 days, use monthly grouping
      }
      loadAllAnalytics();
    }
  }

  void setGrouping(String value) {
    if (selectedGroup.value == value) return;
    selectedGroup.value = value;
    loadAllAnalytics();
  }

  void setLeaderboardMetric(String value) {
    if (leaderboardMetric.value == value) return;
    leaderboardMetric.value = value;
    _loadHeavyUsers();
  }

  /// Map frontend metric names to backend metric names
  String _mapMetricToBackend(String metric) {
    if (metric == 'logins') return 'sessions'; // Backend expects 'sessions'
    if (metric == 'avg') return 'avgDuration';
    return 'duration';
  }

  Future<void> _loadDeviceTypeCounts() async {
    try {
      isDeviceCountsLoading.value = true;
      final counts = await _analyticsService.getDeviceTypeCounts();
      deviceTypeCounts.value = counts;
    } catch (e) {
      print('AdminAnalyticsController device counts error: $e');
      deviceTypeCounts.value = {};
    } finally {
      isDeviceCountsLoading.value = false;
    }
  }

  Future<void> _loadDeviceAnalytics() async {
    try {
      isDeviceAnalyticsLoading.value = true;
      final analytics = await _analyticsService.getDeviceAnalytics(
        range: selectedRange.value,
        platform: selectedPlatform.value.isEmpty
            ? null
            : selectedPlatform.value,
        customStartDate: customStartDate.value,
        customEndDate: customEndDate.value,
      );
      deviceAnalytics.value = analytics;
    } catch (e) {
      print('AdminAnalyticsController device analytics error: $e');
      deviceAnalytics.value = null;
    } finally {
      isDeviceAnalyticsLoading.value = false;
    }
  }

  void setSelectedPlatform(String platform) {
    if (selectedPlatform.value == platform) {
      selectedPlatform.value = ''; // Toggle off
    } else {
      selectedPlatform.value = platform;
    }
    _loadDeviceAnalytics();
  }
}
