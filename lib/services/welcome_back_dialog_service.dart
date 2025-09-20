import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'activity_tracking_service.dart';

/// Service to manage welcome back dialog for users returning after inactivity
/// Integrates with ActivityTrackingService for session-based tracking
class WelcomeBackDialogService extends GetxController {
  static final WelcomeBackDialogService _instance =
      WelcomeBackDialogService._internal();
  factory WelcomeBackDialogService() => _instance;
  WelcomeBackDialogService._internal();

  final GetStorage _storage = GetStorage();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Session management
  String? _currentSessionId;
  final RxBool _isDialogShownInSession = false.obs;

  @override
  void onInit() {
    super.onInit();
    _initializeSession();
  }

  /// Initialize session for dialog tracking
  void _initializeSession() {
    _currentSessionId = _generateSessionId();
    print('[WelcomeBackDialog] Session initialized: $_currentSessionId');
  }

  /// Generate unique session ID
  String _generateSessionId() {
    return DateTime.now().millisecondsSinceEpoch.toString();
  }

  /// Get current user ID
  String? _getCurrentUserId() {
    return _auth.currentUser?.uid;
  }

  /// Get session-based storage key
  String get _sessionKey {
    final userId = _getCurrentUserId();
    if (userId == null) return '';
    return 'welcome_back_session_${userId}_$_currentSessionId';
  }

  /// Check if user should see welcome back dialog
  bool shouldShowWelcomeBackDialog() {
    final userId = _getCurrentUserId();
    if (userId == null) return false;

    // Check if dialog already shown in this session
    if (_isDialogShownInSession.value) {
      print('[WelcomeBackDialog] Dialog already shown in this session');
      return false;
    }

    // Check if dialog was shown in this session (from storage)
    if (_storage.read(_sessionKey) == true) {
      print(
        '[WelcomeBackDialog] Dialog already shown in this session (from storage)',
      );
      return false;
    }

    // Check if user was inactive for 7+ days
    if (!_isUserReturningAfterInactivity()) {
      print(
        '[WelcomeBackDialog] User not returning after 7+ days of inactivity',
      );
      return false;
    }

    print('[WelcomeBackDialog] Conditions met - should show dialog');
    return true;
  }

  /// Check if user is returning after 7+ days of inactivity
  bool _isUserReturningAfterInactivity() {
    try {
      final userId = _getCurrentUserId();
      if (userId == null) return false;

      // Get last activity from ActivityTrackingService
      final activityService = Get.find<ActivityTrackingService>();
      final lastActivity = activityService.lastActivityUpdate;

      // Calculate 7 days ago
      final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));

      // Check if last activity was more than 7 days ago
      final isReturningAfterInactivity = lastActivity.isBefore(sevenDaysAgo);

      print('[WelcomeBackDialog] Last activity: $lastActivity');
      print('[WelcomeBackDialog] Seven days ago: $sevenDaysAgo');
      print(
        '[WelcomeBackDialog] Is returning after inactivity: $isReturningAfterInactivity',
      );

      return isReturningAfterInactivity;
    } catch (e) {
      print('[WelcomeBackDialog] Error checking inactivity: $e');
      return false;
    }
  }

  /// Show welcome back dialog with your specified content
  void showWelcomeBackDialog(BuildContext context) {
    if (!shouldShowWelcomeBackDialog()) return;

    print('[WelcomeBackDialog] Showing welcome back dialog');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        title: Text(
          "😅 Been away, champ?",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.grey[800],
          ),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text(
              "We've got some catching up to do! ⚡",
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              "The league is buzzing and predictions are waiting 👀",
              style: GoogleFonts.poppins(fontSize: 15, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              "Let's keep up and earn those rewards 🎁⚽",
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _markDialogAsShownForSession();
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      "🙌 Catch Up Later",
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      _markDialogAsShownForSession();
                      _navigateToPredictions();
                    },
                    child: Text(
                      "👉 Make Predictions",
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Mark dialog as shown for this session
  void _markDialogAsShownForSession() {
    _isDialogShownInSession.value = true;
    _storage.write(_sessionKey, true);
    print(
      '[WelcomeBackDialog] Dialog marked as shown for session: $_currentSessionId',
    );
  }

  /// Navigate to predictions screen
  void _navigateToPredictions() {
    try {
      // Navigate to predictions (you'll update route later)
      Get.toNamed('/predictions');
      print('[WelcomeBackDialog] Navigated to predictions screen');
    } catch (e) {
      print('[WelcomeBackDialog] Error navigating to predictions: $e');
      // Fallback navigation
      Get.toNamed('/home');
    }
  }

  /// Check welcome back conditions and show dialog if needed
  void checkWelcomeBackConditions(BuildContext context) {
    if (shouldShowWelcomeBackDialog()) {
      // Add a small delay to ensure context is ready
      Future.delayed(const Duration(milliseconds: 300), () {
        if (context.mounted) {
          showWelcomeBackDialog(context);
        }
      });
    }
  }

  /// Reset session (for testing or manual reset)
  void resetSession() {
    _currentSessionId = _generateSessionId();
    _isDialogShownInSession.value = false;
    print('[WelcomeBackDialog] Session reset: $_currentSessionId');
  }

  /// Get current session ID
  String? get currentSessionId => _currentSessionId;

  /// Check if dialog was shown in current session
  bool get isDialogShownInSession => _isDialogShownInSession.value;

  /// Force show dialog (for testing)
  void forceShowDialog(BuildContext context) {
    _isDialogShownInSession.value = false;
    _storage.remove(_sessionKey);
    showWelcomeBackDialog(context);
  }

  /// Test method that simulates user returning after 7+ days
  void testShowDialogAsReturningUser(BuildContext context) {
    print(
      '[WelcomeBackDialog] Test mode: Simulating user returning after 7+ days',
    );

    // Reset session state to allow dialog to show
    _isDialogShownInSession.value = false;
    _storage.remove(_sessionKey);

    // Show the dialog directly (bypassing all checks)
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        title: Text(
          "😅 Been away, champ?",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.grey[800],
          ),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text(
              "We've got some catching up to do! ⚡",
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              "The league is buzzing and predictions are waiting 👀",
              style: GoogleFonts.poppins(fontSize: 15, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              "Let's keep up and earn those rewards 🎁⚽",
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _markDialogAsShownForSession();
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      "🙌 Catch Up Later",
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      _markDialogAsShownForSession();
                      _navigateToPredictions();
                    },
                    child: Text(
                      "👉 Make Predictions",
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // Mark as shown for this session
    _markDialogAsShownForSession();
  }
}
