import 'package:get/get.dart';
import 'package:flutter/material.dart';
import '../models/points_analysis_model.dart' as analysis;
import '../services/auth_service.dart';
import '../services/points_analysis_service.dart';
import '../controllers/unified_points_controller.dart';

class PointsAnalysisController extends GetxController {
  final AuthService _authService = Get.find<AuthService>();
  PointsAnalysisService? _pointsService;
  UnifiedPointsController? _unifiedPointsController;

  // Observable state
  final Rx<analysis.PointsAnalysisModel?> pointsAnalysis =
      Rx<analysis.PointsAnalysisModel?>(null);
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxInt selectedTabIndex = 0.obs;
  final RxBool useUnifiedSystem = true.obs; // Flag to switch between systems

  // Controllers for data sources (kept for backward compatibility)
  // PointsController? _pointsController;
  // DraftingPointsController? _draftingController;
  // ReferralController? _referralController;

  @override
  void onInit() {
    super.onInit();
    _initializeControllers();
    _initializeFirebaseService();
    loadPointsAnalysis();
  }

  void _initializeFirebaseService() {
    try {
      _pointsService = Get.put(PointsAnalysisService());
      debugPrint(
        '[INFO] PointsAnalysisController: PointsAnalysisService initialized successfully',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] PointsAnalysisController: PointsAnalysisService initialization failed - $e',
      );
      // Try to get existing instance
      try {
        _pointsService = Get.find<PointsAnalysisService>();
        debugPrint(
          '[INFO] PointsAnalysisController: Using existing PointsAnalysisService instance',
        );
      } catch (findError) {
        debugPrint(
          '[ERROR] PointsAnalysisController: Failed to find existing PointsAnalysisService - $findError',
        );
      }
    }

