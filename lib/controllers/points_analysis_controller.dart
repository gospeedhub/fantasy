import 'package:get/get.dart';
import 'package:flutter/material.dart';
import '../models/points_analysis_model.dart' as analysis;
import '../services/auth_service.dart';
import '../services/points_analysis_service.dart';
import 'dart:async';

/// Controller for Points Analysis screen
/// Refactored for Distributed SSOT:
/// - Summary, Breakdown, and Weekly Performance -> userPoints doc
/// - Audit Trail -> userPointsTransactions collection
class PointsAnalysisController extends GetxController {
  final AuthService _authService = Get.find<AuthService>();
  PointsAnalysisService? _pointsService;
  StreamSubscription? _pointsSubscription;

  // Observable state
  final Rx<analysis.PointsAnalysisModel?> pointsAnalysis =
      Rx<analysis.PointsAnalysisModel?>(null);
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxInt selectedTabIndex = 0.obs;

  @override
  void onInit() {
    super.onInit();
    _initializeService();
    _setupPointsStream();
  }

  @override
  void onClose() {
    _pointsSubscription?.cancel();
    super.onClose();
  }

  void _initializeService() {
    try {
      _pointsService = Get.put(PointsAnalysisService());
    } catch (_) {
      try {
        _pointsService = Get.find<PointsAnalysisService>();
      } catch (_) {
        debugPrint('[ERROR] PointsAnalysisController: Could not find PointsAnalysisService');
      }
    }
  }

  /// Sets up real-time stream listener for ultimate consistency
  void _setupPointsStream() {
    if (_pointsService == null) {
      errorMessage.value = 'Service not initialized';
      return;
    }

    // Cancel existing subscription if any to prevent memory leaks and multiple listeners
    _pointsSubscription?.cancel();

    isLoading.value = true;
    _pointsSubscription = _pointsService!.getUnifiedPointsAnalysisStream().listen(
      (analysisData) {
        if (analysisData != null) {
          pointsAnalysis.value = analysisData;
          debugPrint('[SUCCESS] PointsAnalysisController: Stream received data. Weeks: ${analysisData.weeklyPerformance.length}');
          errorMessage.value = '';
        }
        isLoading.value = false;
      },
      onError: (error) {
        debugPrint('[ERROR] PointsAnalysisController Stream: $error');
        errorMessage.value = 'Failed to sync points data: $error';
        isLoading.value = false;
      },
    );
  }

  /// Manual load/refresh manually triggers a stream re-setup if needed
  Future<void> loadPointsAnalysis() async {
    _setupPointsStream();
  }

  void changeTab(int index) {
    selectedTabIndex.value = index;
  }

  Future<void> refreshData() async {
    _setupPointsStream();
  }

  // Helper methods for UI (Formatting consistency)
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
