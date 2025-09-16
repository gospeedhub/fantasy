import 'package:get/get.dart';
import 'package:flutter/material.dart';
import '../models/points_analysis_model.dart' as analysis;
import '../services/auth_service.dart';
// import '../services/api_service.dart'; // TODO: Use for real API calls
import '../controllers/points_controller.dart';
import '../controllers/drafting_points_controller.dart';
import '../controllers/referral_controller.dart';

class PointsAnalysisController extends GetxController {
  final AuthService _authService = Get.find<AuthService>();
  // final ApiService _apiService = Get.find<ApiService>(); // TODO: Use for real API calls
  
  // Observable state
  final Rx<analysis.PointsAnalysisModel?> pointsAnalysis = Rx<analysis.PointsAnalysisModel?>(null);
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxInt selectedTabIndex = 0.obs;

  // Controllers for data sources
  PointsController? _pointsController;
  DraftingPointsController? _draftingController;
  ReferralController? _referralController;

  @override
  void onInit() {
    super.onInit();
    _initializeControllers();
    loadPointsAnalysis();
  }

  void _initializeControllers() {
    try {
      _pointsController = Get.find<PointsController>();
    } catch (e) {
      debugPrint('PointsController not found: $e');
    }

    try {
      _draftingController = Get.find<DraftingPointsController>();
    } catch (e) {
      debugPrint('DraftingPointsController not found: $e');
    }

    try {
      _referralController = Get.find<ReferralController>();
    } catch (e) {
      debugPrint('ReferralController not found: $e');
    }
  }

  Future<void> loadPointsAnalysis() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      // Get current user
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Fetch data from multiple sources
      final analysis = await _fetchPointsAnalysis(user.uid);
      pointsAnalysis.value = analysis;

    } catch (e) {
      errorMessage.value = 'Failed to load points analysis: ${e.toString()}';
      debugPrint('Error loading points analysis: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<analysis.PointsAnalysisModel> _fetchPointsAnalysis(String userId) async {
    // Get points breakdown from various controllers
    final breakdown = _getPointsBreakdown();
    
    // Generate mock transaction history (replace with real API calls)
    final transactions = _generateMockTransactions(breakdown);
    
    // Generate mock weekly performance (replace with real API calls)
    final weeklyPerformance = _generateMockWeeklyPerformance();
    
    // Generate mock comparison data (replace with real API calls)
    final comparison = _generateMockComparison();

    return analysis.PointsAnalysisModel(
      totalPoints: breakdown.total,
      breakdown: breakdown,
      transactions: transactions,
      weeklyPerformance: weeklyPerformance,
      comparison: comparison,
    );
  }

  analysis.PointsBreakdown _getPointsBreakdown() {
    int teamPoints = 0;
    int signupBonus = 0;
    int draftBonus = 0;
    int referralPoints = 0;
    int predictionPoints = 0;
    int otherPoints = 0;

    // Get team points from PointsController
    if (_pointsController != null) {
      teamPoints = _pointsController!.totalPoints.value;
    }

    // Get drafting points
    if (_draftingController != null) {
      signupBonus = _draftingController!.signupBonus.value;
      draftBonus = _draftingController!.draftBonus.value;
    }

    // Get referral points
    if (_referralController != null) {
      final stats = _referralController!.stats.value;
      referralPoints = stats?.totalPoints ?? 0;
    }

    // TODO: Get prediction points from PredictionController
    // TODO: Get other points from other sources

    return analysis.PointsBreakdown(
      teamPoints: teamPoints,
      signupBonus: signupBonus,
      draftBonus: draftBonus,
      referralPoints: referralPoints,
      predictionPoints: predictionPoints,
      otherPoints: otherPoints,
    );
  }

  List<analysis.PointsTransaction> _generateMockTransactions(analysis.PointsBreakdown breakdown) {
    final transactions = <analysis.PointsTransaction>[];
    int runningTotal = 0;

    // Add signup bonus transaction
    if (breakdown.signupBonus > 0) {
      runningTotal += breakdown.signupBonus;
      transactions.add(analysis.PointsTransaction(
        id: 'signup_${DateTime.now().millisecondsSinceEpoch}',
        date: DateTime.now().subtract(const Duration(days: 30)),
        type: analysis.TransactionType.signup,
        points: breakdown.signupBonus,
        description: 'Welcome bonus for joining Fantasy League',
        runningTotal: runningTotal,
      ));
    }

    // Add draft bonus transaction
    if (breakdown.draftBonus > 0) {
      runningTotal += breakdown.draftBonus;
      transactions.add(analysis.PointsTransaction(
        id: 'draft_${DateTime.now().millisecondsSinceEpoch}',
        date: DateTime.now().subtract(const Duration(days: 25)),
        type: analysis.TransactionType.draft,
        points: breakdown.draftBonus,
        description: 'Bonus for completing team draft',
        runningTotal: runningTotal,
      ));
    }

    // Add referral transactions
    if (breakdown.referralPoints > 0) {
      runningTotal += breakdown.referralPoints;
      transactions.add(analysis.PointsTransaction(
        id: 'referral_${DateTime.now().millisecondsSinceEpoch}',
        date: DateTime.now().subtract(const Duration(days: 20)),
        type: analysis.TransactionType.referral,
        points: breakdown.referralPoints,
        description: 'Points earned from successful referrals',
        runningTotal: runningTotal,
      ));
    }

    // Add team performance transactions (mock data)
    if (breakdown.teamPoints > 0) {
      // Simulate weekly team performance
      final weeklyPoints = breakdown.teamPoints ~/ 5; // Assume 5 weeks
      for (int week = 1; week <= 5; week++) {
        runningTotal += weeklyPoints;
        transactions.add(analysis.PointsTransaction(
          id: 'team_week_$week',
          date: DateTime.now().subtract(Duration(days: (5 - week) * 7)),
          type: analysis.TransactionType.teamPerformance,
          points: weeklyPoints,
          description: 'Gameweek $week team performance',
          runningTotal: runningTotal,
          metadata: {'gameweek': week},
        ));
      }
    }

    // Sort transactions by date (newest first)
    transactions.sort((a, b) => b.date.compareTo(a.date));

    return transactions;
  }

  List<analysis.WeeklyPerformance> _generateMockWeeklyPerformance() {
    final performance = <analysis.WeeklyPerformance>[];
    
    // Generate mock data for 5 gameweeks
    for (int week = 1; week <= 5; week++) {
      performance.add(analysis.WeeklyPerformance(
        gameweek: week,
        points: 45 + (week * 5), // Increasing performance
        rank: 10 - week, // Improving rank
        averagePoints: 35.0 + (week * 2),
        totalUsers: 150,
      ));
    }

    return performance;
  }

  analysis.PointsComparison _generateMockComparison() {
    return analysis.PointsComparison(
      userRank: 25,
      totalUsers: 150,
      percentile: 83.3, // Top 17%
      pointsAboveAverage: 125,
      pointsBelowLeader: 200,
    );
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

  String getRankSuffix(int rank) {
    if (rank >= 11 && rank <= 13) return 'th';
    switch (rank % 10) {
      case 1: return 'st';
      case 2: return 'nd';
      case 3: return 'rd';
      default: return 'th';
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