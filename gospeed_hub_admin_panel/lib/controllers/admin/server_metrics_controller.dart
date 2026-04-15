import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../models/admin/server_metric_model.dart';
import '../../services/admin/server_metrics_service.dart';

/// Controller for real-time server metrics monitoring
/// Polls backend API since metrics are stored in-memory only
class ServerMetricsController extends GetxController {
  final ServerMetricsService _metricsService = Get.find<ServerMetricsService>();
  
  // Observable data
  final RxList<ServerMetric> metricsHistory = <ServerMetric>[].obs;
  final Rx<ServerMetric?> currentMetric = Rx<ServerMetric?>(null);
  final Rx<ServerHealth?> serverHealth = Rx<ServerHealth?>(null);
  final RxBool isConnected = false.obs;
  final RxString lastUpdateTime = ''.obs;
  final RxBool isLoading = false.obs;
  
  // Timer for polling
  Timer? _metricsPollingTimer;
  
  // Configuration
  static const int maxHistorySize = 100; // Keep last 100 metrics
  static const Duration pollingInterval = Duration(seconds: 30); // Poll every 30 seconds (matches backend collection interval)
  
  @override
  void onInit() {
    super.onInit();
    // Load metrics immediately
    _loadMetricsFromBackend();
    // Start periodic polling
    _startPolling();
  }
  
  @override
  void onClose() {
    _metricsPollingTimer?.cancel();
    super.onClose();
  }
  
  /// Start periodic polling from backend API
  void _startPolling() {
    _metricsPollingTimer?.cancel();
    _metricsPollingTimer = Timer.periodic(pollingInterval, (_) {
      _loadMetricsFromBackend();
    });
    print('[INFO] ServerMetricsController: Started polling metrics every ${pollingInterval.inSeconds}s');
  }
  
  /// Load metrics from backend API
  Future<void> _loadMetricsFromBackend() async {
    try {
      isLoading.value = true;
      
      // Fetch current metric and health safely
      try {
        // Use individual try-catch to keep it robust and satisfy lints
        ServerMetric? metric;
        try {
          metric = await _metricsService.getCurrentMetrics();
        } catch (_) {
          metric = null;
        }

        List<ServerMetric> history;
        try {
          history = await _metricsService.getMetricsHistory(limit: maxHistorySize);
        } catch (_) {
          history = [];
        }

        ServerHealth? health;
        try {
          health = await _metricsService.getServerHealth();
        } catch (_) {
          health = null;
        }

        // Update observables if data exists
        if (metric != null) {
          currentMetric.value = metric;
        }
        
        if (history.isNotEmpty) {
          history.sort((a, b) => a.timestamp.compareTo(b.timestamp));
          metricsHistory.assignAll(history);
        }
        
        if (health != null) {
          serverHealth.value = health;
        }

        lastUpdateTime.value = DateTime.now().toIso8601String();
        isConnected.value = true;
      } catch (innerError) {
        print('[ERROR] ServerMetricsController: Internal processing error: $innerError');
        isConnected.value = false;
      }
    } catch (e) {
      print('[ERROR] ServerMetricsController: Error loading metrics: $e');
      isConnected.value = false;
    } finally {
      isLoading.value = false;
    }
  }
  
  /// Manual refresh
  Future<void> refresh() async {
    await _loadMetricsFromBackend();
  }
  
  /// Get health status color based on metric value
  static Color getHealthColor(double value, {bool isCpu = true}) {
    if (isCpu) {
      if (value < 50) return Colors.green;
      if (value < 80) return Colors.orange;
      return Colors.red;
    } else {
      // Memory
      if (value < 70) return Colors.green;
      if (value < 90) return Colors.orange;
      return Colors.red;
    }
  }
  
  /// Get health status text
  static String getHealthStatus(double value, {bool isCpu = true}) {
    if (isCpu) {
      if (value < 50) return 'Healthy';
      if (value < 80) return 'Warning';
      return 'Critical';
    } else {
      // Memory
      if (value < 70) return 'Healthy';
      if (value < 90) return 'Warning';
      return 'Critical';
    }
  }
}


