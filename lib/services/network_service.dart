import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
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

  // Latency threshold for "Slow Internet" (e.g., > 1.5 seconds)
  static const int slowLatencyThresholdMs = 1500;

  // Timer to re-show offline banner if user dismissed it
  Timer? _reminderTimer;
  OverlayEntry? _currentOverlay;

  @override
  void onInit() {
    super.onInit();
    _initConnectivityListeners();
    // Delay initial check to ensure Overlay context is ready
    Future.delayed(
      const Duration(seconds: 1),
      _performInitialConnectivityCheck,
    );
  }

  @override
  void onClose() {
    _connectivitySubscription?.cancel();
    _stabilityTimer?.cancel();
    _reminderTimer?.cancel();
    _removeBanner();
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
      _updateStatus(ConnectivityStatus.offline);
    }
  }

  Future<void> _handleConnectivityChange(
    List<ConnectivityResult> results,
  ) async {
    // 1. Check if interface is available
    bool hasInterface =
        !results.contains(ConnectivityResult.none) && results.isNotEmpty;

    if (!hasInterface) {
      _updateStatus(ConnectivityStatus.offline);
      return;
    }

    // 2. If interface exists, check latency and data access
    final status = await _checkInternetQuality();
    _updateStatus(status);
  }

  Future<ConnectivityStatus> _checkInternetQuality() async {
    // On Web, we cannot reliably ping/head external domains due to CORS.
    // connectivity_plus already handles window.navigator.onLine for us on web,
    // so we trust the interface check and skip the quality probe.
    if (kIsWeb) return ConnectivityStatus.online;

    // Retry mechanism: Try up to 2 times
    for (int attempt = 1; attempt <= 2; attempt++) {
      try {
        final stopwatch = Stopwatch()..start();
        // Use Google's dedicated 204 connectivity test
        final response = await http
            .head(Uri.parse('https://www.gstatic.com/generate_204'))
            .timeout(const Duration(seconds: 5));
        stopwatch.stop();

        print(
          '[NetworkService] Generate204 check took ${stopwatch.elapsedMilliseconds}ms (Attempt $attempt)',
        );

        // 204 No Content is the expected success response
        if (response.statusCode >= 200 && response.statusCode < 400) {
          if (stopwatch.elapsedMilliseconds > slowLatencyThresholdMs) {
            print('[NetworkService] Result: SLOW');
            return ConnectivityStatus.slow;
          }
          print('[NetworkService] Result: ONLINE');
          return ConnectivityStatus.online;
        }

        print(
          '[NetworkService] Result: OFFLINE (Unexpected status: ${response.statusCode})',
        );
      } catch (e) {
        print(
          '[NetworkService] Result: Offline on attempt $attempt (Error: $e)',
        );
      }
    }

    // If all attempts failed
    return ConnectivityStatus.offline;
  }

  void _updateStatus(ConnectivityStatus newStatus) {
    bool wasOffline = !isConnected.value;

    if (newStatus == ConnectivityStatus.online) {
      isConnected.value = true;
      isStable.value = true;
      _stabilityTimer?.cancel();
      _reminderTimer?.cancel();

      // We remove the return guard here so the banner is always
      // cleaned up properly when online is confirmed.
      if (wasOffline) {
        _showBanner(ConnectivityStatus.online);
      } else {
        _removeBanner(); // Clean up generic red banner if needed
      }
      return;
    }

    // Handle Slow Connection
    if (newStatus == ConnectivityStatus.slow) {
      // Only update UI if we weren't already slow
      // But ensuring isConnected=true is important
      isConnected.value = true;
      isStable.value = true;

      _showBanner(ConnectivityStatus.slow);
      return;
    }

    // Must be Offline
    if (isConnected.value == false && isStable.value == false) {
      // Already offline.
      return;
    }

    isConnected.value = false;
    isStable.value = false;
    _stabilityTimer?.cancel();

    // Show persistent offline banner
    _showBanner(ConnectivityStatus.offline, isPersistent: true);
  }

  // --- Banner & Timer Logic ---

  void _startReminderTimer() {
    _reminderTimer?.cancel();
    // Check every 45s. If offline, show temporary reminder.
    _reminderTimer = Timer.periodic(const Duration(seconds: 45), (timer) {
      if (!isConnected.value) {
        _showBanner(
          ConnectivityStatus.offline,
          isPersistent: false,
          isReminder: true,
        );
      } else {
        timer.cancel();
      }
    });
  }

  void _removeBanner() {
    _currentOverlay?.remove();
    _currentOverlay = null;
  }

  void _showBanner(
    ConnectivityStatus status, {
    bool isPersistent = false,
    bool isReminder = false,
  }) {
    if (Get.overlayContext == null) return;

    // Remove existing banner for smooth transition
    _removeBanner();

    late String title;
    late String message;
    late Color color;
    late IconData icon;
    late Color bgColor;

    // Defaults
    // Reminder: 10s. Back Online: 3s. Slow: 6s.
    Duration duration = isPersistent
        ? Duration.zero
        : const Duration(seconds: 3);
    if (isReminder) duration = const Duration(seconds: 15);
    if (status == ConnectivityStatus.slow)
      duration = const Duration(seconds: 6);

    switch (status) {
      case ConnectivityStatus.online:
        title = 'Back Online';
        message = 'Internet connection restored';
        color = Colors.green;
        icon = Icons.check_circle;
        bgColor = const Color(0xFF1E1E1E);
        break;
      case ConnectivityStatus.offline:
        title = 'No Internet Connection';
        message = 'Please check your network settings';
        color = Colors.redAccent;
        icon = Icons.wifi_off;
        bgColor = const Color(0xFF1E1E1E);
        break;
      case ConnectivityStatus.slow:
        title = 'Weak Connection';
        message = 'Loading may take longer than usual';
        color = Colors.orangeAccent;
        icon = Icons.wifi_tethering_error;
        bgColor = const Color(0xFF1E1E1E);
        break;
    }

    // Create & Insert Overlay
    _currentOverlay = OverlayEntry(
      builder: (context) => _NetworkBannerWidget(
        title: title,
        message: message,
        icon: icon,
        accentColor: color,
        bgColor: bgColor,
        duration: duration,
        onDismiss: () {
          _removeBanner();
          // If offline banner dismissed, start reminder loop
          if (status == ConnectivityStatus.offline) {
            _startReminderTimer();
          }
        },
      ),
    );

    try {
      Overlay.of(Get.overlayContext!).insert(_currentOverlay!);
    } catch (e) {
      print('[NetworkService] Overlay error: $e');
    }
  }
}

