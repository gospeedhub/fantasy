import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'league_table_controller.dart';
import 'weekly_performance_controller.dart';

/// Auto Refresh Controller - Removed all real-time listeners
/// Data now refreshes only via pull-to-refresh or manual refresh
class AutoRefreshController extends GetxController {
  // All real-time listeners removed - data refreshes on demand only
  
  // Refresh state
  final RxBool isAutoRefreshEnabled = true.obs;
  final RxBool isRefreshingLeagueTable = false.obs;
  final RxBool isRefreshingFantasyRankings = false.obs;
  final RxString lastRefreshTime = ''.obs;
  
  // Controllers references
  LeagueTableController? leagueTableController;
  WeeklyPerformanceController? weeklyPerformanceController;
  
  @override
  void onInit() {
    super.onInit();
    _initializeControllers();
    debugPrint('[INFO] AutoRefreshController: Initialized - no auto-refresh or listeners');
    debugPrint('[INFO] AutoRefreshController: Data refreshes only via pull-to-refresh or manual refresh');
  }

  @override
  void onClose() {
    super.onClose();
  }
  
  void _initializeControllers() {
    try {
      leagueTableController = Get.find<LeagueTableController>();
      debugPrint('[SUCCESS] AutoRefreshController: LeagueTableController found');
    } catch (e) {
      debugPrint('[ERROR] AutoRefreshController: LeagueTableController not found: $e');
    }
    
    try {
      weeklyPerformanceController = Get.find<WeeklyPerformanceController>();
      debugPrint('[SUCCESS] AutoRefreshController: WeeklyPerformanceController found');
    } catch (e) {
      debugPrint('[ERROR] AutoRefreshController: WeeklyPerformanceController not found: $e');
    }
  }
  
  // All auto-refresh timers and Firebase listeners removed
  // Data refreshes only via manual refresh or pull-to-refresh
  
  /// Refresh Premier League table
  Future<void> _refreshLeagueTable() async {
    if (isRefreshingLeagueTable.value) return;
    
    try {
      isRefreshingLeagueTable.value = true;
      debugPrint('[REFRESHING] AutoRefreshController: Refreshing Premier League table');
      debugPrint('[STATUS] AutoRefreshController: Premier League refresh started at ${DateTime.now().toIso8601String()}');
      
      if (leagueTableController != null) {
        await leagueTableController!.refreshLeagueTable();
        debugPrint('[SUCCESS] AutoRefreshController: Premier League table refreshed successfully');
      } else {
        // Try to find the controller dynamically
        try {
          final controller = Get.find<LeagueTableController>();
          await controller.refreshLeagueTable();
          debugPrint('[SUCCESS] AutoRefreshController: Premier League table refreshed successfully (dynamic)');
        } catch (e) {
          debugPrint('[ERROR] Could not refresh league table: $e');
        }
      }
      
      _updateLastRefreshTime();
    } catch (e) {
      debugPrint('[ERROR] Error refreshing Premier League table: $e');
    } finally {
      isRefreshingLeagueTable.value = false;
    }
  }
  
  /// Refresh Fantasy League rankings
  Future<void> _refreshFantasyRankings() async {
    if (isRefreshingFantasyRankings.value) return;
    
    try {
      isRefreshingFantasyRankings.value = true;
      debugPrint('[REFRESHING] AutoRefreshController: Refreshing Fantasy League rankings');
      debugPrint('[STATUS] AutoRefreshController: Fantasy League refresh started at ${DateTime.now().toIso8601String()}');
      
      if (weeklyPerformanceController != null) {
        await weeklyPerformanceController!.loadCurrentGameweek();
        // availableGameweeks is automatically loaded by WeeklyPerformanceController
        // and refreshed as needed - no need to call it directly
        debugPrint('[SUCCESS] AutoRefreshController: Fantasy League rankings refreshed successfully');
      } else {
        // Try to find the controller dynamically
        try {
          final controller = Get.find<WeeklyPerformanceController>();
          await controller.loadCurrentGameweek();
          // availableGameweeks is automatically loaded by WeeklyPerformanceController
          // and refreshed as needed - no need to call it directly
          debugPrint('[SUCCESS] AutoRefreshController: Fantasy League rankings refreshed successfully (dynamic)');
        } catch (e) {
          debugPrint('[ERROR] Could not refresh fantasy rankings: $e');
        }
      }
      
      _updateLastRefreshTime();
    } catch (e) {
      debugPrint('[ERROR] Error refreshing Fantasy League rankings: $e');
    } finally {
      isRefreshingFantasyRankings.value = false;
    }
  }
  
  /// Refresh all data
  Future<void> _refreshAllData() async {
    debugPrint('[REFRESHING] AutoRefreshController: Refreshing all data');
    await Future.wait([
      _refreshLeagueTable(),
      _refreshFantasyRankings(),
    ]);
  }
  
  /// Update last refresh time
  void _updateLastRefreshTime() {
    final now = DateTime.now();
    lastRefreshTime.value = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }
  
  /// Toggle auto-refresh on/off (no-op now, kept for API compatibility)
  void toggleAutoRefresh() {
    debugPrint('[INFO] AutoRefreshController: Auto-refresh is disabled - use manual refresh instead');
    // No-op: auto-refresh is disabled to eliminate Firestore costs
  }
  
  /// Manually refresh all data
  Future<void> manualRefresh() async {
    debugPrint('[TRIGGERED] AutoRefreshController: Manual refresh triggered');
    await _refreshAllData();
  }
  
  /// Refresh only Premier League data
  Future<void> refreshPremierLeague() async {
    await _refreshLeagueTable();
  }
  
  /// Refresh only Fantasy League data
  Future<void> refreshFantasyLeague() async {
    await _refreshFantasyRankings();
  }
  
  /// Get refresh status
  Map<String, dynamic> getRefreshStatus() {
    return {
      'isEnabled': false, // Always false - no auto-refresh
      'lastRefresh': lastRefreshTime.value,
      'isRefreshingLeagueTable': isRefreshingLeagueTable.value,
      'isRefreshingFantasyRankings': isRefreshingFantasyRankings.value,
      'refreshInterval': 0, // No interval - manual refresh only
      'note': 'Auto-refresh disabled - use pull-to-refresh or manual refresh',
    };
  }
  
  /// Print current status for debugging
  void printStatus() {
    debugPrint('[STATUS] AutoRefreshController Status:');
    debugPrint('   [INFO] Auto-refresh: DISABLED (manual refresh only)');
    debugPrint('   [LAST REFRESH] Last refresh: ${lastRefreshTime.value}');
    debugPrint('   [REFRESHING] Refreshing Premier League: ${isRefreshingLeagueTable.value}');
    debugPrint('   [REFRESHING] Refreshing Fantasy League: ${isRefreshingFantasyRankings.value}');
    debugPrint('   [CONTROLLER] League Table Controller: ${leagueTableController != null ? "Connected" : "Not connected"}');
    debugPrint('   [CONTROLLER] Fantasy Controller: ${weeklyPerformanceController != null ? "Connected" : "Not connected"}');
  }
  
  /// Test method to manually trigger refresh (for debugging)
  Future<void> testRefresh() async {
    debugPrint('[TRIGGERED] AutoRefreshController: Manual test refresh triggered');
    await _refreshAllData();
  }
}

