import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../models/points_analysis_model.dart' as analysis;
import '../models/user_model.dart';
import '../models/unified_points_model.dart';
import '../constants/firestore_collections.dart';
import 'unified_points_service.dart';
import 'gameweek_firestore_service.dart';

/// Comprehensive service for points analysis with Firebase integration
/// Enforces Ultimate SSOT:
/// - Summary, Breakdown, and Weekly Performance -> userPoints doc
/// - Audit Trail -> userPointsTransactions collection
class PointsAnalysisService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  UnifiedPointsService? _unifiedPointsService;
  GameweekFirestoreService? _gameweekService;

  String? get currentUserId => _auth.currentUser?.uid;

  @override
  void onInit() {
    super.onInit();
    try {
      _unifiedPointsService = Get.find<UnifiedPointsService>();
    } catch (_) {}
    try {
      _gameweekService = Get.find<GameweekFirestoreService>();
    } catch (_) {}
  }

  /// Calculates statistics for performance chart
  static Map<String, dynamic> calculatePerformanceStats(
    List<analysis.WeeklyPerformance> performance,
  ) {
    if (performance.isEmpty) {
      return {
        'totalWeeks': 0,
        'averagePoints': 0.0,
        'bestWeek': 0,
        'worstWeek': 0,
      };
    }
    final totalWeeks = performance.length;
    final totalPoints = performance.fold(0, (sum, week) => sum + week.points);
    final bestWeek = getBestWeekPoints(performance);
    final worstWeek = getWorstWeekPoints(performance);

    return {
      'totalWeeks': totalWeeks,
      'averagePoints': totalPoints / totalWeeks,
      'bestWeek': bestWeek,
      'worstWeek': worstWeek,
    };
  }

  /// Calculates weekly average points
  static double calculateWeeklyAverage(
    List<analysis.WeeklyPerformance> performance,
  ) {
    if (performance.isEmpty) return 0.0;
    final totalPoints = performance.fold(0, (sum, week) => sum + week.points);
    return totalPoints / performance.length;
  }

  /// Gets the best week points
  static int getBestWeekPoints(List<analysis.WeeklyPerformance> performance) {
    if (performance.isEmpty) return 0;
    return performance.map((w) => w.points).reduce((a, b) => a > b ? a : b);
  }

  /// Gets the worst week points
  static int getWorstWeekPoints(List<analysis.WeeklyPerformance> performance) {
    if (performance.isEmpty) return 0;
    return performance.map((w) => w.points).reduce((a, b) => a < b ? a : b);
  }

  /// Formats readable dates
  static String formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    if (difference.inDays == 0) return 'Today';
    if (difference.inDays == 1) return 'Yesterday';
    if (difference.inDays < 7) return '${difference.inDays} days ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  /// Get comprehensive points analysis using Distributed SSOT (One-time fetch)
  Future<analysis.PointsAnalysisModel?> getUnifiedPointsAnalysis() async {
    try {
      if (_unifiedPointsService == null) return null;
      final userPoints = _unifiedPointsService!.currentUserPoints.value;
      if (userPoints == null) return null;
      return await _convertToAnalysisModel(userPoints);
    } catch (e) {
      debugPrint(
        '[ERROR] PointsAnalysisService: Failed to gather distributed SSOT: $e',
      );
      return null;
    }
  }

  /// Get real-time unified points analysis stream
  /// Reacts to changes in points, transactions, and rankings
  Stream<analysis.PointsAnalysisModel?> getUnifiedPointsAnalysisStream() {
    if (_unifiedPointsService == null) {
      return Stream.value(null);
    }

    // Capture initial values and setup listeners
    // We use a StreamController to merge updates from different sources
    final controller = StreamController<analysis.PointsAnalysisModel?>();

    void update() async {
      if (controller.isClosed) return;
      final userPoints = _unifiedPointsService!.currentUserPoints.value;
      if (userPoints == null) {
        controller.add(null);
        return;
      }
      final model = await _convertToAnalysisModel(userPoints);
      if (!controller.isClosed) {
        controller.add(model);
      }
    }

    // Initial update
    update();

    // Listen to all relevant sources
    final subPoints = _unifiedPointsService!.currentUserPoints.stream.listen(
      (_) => update(),
    );
    final subTransactions = _unifiedPointsService!.userTransactions.stream
        .listen((_) => update());
    final subRankings = _unifiedPointsService!.seasonalRankings.stream.listen(
      (_) => update(),
    );

    controller.onCancel = () {
      subPoints.cancel();
      subTransactions.cancel();
      subRankings.cancel();
      controller.close();
    };

    return controller.stream;
  }

  /// Helper to convert UnifiedUserPoints to Analysis model
  Future<analysis.PointsAnalysisModel> _convertToAnalysisModel(
    UnifiedUserPoints userPoints,
  ) async {
    // 1. Source Weekly Performance from UNIFIED document (gameweekBreakdown)
    final weeklyPerformance = userPoints.gameweekBreakdown.entries.map((entry) {
      final gameweek = int.tryParse(entry.key) ?? 0;
      final data = entry.value;
      return analysis.WeeklyPerformance(
        gameweek: gameweek,
        points: data.points,
        rank: data.rank ?? 0,
        averagePoints: 0.0,
        totalUsers: 0,
      );
    }).toList();

    weeklyPerformance.sort((a, b) => a.gameweek.compareTo(b.gameweek));

    // 2. Source Transactions from UNIFIED AUDIT collection
    final transactions = <analysis.PointsTransaction>[];
    int runningTotal = 0;
    final sortedTx = List<UnifiedPointsTransaction>.from(
      _unifiedPointsService!.userTransactions,
    );
    sortedTx.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    for (final tx in sortedTx) {
      runningTotal += tx.points;
      transactions.add(
        analysis.PointsTransaction(
          id: tx.id,
          date: tx.createdAt,
          type: _convertTransactionType(tx.source),
          points: tx.points,
          description: tx.metadata['description'] ?? '${tx.source} points',
          runningTotal: runningTotal,
          metadata: tx.metadata,
        ),
      );
    }

    // 3. Source Aggregates from UNIFIED SNAPSHOT
    double percentile = userPoints.percentile;
    final comparison = analysis.PointsComparison(
      userRank: userPoints.rank,
      totalUsers: userPoints.rank > 0
          ? (userPoints.rank / (percentile / 100 + 0.0001)).round()
          : 100,
      percentile: percentile,
    );

    final breakdown = analysis.PointsBreakdown(
      teamPoints: userPoints.breakdown.teamPerformance,
      signupBonus: userPoints.breakdown.signupBonus,
      draftBonus: userPoints.breakdown.draftBonus,
      referralPoints: userPoints.breakdown.referralPoints,
      predictionPoints: userPoints.breakdown.predictionPoints,
      otherPoints: 0,
    );

    return analysis.PointsAnalysisModel(
      totalPoints: userPoints.totalPoints,
      breakdown: breakdown,
      transactions: transactions.reversed.toList(),
      weeklyPerformance: weeklyPerformance,
      insights: _calculateInsights(
        breakdown,
        weeklyPerformance,
        userPoints.rank,
      ),
      comparison: comparison,
      currentGameweek: _gameweekService?.currentGameweek ?? 1,
    );
  }


  List<analysis.InsightItem> _calculateInsights(
    analysis.PointsBreakdown breakdown,
    List<analysis.WeeklyPerformance> performance,
    int currentRank,
  ) {
    final insights = <analysis.InsightItem>[];

    // 1. Primary Source Insight
    final sources = {
      'Team Performance': breakdown.teamPoints,
      'Signup Bonus': breakdown.signupBonus,
      'Draft Bonus': breakdown.draftBonus,
      'Referral Points': breakdown.referralPoints,
      'Prediction Points': breakdown.predictionPoints,
    };

    final primaryEntry = sources.entries.reduce(
      (a, b) => a.value > b.value ? a : b,
    );
    if (primaryEntry.value > 0) {
      insights.add(
        analysis.InsightItem(
          title: 'Primary Source',
          value: primaryEntry.key,
          description:
              'Most of your points come from ${primaryEntry.key.toLowerCase()}',
          icon: _getIconForSource(primaryEntry.key),
          color: _getColorForSource(primaryEntry.key),
        ),
      );
    }

    // 2. Consistency Insight
    if (performance.length >= 2) {
      final points = performance.map((w) => w.points).toList();
      final avg = points.reduce((a, b) => a + b) / points.length;
      final avgOfSquares =
          points.map((p) => p * p).reduce((a, b) => a + b) / points.length;
      final variance = avgOfSquares - (avg * avg); 
     
      String consistencyValue = 'Steady';
      String consistencyDesc = 'Your weekly performance is consistent';
      if (variance > 400) {
        // arbitrary threshold for high volatility
        consistencyValue = 'Streaky';
        consistencyDesc = 'Your score varies significantly between weeks';
      } else if (variance < 100) {
        consistencyValue = 'Highly Consistent';
        consistencyDesc = 'You maintain a very stable scoring pattern';
      }

      insights.add(
        analysis.InsightItem(
          title: 'Consistency',
          value: consistencyValue,
          description: consistencyDesc,
          icon: 'trending_up',
          color: 'green',
        ),
      );
    }

    // 3. Ranking Trend Insight
    if (performance.length >= 2) {
      final lastWeekRank = performance[performance.length - 2].rank;
      final thisWeekRank = performance[performance.length - 1].rank;


      if (lastWeekRank > 0 && thisWeekRank > 0) {
        String trendValue = 'Stable';
        String trendDesc = 'Your ranking position is holding steady';
        String icon = 'horizontal_rule';
        String color = 'blue';

        if (thisWeekRank < lastWeekRank) {
          trendValue = 'Improving';
          trendDesc =
              'You have climbed ${lastWeekRank - thisWeekRank} spots since last week';
          icon = 'chart_line_up';
          color = 'orange';
        } else if (thisWeekRank > lastWeekRank) {
          trendValue = 'Declining';
          trendDesc =
              'Your rank has slipped by ${thisWeekRank - lastWeekRank} positions compared to last week';
          icon = 'chart_line_down';
          color = 'red';
        }

        insights.add(
          analysis.InsightItem(
            title: 'Ranking Trend',
            value: trendValue,
            description: trendDesc,
            icon: icon,
            color: color,
          ),
        );
      }
    }

    // Fallback if no insights generated
    if (insights.isEmpty) {
      insights.add(
        analysis.InsightItem(
          title: 'Engagement',
          value: 'New Player',
          description: 'Keep participating to see more trend insights',
          icon: 'stars',
          color: 'blue',
        ),
      );
    }

    return insights;
  }

  String _getIconForSource(String source) {
    if (source == 'Team Performance') return 'sports_soccer';
    if (source == 'Signup Bonus') return 'card_giftcard';
    if (source == 'Draft Bonus') return 'edit';
    if (source == 'Referral Points') return 'share';
    if (source == 'Prediction Points') return 'psychology';
    return 'info';
  }

  String _getColorForSource(String source) {
    if (source == 'Team Performance') return 'blue';
    if (source == 'Signup Bonus') return 'green';
    if (source == 'Draft Bonus') return 'orange';
    if (source == 'Referral Points') return 'purple';
    if (source == 'Prediction Points') return 'red';
    return 'grey';
  }

  analysis.TransactionType _convertTransactionType(String source) {
    if (source.contains('signup')) return analysis.TransactionType.signup;
    if (source.contains('draft')) return analysis.TransactionType.draft;
    if (source.contains('referral')) return analysis.TransactionType.referral;
    if (source.contains('prediction'))
      return analysis.TransactionType.prediction;
    if (source.contains('team'))
      return analysis.TransactionType.teamPerformance;
    return analysis.TransactionType.other;
  }
}
