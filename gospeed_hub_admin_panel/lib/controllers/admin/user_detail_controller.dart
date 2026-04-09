import 'dart:async';

import 'package:get/get.dart';
import '../../services/admin/users_admin_service.dart';
import '../../services/admin/date_range_filter_service.dart';
import '../../services/admin/admin_auth_service.dart';
import '../../services/toast_service.dart';

/// Controller for user detail view
/// Manages loading and displaying comprehensive user information
class UserDetailController extends GetxController {
  late final UsersAdminService _service;
  StreamSubscription<bool>? _onlineStatusSubscription;
  
  final String userId;
  final bool isAdminUser;
  
  // User basic info
  final Rx<Map<String, dynamic>?> userData = Rx<Map<String, dynamic>?>(null);
  
  // Points data
  final Rx<Map<String, dynamic>?> pointsData = Rx<Map<String, dynamic>?>(null);
  
  // Weekly performance data for chart
  final RxList<Map<String, dynamic>> weeklyPerformance = <Map<String, dynamic>>[].obs;
  
  // Current gameweek info
  final RxInt currentGameweek = 0.obs;
  
  // Teams data
  final RxList<Map<String, dynamic>> teams = <Map<String, dynamic>>[].obs;
  
  // Referral data
  final Rx<Map<String, dynamic>?> referralData = Rx<Map<String, dynamic>?>(null);
  
  // Activity data
  final RxList<Map<String, dynamic>> transactions = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> activityLogs = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> userSessions = <Map<String, dynamic>>[].obs;
  
  // Chart filter
  final RxString chartRangeFilter = 'all'.obs; // 'all', 'last5', 'last10', 'last20', 'custom'
  final Rx<int?> customStartGameweek = Rx<int?>(null);
  final Rx<int?> customEndGameweek = Rx<int?>(null);
  
  // Date range filter for activity metrics (same as analytics screen)
  final RxString selectedRange = 'weekly'.obs; // 'hourly', 'daily', 'weekly', 'monthly', 'custom'
  final Rx<DateTime?> customStartDate = Rx<DateTime?>(null);
  final Rx<DateTime?> customEndDate = Rx<DateTime?>(null);
  
  // Loading states
  final RxBool isLoadingUser = true.obs;
  final RxBool isLoadingPoints = true.obs;
  final RxBool isLoadingTeams = true.obs;
  final RxBool isLoadingReferrals = true.obs;
  final RxBool isLoadingActivity = true.obs;
  
  // Error states
  final RxString errorMessage = ''.obs;
  
  // Action states
  final RxBool isPerformingAction = false.obs;
  final RxBool liveIsOnline = false.obs;

  UserDetailController({
    required this.userId,
    this.isAdminUser = false,
  });

  @override
  void onInit() {
    super.onInit();
    if (!Get.isRegistered<UsersAdminService>()) {
      Get.put(UsersAdminService(), permanent: true);
    }
    _service = Get.find<UsersAdminService>();
    _listenToLiveOnlineStatus();
    loadAllUserData();
  }

  void _listenToLiveOnlineStatus() {
    _onlineStatusSubscription?.cancel();
    _onlineStatusSubscription = _service.userOnlineStatusStream(userId).listen(
      (isOnline) {
        liveIsOnline.value = isOnline;
      },
      onError: (error) {
        print('Error listening to user online status: $error');
      },
    );
  }

  /// Load all user data in parallel
  Future<void> loadAllUserData() async {
    try {
      errorMessage.value = '';
      
      // Load all data in parallel for better performance
      await Future.wait([
        loadUserData(),
        loadPointsData(),
        loadTeamsData(),
        loadReferralData(),
        loadActivityData(),
      ]);
    } catch (e) {
      print('Error loading user data: $e');
      errorMessage.value = 'Failed to load user data: ${e.toString()}';
      ToastService.showError('Failed to load user data');
    }
  }

  /// Load basic user information
  Future<void> loadUserData() async {
    try {
      isLoadingUser.value = true;
      final data = await _service.getUserDetails(userId, isAdmin: isAdminUser);
      userData.value = data;
    } catch (e) {
      print('Error loading user data: $e');
      errorMessage.value = 'Failed to load user information';
    } finally {
      isLoadingUser.value = false;
    }
  }

