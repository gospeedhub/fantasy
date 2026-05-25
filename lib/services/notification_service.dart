import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../models/notification_model.dart';
import 'api_service.dart';
import 'badge_service.dart';

class NotificationService extends GetxController {
  static const String _notificationsKey = 'fantasy_notifications_v1';
  static const String _permissionsKey = 'notification_permissions_v1';

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  final GetStorage _box = GetStorage();

  final RxBool isInitialized = false.obs;
  final RxBool hasPermission = false.obs;
  final RxList<NotificationData> notifications = <NotificationData>[].obs;
  final RxInt unreadCount = 0.obs;

  // Flag to prevent duplicate welcome notifications during the same session
  bool _welcomeNotificationInProgress = false;

  @override
  void onInit() {
    super.onInit();
    _initializeNotifications();
    _loadNotifications();
  }

  Future<void> _initializeNotifications() async {
    try {
      print(' [NotificationService] Initializing notifications...');

      // Android initialization settings
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/launcher_icon');

      // iOS initialization settings
      const DarwinInitializationSettings initializationSettingsIOS =
          DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          );

      const InitializationSettings initializationSettings =
          InitializationSettings(
            android: initializationSettingsAndroid,
            iOS: initializationSettingsIOS,
          );

      await _flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // Request permissions
      await _requestPermissions();

      // Create notification channels for Android
      await _createNotificationChannels();

      isInitialized.value = true;
      print(
        '[SUCCESS] [NotificationService] Notifications initialized successfully',
      );

      // Clear notification badge count on startup
      try {
        Get.find<BadgeService>().clearBadge();
      } catch (_) {}
    } catch (e) {
      print(
        '[ERROR] [NotificationService] Error initializing notifications: $e',
      );
    }
  }

  Future<void> _requestPermissions() async {
    try {
      if (Platform.isAndroid) {
        final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
            _flutterLocalNotificationsPlugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >();

        final bool? granted = await androidImplementation
            ?.requestNotificationsPermission();
        hasPermission.value = granted ?? false;
      } else if (Platform.isIOS) {
        final bool? granted = await _flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        hasPermission.value = granted ?? false;
      }

      _box.write(_permissionsKey, hasPermission.value);
      print(
        ' [NotificationService] Permission granted: ${hasPermission.value}',
      );
    } catch (e) {
      print('[ERROR] [NotificationService] Error requesting permissions: $e');
    }
  }

  Future<void> _createNotificationChannels() async {
    if (!Platform.isAndroid) return;

    try {
      final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
          _flutterLocalNotificationsPlugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();

      // Points notification channel
      await androidImplementation?.createNotificationChannel(
        const AndroidNotificationChannel(
          'points_channel',
          'Points Updates',
          description: 'Notifications for points gained by your players',
          importance: Importance.high,
          enableVibration: true,
          playSound: true,
        ),
      );

      // Achievement notification channel
      await androidImplementation?.createNotificationChannel(
        const AndroidNotificationChannel(
          'achievement_channel',
          'Achievements',
          description: 'Notifications for unlocked achievements',
          importance: Importance.max,
          enableVibration: true,
          playSound: true,
        ),
      );

      // General notification channel
      await androidImplementation?.createNotificationChannel(
        const AndroidNotificationChannel(
          'general_channel',
          'General Updates',
          description: 'General app notifications',
          importance: Importance.defaultImportance,
          enableVibration: true,
          playSound: true,
        ),
      );

      print('[SUCCESS] [NotificationService] Notification channels created');
    } catch (e) {
      print(
        '[ERROR] [NotificationService] Error creating notification channels: $e',
      );
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    try {
      // Clear badge count
      try {
        Get.find<BadgeService>().clearBadge();
      } catch (_) {}

      final String? payload = response.payload;
      if (payload != null) {
        // Handle notification tap based on payload
        print(' [NotificationService] Notification tapped: $payload');
        // You can add navigation logic here based on the payload
      }
    } catch (e) {
      print(
        '[ERROR] [NotificationService] Error handling notification tap: $e',
      );
    }
  }

  Future<void> _loadNotifications() async {
    try {
      final List<dynamic>? storedNotifications = _box.read(_notificationsKey);
      if (storedNotifications != null) {
        notifications.value = storedNotifications
            .map((json) => NotificationData.fromMap(json))
            .toList();
        _updateUnreadCount();
      }
    } catch (e) {
      print('[ERROR] [NotificationService] Error loading notifications: $e');
    }
  }

  Future<void> _saveNotifications() async {
    try {
      final List<Map<String, dynamic>> notificationsToSave = notifications
          .map((notification) => notification.toMap())
          .toList();
      await _box.write(_notificationsKey, notificationsToSave);
    } catch (e) {
      print('[ERROR] [NotificationService] Error saving notifications: $e');
    }
  }

  void _updateUnreadCount() {
    unreadCount.value = notifications.where((n) => !n.isRead).length;
  }

  // Public methods for showing notifications

  Future<void> showNotification(NotificationData notificationData) async {
    if (!isInitialized.value || !hasPermission.value) {
      print(
        '[WARNING] [NotificationService] Notifications not initialized or permission not granted',
      );
      return;
    }

    try {
      // Add to local storage
      notifications.insert(0, notificationData);
      _updateUnreadCount();
      await _saveNotifications();

      // Show the notification
      await _flutterLocalNotificationsPlugin.show(
        notificationData.id.hashCode,
        notificationData.title,
        notificationData.body,
        _getNotificationDetails(notificationData),
        payload: notificationData.payload?.toString(),
      );

      print(
        '[SUCCESS] [NotificationService] Notification shown: ${notificationData.title}',
      );
    } catch (e) {
      print('[ERROR] [NotificationService] Error showing notification: $e');
    }
  }

  NotificationDetails _getNotificationDetails(
    NotificationData notificationData,
  ) {
    String channelId = 'general_channel';
    Importance importance = Importance.defaultImportance;
    Priority priority = Priority.defaultPriority;

    switch (notificationData.type) {
      case NotificationType.pointsGained:
        channelId = 'points_channel';
        importance = Importance.high;
        priority = Priority.high;
        break;
      case NotificationType.achievementUnlocked:
        channelId = 'achievement_channel';
        importance = Importance.max;
        priority = Priority.max;
        break;
      default:
        channelId = 'general_channel';
        break;
    }

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        _getChannelName(notificationData.type),
        channelDescription: _getChannelDescription(notificationData.type),
        importance: importance,
        priority: priority,
        enableVibration: true,
        playSound: true,
        icon: '@mipmap/launcher_icon',
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  String _getChannelName(NotificationType type) {
    switch (type) {
      case NotificationType.pointsGained:
        return 'Points Updates';
      case NotificationType.achievementUnlocked:
        return 'Achievements';
      default:
        return 'General Updates';
    }
  }

  String _getChannelDescription(NotificationType type) {
    switch (type) {
      case NotificationType.pointsGained:
        return 'Notifications for points gained by your players';
      case NotificationType.achievementUnlocked:
        return 'Notifications for unlocked achievements';
      default:
        return 'General app notifications';
    }
  }

  // Convenience methods for different notification types

  Future<void> showPointsNotification({
    required int pointsGained,
    required String playerName,
    required String reason,
    String? imageUrl,
  }) async {
    final notification = PointsNotificationData.create(
      pointsGained: pointsGained,
      playerName: playerName,
      reason: reason,
      imageUrl: imageUrl,
    );
    await showNotification(notification);
  }

  Future<void> showAchievementNotification({
    required String achievementName,
    required String achievementDescription,
    String? reward,
    String? imageUrl,
  }) async {
    final notification = AchievementNotificationData.create(
      achievementName: achievementName,
      achievementDescription: achievementDescription,
      reward: reward,
      imageUrl: imageUrl,
    );
    await showNotification(notification);
  }

  Future<void> showGeneralNotification({
    required String title,
    required String body,
    NotificationPriority priority = NotificationPriority.normal,
    Map<String, dynamic>? payload,
    String? imageUrl,
  }) async {
    final notification = NotificationData(
      id: 'general_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      body: body,
      type: NotificationType.general,
      priority: priority,
      payload: payload,
      scheduledTime: DateTime.now(),
      imageUrl: imageUrl,
    );
    await showNotification(notification);
  }

  // Notification management methods

  Future<void> markAsRead(String notificationId) async {
    try {
      final index = notifications.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        notifications[index] = notifications[index].copyWith(isRead: true);
        _updateUnreadCount();
        await _saveNotifications();
      }
    } catch (e) {
      print(
        '[ERROR] [NotificationService] Error marking notification as read: $e',
      );
    }
  }

  Future<void> markAllAsRead() async {
    try {
      // Clear badge count
      try {
        Get.find<BadgeService>().clearBadge();
      } catch (_) {}

      for (int i = 0; i < notifications.length; i++) {
        notifications[i] = notifications[i].copyWith(isRead: true);
      }
      _updateUnreadCount();
      await _saveNotifications();
    } catch (e) {
      print(
        '[ERROR] [NotificationService] Error marking all notifications as read: $e',
      );
    }
  }

  Future<void> clearAllNotifications() async {
    try {
      notifications.clear();
      unreadCount.value = 0;
      _welcomeNotificationInProgress = false; // Reset progress flag
      await _saveNotifications();
    } catch (e) {
      print('[ERROR] [NotificationService] Error clearing notifications: $e');
    }
  }

  Future<void> deleteNotification(String notificationId) async {
    try {
      notifications.removeWhere((n) => n.id == notificationId);
      _updateUnreadCount();
      await _saveNotifications();
    } catch (e) {
      print('[ERROR] [NotificationService] Error deleting notification: $e');
    }
  }

  // Getter methods
  List<NotificationData> get unreadNotifications =>
      notifications.where((n) => !n.isRead).toList();

  List<NotificationData> get readNotifications =>
      notifications.where((n) => n.isRead).toList();

  List<NotificationData> getNotificationsByType(NotificationType type) =>
      notifications.where((n) => n.type == type).toList();

  /// Reset welcome notification progress flag (for testing or manual reset)
  void resetWelcomeNotificationProgress() {
    _welcomeNotificationInProgress = false;
    print('[INFO] Welcome notification progress flag reset');
  }

  /// Send welcome notification after FCM token registration
  Future<bool> sendWelcomeNotification() async {
    try {
      print(
        '[INFO] Sending welcome notification after FCM token registration...',
      );

      // Prevent duplicate notifications during the same session
      if (_welcomeNotificationInProgress) {
        print(
          '[INFO] Welcome notification already in progress, skipping duplicate...',
        );
        return true;
      }

      // Check if welcome notification was already sent locally (additional safety)
      const String welcomeNotificationKey = 'welcome_notification_sent_v1';
      final bool welcomeNotificationSent =
          _box.read(welcomeNotificationKey) ?? false;

      if (welcomeNotificationSent) {
        print('[INFO] Welcome notification already sent locally, skipping...');
        return true;
      }

      // Set flag to prevent concurrent calls
      _welcomeNotificationInProgress = true;

      if (!Get.isRegistered<ApiService>()) {
        print('[ERROR] ApiService not registered');
        _welcomeNotificationInProgress = false;
        return false;
      }

      final apiService = Get.find<ApiService>();
      final response = await apiService.post(
        '/api/notifications/send-welcome',
        body: {},
      );

      if (response.success) {
        print('[SUCCESS] Welcome notification sent successfully');

        // Mark as sent locally to prevent future attempts
        await _box.write(welcomeNotificationKey, true);

        _welcomeNotificationInProgress = false;
        return true;
      } else {
        print(
          '[ERROR] Failed to send welcome notification: ${response.message}',
        );
        _welcomeNotificationInProgress = false;
        return false;
      }
    } catch (e) {
      print('[ERROR] Error sending welcome notification: $e');
      _welcomeNotificationInProgress = false;
      return false;
    }
  }
}
