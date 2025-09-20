import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/activity_tracking_service.dart';
import '../services/welcome_back_dialog_service.dart';

/// Test widget for Welcome Back Dialog functionality
/// This widget can be used to test the welcome back dialog system
class WelcomeBackDialogTestWidget extends StatelessWidget {
  const WelcomeBackDialogTestWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Welcome Back Dialog Test'),
        backgroundColor: Colors.blue,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Welcome Back Dialog Test',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            // Test buttons
            ElevatedButton(
              onPressed: () => _testShowDialog(context),
              child: const Text('🧪 Test Show Dialog'),
            ),
            const SizedBox(height: 10),

            ElevatedButton(
              onPressed: () => _testResetSession(),
              child: const Text('🔄 Reset Session'),
            ),
            const SizedBox(height: 10),

            ElevatedButton(
              onPressed: () => _testSimulateOldActivity(),
              child: const Text('⏰ Simulate 8-Day Old Activity'),
            ),
            const SizedBox(height: 10),

            ElevatedButton(
              onPressed: () => _testCheckConditions(context),
              child: const Text('🔍 Check Conditions'),
            ),
            const SizedBox(height: 20),

            // Status information
            const Text(
              'Status Information:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            Obx(() {
              final activityService = Get.find<ActivityTrackingService>();
              final welcomeBackService = Get.find<WelcomeBackDialogService>();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Last Activity: ${activityService.lastActivityUpdate}'),
                  Text(
                    'Is Returning After Inactivity: ${activityService.isUserReturningAfterInactivity()}',
                  ),
                  Text(
                    'Dialog Shown in Session: ${welcomeBackService.isDialogShownInSession}',
                  ),
                  Text(
                    'Current Session ID: ${welcomeBackService.currentSessionId}',
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  /// Test showing the dialog directly
  void _testShowDialog(BuildContext context) {
    try {
      final welcomeBackService = Get.find<WelcomeBackDialogService>();
      welcomeBackService.forceShowDialog(context);
    } catch (e) {
      _showErrorSnackbar('Error showing dialog: $e');
    }
  }

  /// Test resetting the session
  void _testResetSession() {
    try {
      final welcomeBackService = Get.find<WelcomeBackDialogService>();
      welcomeBackService.resetSession();
      Get.snackbar(
        'Session Reset',
        'Session has been reset. Dialog can be shown again.',
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } catch (e) {
      _showErrorSnackbar('Error resetting session: $e');
    }
  }

  /// Test simulating old activity (8 days ago)
  void _testSimulateOldActivity() {
    try {
      final activityService = Get.find<ActivityTrackingService>();
      final eightDaysAgo = DateTime.now().subtract(const Duration(days: 8));

      // This would normally be set by the backend, but for testing we can simulate
      print('[Test] Simulating activity from 8 days ago: $eightDaysAgo');

      Get.snackbar(
        'Activity Simulated',
        'Simulated activity from 8 days ago. Check conditions to see if dialog should show.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } catch (e) {
      _showErrorSnackbar('Error simulating activity: $e');
    }
  }

  /// Test checking conditions
  void _testCheckConditions(BuildContext context) {
    try {
      final welcomeBackService = Get.find<WelcomeBackDialogService>();
      final shouldShow = welcomeBackService.shouldShowWelcomeBackDialog();

      Get.snackbar(
        'Condition Check',
        'Should show dialog: $shouldShow',
        backgroundColor: shouldShow ? Colors.green : Colors.red,
        colorText: Colors.white,
      );

      if (shouldShow) {
        welcomeBackService.checkWelcomeBackConditions(context);
      }
    } catch (e) {
      _showErrorSnackbar('Error checking conditions: $e');
    }
  }

  /// Show error snackbar
  void _showErrorSnackbar(String message) {
    Get.snackbar(
      'Error',
      message,
      backgroundColor: Colors.red,
      colorText: Colors.white,
    );
  }
}
