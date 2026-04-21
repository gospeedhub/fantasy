import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../models/admin/server_metric_model.dart';
import '../../services/admin/server_metrics_service.dart';
import '../../services/toast_service.dart';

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
  final RxBool isStale = false.obs;
  final RxString errorMessage = ''.obs;
  final RxBool hasError = false.obs;
  
  // Timer for polling
  Timer? _metricsPollingTimer;
  Timer? _stalenessTimer;
  DateTime? _lastAutoTriggerTime;
  final RxBool isRefreshing = false.obs;
  
  // Configuration
  static const int maxHistorySize = 100; // Keep last 100 metrics
  static const Duration pollingInterval = Duration(seconds: 30); // Poll every 30 seconds
  static const Duration staleThreshold = Duration(minutes: 10); // Mark as stale after 10 mins without update
  static const Duration autoTriggerThreshold = Duration(minutes: 7); // Pre-emptively refresh at 7 mins
  static const Duration triggerThrottle = Duration(minutes: 5); // Don't auto-trigger more than once every 5 mins
  
  @override
  void onInit() {
    super.onInit();
    // Load metrics immediately
    _loadMetricsFromBackend();
    // Start periodic polling
    _startPolling();
    // Start staleness checker
    _startStalenessChecker();
  }
  
  @override
  void onClose() {
    _metricsPollingTimer?.cancel();
    _stalenessTimer?.cancel();
    super.onClose();
  }
  
  /// Check if data is stale based on last update time
  void _startStalenessChecker() {
    _stalenessTimer?.cancel();
    _stalenessTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _checkStaleness();
    });
  }

  void _checkStaleness() {
    if (lastUpdateTime.value.isEmpty) {
      isStale.value = false;
      return;
    }

    try {
      final lastUpdate = DateTime.parse(lastUpdateTime.value);
      final age = DateTime.now().difference(lastUpdate);
      
      // 1. Set UI stale flag (at 10 mins)
      isStale.value = age > staleThreshold;
      
      // 2. Pre-emptively trigger backend refresh (at 7 mins)
      if (age > autoTriggerThreshold) {
        _autoTriggerAggregation();
      }
    } catch (_) {
      isStale.value = false;
    }
  }

  /// Trigger background worker if not throttled
  Future<void> _autoTriggerAggregation() async {
    final now = DateTime.now();
    if (_lastAutoTriggerTime != null && 
        now.difference(_lastAutoTriggerTime!) < triggerThrottle) {
      return; // Throttled
    }

    _lastAutoTriggerTime = now;
    debugPrint('[HEALTH] Pre-emptive auto-triggering background aggregation...');
    try {
      await _metricsService.triggerManualAggregation();
    } catch (e) {
      debugPrint('[ERROR] Auto-trigger failed: $e');
    }
  }

  /// Manually force a backend refresh
  Future<void> manualRefreshVitals() async {
    if (isRefreshing.value) return;
    
    try {
      isRefreshing.value = true;
      _lastAutoTriggerTime = DateTime.now(); // Reset throttle
      await _metricsService.triggerManualAggregation();
      
      // Give the backend a few seconds to run before polling
      await Future.delayed(const Duration(seconds: 3));
      await _loadMetricsFromBackend();
      
      ToastService.showSuccess('System health refresh initiated');
    } catch (e) {
      ToastService.showError('Failed to trigger refresh');
    } finally {
      isRefreshing.value = false;
    }
  }

  /// Start periodic polling from backend API
  void _startPolling() {
    _metricsPollingTimer?.cancel();
    _metricsPollingTimer = Timer.periodic(pollingInterval, (_) {
      _loadMetricsFromBackend();
    });
  }
  
  /// Load metrics from backend API
  Future<void> _loadMetricsFromBackend() async {
    try {
      isLoading.value = true;
      hasError.value = false;
      errorMessage.value = '';
      
      // Fetch current metric safely
      ServerMetric? metric;
      try {
        metric = await _metricsService.getCurrentMetrics();
      } catch (e) {
        debugPrint('[ERROR] ServerMetricsController: Failed to fetch current metrics: $e');
        metric = null;
      }

      // Fetch history safely
      List<ServerMetric> history = [];
      try {
        history = await _metricsService.getMetricsHistory(limit: maxHistorySize);
      } catch (e) {
        debugPrint('[ERROR] ServerMetricsController: Failed to fetch history: $e');
      }

      // Fetch health safely
      ServerHealth? health;
      try {
        health = await _metricsService.getServerHealth();
      } catch (e) {
        debugPrint('[ERROR] ServerMetricsController: Failed to fetch health: $e');
        health = null;
      }

      // Update current metric
      if (metric != null) {
        currentMetric.value = metric;
        lastUpdateTime.value = metric.timestamp.toIso8601String();
      }

      // Update history
      if (history.isNotEmpty) {
        history.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        metricsHistory.assignAll(history);
      }

      // Update health
      if (health != null) {
        serverHealth.value = health;
      }

      // Update status flags
      isConnected.value = (metric != null || history.isNotEmpty);
      _checkStaleness();

    } catch (e) {
      debugPrint('[ERROR] ServerMetricsController: Critical error loading metrics: $e');
      errorMessage.value = e.toString();
      hasError.value = true;
      isConnected.value = false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Manually refresh metrics
  Future<void> refreshMetrics() async {
    await _loadMetricsFromBackend();
  }
  
  /// Manual refresh
  Future<void> refresh() async {
    await _loadMetricsFromBackend();
  }
  
  /// Get health status color based on metric value
  static Color getHealthColor(double value, {bool isCpu = true}) {
    if (isCpu) {
      // Latency (ms)
      if (value < 1000) return Colors.green;
      if (value < 2000) return Colors.blue; // Congested/Slow
      if (value < 4000) return Colors.orange; // Degraded
      return Colors.red; // Unstable
    } else {
      // Error Rate (%)
      if (value < 1.0) return Colors.green;
      if (value < 3.0) return Colors.orange;
      return Colors.red;
    }
  }
  
  /// Get health status text
  static String getHealthStatus(double value, {bool isCpu = true}) {
    if (isCpu) {
      if (value < 1000) return 'Optimal';
      if (value < 2000) return 'Congested';
      if (value < 4000) return 'Degraded';
      return 'Unstable';
    } else {
      // Error Rate
      if (value < 1.0) return 'Optimal';
      if (value < 3.0) return 'Warning';
      return 'Unstable';
    }
  }
}


