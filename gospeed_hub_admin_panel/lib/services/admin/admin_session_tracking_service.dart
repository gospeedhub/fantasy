import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'admin_auth_service.dart';
import '../../constants/firestore_collections.dart';
import '../../models/admin/admin_user_model.dart';

/// Service for tracking admin sessions and activities
/// Synchronizes management sessions with the authoritative userSessions collection
class AdminSessionTrackingService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  final RxnString _sessionId = RxnString();
  final RxBool _isStarting = false.obs;

  StreamSubscription<AdminUser?>? _adminSubscription;
  StreamSubscription<String>? _docIdSubscription;

  /// Accessor for current session id
  String? get currentSessionId => _sessionId.value;
  bool get hasActiveSession => _sessionId.value != null;

  @override
  void onInit() {
    super.onInit();
    _setupAuthListeners();
  }

  @override
  void onClose() {
    if (hasActiveSession) {
      endSession(reason: 'service_closed');
    }
    _adminSubscription?.cancel();
    _docIdSubscription?.cancel();
    super.onClose();
  }

  void _setupAuthListeners() {
    final authService = Get.find<AdminAuthService>();

    // Listen to admin changes
    _adminSubscription = authService.currentAdmin.listen((admin) {
      if (admin == null) {
        endSession(reason: 'logout');
      } else {
        // We wait for the docId specifically to ensure we have the correct identifier
      }
    });

    // Listen to document ID changes - this is the authoritative trigger for session start
    _docIdSubscription = authService.adminDocumentId.listen((docId) {
      if (docId.isNotEmpty) {
        ensureSessionStarted(entryPoint: 'login_verified');
      }
    });

    // Check if already logged in on initialization
    if (authService.adminDocumentId.value.isNotEmpty) {
      ensureSessionStarted(entryPoint: 'service_init');
    }
  }

  /// Ensures a session is started for the currently logged-in admin
  Future<void> ensureSessionStarted({String entryPoint = 'auto'}) async {
    final authService = Get.find<AdminAuthService>();
    final adminId = authService.adminDocumentId.value;

    if (adminId.isEmpty || hasActiveSession || _isStarting.value) {
      return;
    }

    await _startSession(adminId: adminId, entryPoint: entryPoint);
  }

  Future<void> _startSession({
    required String adminId,
    required String entryPoint,
  }) async {
    if (_isStarting.value) return;
    _isStarting.value = true;

    try {
      final now = DateTime.now();
      final sessionId = 'admin_${adminId}_${now.millisecondsSinceEpoch}';
      final timestamp = Timestamp.fromDate(now);

      // Collect device info
      final payload = await _buildPlatformPayload(entryPoint: entryPoint);

      final dayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      final sessionData = {
        'userId': adminId,
        'sessionId': sessionId,
        'startedAt': timestamp,
        'lastActivityAt': timestamp,
        'updatedAt': timestamp,
        'isActive': true,
        'durationSeconds': 0,
        'totalActions': 0,
        'actionCounts': <String, int>{},
        'portalType': 'admin_panel',
        'loginMethod': 'email',
        'entryPoint': entryPoint,
        'platform': payload['platform'] ?? 'web',
        'appVersion': '1.0.0',
        'timeZone': now.timeZoneName,
        'timeZoneOffsetMinutes': now.timeZoneOffset.inMinutes,
        'deviceInfo': payload['deviceInfo'] ?? {},
        'deviceName': payload['deviceName'],
        'deviceModel': payload['deviceModel'],
        'osVersion': payload['osVersion'],
        'dayKey': dayKey,
        'monthKey': monthKey,
      };

      // Record session in userSessions collection
      await _firestore
          .collection('userSessions')
          .doc(sessionId)
          .set(sessionData);

      // Link session to admin user document
      await _firestore
          .collection(FirestoreCollections.adminUsers)
          .doc(adminId)
          .update({
            'currentSessionId': sessionId,
            'lastLoginAt': timestamp,
            'lastActiveAt': timestamp,
          });

      _sessionId.value = sessionId;
      print('[AdminSessionTracking] Session started: $sessionId');

      // Record initial login activity immediately so dashboard doesn't show 0 activity
      await recordEvent(
        eventType: 'admin_login',
        metadata: {'entryPoint': entryPoint},
      );
    } catch (e) {
      print('[AdminSessionTracking] Error starting session: $e');
    } finally {
      _isStarting.value = false;
    }
  }

  /// Ends the current active session
  Future<void> endSession({String reason = 'manual_exit'}) async {
    final sessionId = _sessionId.value;
    if (sessionId == null) return;

    try {
      final now = DateTime.now();
      final timestamp = Timestamp.fromDate(now);

      final sessionRef = _firestore.collection('userSessions').doc(sessionId);
      final sessionDoc = await sessionRef.get();

      if (sessionDoc.exists) {
        final data = sessionDoc.data()!;
        final startedAt = (data['startedAt'] as Timestamp).toDate();
        final durationSeconds = now.difference(startedAt).inSeconds;

        await sessionRef.update({
          'isActive': false,
          'endedAt': timestamp,
          'updatedAt': timestamp,
          'durationSeconds': durationSeconds,
          'endReason': reason,
        });

        // Clear current session from admin doc
        final adminId = data['userId'] as String;
        await _firestore
            .collection(FirestoreCollections.adminUsers)
            .doc(adminId)
            .update({
              'currentSessionId': FieldValue.delete(),
              'lastActiveAt': timestamp,
            });
      }
    } catch (e) {
      print('[AdminSessionTracking] Error ending session: $e');
    } finally {
      _sessionId.value = null;
    }
  }

  /// Records an activity event in the current session
  Future<void> recordEvent({
    required String eventType,
    String? screenName,
    Map<String, dynamic>? metadata,
  }) async {
    final sessionId = _sessionId.value;
    if (sessionId == null) return;

    try {
      final now = DateTime.now();
      final timestamp = Timestamp.fromDate(now);

      final sessionRef = _firestore.collection('userSessions').doc(sessionId);

      final updates = <String, dynamic>{
        'lastActivityAt': timestamp,
        'updatedAt': timestamp,
        'totalActions': FieldValue.increment(1),
        'actionCounts.$eventType': FieldValue.increment(1),
      };

      if (screenName != null) {
        updates['currentScreen'] = screenName;
      }

      if (metadata != null) {
        // Append to metadata if needed, but the basic schema uses a map
        updates['metadata'] = metadata;
      }

      await sessionRef.update(updates);
    } catch (e) {
      print('[AdminSessionTracking] Error recording event: $e');
    }
  }

  Future<Map<String, dynamic>> _buildPlatformPayload({
    required String entryPoint,
  }) async {
    final platformName = kIsWeb
        ? 'web'
        : GetPlatform.isAndroid
        ? 'android'
        : GetPlatform.isIOS
        ? 'ios'
        : 'desktop';

    Map<String, dynamic> deviceInfoMap = {};
    String? deviceName;
    String? deviceModel;
    String? osVersion;

    try {
      if (kIsWeb) {
        final webInfo = await _deviceInfo.webBrowserInfo;
        deviceName = webInfo.browserName.name;
        deviceModel = webInfo.platform;
        osVersion = webInfo.userAgent;
        deviceInfoMap = {
          'browser': webInfo.browserName.name,
          'platform': webInfo.platform,
          'language': webInfo.language,
        };
      } else {
        // Mobile fallback
        deviceInfoMap = {'platform': platformName};
      }
    } catch (e) {
      print('[AdminSessionTracking] Error building platform payload: $e');
    }

    return {
      'platform': platformName,
      'deviceInfo': deviceInfoMap,
      'deviceName': deviceName,
      'deviceModel': deviceModel,
      'osVersion': osVersion,
    };
  }
}