  /// Load user points summary
  Future<void> loadPointsData() async {
    try {
      isLoadingPoints.value = true;
      final data = await _service.getUserPointsSummary(userId);
      pointsData.value = data;
      
      // Extract weekly performance from gameweekBreakdown
      if (data != null) {
        final gameweekBreakdown = data['gameweekBreakdown'] as Map<String, dynamic>? ?? {};
        final performanceList = <Map<String, dynamic>>[];
        
        // Convert gameweekBreakdown to weekly performance list
        gameweekBreakdown.forEach((gameweekStr, gameweekData) {
          final gameweek = int.tryParse(gameweekStr) ?? 0;
          if (gameweek > 0 && gameweekData is Map) {
            final points = gameweekData['points'] ?? gameweekData['total'] ?? 0;
            performanceList.add({
              'gameweek': gameweek,
              'points': points,
            });
          }
        });
        
        // Sort by gameweek
        performanceList.sort((a, b) => (a['gameweek'] as int).compareTo(b['gameweek'] as int));
        weeklyPerformance.value = performanceList;
        
        // Load current gameweek after we have the performance data
        await _loadCurrentGameweek(performanceList);
      } else {
        // Even if no data, try to load current gameweek
        await _loadCurrentGameweek([]);
      }
    } catch (e) {
      print('Error loading points data: $e');
      // Points data is optional, don't show error
    } finally {
      isLoadingPoints.value = false;
    }
  }
  
  /// Load current gameweek from system config
  Future<void> _loadCurrentGameweek(List<Map<String, dynamic>> performanceList) async {
    try {
      // Try to get from Firestore systemConfig collection
      final systemConfigDoc = await _service.getSystemConfig();
      if (systemConfigDoc != null) {
        currentGameweek.value = systemConfigDoc['currentGameweek'] ?? 0;
      }
      
      // Fallback: infer from weekly performance if systemConfig doesn't have it
      if (currentGameweek.value == 0 && performanceList.isNotEmpty) {
        final maxGameweek = performanceList.map((w) => w['gameweek'] as int).reduce((a, b) => a > b ? a : b);
        currentGameweek.value = maxGameweek;
      }
    } catch (e) {
      print('Error loading current gameweek: $e');
      // Try to infer from weekly performance
      if (performanceList.isNotEmpty) {
        final maxGameweek = performanceList.map((w) => w['gameweek'] as int).reduce((a, b) => a > b ? a : b);
        currentGameweek.value = maxGameweek;
      }
    }
  }

  /// Load user teams
  Future<void> loadTeamsData() async {
    try {
      isLoadingTeams.value = true;
      final teamsList = await _service.getUserTeams(userId);
      teams.value = teamsList;
    } catch (e) {
      print('Error loading teams data: $e');
      teams.value = [];
    } finally {
      isLoadingTeams.value = false;
    }
  }

  /// Load referral information
  Future<void> loadReferralData() async {
    try {
      isLoadingReferrals.value = true;
      final data = await _service.getUserReferralInfo(userId);
      referralData.value = data;
    } catch (e) {
      print('Error loading referral data: $e');
      referralData.value = null;
    } finally {
      isLoadingReferrals.value = false;
    }
  }

  /// Load activity and transactions
  Future<void> loadActivityData() async {
    try {
      isLoadingActivity.value = true;
      
      // Get date range parameters for filtering
      final dateParams = _getDateRangeParams();
      
      // Load all in parallel - fetch more activity logs to get comprehensive data
      final results = await Future.wait([
        _service.getUserPointsTransactions(userId, limit: 20),
        _service.getUserActivityTimelineFromFirestore(userId, limit: 100), // Increased limit to get all activity types
        _service.getUserSessions(userId),
      ]);
      
      transactions.value = results[0];
      activityLogs.value = results[1];
      
      // Filter sessions by date range
      final allSessions = results[2];
      final startDate = dateParams['startDate'];
      final endDate = dateParams['endDate'];
      
      if (startDate != null && endDate != null) {
        userSessions.value = allSessions.where((session) {
          final startedAt = session['startedAt'] as DateTime?;
          if (startedAt == null) return false;
          return startedAt.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
                 startedAt.isBefore(endDate.add(const Duration(days: 1)));
        }).toList();
      } else {
        userSessions.value = allSessions;
      }
    } catch (e) {
      print('Error loading activity data: $e');
      transactions.value = [];
      activityLogs.value = [];
      userSessions.value = [];
    } finally {
      isLoadingActivity.value = false;
    }
  }
  
  /// Get date range parameters for filtering
  Map<String, DateTime?> _getDateRangeParams() {
    final dateRange = DateRangeFilterService.calculateDateRange(
      range: selectedRange.value,
      customStartDate: customStartDate.value,
      customEndDate: customEndDate.value,
    );
    return {
      'startDate': dateRange['startDate'],
      'endDate': dateRange['endDate'],
    };
  }
  
