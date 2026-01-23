import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/notification_service.dart';
import '../services/settings_service.dart';
import '../services/toast_service.dart';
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
      print(
        '[ERROR] [NotificationController] Error finding NotificationService: $e',
      );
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
    ToastService.showWarning('Please enable push notifications in Settings to test notifications.');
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
      print(
        '[ERROR] [NotificationController] Error showing points notification: $e',
      );
      ToastService.showError('Failed to show notification. Please try again.');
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
      ToastService.showError('Failed to show notification. Please try again.');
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
      ToastService.showError('Failed to show notification. Please try again.');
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
      ToastService.showSuccess('All notifications marked as read.');
    } catch (e) {
      print(
        '[ERROR] [NotificationController] Error marking all notifications as read: $e',
      );
      ToastService.showError('Failed to mark notifications as read. Please try again.');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> clearAllNotifications() async {
    isLoading.value = true;
    try {
      await _notificationService.clearAllNotifications();
      ToastService.showSuccess('All notifications cleared.');
    } catch (e) {
      print(
        '[ERROR] [NotificationController] Error clearing notifications: $e',
      );
      ToastService.showError('Failed to clear notifications. Please try again.');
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
}