    // Initialize unified points controller
    try {
      _unifiedPointsController = Get.put(
        UnifiedPointsController(),
        permanent: true,
      );
      debugPrint(
        '[INFO] PointsAnalysisController: UnifiedPointsController initialized successfully',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] PointsAnalysisController: UnifiedPointsController initialization failed - $e',
      );
      // Try to get existing instance
      try {
        _unifiedPointsController = Get.find<UnifiedPointsController>();
        debugPrint(
          '[INFO] PointsAnalysisController: Using existing UnifiedPointsController instance',
        );
      } catch (findError) {
        debugPrint(
          '[ERROR] PointsAnalysisController: Failed to find existing UnifiedPointsController - $findError',
        );
      }
    }
  }

  void _initializeControllers() {
    // Controllers are no longer needed as we use Firebase service directly
    // This method is kept for backward compatibility
  }

  Future<void> loadPointsAnalysis() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      debugPrint(
        '[INFO] PointsAnalysisController: Starting to load points analysis...',
      );

      // Get current user
      final user = _authService.currentUser;
      if (user == null) {
        debugPrint('[ERROR] PointsAnalysisController: User not authenticated');
        throw Exception('User not authenticated');
      }

      debugPrint(
        '[INFO] PointsAnalysisController: User authenticated: ${user.uid}',
      );

      analysis.PointsAnalysisModel? analysisData;

      // Try unified system first if available and enabled
      if (useUnifiedSystem.value && _unifiedPointsController != null) {
        debugPrint(
          '[INFO] PointsAnalysisController: Using unified points system',
        );
        analysisData = await _fetchUnifiedPointsAnalysis();
      }

      // Fallback to legacy system if unified system fails or is disabled
      if (analysisData == null) {
        debugPrint(
          '[INFO] PointsAnalysisController: Using legacy points analysis system',
        );
        analysisData = await _fetchLegacyPointsAnalysis(user.uid);
      }

      pointsAnalysis.value = analysisData;
      debugPrint(
        '[INFO] PointsAnalysisController: Points analysis loaded successfully. Total points: ${analysisData.totalPoints}',
      );
    } catch (e) {
      errorMessage.value = 'Failed to load points analysis: ${e.toString()}';
      debugPrint(
        '[ERROR] PointsAnalysisController: Failed to load points analysis - $e',
      );
    } finally {
      isLoading.value = false;
    }
  }

  /// Fetch points analysis using unified system
  Future<analysis.PointsAnalysisModel?> _fetchUnifiedPointsAnalysis() async {
    try {
      if (_unifiedPointsController == null || _pointsService == null) {
        return null;
      }

      debugPrint(
        '[INFO] PointsAnalysisController: Fetching unified points analysis...',
      );
      final analysis = await _pointsService!.getUnifiedPointsAnalysis();

      if (analysis != null) {
        debugPrint(
          '[SUCCESS] PointsAnalysisController: Unified points analysis loaded successfully',
        );
      } else {
        debugPrint(
          '[WARNING] PointsAnalysisController: No unified points data available',
        );
      }

      return analysis;
    } catch (e) {
      debugPrint(
        '[ERROR] PointsAnalysisController: Failed to fetch unified points analysis: $e',
      );
      return null;
    }
  }

  /// Fetch points analysis using legacy system
  Future<analysis.PointsAnalysisModel> _fetchLegacyPointsAnalysis(
    String userId,
  ) async {
    if (_pointsService == null) {
      throw Exception('PointsAnalysisService not initialized');
    }

    debugPrint(
      '[INFO] PointsAnalysisController: Fetching legacy points analysis...',
    );
    return await _fetchPointsAnalysis(userId);
  }

  Future<analysis.PointsAnalysisModel> _fetchPointsAnalysis(
    String userId,
  ) async {
    if (_pointsService == null) {
      throw Exception('PointsAnalysisService not initialized');
    }

    debugPrint('[INFO] PointsAnalysisController: Fetching points breakdown...');

    // Get comprehensive points breakdown from Firebase
    final breakdownData = await _pointsService!.getPointsBreakdown();
    debugPrint(
      '[INFO] PointsAnalysisController: Breakdown data: $breakdownData',
    );

    final breakdown = analysis.PointsBreakdown(
      teamPoints: breakdownData['teamPoints'] ?? 0,
      signupBonus: breakdownData['signupBonus'] ?? 0,
      draftBonus: breakdownData['draftBonus'] ?? 0,
      referralPoints: breakdownData['referralPoints'] ?? 0,
      predictionPoints: breakdownData['predictionPoints'] ?? 0,
      otherPoints: breakdownData['otherPoints'] ?? 0,
    );

    debugPrint(
      '[INFO] PointsAnalysisController: Breakdown created - Team: ${breakdown.teamPoints}, Signup: ${breakdown.signupBonus}, Draft: ${breakdown.draftBonus}',
    );

    // Get real transaction history from Firebase
    final transactions = await _getRealTransactions();
    debugPrint(
      '[INFO] PointsAnalysisController: Transactions loaded: ${transactions.length}',
    );

    // Get weekly performance data
    final weeklyPerformance = await _getWeeklyPerformance();
    debugPrint(
      '[INFO] PointsAnalysisController: Weekly performance loaded: ${weeklyPerformance.length}',
    );

    // Get real comparison data from Firebase
    final comparisonData = await _pointsService!.getUserRanking();
    debugPrint(
      '[INFO] PointsAnalysisController: Comparison data: $comparisonData',
    );

    final comparison = analysis.PointsComparison(
      userRank: comparisonData['userRank'] ?? 0,
      totalUsers: comparisonData['totalUsers'] ?? 0,
      percentile: comparisonData['percentile'] ?? 0.0,
      pointsAboveAverage: comparisonData['pointsAboveAverage'] ?? 0,
      pointsBelowLeader: comparisonData['pointsBelowLeader'] ?? 0,
    );

    final result = analysis.PointsAnalysisModel(
      totalPoints: breakdownData['totalPoints'] ?? 0,
      breakdown: breakdown,
      transactions: transactions,
      weeklyPerformance: weeklyPerformance,
      comparison: comparison,
    );

    debugPrint(
      '[INFO] PointsAnalysisController: Final result - Total points: ${result.totalPoints}',
    );
    return result;
  }

  /// Get real transaction history from Firebase
  Future<List<analysis.PointsTransaction>> _getRealTransactions() async {
    try {
      if (_pointsService == null) {
        debugPrint(
          '[WARNING] PointsAnalysisController: PointsAnalysisService not available for transactions',
        );
        return [];
      }

      final transactions = await _pointsService!.getPointsTransactions();
      return transactions
          .map(
            (transaction) => analysis.PointsTransaction(
              id: transaction.id,
              date: transaction.createdAt,
              type: _mapTransactionType(transaction.type),
              points: transaction.points,
              description: transaction.description,
              runningTotal: 0, // This would need to be calculated
              metadata: transaction.referralId != null
                  ? {'referralId': transaction.referralId}
                  : null,
            ),
          )
          .toList();
    } catch (e) {
      debugPrint(
        '[ERROR] PointsAnalysisController: Failed to get real transactions - $e',
      );
      return [];
    }
  }

  /// Get weekly performance data
  Future<List<analysis.WeeklyPerformance>> _getWeeklyPerformance() async {
    try {
      if (_pointsService == null) {
        debugPrint(
          '[WARNING] PointsAnalysisController: PointsAnalysisService not available for weekly performance',
        );
        return [];
      }

      debugPrint(
        '[INFO] PointsAnalysisController: Fetching weekly performance data...',
      );
      final performanceData = await _pointsService!.getWeeklyPerformance();
      debugPrint(
        '[INFO] PointsAnalysisController: Received ${performanceData.length} weekly performance records',
      );

      if (performanceData.isEmpty) {
        debugPrint(
          '[WARNING] PointsAnalysisController: No weekly performance data received',
        );
        return [];
      }

      final weeklyPerformance = performanceData.map((data) {
        debugPrint('[DEBUG] PointsAnalysisController: Processing data: $data');
        return analysis.WeeklyPerformance(
          gameweek: data['gameweek'] ?? 0,
          points: data['points'] ?? 0,
          rank: data['rank'] ?? 0,
          averagePoints: (data['averagePoints'] ?? 0).toDouble(),
          totalUsers: data['totalUsers'] ?? 0,
        );
      }).toList();

      debugPrint(
        '[SUCCESS] PointsAnalysisController: Created ${weeklyPerformance.length} WeeklyPerformance objects',
      );
      return weeklyPerformance;
    } catch (e) {
      debugPrint(
        '[ERROR] PointsAnalysisController: Failed to get weekly performance - $e',
      );
      return [];
    }
  }

  /// Map transaction type string to enum
  analysis.TransactionType _mapTransactionType(String type) {
    switch (type.toLowerCase()) {
      case 'signup_bonus':
        return analysis.TransactionType.signup;
      case 'draft_bonus':
        return analysis.TransactionType.draft;
      case 'referral_bonus':
      case 'level2_bonus':
      case 'level3_bonus':
        return analysis.TransactionType.referral;
      case 'team_performance':
        return analysis.TransactionType.teamPerformance;
      case 'prediction':
        return analysis.TransactionType.prediction;
      default:
        return analysis.TransactionType.other;
    }
  }

  void changeTab(int index) {
    selectedTabIndex.value = index;
  }

  Future<void> refreshData() async {
    await loadPointsAnalysis();
  }

  // Helper methods for UI
  String getFormattedTotalPoints() {
    final total = pointsAnalysis.value?.totalPoints ?? 0;
    return total.toString();
  }

  String getFormattedDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String getFormattedTime(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Color getTransactionColor(analysis.TransactionType type) {
    switch (type) {
      case analysis.TransactionType.signup:
        return Colors.green;
      case analysis.TransactionType.draft:
        return Colors.blue;
      case analysis.TransactionType.referral:
        return Colors.purple;
      case analysis.TransactionType.prediction:
        return Colors.orange;
      case analysis.TransactionType.teamPerformance:
        return Colors.teal;
      case analysis.TransactionType.other:
        return Colors.grey;
    }
  }

  IconData getTransactionIcon(analysis.TransactionType type) {
    switch (type) {
      case analysis.TransactionType.signup:
        return Icons.person_add;
      case analysis.TransactionType.draft:
        return Icons.sports_soccer;
      case analysis.TransactionType.referral:
        return Icons.share;
      case analysis.TransactionType.prediction:
        return Icons.psychology;
      case analysis.TransactionType.teamPerformance:
        return Icons.trending_up;
      case analysis.TransactionType.other:
        return Icons.more_horiz;
    }
  }

  String getRankSuffix(int rank) {
    if (rank >= 11 && rank <= 13) return 'th';
    switch (rank % 10) {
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

  String getPercentileText(double percentile) {
    if (percentile >= 90) return 'Top 10%';
    if (percentile >= 75) return 'Top 25%';
    if (percentile >= 50) return 'Above Average';
    if (percentile >= 25) return 'Below Average';
    return 'Bottom 25%';
  }
}