  /// Set date range filter (loads in background without showing loading indicator)
  void setRange(String range) {
    selectedRange.value = range;
    if (range != 'custom') {
      customStartDate.value = null;
      customEndDate.value = null;
    }
    _loadActivityDataInBackground();
  }
  
  /// Set custom date range (loads in background without showing loading indicator)
  void setCustomDateRange(DateTime startDate, DateTime endDate) {
    customStartDate.value = startDate;
    customEndDate.value = endDate;
    selectedRange.value = 'custom';
    _loadActivityDataInBackground();
  }
  
  /// Load activity data in background without showing loading indicator
  Future<void> _loadActivityDataInBackground() async {
    try {
      // Don't set isLoadingActivity - load silently in background
      
      // Get date range parameters for filtering
      final dateParams = _getDateRangeParams();
      
      // Load all in parallel - fetch more activity logs to get comprehensive data
      final results = await Future.wait([
        _service.getUserPointsTransactions(userId, limit: 20),
        _service.getUserActivityTimelineFromFirestore(userId, limit: 100), // Increased limit to get all activity types
        _service.getUserSessions(userId),
      ]);
      
      transactions.value = results[0];
      activityLogs.value = results[1];
      
      // Filter sessions by date range
      final allSessions = results[2];
      final startDate = dateParams['startDate'];
      final endDate = dateParams['endDate'];
      
      if (startDate != null && endDate != null) {
        userSessions.value = allSessions.where((session) {
          final startedAt = session['startedAt'] as DateTime?;
          if (startedAt == null) return false;
          return startedAt.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
                 startedAt.isBefore(endDate.add(const Duration(days: 1)));
        }).toList();
      } else {
        userSessions.value = allSessions;
      }
    } catch (e) {
      print('Error loading activity data in background: $e');
      // Don't update values on error to keep existing data visible
    }
  }

  /// Refresh all data
  Future<void> refresh() async {
    await loadAllUserData();
  }

  /// Suspend user
  Future<bool> suspendUser(String reason, {Duration? duration}) async {
    try {
      if (!canManageUser) {
        ToastService.showError('You cannot suspend yourself');
        return false;
      }
      isPerformingAction.value = true;
      final success = await _service.suspendUser(userId, reason, duration: duration);
      if (success) {
        ToastService.showSuccess('User suspended successfully');
        await loadUserData(); // Reload to get updated status
        return true;
      } else {
        ToastService.showError('Failed to suspend user');
        return false;
      }
    } catch (e) {
      print('Error suspending user: $e');
      ToastService.showError('Failed to suspend user: ${e.toString()}');
      return false;
    } finally {
      isPerformingAction.value = false;
    }
  }

  /// Unsuspend user
  Future<bool> unsuspendUser() async {
    try {
      isPerformingAction.value = true;
      final success = await _service.unsuspendUser(userId);
      if (success) {
        ToastService.showSuccess('User unsuspended successfully');
        await loadUserData(); // Reload to get updated status
        return true;
      } else {
        ToastService.showError('Failed to unsuspend user');
        return false;
      }
    } catch (e) {
      print('Error unsuspending user: $e');
      ToastService.showError('Failed to unsuspend user: ${e.toString()}');
      return false;
    } finally {
      isPerformingAction.value = false;
    }
  }

  /// Ban user
  Future<bool> banUser(String reason) async {
    try {
      if (!canManageUser) {
        ToastService.showError('You cannot ban yourself');
        return false;
      }
      isPerformingAction.value = true;
      final success = await _service.banUser(userId, reason);
      if (success) {
        ToastService.showSuccess('User banned successfully');
        await loadUserData(); // Reload to get updated status
        return true;
      } else {
        ToastService.showError('Failed to ban user');
        return false;
      }
    } catch (e) {
      print('Error banning user: $e');
      ToastService.showError('Failed to ban user: ${e.toString()}');
      return false;
    } finally {
      isPerformingAction.value = false;
    }
  }

  /// Unban user
  Future<bool> unbanUser() async {
    try {
      isPerformingAction.value = true;
      final success = await _service.unbanUser(userId);
      if (success) {
        ToastService.showSuccess('User unbanned successfully');
        await loadUserData(); // Reload to get updated status
        return true;
      } else {
        ToastService.showError('Failed to unban user');
        return false;
      }
    } catch (e) {
      print('Error unbanning user: $e');
      ToastService.showError('Failed to unban user: ${e.toString()}');
      return false;
    } finally {
      isPerformingAction.value = false;
    }
  }

