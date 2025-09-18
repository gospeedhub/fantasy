import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/notification_service.dart';
import '../services/settings_service.dart';
import '../models/notification_model.dart';

class NotificationController extends GetxController {
  late final NotificationService _notificationService;

  // Observable state
  final RxList<NotificationData> notifications = <NotificationData>[].obs;
  final RxInt unreadCount = 0.obs;
  final RxBool isLoading = false.obs;
  final RxBool hasPermission = false.obs;

  @override
  void onInit() {
    super.onInit();
    _initializeService();
  }

  void _initializeService() {
    try {
      _notificationService = Get.find<NotificationService>();
      _bindToService();
    } catch (e) {
      print('[ERROR] [NotificationController] Error finding NotificationService: $e');
      // Fallback: create the service if not found
      _notificationService = Get.put(NotificationService(), permanent: true);
      _bindToService();
    }
  }

  void _bindToService() {
    // Bind to service observables
    notifications.bindStream(_notificationService.notifications.stream);
    unreadCount.bindStream(_notificationService.unreadCount.stream);
    hasPermission.bindStream(_notificationService.hasPermission.stream);
  }

  // Check if push notifications are enabled in settings
  bool _isPushNotificationsEnabled() {
    try {
      final settingsService = Get.find<SettingsService>();
      return settingsService.pushNotificationsEnabled.value;
    } catch (e) {
      print(
        '[ERROR] [NotificationController] Error checking push notification setting: $e',
      );
      return false; // Default to false if settings service not found
    }
  }

  // Show error message when push notifications are disabled
  void _showPushNotificationsDisabledMessage() {
    Get.snackbar(
      'Push Notifications Disabled',
      'Please enable push notifications in Settings to test notifications.',
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.orange,
      colorText: Colors.white,
      duration: const Duration(seconds: 3),
    );
  }

  // Public methods that delegate to the service

  Future<void> showPointsNotification({
    required int pointsGained,
    required String playerName,
    required String reason,
    String? imageUrl,
  }) async {
    // Check if push notifications are enabled
    if (!_isPushNotificationsEnabled()) {
      _showPushNotificationsDisabledMessage();
      return;
    }

    isLoading.value = true;
    try {
      await _notificationService.showPointsNotification(
        pointsGained: pointsGained,
        playerName: playerName,
        reason: reason,
        imageUrl: imageUrl,
      );
    } catch (e) {
      print('[ERROR] [NotificationController] Error showing points notification: $e');
      Get.snackbar(
        'Error',
        'Failed to show notification',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> showAchievementNotification({
    required String achievementName,
    required String achievementDescription,
    String? reward,
    String? imageUrl,
  }) async {
    // Check if push notifications are enabled
    if (!_isPushNotificationsEnabled()) {
      _showPushNotificationsDisabledMessage();
      return;
    }

    isLoading.value = true;
    try {
      await _notificationService.showAchievementNotification(
        achievementName: achievementName,
        achievementDescription: achievementDescription,
        reward: reward,
        imageUrl: imageUrl,
      );
    } catch (e) {
      print(
        '[ERROR] [NotificationController] Error showing achievement notification: $e',
      );
      Get.snackbar(
        'Error',
        'Failed to show notification',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> showGeneralNotification({
    required String title,
    required String body,
    NotificationPriority priority = NotificationPriority.normal,
    Map<String, dynamic>? payload,
    String? imageUrl,
  }) async {
    // Check if push notifications are enabled
    if (!_isPushNotificationsEnabled()) {
      _showPushNotificationsDisabledMessage();
      return;
    }

    isLoading.value = true;
    try {
      await _notificationService.showGeneralNotification(
        title: title,
        body: body,
        priority: priority,
        payload: payload,
        imageUrl: imageUrl,
      );
    } catch (e) {
      print(
        '[ERROR] [NotificationController] Error showing general notification: $e',
      );
      Get.snackbar(
        'Error',
        'Failed to show notification',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> showDemoNotification() async {
    // Check if push notifications are enabled
    if (!_isPushNotificationsEnabled()) {
      _showPushNotificationsDisabledMessage();
      return;
    }

    isLoading.value = true;
    try {
      await _notificationService.showDemoNotification();
      Get.snackbar(
        'Success',
        'Demo notification sent!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Get.theme.primaryColor,
        colorText: Get.theme.colorScheme.onPrimary,
      );
    } catch (e) {
      print('[ERROR] [NotificationController] Error showing demo notification: $e');
      Get.snackbar(
        'Error',
        'Failed to show demo notification',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _notificationService.markAsRead(notificationId);
    } catch (e) {
      print(
        '[ERROR] [NotificationController] Error marking notification as read: $e',
      );
    }
  }

  Future<void> markAllAsRead() async {
    isLoading.value = true;
    try {
      await _notificationService.markAllAsRead();
      Get.snackbar(
        'Success',
        'All notifications marked as read',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      print(
        '[ERROR] [NotificationController] Error marking all notifications as read: $e',
      );
      Get.snackbar(
        'Error',
        'Failed to mark notifications as read',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> clearAllNotifications() async {
    isLoading.value = true;
    try {
      await _notificationService.clearAllNotifications();
      Get.snackbar(
        'Success',
        'All notifications cleared',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      print('[ERROR] [NotificationController] Error clearing notifications: $e');
      Get.snackbar(
        'Error',
        'Failed to clear notifications',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteNotification(String notificationId) async {
    try {
      await _notificationService.deleteNotification(notificationId);
    } catch (e) {
      print('[ERROR] [NotificationController] Error deleting notification: $e');
    }
  }

  // Convenience getters
  List<NotificationData> get unreadNotifications =>
      _notificationService.unreadNotifications;

  List<NotificationData> get readNotifications =>
      _notificationService.readNotifications;

  List<NotificationData> getNotificationsByType(NotificationType type) =>
      _notificationService.getNotificationsByType(type);

  // Demo methods for testing different notification types
  Future<void> showTestPointsNotification() async {
    await showPointsNotification(
      pointsGained: 15,
      playerName: 'Mohamed Salah',
      reason: 'Goal scored',
      imageUrl: null,
    );
  }

  Future<void> showTestAchievementNotification() async {
    await showAchievementNotification(
      achievementName: 'First Goal',
      achievementDescription:
          'Your player scored their first goal of the season!',
      reward: '50 bonus points',
      imageUrl: null,
    );
  }

  Future<void> showTestLeagueNotification() async {
    await showGeneralNotification(
      title: 'League Update [STATUS]',
      body: 'You moved up to 3rd place in your league!',
      priority: NotificationPriority.high,
      payload: {'type': 'league_update', 'position': 3},
    );
  }

  Future<void> showTestPredictionNotification() async {
    await showGeneralNotification(
      title: 'Prediction Result [TARGET]',
      body: 'Your prediction was correct! You earned 10 points.',
      priority: NotificationPriority.normal,
      payload: {'type': 'prediction_result', 'points': 10},
    );
  }

  Future<void> showTestReferralNotification() async {
    await showGeneralNotification(
      title: 'Referral Bonus [GIFT]',
      body: 'Your friend joined the league! You earned 25 bonus points.',
      priority: NotificationPriority.high,
      payload: {'type': 'referral_bonus', 'points': 25},
    );
  }
}
