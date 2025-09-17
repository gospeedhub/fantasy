import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/settings_service.dart';

class SettingsController extends GetxController {
  late SettingsService _settingsService;

  // Observable states
  final RxBool isLoading = false.obs;
  final RxBool pushNotificationsEnabled = false.obs;

  final RxString themeMode = 'light'.obs;

  @override
  void onInit() {
    super.onInit();
    _initializeService();
    _bindToService();
    print('[SUCCESS] SettingsController initialized');
  }

  void _initializeService() {
    _settingsService = Get.find<SettingsService>();
  }

  void _bindToService() {
    // Bind to settings service observables
    pushNotificationsEnabled.bindStream(
      _settingsService.pushNotificationsEnabled.stream,
    );

    themeMode.bindStream(_settingsService.themeMode.stream);
  }

  // Push Notifications Methods
  Future<void> togglePushNotifications() async {
    if (isLoading.value) return;

    try {
      isLoading.value = true;

      final success = await _settingsService.togglePushNotifications();

      if (success) {
        // Show success message
        Get.snackbar(
          'Success',
          'Push notifications ${pushNotificationsEnabled.value ? 'enabled' : 'disabled'}',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      print('[ERROR] Error in SettingsController.togglePushNotifications: $e');
      Get.snackbar(
        'Error',
        'Failed to update notification settings',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Theme Methods
  Future<void> setThemeMode(String mode) async {
    if (isLoading.value) return;

    try {
      isLoading.value = true;

      await _settingsService.setThemeMode(mode);

      Get.snackbar(
        'Success',
        'Theme changed to $mode',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      print('[ERROR] Error in SettingsController.setThemeMode: $e');
      Get.snackbar(
        'Error',
        'Failed to change theme',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Utility Methods
  bool get isPushNotificationsEnabled => pushNotificationsEnabled.value;

  String get currentTheme => themeMode.value;

  // Check system notification permission
  Future<bool> checkSystemNotificationPermission() async {
    try {
      return await _settingsService.checkSystemNotificationPermission();
    } catch (e) {
      print('[ERROR] Error checking system notification permission: $e');
      return false;
    }
  }

  // Refresh settings from storage
  Future<void> refreshSettings() async {
    try {
      // Reload settings by re-reading from storage
      pushNotificationsEnabled.value =
          _settingsService.pushNotificationsEnabled.value;

      themeMode.value = _settingsService.themeMode.value;
    } catch (e) {
      print('[ERROR] Error refreshing settings: $e');
    }
  }

  // Clear all settings (for testing)
  Future<void> clearAllSettings() async {
    try {
      isLoading.value = true;
      await _settingsService.clearAllSettings();
      Get.snackbar(
        'Success',
        'All settings cleared',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } catch (e) {
      print('[ERROR] Error clearing settings: $e');
      Get.snackbar(
        'Error',
        'Failed to clear settings',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }
}
