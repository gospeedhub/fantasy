import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';

/// Service for checking internet connectivity and monitoring connection status
class ConnectivityService extends GetxController {
  final RxBool isConnected = true.obs;
  final RxBool isChecking = false.obs;

  Timer? _monitoringTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isMonitoring = false;
  final Connectivity _connectivity = Connectivity();

  @override
  void onInit() {
    super.onInit();
    checkConnectivity();
  }

  @override
  void onClose() {
    stopMonitoring();
    super.onClose();
  }

  /// Check if device has internet connectivity
  /// Returns true if connected, false otherwise
  Future<bool> checkConnectivity() async {
    isChecking.value = true;
    try {
      // 1. Try checking network interface status first
      // Note: connectivity_plus v6+ returns List<ConnectivityResult>
      List<ConnectivityResult> result = [ConnectivityResult.none];

      try {
        result = await _connectivity.checkConnectivity();

        // If plugin check succeeded and says we have NO connection, return false immediately.
        // We only trust the negative result here. Positive result still needs verification on native.
        if (result.contains(ConnectivityResult.none) && result.length == 1) {
          isConnected.value = false;
          return false;
        }
      } catch (e) {
        // Fallback if plugin fails (e.g. MissingPluginException on hot restart, or inconsistent platform channel)
        debugPrint(
          '[ConnectivityService] Plugin check failed: $e. Proceeding to fallback verification.',
        );
        // We don't return false here; we assume "maybe connected" and let the ping/web-logic verify.
      }

      // 2. Platform-specific verification
      if (kIsWeb) {
        // On Web, HTTP requests to google.com fail due to CORS.
        // If the plugin passed or failed, we default to trusting the browser/assuming true
        // because we can't do a real ping reliably without CORS issues.
        isConnected.value = true;
        return true;
      } else {
        // On Mobile/Desktop, verify actual internet access with a ping
        // This detects cases where WiFi is on but has no internet (captive portals etc),
        // AND it serves as the fallback if the plugin failed.
        try {
          final response = await http
              .get(Uri.parse('https://www.google.com'))
              .timeout(
                const Duration(seconds: 5),
                onTimeout: () {
                  throw TimeoutException('Connection timeout');
                },
              );

          final connected = response.statusCode == 200;
          isConnected.value = connected;
          return connected;
        } catch (_) {
          // Verification failed (timeout or error) -> Offline
          isConnected.value = false;
          return false;
        }
      }
    } catch (e) {
      print('[ConnectivityService] Connection check failed: $e');
      isConnected.value = false;
      return false;
    } finally {
      isChecking.value = false;
    }
  }

  /// Start monitoring connectivity status periodically
  void startMonitoring({
    Duration interval = const Duration(seconds: 5),
    void Function(bool isConnected)? onConnectivityChanged,
  }) {
    if (_isMonitoring) stopMonitoring();

    _isMonitoring = true;
    _monitoringTimer = Timer.periodic(interval, (timer) async {
      final previousStatus = isConnected.value;
      final currentStatus = await checkConnectivity();

      if (previousStatus != currentStatus && onConnectivityChanged != null) {
        onConnectivityChanged(currentStatus);
      }
    });

    // Also listen to connectivity stream for immediate updates
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      results,
    ) {
      // Trigger a check when network interface changes
      checkConnectivity().then((status) {
        if (onConnectivityChanged != null) {
          onConnectivityChanged(status);
        }
      });
    });
  }

  void stopMonitoring() {
    _monitoringTimer?.cancel();
    _monitoringTimer = null;
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _isMonitoring = false;
  }

  bool get isMonitoring => _isMonitoring;
}
