import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/unified_points_service.dart';
import '../models/unified_points_model.dart';
import '../services/auth_service.dart';

/// Unified Points Controller
/// Manages the unified points system with real-time updates
class UnifiedPointsController extends GetxController {
  late final UnifiedPointsService _unifiedPointsService;
  late final AuthService _authService;

  // Observable state
  final RxBool isInitialized = false.obs;
  final RxString statusMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    debugPrint('[INFO] UnifiedPointsController: Initializing...');

    try {
      // Initialize services
      _authService = Get.find<AuthService>();
      _unifiedPointsService = Get.put(UnifiedPointsService(), permanent: true);

      // Set up reactive listeners
      _setupReactiveListeners();

      // Check if user is already authenticated and load data immediately
      // This is critical because the listener only triggers on auth state changes,
      // not when user is already authenticated at initialization
      final currentUser = _authService.user.value;
      if (currentUser != null) {
        debugPrint(
          '[INFO] UnifiedPointsController: User already authenticated, loading points immediately',
        );
        // Load data asynchronously to avoid blocking initialization
        Future.microtask(() {
          refreshData();
        });
      } else {
        debugPrint(
          '[INFO] UnifiedPointsController: No user authenticated yet, will load when user signs in',
        );
      }

      isInitialized.value = true;
      statusMessage.value = 'Unified points system initialized successfully';
      debugPrint('[SUCCESS] UnifiedPointsController: Initialized successfully');
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsController: Initialization failed: $e');
      statusMessage.value = 'Failed to initialize unified points system: $e';
    }
  }

  /// Set up reactive listeners for real-time updates
  void _setupReactiveListeners() {
    // Listen for authentication changes using user stream
    ever(_authService.user, (User? user) {
      if (user != null) {
        debugPrint(
          '[INFO] UnifiedPointsController: User signed in, refreshing data',
        );
        refreshData();
      } else {
        debugPrint(
          '[INFO] UnifiedPointsController: User signed out, clearing data',
        );
        clearData();
      }
    });

    // Listen for connection status changes
    ever(_unifiedPointsService.isConnected, (bool isConnected) {
      if (isConnected) {
        statusMessage.value = 'Connected to real-time updates';
      } else {
        statusMessage.value = 'Connection lost - using cached data';
      }
    });

    // Listen for error messages
    ever(_unifiedPointsService.errorMessage, (String error) {
      if (error.isNotEmpty) {
        statusMessage.value = 'Error: $error';
        debugPrint('[ERROR] UnifiedPointsController: $error');
      }
    });
  }

  // ============================================================================
  // GETTERS FOR EASY ACCESS TO UNIFIED POINTS DATA
  // ============================================================================

  /// Get current user's unified points
  UnifiedUserPoints? get currentUserPoints =>
      _unifiedPointsService.currentUserPoints.value;

  /// Get seasonal rankings
  List<SeasonalRanking> get seasonalRankings =>
      _unifiedPointsService.seasonalRankings;

  /// Get gameweek rankings
  List<GameweekRanking> get gameweekRankings =>
      _unifiedPointsService.gameweekRankings;

  /// Get user transactions
  List<UnifiedPointsTransaction> get userTransactions =>
      _unifiedPointsService.userTransactions;

  /// Stream of current user points for reactive listeners
  Stream<UnifiedUserPoints?> get totalPointsStream =>
      _unifiedPointsService.currentUserPoints.stream;

  /// Get current user's total points
  int get totalPoints => _unifiedPointsService.totalPoints;

  /// Get current user's rank
  int get rank => _unifiedPointsService.rank;

  /// Get current user's percentile
  double get percentile => _unifiedPointsService.percentile;

  /// Get current user's points breakdown
  PointsBreakdown get pointsBreakdown => _unifiedPointsService.pointsBreakdown;

  /// Get loading state
  bool get isLoading => _unifiedPointsService.isLoading.value;

  /// Get connection status
  bool get isConnected => _unifiedPointsService.isConnected.value;

  /// Get error message
  String get errorMessage => _unifiedPointsService.errorMessage.value;

  /// Get current gameweek
  int get currentGameweek => _unifiedPointsService.currentGameweek.value;

  /// Get current season
  String get currentSeason => _unifiedPointsService.currentSeason.value;

  /// Check if user has points data
  bool get hasUserPoints => _unifiedPointsService.hasUserPoints;

  // ============================================================================
  // PUBLIC METHODS
  // ============================================================================

  /// Refresh all data manually
  Future<void> refreshData() async {
    try {
      debugPrint('[INFO] UnifiedPointsController: Refreshing data...');
      await _unifiedPointsService.refreshData();
      statusMessage.value = 'Data refreshed successfully';
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsController: Failed to refresh data: $e');
      statusMessage.value = 'Failed to refresh data: $e';
    }
  }

  /// Get user's gameweek points for a specific gameweek
  Future<GameweekData?> getUserGameweekPoints(int gameweek) async {
    try {
      return await _unifiedPointsService.getUserGameweekPoints(gameweek);
    } catch (e) {
      debugPrint(
        '[ERROR] UnifiedPointsController: Failed to get gameweek points: $e',
      );
      return null;
    }
  }

  /// Get user's current rank from seasonal rankings
  int? getCurrentUserRank() {
    return _unifiedPointsService.getCurrentUserRank();
  }

  /// Get user's gameweek rank for a specific gameweek
  int getGameweekRank(int gameweek) {
    return _unifiedPointsService.getGameweekRank(gameweek);
  }

  /// Get user's current percentile from seasonal rankings
  double? getCurrentUserPercentile() {
    return _unifiedPointsService.getCurrentUserPercentile();
  }

  /// Clear all data (used when user logs out)
  void clearData() {
    debugPrint('[INFO] UnifiedPointsController: Clearing all data');
    _unifiedPointsService.clearData();
    statusMessage.value = 'Data cleared';
  }

  /// Get points summary for display
  Map<String, dynamic> getPointsSummary() {
    final userPoints = currentUserPoints;
    if (userPoints == null) {
      return {
        'totalPoints': 0,
        'rank': 0,
        'percentile': 0.0,
        'breakdown': {},
        'hasData': false,
      };
    }

    return {
      'totalPoints': userPoints.totalPoints,
      'rank': userPoints.rank,
      'percentile': userPoints.percentile,
      'breakdown': {
        'teamPerformance': userPoints.breakdown.teamPerformance,
        'signupBonus': userPoints.breakdown.signupBonus,
        'draftBonus': userPoints.breakdown.draftBonus,
        'referralPoints': userPoints.breakdown.referralPoints,
        'predictionPoints': userPoints.breakdown.predictionPoints,
      },
      'hasData': true,
      'lastUpdated': userPoints.lastUpdated,
      'version': userPoints.version,
    };
  }

  /// Get gameweek summary for display
  Map<String, dynamic> getGameweekSummary(int gameweek) {
    final userPoints = currentUserPoints;
    if (userPoints == null) {
      return {
        'gameweek': gameweek,
        'totalPoints': 0,
        'breakdown': {},
        'hasData': false,
      };
    }

    final gameweekData = userPoints.gameweekBreakdown[gameweek.toString()];
    if (gameweekData == null) {
      return {
        'gameweek': gameweek,
        'totalPoints': 0,
        'breakdown': {},
        'hasData': false,
      };
    }

    return {
      'gameweek': gameweek,
      'totalPoints': gameweekData.points,
      'breakdown': {
        'teamPerformance': gameweekData.teamPerformance,
        'signupBonus': gameweekData.signupBonus,
        'draftBonus': gameweekData.draftBonus,
        'referralPoints': gameweekData.referralPoints,
        'predictionPoints': gameweekData.predictionPoints,
      },
      'hasData': true,
      'updatedAt': gameweekData.updatedAt,
    };
  }

  /// Get rankings summary for display
  Map<String, dynamic> getRankingsSummary() {
    return {
      'seasonal': {
        'totalUsers': seasonalRankings.length,
        'topUsers': seasonalRankings
            .take(10)
            .map(
              (ranking) => {
                'userId': ranking.userId,
                'displayName': ranking.displayName,
                'teamName': ranking.teamName,
                'totalPoints': ranking.totalPoints,
                'rank': ranking.rank,
                'percentile': ranking.percentile,
              },
            )
            .toList(),
      },
      'gameweek': {
        'gameweek': currentGameweek,
        'season': currentSeason,
        'totalUsers': gameweekRankings.length,
        'topUsers': gameweekRankings
            .take(10)
            .map(
              (ranking) => {
                'userId': ranking.userId,
                'displayName': ranking.displayName,
                'teamName': ranking.teamName,
                'gameweekPoints': ranking.gameweekPoints,
                'rank': ranking.rank,
              },
            )
            .toList(),
      },
    };
  }

  /// Get transactions summary for display
  Map<String, dynamic> getTransactionsSummary() {
    return {
      'totalTransactions': userTransactions.length,
      'recentTransactions': userTransactions
          .take(20)
          .map(
            (transaction) => {
              'id': transaction.id,
              'source': transaction.source,
              'points': transaction.points,
              'metadata': transaction.metadata,
              'createdAt': transaction.createdAt,
            },
          )
          .toList(),
      'pointsBySource': _calculatePointsBySource(),
    };
  }

  /// Calculate points by source from transactions
  Map<String, int> _calculatePointsBySource() {
    final Map<String, int> pointsBySource = {};

    for (final transaction in userTransactions) {
      final source = transaction.source;
      pointsBySource[source] =
          (pointsBySource[source] ?? 0) + transaction.points;
    }

    return pointsBySource;
  }

  /// Check if system is ready
  bool get isReady =>
      isInitialized.value && !isLoading && _authService.isSignedIn;

  /// Get system status
  Map<String, dynamic> getSystemStatus() {
    return {
      'isInitialized': isInitialized.value,
      'isLoading': isLoading,
      'isConnected': isConnected,
      'hasUserPoints': hasUserPoints,
      'isReady': isReady,
      'currentGameweek': currentGameweek,
      'currentSeason': currentSeason,
      'errorMessage': errorMessage,
      'statusMessage': statusMessage.value,
    };
  }
}
