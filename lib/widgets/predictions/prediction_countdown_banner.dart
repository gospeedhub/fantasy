import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get_storage/get_storage.dart';
import 'dart:async';
import '../../controllers/prediction_controller.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';

/// Banner widget showing countdown to first match kickoff
/// Shows different messages based on whether prediction window is open (within 24 hours)
class PredictionCountdownBanner extends StatefulWidget {
  final bool showOnPredictionsScreen;

  const PredictionCountdownBanner({
    super.key,
    this.showOnPredictionsScreen = true,
  });

  @override
  State<PredictionCountdownBanner> createState() =>
      _PredictionCountdownBannerState();
}

class _PredictionCountdownBannerState extends State<PredictionCountdownBanner> {
  Timer? _countdownTimer;
  Timer? _retryTimer;
  String? _timeRemaining;
  bool _showBanner = false;
  bool _isWindowOpen = false; // True when within 24 hours
  bool _isDismissed = false;
  bool _isBackgroundFetchInFlight = false;
  String? _currentGameweekKey;
  final GetStorage _storage = GetStorage();
  static const String _dismissedPrefix = 'prediction_banner_dismissed_gw_';

  @override
  void initState() {
    super.initState();
    // Load matches if not already loaded
    _loadMatchesIfNeeded();
    _updateCountdown();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _updateCountdown();
      }
    });

    // Retry every 60 seconds if empty (Debug mode behavior)
    _retryTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) {
        final controller = Get.find<PredictionController>();
        if (controller.upcomingMatches.isEmpty && !_isBackgroundFetchInFlight) {
          debugPrint('[INFO] Banner: Retrying match fetch (60s interval)...');
          _loadMatchesIfNeeded();
        }
      }
    });
  }

  Future<void> _loadMatchesIfNeeded() async {
    if (_isBackgroundFetchInFlight) return;
    try {
      _isBackgroundFetchInFlight = true;
      final controller = Get.find<PredictionController>();
      // If matches are empty, try to load them
      if (controller.upcomingMatches.isEmpty) {
        // Banner retries are background-only; avoid triggering full-screen loaders.
        await controller.getUpcomingMatchesForPrediction(
          silent: true,
          forceRefresh: true,
          filterWithin24Hours: false,
        );
      }
    } catch (e) {
      print('[WARNING] PredictionCountdownBanner: Could not load matches: $e');
    } finally {
      _isBackgroundFetchInFlight = false;
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _retryTimer?.cancel();
    super.dispose();
  }

  void _updateCountdown() {
    try {
      final controller = Get.find<PredictionController>();
      final matches = controller.upcomingMatches;

      // If matches are empty and not loading, don't trigger another fetch here (handled in build/initState)
      if (matches.isEmpty && !controller.isLoading.value) {
        if (mounted && _showBanner) {
          setState(() {
            _showBanner = false;
            _timeRemaining = null;
            _isWindowOpen = false;
          });
        }
        return;
      }

      // If still loading, don't show banner yet
      if (matches.isEmpty && controller.isLoading.value) {
        if (mounted && _showBanner) {
          setState(() {
            _showBanner = false;
            _timeRemaining = null;
            _isWindowOpen = false;
          });
        }
        return;
      }

      // Find first match (earliest kickoff) - same logic as predictions screen
      // Sort matches by kickoff time
      final sortedMatches = List<Map<String, dynamic>>.from(matches);
      sortedMatches.sort((a, b) {
        try {
          final aKickoff = _parseKickoff(a['kickoff'] ?? a['date']);
          final bKickoff = _parseKickoff(b['kickoff'] ?? b['date']);
          return aKickoff.compareTo(bKickoff);
        } catch (_) {
          return 0;
        }
      });

      if (sortedMatches.isEmpty) {
        if (mounted && _showBanner) {
          setState(() {
            _showBanner = false;
            _timeRemaining = null;
            _isWindowOpen = false;
          });
        }
        return;
      }

      final firstMatch = sortedMatches.first;

      // Get gameweek for dismissal tracking
      final gameweek = firstMatch['gameweek']?.toString() ?? '1';
      final season = firstMatch['season']?.toString() ?? '2025/26';
      final gameweekKey =
          '${_dismissedPrefix}${gameweek}_${season.replaceAll('/', '-')}';

      // Check if dismissed for this gameweek
      if (_currentGameweekKey != gameweekKey) {
        _currentGameweekKey = gameweekKey;
        _isDismissed = _storage.read<bool>(gameweekKey) ?? false;
      }

      // Use controller's method to check if window is open (Controlled by status and backend automation)
      final isWindowOpen = controller.isPredictionWindowOpen();

      // Get time until prediction window opens (24 hours before kickoff)
      final timeUntilWindowOpens = controller
          .getTimeUntilPredictionWindowOpens();

      // Get time until kickoff (for when window is open)
      final kickoff = _parseKickoff(
        firstMatch['kickoff'] ?? firstMatch['date'],
      );
      final now = DateTime.now();
      final timeUntilKickoff = kickoff.difference(now);

      // Always show banner if window is not open (to inform user when it opens)
      // Show banner if window is open AND not dismissed (on home screen only)
      final shouldShow =
          !isWindowOpen ||
          (isWindowOpen && !_isDismissed && !widget.showOnPredictionsScreen);

      if (shouldShow) {
        String timeStr;
        if (isWindowOpen) {
          // If scheduled, show time until closingTime. Otherwise, show time until kickoff.
          if (controller.predictionStatus.value == 'scheduled' && 
              controller.predictionClosingTime.value != null) {
            final diff = controller.predictionClosingTime.value!.difference(now);
            timeStr = controller.formatCountdown(diff.isNegative ? Duration.zero : diff);
          } else {
            // Default: time until kickoff (24h or forced_open)
            if (!timeUntilKickoff.isNegative) {
              timeStr = controller.formatCountdown(timeUntilKickoff);
            } else {
              timeStr = '0s';
            }
          }
        } else {
          // Window is not open (either explicitly closed or waiting for auto-timer)
          final status = controller.predictionStatus.value;
          if (status == 'forced_closed') {
            timeStr = 'Locked';
          } else if (status == 'scheduled') {
            // Handle Scheduled mode exclusively
            if (controller.predictionOpeningTime.value != null && 
                controller.predictionOpeningTime.value!.isAfter(now)) {
              final diff = controller.predictionOpeningTime.value!.difference(now);
              timeStr = controller.formatCountdown(diff);
            } else {
              // If the opening time has passed but isWindowOpen is false, 
              // it means the closing time has also passed.
              timeStr = 'Closed';
            }
          } else if (status == 'auto_24h' && timeUntilWindowOpens != null &&
              !timeUntilWindowOpens.isNegative) {
            // Only handle 24h timer if mode is explicitly auto_24h
            timeStr = controller.formatCountdown(timeUntilWindowOpens);
          } else {
            timeStr = 'Opening soon';
          }
        }

        if (mounted &&
            (_showBanner != true ||
                _timeRemaining != timeStr ||
                _isWindowOpen != isWindowOpen)) {
          setState(() {
            _showBanner = true;
            _timeRemaining = timeStr;
            _isWindowOpen = isWindowOpen;
          });
        }
      } else {
        if (mounted && _showBanner) {
          setState(() {
            _showBanner = false;
            _timeRemaining = null;
            _isWindowOpen = isWindowOpen;
          });
        }
      }
    } catch (e) {
      // Error parsing, don't show banner
      if (mounted && _showBanner) {
        setState(() {
          _showBanner = false;
          _timeRemaining = null;
          _isWindowOpen = false;
        });
      }
    }
  }

  void _dismissBanner() {
    if (_currentGameweekKey != null) {
      _storage.write(_currentGameweekKey!, true);
      setState(() {
        _isDismissed = true;
        _showBanner = false;
      });
    }
  }

  DateTime _parseKickoff(dynamic raw) {
    if (raw == null) return DateTime.now();
    try {
      return DateTime.parse(raw.toString());
    } catch (_) {
      return DateTime.now();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Use Obx to make it reactive to upcomingMatches changes
    return Obx(() {
      // Re-check if matches were loaded after widget build
      final controller = Get.find<PredictionController>();

      // Access observable for reactive updates without triggering fetches here.
      final matchCount = controller.upcomingMatches.length;

      // Optional: Update local state if needed based on changes
      if (matchCount > 0 && !_showBanner && mounted) {
        // Schedules a microtask to update countdown if needed
        Future.microtask(() => _updateCountdown());
      }

      if (!_showBanner || _timeRemaining == null) {
        return const SizedBox.shrink();
      }

      // Use same margin as the card below when on predictions screen
      final margin = widget.showOnPredictionsScreen
          ? Responsive.responsivePadding(context)
          : EdgeInsets.only(
              top: 0,
              bottom: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 12.0
                  : 16.0,
            );

      return Container(
        margin: margin,
        padding: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context)
              ? 16.0
              : Responsive.isTablet(context)
              ? 20.0
              : 24.0,
          vertical: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 20.0,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _isWindowOpen
                ? [AppTheme.accentColor, AppTheme.accentColor.withOpacity(0.8)]
                : [Colors.orange.shade600, Colors.orange.shade500],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: (_isWindowOpen
                  ? AppTheme.accentColor
                  : (controller.predictionStatus.value == 'forced_closed'
                      ? Colors.red
                      : Colors.orange))
                  .withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Icon
            Container(
              padding: EdgeInsets.all(
                Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 10.0
                    : 12.0,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _isWindowOpen
                    ? Icons.check_circle
                    : (controller.predictionStatus.value == 'forced_closed'
                        ? Icons.lock_outline
                        : Icons.schedule),
                color: Colors.white,
                size: Responsive.isMobile(context)
                    ? 24.0
                    : Responsive.isTablet(context)
                    ? 28.0
                    : 32.0,
              ),
            ),
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),

            // Text content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isWindowOpen
                        ? 'Predictions Open!'
                        : (controller.predictionStatus.value == 'forced_closed'
                            ? 'Predictions Locked for This Round'
                            : (controller.predictionStatus.value == 'scheduled' 
                               ? (_timeRemaining == 'Closed' ? 'Prediction window is currently closed' : 'Prediction Window is currently closed') 
                               : 'Prediction Window is currently closed')),
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 4.0
                        : Responsive.isTablet(context)
                        ? 6.0
                        : 8.0,
                  ),
                  Text(
                    _isWindowOpen
                        ? (controller.predictionStatus.value == 'scheduled' 
                           ? 'Predictions close in $_timeRemaining' 
                           : 'First match starts in $_timeRemaining')
                        : (controller.predictionStatus.value == 'forced_closed'
                            ? 'Check back soon for updates'
                            : (controller.predictionStatus.value == 'scheduled'
                               ? (_timeRemaining == 'Closed' ? 'Check back soon for the next round' : 'Opens in $_timeRemaining')
                               : 'Prediction window opens in $_timeRemaining')),
                    style: GoogleFonts.poppins(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 13,
                        tablet: 14,
                        desktop: 15,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            // Action buttons (only on home screen when window is open)
            if (_isWindowOpen && !widget.showOnPredictionsScreen) ...[
              // Predict button
              TextButton(
                onPressed: () {
                  Get.toNamed('/predictions');
                },
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.accentColor,
                  padding: EdgeInsets.symmetric(
                    horizontal: Responsive.isMobile(context)
                        ? 16.0
                        : Responsive.isTablet(context)
                        ? 20.0
                        : 24.0,
                    vertical: Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 10.0
                        : 12.0,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Predict',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              // Dismiss button
              IconButton(
                onPressed: _dismissBanner,
                icon: const Icon(Icons.close, color: Colors.white),
                padding: EdgeInsets.all(
                  Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                constraints: const BoxConstraints(),
                tooltip: 'Dismiss',
              ),
            ],
          ],
        ),
      );
    });
  }
}
