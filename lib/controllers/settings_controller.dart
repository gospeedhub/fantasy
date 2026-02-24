import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/settings_service.dart';
import '../services/toast_service.dart';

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
        ToastService.showSuccess(
          'Push notifications ${pushNotificationsEnabled.value ? 'enabled' : 'disabled'}.',
        );
      }
    } catch (e) {
      print('[ERROR] Error in SettingsController.togglePushNotifications: $e');
      ToastService.showError(
        'Failed to update notification settings. Please try again.',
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

      // Apply theme change without rebuilding the whole GetMaterialApp
      Get.changeThemeMode(mode == 'dark' ? ThemeMode.dark : ThemeMode.light);

      // ToastService.showSuccess('Theme changed to $mode.');
    } catch (e) {
      print('[ERROR] Error in SettingsController.setThemeMode: $e');
      ToastService.showError('Failed to change theme. Please try again.');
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
      ToastService.showSuccess('All settings cleared.');
    } catch (e) {
      print('[ERROR] Error clearing settings: $e');
      ToastService.showError('Failed to clear settings. Please try again.');
    } finally {
      isLoading.value = false;
    }
  }
}
