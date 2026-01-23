import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'api_service.dart';
import 'session_tracking_service.dart';
import 'welcome_back_dialog_service.dart';

/// Service to track user activity and update backend
/// This service ensures user activity is tracked for inactivity reminders
class ActivityTrackingService extends GetxController {
  static final ActivityTrackingService _instance =
      ActivityTrackingService._internal();
  factory ActivityTrackingService() => _instance;
  ActivityTrackingService._internal();

  final ApiService _apiService = ApiService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  SessionTrackingService? _sessionTrackingService;

  final RxBool _isTrackingEnabled = true.obs;
  final Rx<DateTime> _lastActivityUpdate = DateTime.now().obs;

  /// Minimum time between activity updates (in seconds)
  /// Prevents excessive API calls
  static const int _minUpdateInterval = 30; // 30 seconds

  @override
  void onInit() {
    super.onInit();
    if (Get.isRegistered<SessionTrackingService>()) {
      _sessionTrackingService = Get.find<SessionTrackingService>();
    }
    _initializeActivityTracking();
  }

  /// Initialize activity tracking
  void _initializeActivityTracking() {
    print('[ActivityTracking] Service initialized');

    // Track initial app open
    _trackActivity('app_open');
  }

  /// Track user activity with automatic throttling
  /// [activityType] - Type of activity (app_open, screen_view, user_interaction, etc.)
  Future<void> _trackActivity(
    String activityType, {
    String? screenName,
    Map<String, dynamic>? metadata,
  }) async {
    if (!_isTrackingEnabled.value) return;
    if (_auth.currentUser == null) return;

    final now = DateTime.now();
    final timeSinceLastUpdate = now
        .difference(_lastActivityUpdate.value)
        .inSeconds;

    // Throttle updates to prevent excessive API calls
    if (timeSinceLastUpdate < _minUpdateInterval) {
      print(
        '[ActivityTracking] Throttled activity update ($activityType) - too soon',
      );
      return;
    }

    try {
      print('[ActivityTracking] Tracking activity: $activityType');

      if (_sessionTrackingService != null) {
        await _sessionTrackingService!.recordEvent(
          eventType: activityType,
          screenName: screenName,
          metadata: metadata,
        );
        _lastActivityUpdate.value = now;
        return;
      }

      final response = await _apiService.updateUserActivity();

      if (response['success'] == true) {
        _lastActivityUpdate.value = now;
        print(
          '[ActivityTracking] Activity updated successfully: $activityType',
        );
      } else {
        print(
          '[ActivityTracking] Failed to update activity: ${response['error']}',
        );
      }
    } catch (e) {
      print('[ActivityTracking] Error tracking activity: $e');
      try {
        final response = await _apiService.updateUserActivity();
        if (response['success'] == true) {
          _lastActivityUpdate.value = now;
        }
      } catch (_) {}
    }
  }

  /// Track app open (called on app startup)
  void trackAppOpen() {
    _trackActivity('app_open');
  }

  /// Track screen view (called when user navigates to a new screen)
  void trackScreenView(String screenName) {
    _trackActivity(
      'screen_view_$screenName',
      screenName: screenName,
    );
  }

  /// Track user interaction (button taps, form submissions, etc.)
  void trackUserInteraction(String interactionType) {
    _trackActivity('interaction_$interactionType');
  }

  /// Track team-related activities
  void trackTeamActivity(String teamAction) {
    _trackActivity('team_$teamAction');
  }

  /// Track authentication activities
  void trackAuthActivity(String authAction) {
    _trackActivity('auth_$authAction');
  }

  /// Enable/disable activity tracking
  void setTrackingEnabled(bool enabled) {
    _isTrackingEnabled.value = enabled;
    print('[ActivityTracking] Tracking ${enabled ? 'enabled' : 'disabled'}');
  }

  /// Get tracking status
  bool get isTrackingEnabled => _isTrackingEnabled.value;

  /// Force update activity (bypasses throttling)
  /// Use sparingly for critical activities
  Future<void> forceUpdateActivity(String activityType) async {
    if (!_isTrackingEnabled.value) return;
    if (_auth.currentUser == null) return;

    try {
      print('[ActivityTracking] Force updating activity: $activityType');

      if (_sessionTrackingService != null) {
        await _sessionTrackingService!.recordEvent(
          eventType: activityType,
        );
        _lastActivityUpdate.value = DateTime.now();
      } else {
        final response = await _apiService.updateUserActivity();

        if (response['success'] == true) {
          _lastActivityUpdate.value = DateTime.now();
          print(
            '[ActivityTracking] Activity force updated successfully: $activityType',
          );
        } else {
          print(
            '[ActivityTracking] Failed to force update activity: ${response['error']}',
          );
        }
      }
    } catch (e) {
      print('[ActivityTracking] Error force updating activity: $e');
    }
  }

  // ============================================================================
  // WELCOME BACK DIALOG INTEGRATION
  // ============================================================================

  /// Check welcome back conditions and show dialog if needed
  /// Called from screen navigation points
  void checkWelcomeBackConditions(BuildContext context) {
    try {
      if (Get.isRegistered<WelcomeBackDialogService>()) {
        final welcomeBackService = Get.find<WelcomeBackDialogService>();
        welcomeBackService.checkWelcomeBackConditions(context);
      } else {
        print('[ActivityTracking] WelcomeBackDialogService not registered');
      }
    } catch (e) {
      print('[ActivityTracking] Error checking welcome back conditions: $e');
    }
  }

  /// Track screen view with welcome back dialog check
  /// Enhanced version that also checks for welcome back dialog
  void trackScreenViewWithWelcomeBack(String screenName, BuildContext context) {
    // Track the screen view first
    trackScreenView(screenName);

    // Check welcome back conditions after a delay
    Future.delayed(const Duration(milliseconds: 500), () {
      if (context.mounted) {
        checkWelcomeBackConditions(context);
      }
    });
  }

  /// Check if user is returning after 7+ days of inactivity
  /// Used by WelcomeBackDialogService
  bool isUserReturningAfterInactivity() {
    try {
      final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
      final isReturning = _lastActivityUpdate.value.isBefore(sevenDaysAgo);

      print('[ActivityTracking] Last activity: ${_lastActivityUpdate.value}');
      print('[ActivityTracking] Seven days ago: $sevenDaysAgo');
      print('[ActivityTracking] Is returning after inactivity: $isReturning');

      return isReturning;
    } catch (e) {
      print('[ActivityTracking] Error checking inactivity: $e');
      return false;
    }
  }

  /// Get last activity update time
  /// Used by WelcomeBackDialogService
  DateTime get lastActivityUpdate => _lastActivityUpdate.value;
}
