import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

/// Service to handle network connectivity with stability checks.
/// Prevents "flapping" usage by debouncing temporary disconnects.
class NetworkService extends GetxService {
  final Connectivity _connectivity = Connectivity();

  /// Real-time raw connection status (changes instantly)
  final RxBool isConnected = true.obs;

  /// Stable connection status (debounced)
  /// Only goes false if disconnected for more than [stabilityDuration]
  final RxBool isStable = true.obs;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _stabilityTimer;

  // Duration to wait before declaring connection "unstable/offline"
  // This prevents brief network switches (WiFi -> Data) from triggering offline logic
  static const Duration stabilityDuration = Duration(seconds: 3);

  @override
  void onInit() {
    super.onInit();
    _initConnectivityListeners();
    _performInitialConnectivityCheck();
  }

  @override
  void onClose() {
    _connectivitySubscription?.cancel();
    _stabilityTimer?.cancel();
    super.onClose();
  }

  void _initConnectivityListeners() {
    // Note: connectivity_plus v6 emits List<ConnectivityResult>
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      results,
    ) {
      _handleConnectivityChange(results);
    });
  }

  Future<void> _performInitialConnectivityCheck() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _handleConnectivityChange(results);
    } catch (e) {
      debugPrint('[NetworkService] Initial check failed: $e');
      // Assume offline if check fails initially
      _updateStatus(false);
    }
  }

  void _handleConnectivityChange(List<ConnectivityResult> results) {
    // If ANY result is not 'none', we are technically connected
    bool hasConnection =
        !results.contains(ConnectivityResult.none) && results.isNotEmpty;

    // For mobile/desktop, we might want to double-check with a ping if it says connected
    // But for "flapping" prevention, relying on network interface is usually enough first step
    _updateStatus(hasConnection);
  }

  void _updateStatus(bool isNowConnected) {
    if (isConnected.value == isNowConnected) return;

    print('[NetworkService] Connection state changed: $isNowConnected');
    isConnected.value = isNowConnected;

    if (isNowConnected) {
      // If we are back online, cancel any pending "offline" timer and mark stable immediately
      _stabilityTimer?.cancel();
      isStable.value = true;
      print('[NetworkService] Connection RESTORED (Stable: true)');
    } else {
      // If we went offline, start a timer. Only mark isStable=false if it STAYS offline.
      _stabilityTimer?.cancel();
      print(
        '[NetworkService] Connection LOST. Waiting ${stabilityDuration.inSeconds}s for stability...',
      );

      _stabilityTimer = Timer(stabilityDuration, () {
        if (!isConnected.value) {
          isStable.value = false;
          print('[NetworkService] Connection CONFIRMED LOST (Stable: false)');
        }
      });
    }
  }
}
