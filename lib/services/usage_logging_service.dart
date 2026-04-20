import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../services/auth_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io' show Platform;

/// Service for logging user activities and app usage
class UsageLoggingService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = Get.find<AuthService>();
  
  String? _currentSessionId;
  Map<String, dynamic>? _deviceInfo;
  String? _appVersion;

  @override
  void onInit() {
    super.onInit();
    _initializeSession();
  }

  /// Initialize session and device info
  Future<void> _initializeSession() async {
    try {
      _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
      
      // Get basic device info - check web first since Platform doesn't work on web
      if (kIsWeb) {
        _deviceInfo = {
          'platform': 'web',
        };
      } else if (Platform.isAndroid) {
        _deviceInfo = {
          'platform': 'android',
        };
      } else if (Platform.isIOS) {
        _deviceInfo = {
          'platform': 'ios',
        };
      } else {
        _deviceInfo = {
          'platform': Platform.operatingSystem.toLowerCase(),
        };
      }
      
      _appVersion = '1.0.0';
    } catch (e) {
      print('Error initializing usage logging session: $e');
      _deviceInfo = {
        'platform': 'unknown',
      };
    }
  }

  /// Log a screen view
  Future<void> logScreenView(String screenName) async {
    try {
      final user = _authService.user.value;
      if (user == null) return;

      final deviceInfo = _deviceInfo ?? {'platform': 'unknown'};
      final platform = deviceInfo['platform'] ?? 'unknown';
      final expiresAt = Timestamp.fromDate(
        DateTime.now().toUtc().add(const Duration(hours: 24)),
      );
      
      await _firestore.collection('usageLogs').add({
        'logId': _firestore.collection('usageLogs').doc().id,
        'userId': user.uid,
        'sessionId': _currentSessionId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        'timestamp': FieldValue.serverTimestamp(),
        'expiresAt': expiresAt,
        'activityType': 'screen_view',
        'screen': screenName,
        'success': true,
        'platform': platform,
        'deviceInfo': deviceInfo,
        'appVersion': _appVersion,
      });
    } catch (e) {
      print('Error logging screen view: $e');
      // Don't throw - logging failures shouldn't break the app
    }
  }

  /// Log a user action
  Future<void> logAction(String action, {String? screen, Map<String, dynamic>? metadata}) async {
    try {
      final user = _authService.user.value;
      if (user == null) return;

      final deviceInfo = _deviceInfo ?? {'platform': 'unknown'};
      final platform = deviceInfo['platform'] ?? 'unknown';
      final expiresAt = Timestamp.fromDate(
        DateTime.now().toUtc().add(const Duration(hours: 24)),
      );
      
      await _firestore.collection('usageLogs').add({
        'logId': _firestore.collection('usageLogs').doc().id,
        'userId': user.uid,
        'sessionId': _currentSessionId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        'timestamp': FieldValue.serverTimestamp(),
        'expiresAt': expiresAt,
        'activityType': 'action',
        'action': action,
        'screen': screen,
        'success': true,
        'platform': platform,
        'deviceInfo': deviceInfo,
        'appVersion': _appVersion,
        'metadata': metadata,
      });
    } catch (e) {
      print('Error logging action: $e');
    }
  }

  /// Log an error
  Future<void> logError(String errorMessage, {String? screen, String? action, Map<String, dynamic>? metadata}) async {
    try {
      final user = _authService.user.value;
      if (user == null) return;

      final deviceInfo = _deviceInfo ?? {'platform': 'unknown'};
      final platform = deviceInfo['platform'] ?? 'unknown';
      final expiresAt = Timestamp.fromDate(
        DateTime.now().toUtc().add(const Duration(hours: 24)),
      );
      
      await _firestore.collection('usageLogs').add({
        'logId': _firestore.collection('usageLogs').doc().id,
        'userId': user.uid,
        'sessionId': _currentSessionId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        'timestamp': FieldValue.serverTimestamp(),
        'expiresAt': expiresAt,
        'activityType': 'error',
        'screen': screen,
        'action': action,
        'success': false,
        'errorMessage': errorMessage,
        'platform': platform,
        'deviceInfo': deviceInfo,
        'appVersion': _appVersion,
        'metadata': metadata,
      });
    } catch (e) {
      print('Error logging error: $e');
    }
  }
}

