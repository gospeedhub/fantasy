import 'dart:async';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'league_table_controller.dart';
import 'weekly_performance_controller.dart';

class AutoRefreshController extends GetxController {
  static const Duration _refreshInterval = Duration(seconds: 30);
  
  // Timers for different data types
  Timer? _leagueTableTimer;
  Timer? _fantasyRankingsTimer;
  
  // Firebase listeners
  StreamSubscription<QuerySnapshot>? _leagueTableListener;
  StreamSubscription<QuerySnapshot>? _fantasyRankingsListener;
  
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
    _startAutoRefresh();
    _setupFirebaseListeners();
  }
  
  @override
  void onClose() {
    _stopAutoRefresh();
    _stopFirebaseListeners();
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
  
  /// Start auto-refresh timers (DISABLED - Using Firebase real-time only)
  void _startAutoRefresh() {
    debugPrint('[INFO] AutoRefreshController: Auto-refresh timers disabled - using Firebase real-time updates only');
    // Timer-based refresh disabled to avoid conflicts with Firebase real-time updates
    // Only Firebase listeners are active for real-time updates
  }
  
  /// Stop auto-refresh timers
  void _stopAutoRefresh() {
    debugPrint('[STOPPING] AutoRefreshController: Stopping auto-refresh timers');
    
    _leagueTableTimer?.cancel();
    _fantasyRankingsTimer?.cancel();
    
    _leagueTableTimer = null;
    _fantasyRankingsTimer = null;
  }
  
  /// Setup Firebase real-time listeners
  void _setupFirebaseListeners() {
    debugPrint('[SETTING UP] AutoRefreshController: Setting up Firebase listeners');
    
    // Listen to Premier League standings changes
    _leagueTableListener = FirebaseFirestore.instance
        .collection('standings')
        .snapshots()
        .listen((snapshot) {
      debugPrint('[CHANGED] Premier League standings changed: ${snapshot.docs.length} documents');
      _refreshLeagueTable();
    }, onError: (error) {
      debugPrint('[ERROR] Error listening to Premier League standings: $error');
    });
    
    // Listen to Fantasy League rankings changes
    _fantasyRankingsListener = FirebaseFirestore.instance
        .collection('seasonalRankings')
        .snapshots()
        .listen((snapshot) {
      debugPrint('[CHANGED] Fantasy League rankings changed: ${snapshot.docs.length} documents');
      _refreshFantasyRankings();
    }, onError: (error) {
      debugPrint('[ERROR] Error listening to Fantasy League rankings: $error');
    });
    
    // Listen to gameweek standings changes
    FirebaseFirestore.instance
        .collection('gameweekStandings')
        .snapshots()
        .listen((snapshot) {
      debugPrint('[INFO] Gameweek standings changed: ${snapshot.docs.length} documents');
      _refreshFantasyRankings();
    }, onError: (error) {
      debugPrint('[ERROR] Error listening to gameweek standings: $error');
    });
    
  }
  
  /// Stop Firebase listeners
  void _stopFirebaseListeners() {
    debugPrint('[STOPPING] AutoRefreshController: Stopping Firebase listeners');
    
    _leagueTableListener?.cancel();
    _fantasyRankingsListener?.cancel();
    
    _leagueTableListener = null;
    _fantasyRankingsListener = null;
  }
  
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
        await weeklyPerformanceController!.loadAvailableGameweeks();
        debugPrint('[SUCCESS] AutoRefreshController: Fantasy League rankings refreshed successfully');
      } else {
        // Try to find the controller dynamically
        try {
          final controller = Get.find<WeeklyPerformanceController>();
          await controller.loadCurrentGameweek();
          await controller.loadAvailableGameweeks();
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
  
  /// Toggle auto-refresh on/off
  void toggleAutoRefresh() {
    isAutoRefreshEnabled.value = !isAutoRefreshEnabled.value;
    
    if (isAutoRefreshEnabled.value) {
      _startAutoRefresh();
      debugPrint('[SUCCESS] AutoRefreshController: Auto-refresh enabled');
    } else {
      _stopAutoRefresh();
      debugPrint('[DISABLED] AutoRefreshController: Auto-refresh disabled');
    }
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
      'isEnabled': isAutoRefreshEnabled.value,
      'lastRefresh': lastRefreshTime.value,
      'isRefreshingLeagueTable': isRefreshingLeagueTable.value,
      'isRefreshingFantasyRankings': isRefreshingFantasyRankings.value,
      'refreshInterval': _refreshInterval.inSeconds,
    };
  }
  
  /// Print current status for debugging
  void printStatus() {
    debugPrint('[STATUS] AutoRefreshController Status:');
    debugPrint('   [SUCCESS] Auto-refresh enabled: ${isAutoRefreshEnabled.value}');
    debugPrint('   [REFRESH INTERVAL] Refresh interval: ${_refreshInterval.inSeconds} seconds');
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

