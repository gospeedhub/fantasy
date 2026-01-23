import 'package:get/get.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'fcm_service.dart';
import 'settings_service.dart';

class NotificationHandler extends GetxController {
  final FCMService _fcmService = Get.find<FCMService>();
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // Settings service reference
  SettingsService? _settingsService;

  @override
  void onInit() {
    super.onInit();
    _setupNotificationChannels();
    _setupSettingsService();
  }

  /// Set up Android notification channels
  Future<void> _setupNotificationChannels() async {
    try {
      print('🔔 [NotificationHandler] Setting up notification channels...');

      const AndroidNotificationChannel defaultChannel =
          AndroidNotificationChannel(
            'fantasy_league_default',
            'Fantasy League Notifications',
            description: 'General notifications from Fantasy League',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          );

      const AndroidNotificationChannel scoringChannel =
          AndroidNotificationChannel(
            'fantasy_league_scoring',
            'Player Scoring Updates',
            description: 'Notifications when your players score points',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          );

      const AndroidNotificationChannel matchChannel =
          AndroidNotificationChannel(
            'fantasy_league_matches',
            'Match Updates',
            description: 'Notifications about match events and updates',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          );

      const AndroidNotificationChannel leagueChannel =
          AndroidNotificationChannel(
            'fantasy_league_league',
            'League Updates',
            description: 'Notifications about league standings and changes',
            importance: Importance.defaultImportance,
            playSound: true,
            enableVibration: true,
          );

      const AndroidNotificationChannel predictionChannel =
          AndroidNotificationChannel(
            'fantasy_league_predictions',
            'Prediction Results',
            description: 'Notifications about prediction results and bonuses',
            importance: Importance.defaultImportance,
            playSound: true,
            enableVibration: true,
          );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(defaultChannel);

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(scoringChannel);

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(matchChannel);

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(leagueChannel);

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(predictionChannel);

      print('[SUCCESS] [NotificationHandler] Notification channels created');
    } catch (e) {
      print(
        '[ERROR] [NotificationHandler] Error setting up notification channels: $e',
      );
    }
  }

  /// Show local notification for FCM foreground messages
  Future<void> showFCMNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
    String? channelId,
  }) async {
    try {
      // Check if user has enabled notifications
      if (!_shouldShowNotification()) {
        print(
          '🔔 [NotificationHandler] Notification blocked - user has disabled notifications in app settings',
        );
        return;
      }

      print('🔔 [NotificationHandler] Showing FCM notification: $title');

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
            'fantasy_league_default',
            'Fantasy League Notifications',
            channelDescription: 'General notifications from Fantasy League',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            icon: '@mipmap/launcher_icon',
          );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _localNotifications.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000),
        title,
        body,
        notificationDetails,
        payload: data?.toString(),
      );

      // Also add to your existing notification service
      // Add to existing notification service
      // Note: You'll need to create a NotificationData object based on your existing model
      // _notificationService.showNotification(notificationData);

      print('[SUCCESS] [NotificationHandler] FCM notification shown');
    } catch (e) {
      print('[ERROR] [NotificationHandler] Error showing FCM notification: $e');
    }
  }

  /// Show scoring notification
  Future<void> showScoringNotification({
    required String playerName,
    required String action,
    required int points,
    String? teamName,
  }) async {
    final title = '[GOAL] Player Scored!';
    final body =
        '$playerName $action! +$points points${teamName != null ? ' for $teamName' : ''}';

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'fantasy_league_scoring',
          'Player Scoring Updates',
          channelDescription: 'Notifications when your players score points',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/launcher_icon',
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      notificationDetails,
      payload: 'scoring',
    );

    // Add to existing notification service
    // Note: You'll need to create a NotificationData object based on your existing model
    // _notificationService.showNotification(notificationData);
  }

  /// Show match update notification
  Future<void> showMatchNotification({
    required String title,
    required String body,
    String? matchId,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'fantasy_league_matches',
          'Match Updates',
          channelDescription: 'Notifications about match events and updates',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/launcher_icon',
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      notificationDetails,
      payload: matchId,
    );

    // Add to existing notification service
    // Note: You'll need to create a NotificationData object based on your existing model
    // _notificationService.showNotification(notificationData);
  }

  /// Show league update notification
  Future<void> showLeagueNotification({
    required String title,
    required String body,
    String? leagueId,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'fantasy_league_league',
          'League Updates',
          channelDescription:
              'Notifications about league standings and changes',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/launcher_icon',
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      notificationDetails,
      payload: leagueId,
    );

    // Add to existing notification service
    // Note: You'll need to create a NotificationData object based on your existing model
    // _notificationService.showNotification(notificationData);
  }

  /// Show prediction result notification
  Future<void> showPredictionNotification({
    required String title,
    required String body,
    bool isCorrect = false,
    int? bonusPoints,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'fantasy_league_predictions',
          'Prediction Results',
          channelDescription:
              'Notifications about prediction results and bonuses',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/launcher_icon',
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      notificationDetails,
      payload: 'prediction',
    );

    // Add to existing notification service
    // Note: You'll need to create a NotificationData object based on your existing model
    // _notificationService.showNotification(notificationData);
  }

  /// Handle notification tap
  void handleNotificationTap(String? payload) {
    print(
      '🔔 [NotificationHandler] Notification tapped with payload: $payload',
    );

    if (payload == null) {
      Get.toNamed('/home');
      return;
    }

    // Handle different payload types
    switch (payload) {
      case 'scoring':
        Get.toNamed('/my-team');
        break;
      case 'prediction':
        Get.toNamed('/predictions');
        break;
      default:
        if (payload.startsWith('match_')) {
          Get.toNamed('/matches');
        } else if (payload.startsWith('league_')) {
          Get.toNamed('/leagues');
        } else {
          Get.toNamed('/home');
        }
    }
  }

  /// Check if notifications are enabled
  bool get areNotificationsEnabled => _fcmService.hasPermission.value;

  /// Get FCM token
  String? get fcmToken => _fcmService.getCurrentToken();

  /// Set up settings service
  void _setupSettingsService() {
    try {
      _settingsService = Get.find<SettingsService>();
      print('🔔 [NotificationHandler] Settings service connected');
    } catch (e) {
      print(
        '[WARNING] [NotificationHandler] Settings service not available: $e',
      );
    }
  }

  /// Check if notification should be shown based on user preferences
  bool _shouldShowNotification() {
    try {
      // Check if settings service is available
      if (_settingsService == null) {
        _settingsService = Get.find<SettingsService>();
      }

      // Check user's notification preference
      final userEnabled =
          _settingsService?.pushNotificationsEnabled.value ?? false;

      print(
        '🔔 [NotificationHandler] User notification preference: $userEnabled',
      );
      return userEnabled;
    } catch (e) {
      print(
        '[ERROR] [NotificationHandler] Error checking notification preference: $e',
      );
      // Default to showing notifications if we can't check preferences
      return true;
    }
  }

  /// Check if notifications are fully enabled (permission + user preference)
  bool get areNotificationsFullyEnabled {
    return _fcmService.hasPermission.value && _shouldShowNotification();
  }

  /// Refresh notification settings
  Future<void> refreshNotificationSettings() async {
    await _fcmService.refreshPermissionStatus();
  }
}
