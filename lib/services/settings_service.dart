import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:get/get.dart';
import 'fcm_service.dart';

class SettingsService extends GetxService {
  static SettingsService get to => Get.find();

  late GetStorage _storage;

  // Storage keys
  static const String _pushNotificationsKey = 'push_notifications_enabled';
  static const String _notificationSoundKey = 'notification_sound_enabled';
  static const String _themeKey = 'theme_mode';

  // Observable settings
  final RxBool pushNotificationsEnabled = false.obs;
  final RxBool notificationSoundEnabled = true.obs;
  final RxString themeMode = 'light'.obs;

  @override
  Future<void> onInit() async {
    super.onInit();
    await _initializeStorage();
    await _loadSettings();
    print('[SUCCESS] SettingsService initialized');
  }

  Future<void> _initializeStorage() async {
    _storage = GetStorage();
  }

  Future<void> _loadSettings() async {
    try {
      // Load push notifications setting
      pushNotificationsEnabled.value =
          _storage.read(_pushNotificationsKey) ?? false;

      // Load notification sound setting
      notificationSoundEnabled.value =
          _storage.read(_notificationSoundKey) ?? true;

      // Load theme setting
      themeMode.value = _storage.read(_themeKey) ?? 'light';

      print('[INFO] Settings loaded:');
      print('  - Push Notifications: ${pushNotificationsEnabled.value}');
      print('  - Notification Sound: ${notificationSoundEnabled.value}');
      print('  - Theme: ${themeMode.value}');
    } catch (e) {
      print('[ERROR] Error loading settings: $e');
    }
  }

  // Push Notifications Methods
  Future<bool> togglePushNotifications() async {
    try {
      final newValue = !pushNotificationsEnabled.value;

      if (newValue) {
        // Request notification permission
        final permissionGranted = await _requestNotificationPermission();
        if (permissionGranted) {
          pushNotificationsEnabled.value = true;
          await _storage.write(_pushNotificationsKey, true);
          print('[SUCCESS] Push notifications enabled');

          // Refresh FCM status
          await _refreshFCMStatus();
          return true;
        } else {
          print('[ERROR] Notification permission denied');
          Get.snackbar(
            'Permission Required',
            'Please enable notifications in your device settings .',
            snackPosition: SnackPosition.TOP,
            backgroundColor: Get.theme.colorScheme.error,
            colorText: Colors.white,
            duration: const Duration(seconds: 7),
            mainButton: TextButton(
              onPressed: () async {
                // Close the snackbar first
                Get.closeCurrentSnackbar();
                // Open app settings
                await openAppSettings();
              },
              child: const Text(
                'Go to Settings',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );
          return false;
        }
      } else {
        // Disable notifications
        pushNotificationsEnabled.value = false;
        await _storage.write(_pushNotificationsKey, false);
        print('[SUCCESS] Push notifications disabled');

        // Refresh FCM status
        await _refreshFCMStatus();
        return true;
      }
    } catch (e) {
      print('[ERROR] Error toggling push notifications: $e');
      Get.snackbar(
        'Error',
        'Failed to update notification settings. Please try again.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Get.theme.colorScheme.error,
        colorText: Colors.white,
      );
      return false;
    }
  }

  Future<bool> _requestNotificationPermission() async {
    try {
      final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

      // Request permission for Android 13+
      final result = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();

      if (result == true) {
        return true;
      }

      // For iOS
      final iosResult = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);

      return iosResult ?? false;
    } catch (e) {
      print('[ERROR] Error requesting notification permission: $e');
      return false;
    }
  }

  // Theme Methods
  Future<void> setThemeMode(String mode) async {
    try {
      themeMode.value = mode;
      await _storage.write(_themeKey, mode);
      print('[SUCCESS] Theme set to: $mode');
    } catch (e) {
      print('[ERROR] Error setting theme: $e');
    }
  }

  // Utility Methods
  bool get isPushNotificationsEnabled => pushNotificationsEnabled.value;

  String get currentTheme => themeMode.value;

  // Check if notifications are currently enabled at system level
  Future<bool> checkSystemNotificationPermission() async {
    try {
      final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

      // Check Android permission
      final androidResult = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.areNotificationsEnabled();

      if (androidResult != null) {
        return androidResult;
      }

      // Check iOS permission
      final iosResult = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.checkPermissions();

      return iosResult?.isEnabled ?? false;
    } catch (e) {
      print('[ERROR] Error checking system notification permission: $e');
      return false;
    }
  }

  // Clear all settings (for testing or reset)
  Future<void> clearAllSettings() async {
    try {
      await _storage.remove(_pushNotificationsKey);
      await _storage.remove(_notificationSoundKey);
      await _storage.remove(_themeKey);
      await _loadSettings();
      print('[SUCCESS] All settings cleared');
    } catch (e) {
      print('[ERROR] Error clearing settings: $e');
    }
  }

  // Refresh FCM status when settings change
  Future<void> _refreshFCMStatus() async {
    try {
      // Try to refresh FCM permission status
      final fcmService = Get.find<FCMService>();
      await fcmService.refreshPermissionStatus();
      print('[SUCCESS] FCM status refreshed');
    } catch (e) {
      print('[WARNING] Could not refresh FCM status: $e');
    }
  }

  // Public method to refresh FCM status
  Future<void> refreshFCMStatus() async {
    await _refreshFCMStatus();
  }
}