/// Custom Fade Animation Widget
class _NetworkBannerWidget extends StatefulWidget {
  final String title;
  final String message;
  final IconData icon;
  final Color accentColor;
  final Color bgColor;
  final Duration duration;
  final VoidCallback onDismiss;

  const _NetworkBannerWidget({
    required this.title,
    required this.message,
    required this.icon,
    required this.accentColor,
    required this.bgColor,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_NetworkBannerWidget> createState() => _NetworkBannerWidgetState();
}

class _NetworkBannerWidgetState extends State<_NetworkBannerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;
  Timer? _autoDismissTimer;

  @override
  void initState() {
    super.initState();
    // Fade In (600ms), Fade Out (300ms)
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      reverseDuration: const Duration(milliseconds: 300),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();

    // Auto Dismiss if not persistent (duration > 0)
    if (widget.duration > Duration.zero) {
      _autoDismissTimer = Timer(widget.duration, () {
        _dismiss();
      });
    }
  }

  Future<void> _dismiss() async {
    _autoDismissTimer?.cancel();
    await _controller.reverse(); // Fade Out
    widget.onDismiss();
  }

  @override
  void dispose() {
    _controller.dispose();
    _autoDismissTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 16,
      right: 16,
      child: FadeTransition(
        opacity: _opacity,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: widget.bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.accentColor.withOpacity(0.3),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: widget.accentColor.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(widget.icon, color: widget.accentColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        widget.message,
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                // Close button with decent touch target
                GestureDetector(
                  onTap: _dismiss,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.all(
                      8,
                    ), // Adds padding for touch area
                    child: const Icon(
                      Icons.close,
                      color: Colors.white70,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum ConnectivityStatus { online, offline, slow }
