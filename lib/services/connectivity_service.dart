import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';

/// Service for checking internet connectivity and monitoring connection status
class ConnectivityService extends GetxController {
  final RxBool isConnected = true.obs;
  final RxBool isChecking = false.obs;

  Timer? _monitoringTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isMonitoring = false;
  final Connectivity _connectivity = Connectivity();
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  bool? _isSimulator;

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
        isConnected.value = true;
        return true;
      } else {
        // iOS Simulator Check: If we are on a simulator, don't be too strict with the ping
        // because simulators often have DNS/Proxy issues that make http.get fail.
        if (Platform.isIOS) {
          _isSimulator ??= !(await _deviceInfo.iosInfo).isPhysicalDevice;
          if (_isSimulator!) {
            final connectivityResults = await _connectivity.checkConnectivity();
            final hasNetwork = connectivityResults.any((r) => r != ConnectivityResult.none);
            if (hasNetwork) {
              isConnected.value = true;
              return true;
            }
          }
        }

        // On Mobile/Desktop, verify actual internet access with a ping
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
        } catch (e) {
          debugPrint('[ConnectivityService] Verification failed: $e');
          // If we are on iOS (even physical), and basic connectivity says we're good,
          // but the ping failed, we might be in a restrictive network. 
          // We'll return the basic connectivity status instead of a hard 'false'.
          final results = await _connectivity.checkConnectivity();
          final basicConnected = results.any((r) => r != ConnectivityResult.none);
          isConnected.value = basicConnected;
          return basicConnected;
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
