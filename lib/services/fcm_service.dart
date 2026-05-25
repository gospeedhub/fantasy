import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'notification_handler.dart';
import 'settings_service.dart';
import 'badge_service.dart';
import '../constants/firestore_collections.dart';

class FCMService extends GetxController {
  static const String _fcmTokenKey = 'fcm_token_v1';
  static const String _fcmPermissionKey = 'fcm_permission_v1';

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GetStorage _box = GetStorage();

  final RxBool isInitialized = false.obs;
  final RxBool hasPermission = false.obs;
  final RxString fcmToken = ''.obs;
  final RxString currentUserId = ''.obs;

  // Settings service reference
  SettingsService? _settingsService;

  // Background message handler
  static Future<void> _firebaseMessagingBackgroundHandler(
    RemoteMessage message,
  ) async {
    print(
      ' [FCM Background] Received background message: ${message.messageId}',
    );
    print('[FCM Background] Title: ${message.notification?.title}');
    print(' [FCM Background] Body: ${message.notification?.body}');
    print(' [FCM Background] Data: ${message.data}');

    // Handle background notification logic here
    // Note: You cannot show UI or use GetX controllers in background handler
  }

  @override
  void onInit() {
    super.onInit();
    _initializeFCM();
    _setupAuthListener();
    _setupSettingsListener();
    _setupAppLifecycleListener();
  }