  /// Adjust user points
  Future<bool> adjustPoints(int points, String reason) async {
    try {
      isPerformingAction.value = true;
      final success = await _service.adjustUserPoints(userId, points, reason);
      if (success) {
        ToastService.showSuccess('Points adjusted successfully');
        await loadPointsData(); // Reload points data
        return true;
      } else {
        ToastService.showError('Failed to adjust points');
        return false;
      }
    } catch (e) {
      print('Error adjusting points: $e');
      ToastService.showError('Failed to adjust points: ${e.toString()}');
      return false;
    } finally {
      isPerformingAction.value = false;
    }
  }

  /// Get display name for user
  String getDisplayName() {
    final data = userData.value;
    if (data == null) return 'Loading...';
    
    final displayName = data['displayName'] as String?;
    final email = data['email'] as String?;
    
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }
    if (email != null && email.isNotEmpty) {
      return email;
    }
    return 'Unnamed User';
  }

  /// Get user email
  String getEmail() {
    return userData.value?['email'] ?? '';
  }

  /// Check if user is online
  bool get isOnline {
    if (liveIsOnline.value) return true;
    final fallbackFirestoreOnline = userData.value?['isOnline'] == true;
    return fallbackFirestoreOnline;
  }

  /// Check if user is active
  bool get isActive => userData.value?['isActive'] != false;

  /// Check if user is suspended
  bool get isSuspended => userData.value?['isSuspended'] == true;

  /// Check if user is banned
  bool get isBanned => userData.value?['isBanned'] == true;

  /// Check if logged in admin can manage this user (cannot manage self)
  bool get canManageUser {
    final authService = Get.find<AdminAuthService>();
    return authService.adminDocumentId.value != userId;
  }

  /// Get total points
  int get totalPoints => pointsData.value?['totalPoints'] ?? 0;

  /// Get user rank
  int get rank => pointsData.value?['rank'] ?? 0;

  /// Get user percentile
  double get percentile => pointsData.value?['percentile'] ?? 0.0;

  /// Get teams count
  int get teamsCount => teams.length;
  
  /// Get seasonal points
  int get seasonalPoints => pointsData.value?['totalPoints'] ?? 0;
  
  /// Get seasonal rank
  int get seasonalRank => pointsData.value?['rank'] ?? 0;
  
  /// Get current gameweek points
  int get currentGameweekPoints {
    if (currentGameweek.value == 0) return 0;
    final gameweekBreakdown = pointsData.value?['gameweekBreakdown'] as Map<String, dynamic>? ?? {};
    final gameweekData = gameweekBreakdown[currentGameweek.value.toString()];
    if (gameweekData is Map) {
      return gameweekData['points'] ?? gameweekData['total'] ?? 0;
    }
    return 0;
  }
  
  /// Get current gameweek rank
  int get currentGameweekRank {
    if (currentGameweek.value == 0) return 0;
    final gameweekBreakdown = pointsData.value?['gameweekBreakdown'] as Map<String, dynamic>? ?? {};
    final gameweekData = gameweekBreakdown[currentGameweek.value.toString()];
    if (gameweekData is Map) {
      return gameweekData['rank'] ?? 0;
    }
    return 0;
  }

  /// Get filtered weekly performance based on chart range filter
  List<Map<String, dynamic>> get filteredWeeklyPerformance {
    final allPerformance = weeklyPerformance;
    if (allPerformance.isEmpty) return [];
    
    switch (chartRangeFilter.value) {
      case 'last5':
        return allPerformance.length > 5 ? allPerformance.sublist(0, 5) : allPerformance;
      case 'last10':
        return allPerformance.length > 10 ? allPerformance.sublist(0, 10) : allPerformance;
      case 'last20':
        return allPerformance.length > 20 ? allPerformance.sublist(0, 20) : allPerformance;
      case 'custom':
        final startGw = customStartGameweek.value;
        final endGw = customEndGameweek.value;
        if (startGw != null && endGw != null) {
          return allPerformance.where((perf) {
            final gameweek = perf['gameweek'] as int? ?? 0;
            return gameweek >= startGw && gameweek <= endGw;
          }).toList();
        }
        return allPerformance;
      case 'all':
      default:
        return allPerformance;
    }
  }
  
  /// Set custom gameweek range
  void setCustomGameweekRange(int startGameweek, int endGameweek) {
    customStartGameweek.value = startGameweek;
    customEndGameweek.value = endGameweek;
    chartRangeFilter.value = 'custom';
  }
  
  /// Clear custom range
  void clearCustomRange() {
    customStartGameweek.value = null;
    customEndGameweek.value = null;
  }

  @override
  void onClose() {
    _onlineStatusSubscription?.cancel();
    super.onClose();
  }
}