  Future<void> _initializeFCM() async {
    try {
      print('[INFO] [FCMService] Initializing Firebase Cloud Messaging...');

      // Set up background message handler
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );

      // Request permission
      await _requestPermission();

      // Get FCM token
      await _getFCMToken();

      // Set up message handlers
      _setupMessageHandlers();

      isInitialized.value = true;
      print('[SUCCESS] [FCMService] FCM initialized successfully');

      // Clear badge count on initialization
      try {
        Get.find<BadgeService>().clearBadge();
      } catch (_) {}
    } catch (e) {
      print('[ERROR] [FCMService] FCM initialization failed: $e');
    }
  }

  Future<void> _requestPermission() async {
    try {
      print('[INFO] [FCMService] Requesting notification permissions...');

      NotificationSettings settings = await _firebaseMessaging
          .requestPermission(
            alert: true,
            announcement: false,
            badge: true,
            carPlay: false,
            criticalAlert: false,
            provisional: false,
            sound: true,
          );

      hasPermission.value =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      print(
        '[INFO] [FCMService] Permission status: ${settings.authorizationStatus}',
      );
      print('[INFO] [FCMService] Has permission: ${hasPermission.value}');

      // Store permission status
      await _box.write(_fcmPermissionKey, hasPermission.value);

      if (!hasPermission.value) {
        print('[WARNING] [FCMService] Notification permission denied');
      }
    } catch (e) {
      print('[ERROR] [FCMService] Permission request failed: $e');
    }
  }

  Future<void> _getFCMToken() async {
    try {
      if (!hasPermission.value) {
        print('[WARNING] [FCMService] Cannot get FCM token - no permission');
        return;
      }

      print('[INFO] [FCMService] Getting FCM token...');

      String? token = await _firebaseMessaging.getToken();

      if (token != null) {
        fcmToken.value = token;
        await _box.write(_fcmTokenKey, token);

        print('[INFO] [FCMService] FCM token obtained: $token');

        // Store token in Firestore if user is logged in
        if (currentUserId.value.isNotEmpty) {
          await _storeTokenInFirestore(token);
        }
      } else {
        print('[ERROR] [FCMService] Failed to get FCM token');
      }
    } catch (e) {
      print('[ERROR] [FCMService] Error getting FCM token: $e');
    }
  }

  Future<void> _storeTokenInFirestore(String token) async {
    try {
      if (currentUserId.value.isEmpty) return;

      print(
        '[INFO] [FCMService] Storing FCM token in Firestore for user: ${currentUserId.value}',
      );

      await _firestore.collection(FirestoreCollections.users).doc(currentUserId.value).update({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        'lastSeen': FieldValue.serverTimestamp(),
      });

      print('[SUCCESS] [FCMService] FCM token stored in Firestore');
    } catch (e) {
      print('[ERROR] [FCMService] Error storing FCM token: $e');
    }
  }

  /// Public method to store FCM token in Firestore (for external use)
  Future<void> storeTokenInFirestore(String token) async {
    await _storeTokenInFirestore(token);
  }

  void _setupMessageHandlers() {
    // Handle foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print(' [FCM Foreground] Received message: ${message.messageId}');
      print(' [FCM Foreground] Title: ${message.notification?.title}');
      print(' [FCM Foreground] Body: ${message.notification?.body}');
      print(' [FCM Foreground] Data: ${message.data}');

      // Show local notification when app is in foreground
      _showLocalNotification(message);
    });

    // Handle notification tap when app is in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print(' [FCM Background Tap] Notification tapped: ${message.messageId}');
      _handleNotificationTap(message);
    });

    // Handle notification tap when app is terminated
    _firebaseMessaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print(
          ' [FCM Terminated Tap] App opened from notification: ${message.messageId}',
        );
        _handleNotificationTap(message);
      }
    });

    // Handle token refresh
    _firebaseMessaging.onTokenRefresh.listen((String token) {
      print(
        '[INFO] [FCMService] Token refreshed: ${token.substring(0, 20)}...',
      );
      fcmToken.value = token;
      _box.write(_fcmTokenKey, token);

      if (currentUserId.value.isNotEmpty) {
        _storeTokenInFirestore(token);
      }
    });
  }

  void _setupAuthListener() {
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        currentUserId.value = user.uid;
        print('[INFO] [FCMService] User logged in: ${user.uid}');

        // Store FCM token for logged-in user
        if (fcmToken.value.isNotEmpty) {
          _storeTokenInFirestore(fcmToken.value);
        }
      } else {
        currentUserId.value = '';
        print('[INFO] [FCMService] User logged out');
      }
    });
  }

  void _showLocalNotification(RemoteMessage message) {
    try {
      // Check if user has enabled notifications in app settings
      if (!_shouldShowNotification()) {
        print(
          ' [FCMService] Notification blocked - user has disabled notifications in app settings',
        );
        return;
      }

      // Use the NotificationHandler to show the notification
      final notificationHandler = Get.find<NotificationHandler>();

      notificationHandler.showFCMNotification(
        title: message.notification?.title ?? 'Fantasy League',
        body: message.notification?.body ?? 'New notification',
        data: message.data,
      );

      print(' [FCMService] Local notification shown for foreground message');
    } catch (e) {
      print('[ERROR] [FCMService] Error showing local notification: $e');
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    print(' [FCMService] Handling notification tap');
    print(' [FCMService] Data: ${message.data}');
 
    // Clear badge count
    try {
      Get.find<BadgeService>().clearBadge();
    } catch (_) {}

    // Handle deep linking based on notification data
    final data = message.data;

    if (data.containsKey('type')) {
      switch (data['type']) {
        case 'player_score':
          _navigateToPlayerDetails(data);
          break;
        case 'match_update':
          _navigateToMatchDetails(data);
          break;
        case 'league_update':
          _navigateToLeague(data);
          break;
        case 'prediction_result':
          _navigateToPredictions(data);
          break;
        case 'team_alert':
          _navigateToTeam(data);
          break;
        default:
          _navigateToHome();
      }
    } else {
      _navigateToHome();
    }
  }

  void _navigateToPlayerDetails(Map<String, dynamic> data) {
    if (data.containsKey('playerId')) {
      Get.toNamed('/player-details', arguments: {'playerId': data['playerId']});
    } else {
      _navigateToHome();
    }
  }

  void _navigateToMatchDetails(Map<String, dynamic> data) {
    if (data.containsKey('matchId')) {
      Get.toNamed('/match-details', arguments: {'matchId': data['matchId']});
    } else {
      _navigateToHome();
    }
  }

  void _navigateToLeague(Map<String, dynamic> data) {
    if (data.containsKey('leagueId')) {
      Get.toNamed('/league-details', arguments: {'leagueId': data['leagueId']});
    } else {
      Get.toNamed('/leagues');
    }
  }

  void _navigateToPredictions(Map<String, dynamic> data) {
    Get.toNamed('/predictions');
  }

  void _navigateToTeam(Map<String, dynamic> data) {
    Get.toNamed('/my-team');
  }

  void _navigateToHome() {
    Get.toNamed('/home');
  }

  // Public methods for external use

  /// Subscribe to a topic
  Future<bool> subscribeToTopic(String topic) async {
    try {
      if (!hasPermission.value) {
        print(
          '[WARNING] [FCMService] Cannot subscribe to topic - no permission',
        );
        return false;
      }

      print('[INFO] [FCMService] Subscribing to topic: $topic');
      await _firebaseMessaging.subscribeToTopic(topic);
      print('[SUCCESS] [FCMService] Subscribed to topic: $topic');
      return true;
    } catch (e) {
      print('[ERROR] [FCMService] Error subscribing to topic: $e');
      return false;
    }
  }

  /// Unsubscribe from a topic
  Future<bool> unsubscribeFromTopic(String topic) async {
    try {
      print('[INFO] [FCMService] Unsubscribing from topic: $topic');
      await _firebaseMessaging.unsubscribeFromTopic(topic);
      print('[SUCCESS] [FCMService] Unsubscribed from topic: $topic');
      return true;
    } catch (e) {
      print('[ERROR] [FCMService] Error unsubscribing from topic: $e');
      return false;
    }
  }

  /// Get current FCM token
  String? getCurrentToken() {
    return fcmToken.value.isNotEmpty ? fcmToken.value : null;
  }

  /// Check if FCM is ready
  bool get isReady => isInitialized.value && hasPermission.value;

  /// Refresh FCM token
  Future<void> refreshToken() async {
    await _getFCMToken();
  }

  /// Clear FCM token (for logout)
  Future<void> clearToken() async {
    try {
      if (currentUserId.value.isNotEmpty) {
        // Remove token from Firestore
        await _firestore.collection(FirestoreCollections.users).doc(currentUserId.value).update({
          'fcmToken': FieldValue.delete(),
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        });
      }

      // Clear local token
      fcmToken.value = '';
      await _box.remove(_fcmTokenKey);

      print('[SUCCESS] [FCMService] FCM token cleared');
    } catch (e) {
      print('[ERROR] [FCMService] Error clearing FCM token: $e');
    }
  }

  /// Test FCM functionality
  Future<bool> testFCM() async {
    try {
      if (!isReady) {
        print('[WARNING] [FCMService] FCM not ready for testing');
        return false;
      }

      print('[INFO] [FCMService] Testing FCM functionality...');
      print('[INFO] [FCMService] Token: ${fcmToken.value.substring(0, 20)}...');
      print('[INFO] [FCMService] Permission: ${hasPermission.value}');
      print('[INFO] [FCMService] User ID: ${currentUserId.value}');

      return true;
    } catch (e) {
      print('[ERROR] [FCMService] FCM test failed: $e');
      return false;
    }
  }

  /// Set up settings service listener
  void _setupSettingsListener() {
    try {
      _settingsService = Get.find<SettingsService>();
      print('[INFO] [FCMService] Settings service connected');
    } catch (e) {
      print('[WARNING] [FCMService] Settings service not available: $e');
    }
  }

  /// Set up app lifecycle listener for permission monitoring
  void _setupAppLifecycleListener() {
    // Listen for app state changes
    SystemChannels.lifecycle.setMessageHandler((String? message) async {
      if (message == 'AppLifecycleState.resumed') {
        print('[INFO] [FCMService] App resumed - checking permission status');
        await _checkPermissionStatus();

        // Clear notification badge count when app is resumed
        try {
          Get.find<BadgeService>().clearBadge();
        } catch (_) {}
      }
      return null;
    });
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

      print('[INFO] [FCMService] User notification preference: $userEnabled');
      return userEnabled;
    } catch (e) {
      print('[ERROR] [FCMService] Error checking notification preference: $e');
      // Default to showing notifications if we can't check preferences
      return true;
    }
  }

  /// Check current permission status
  Future<void> _checkPermissionStatus() async {
    try {
      print('[INFO] [FCMService] Checking current permission status...');

      final settings = await _firebaseMessaging.getNotificationSettings();
      final newPermissionStatus =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      if (newPermissionStatus != hasPermission.value) {
        print(
          '[INFO] [FCMService] Permission status changed: ${hasPermission.value} -> $newPermissionStatus',
        );
        hasPermission.value = newPermissionStatus;
        await _box.write(_fcmPermissionKey, newPermissionStatus);

        // If permission was granted, get new token
        if (newPermissionStatus && fcmToken.value.isEmpty) {
          await _getFCMToken();
        }

        // If permission was revoked, clear token
        if (!newPermissionStatus) {
          await clearToken();
        }
      }
    } catch (e) {
      print('[ERROR] [FCMService] Error checking permission status: $e');
    }
  }

  /// Force refresh permission status
  Future<void> refreshPermissionStatus() async {
    await _checkPermissionStatus();
  }

  /// Check if notifications are enabled (both permission and user preference)
  bool get areNotificationsFullyEnabled {
    return hasPermission.value && _shouldShowNotification();
  }

  /// Get current permission status
  AuthorizationStatus? get currentPermissionStatus {
    return hasPermission.value
        ? AuthorizationStatus.authorized
        : AuthorizationStatus.denied;
  }
}
