import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';

/// Handles session level tracking for authenticated users.
/// Creates explicit login sessions and tracks events (NO periodic heartbeats).
/// Events are tracked only on specific user actions to minimize Firestore writes.
/// Writes directly to Firestore without backend dependency.
class SessionTrackingService extends GetxService with WidgetsBindingObserver {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  final RxnString _sessionId = RxnString();
  final RxBool _isStarting = false.obs;

  StreamSubscription<User?>? _authSubscription;
  String _pendingLoginMethod = 'auto_restore';

  // NO heartbeat timer - tracking only on specific events

  /// Accessor for current session id.
  String? get currentSessionId => _sessionId.value;

  bool get hasActiveSession => _sessionId.value != null;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _authSubscription = _auth.authStateChanges().listen(_handleAuthChange);

    if (_auth.currentUser != null) {
      Future.microtask(() {
        ensureSessionStarted(
          loginMethod: 'auto_restore',
          entryPoint: 'app_boot',
        );
      });
    }
  }

  @override
  void onClose() {
    // End session when service is closing
    if (hasActiveSession) {
      endSession(reason: 'service_closed');
    }

    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    // No heartbeat timer to cancel
    super.onClose();
  }

  /// Called by AuthService to hint which login path created the next session.
  void setLoginContext(String loginMethod) {
    _pendingLoginMethod = loginMethod;
  }

  Future<void> ensureSessionStarted({
    String loginMethod = 'auto_restore',
    String entryPoint = 'auto',
  }) async {
    if (_auth.currentUser == null) {
      return;
    }

    if (hasActiveSession || _isStarting.value) {
      return;
    }

    await _startSession(loginMethod: loginMethod, entryPoint: entryPoint);
  }

  Future<void> startOrRefreshSession({
    String loginMethod = 'manual',
    String entryPoint = 'auth_flow',
  }) async {
    await endSession(reason: 'session_refresh');
    await _startSession(loginMethod: loginMethod, entryPoint: entryPoint);
  }

  Future<void> _startSession({
    required String loginMethod,
    required String entryPoint,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }

    // CRITICAL: Validate user has email before tracking session
    // This prevents creating ghost/unnamed users from incomplete registrations or stale sessions
    if (user.email == null || user.email!.isEmpty) {
      debugPrint(
        '[SessionTracking] [WARNING] User has no email - skipping session tracking',
      );
      print('[SessionTracking] [WARNING] User UID: ${user.uid}');
      print(
        '[SessionTracking] [WARNING] This may be an invalid/ghost user from hot reload or stale session',
      );
      print(
        '[SessionTracking] [WARNING] Valid users should have email from proper authentication flow',
      );
      return; // Don't track session for users without email
    }

    if (_isStarting.value) {
      return;
    }

    _isStarting.value = true;

    try {
      // CRITICAL: Verify user document exists in Firestore before updating
      // User documents should only be created during proper registration/signup flows
      final userDocRef = _firestore.collection('users').doc(user.uid);
      final userDoc = await userDocRef.get();

      if (!userDoc.exists) {
        debugPrint(
          '[SessionTracking] [WARNING] User document does not exist in Firestore for UID: ${user.uid}',
        );
        print('[SessionTracking] [WARNING] Email: ${user.email}');
        print(
          '[SessionTracking] [WARNING] Skipping session tracking - user must complete registration first',
        );
        print(
          '[SessionTracking] [WARNING] User documents should only be created during registration, not here',
        );
        return; // Don't create user document - user must complete registration first
      }

      // Verify user document has required data (email)
      final userData = userDoc.data();
      final hasEmail =
          userData?['email'] != null &&
          (userData!['email'] as String).isNotEmpty;
      if (!hasEmail) {
        debugPrint(
          '[SessionTracking] [WARNING] User document exists but has no email - invalid user data',
        );
        print(
          '[SessionTracking] [WARNING] Skipping session tracking to prevent issues',
        );
        return;
      }

      final payload = await _buildSessionStartPayload(
        loginMethod: loginMethod,
        entryPoint: entryPoint,
      );

      final now = DateTime.now();
      final sessionId = '${user.uid}_${now.millisecondsSinceEpoch}';
      final timestamp = Timestamp.fromDate(now);

      // Calculate day and month keys for analytics
      final dayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      final sessionData = {
        'userId': user.uid,
        'sessionId': sessionId,
        'startedAt': timestamp,
        'lastActivityAt': timestamp,
        'updatedAt': timestamp,
        'isActive': true,
        'durationSeconds': 0,
        'totalActions': 0,
        'actionCounts': <String, int>{},
        'loginMethod': payload['loginMethod'] ?? 'unknown',
        'entryPoint': payload['entryPoint'] ?? 'unknown',
        'platform': payload['platform'] ?? 'unknown',
        'appVersion': payload['appVersion'] ?? 'unknown',
        'timeZone': payload['timeZone'] ?? 'UTC',
        'timeZoneOffsetMinutes': payload['timeZoneOffsetMinutes'] ?? 0,
        'deviceInfo': payload['deviceInfo'] ?? <String, dynamic>{},
        'deviceName': payload['deviceName'],
        'deviceModel': payload['deviceModel'],
        'osVersion': payload['osVersion'],
        'dayKey': dayKey,
        'monthKey': monthKey,
      };

      // Write session to Firestore
      await _firestore
          .collection('userSessions')
          .doc(sessionId)
          .set(sessionData);

      // Update user document - use update() which throws if document doesn't exist
      // We've already verified the document exists above, so this is safe.
      // NOTE: isOnline is handled PRIMARILY by PresenceService.
      // We update lastLoginAt and lastActiveAt here for session metadata.
      await userDocRef.update({
        'lastLoginAt': timestamp,
        'lastActiveAt': timestamp,
        'currentSessionId': sessionId,
        'totalSessions': FieldValue.increment(1),
      });

      _sessionId.value = sessionId;
      debugPrint(
        '[SessionTracking] Session started: $sessionId (direct Firestore write)',
      );
      print(
        '[SessionTracking] Session document written to Firestore: $sessionId',
      );
    } catch (error, stackTrace) {
      debugPrint('[SessionTracking] Failed to start session: $error');
      print('[SessionTracking] Error writing session to Firestore: $error');
      print('[SessionTracking] Stack trace: $stackTrace');
    } finally {
      _isStarting.value = false;
    }
  }

  Future<Map<String, dynamic>> _buildSessionStartPayload({
    required String loginMethod,
    required String entryPoint,
  }) async {
    final now = DateTime.now();
    final timeZoneOffsetMinutes = now.timeZoneOffset.inMinutes;
    final platformName = kIsWeb ? 'web' : Platform.operatingSystem;

    // Try to get device info, but don't fail if it errors
    Map<String, dynamic> deviceInfoMap = {};
    Map<String, String?> structuredDeviceInfo = {
      'deviceName': null,
      'deviceModel': null,
      'osVersion': null,
    };

    try {
      final deviceData = await _deviceInfo.deviceInfo;

      // Convert device data to Firestore-safe map (all values must be primitives)
      final rawData = deviceData.data;
      deviceInfoMap = _convertToFirestoreSafeMap(rawData);

      // Extract structured device information for analytics
      structuredDeviceInfo = _extractStructuredDeviceInfo(
        deviceData,
        platformName,
      );

      if (kIsWeb) {
        print('[SessionTracking] Web device info retrieved: $deviceInfoMap');
        print('[SessionTracking] Web structured info: $structuredDeviceInfo');
      }
    } catch (error, stackTrace) {
      print('[SessionTracking] Warning: Failed to get device info: $error');
      print('[SessionTracking] Stack trace: $stackTrace');
      // Continue with empty device info - session should still be created
    }

    return {
      'loginMethod': loginMethod,
      'entryPoint': entryPoint,
      'platform': platformName,
      'appVersion': const String.fromEnvironment('APP_VERSION').isNotEmpty
          ? const String.fromEnvironment('APP_VERSION')
          : (dotenv.isInitialized ? dotenv.env['APP_VERSION'] : null) ??
                'unknown',
      'deviceInfo': deviceInfoMap,
      'deviceName': structuredDeviceInfo['deviceName'],
      'deviceModel': structuredDeviceInfo['deviceModel'],
      'osVersion': structuredDeviceInfo['osVersion'],
      'timeZone': now.timeZoneName,
      'timeZoneOffsetMinutes': timeZoneOffsetMinutes,
    };
  }

  /// Convert a map to Firestore-safe format (converts enums and objects to strings)
  Map<String, dynamic> _convertToFirestoreSafeMap(Map<String, dynamic> data) {
    final result = <String, dynamic>{};
    for (final entry in data.entries) {
      result[entry.key] = _convertToFirestoreSafeValue(entry.value);
    }
    return result;
  }

  /// Convert a value to Firestore-safe format
  dynamic _convertToFirestoreSafeValue(dynamic value) {
    if (value == null) return null;
    if (value is String || value is int || value is double || value is bool) {
      return value;
    }
    if (value is List) {
      return value.map(_convertToFirestoreSafeValue).toList();
    }
    if (value is Map) {
      return _convertToFirestoreSafeMap(Map<String, dynamic>.from(value));
    }
    // For enums and custom objects, convert to string
    return value.toString();
  }

  /// Extract structured device information from device info data
  Map<String, String?> _extractStructuredDeviceInfo(
    dynamic deviceData,
    String platform,
  ) {
    try {
      if (kIsWeb) {
        // Web platform - extract from WebBrowserInfo
        // Try to access directly from WebBrowserInfo object first
        if (deviceData is WebBrowserInfo) {
          final browserNameStr = deviceData.browserName.name;
          final browserName = browserNameStr.isNotEmpty
              ? browserNameStr
              : 'Unknown Browser';
          final platformName = (deviceData.platform?.isNotEmpty ?? false)
              ? deviceData.platform!
              : 'Web';
          final appVersion = (deviceData.appVersion?.isNotEmpty ?? false)
              ? deviceData.appVersion!
              : 'Unknown';

          return {
            'deviceName': browserName,
            'deviceModel': platformName,
            'osVersion': appVersion,
          };
        }

        // Fallback: try to extract from serialized data map
        try {
          final data = deviceData.data as Map<String, dynamic>;
          String? browserName;

          // Handle browserName which might be a map with 'name' property
          if (data['browserName'] != null) {
            if (data['browserName'] is Map) {
              browserName = (data['browserName'] as Map)['name'] as String?;
            } else {
              browserName = data['browserName'] as String?;
            }
          }

          final platformName = data['platform'] as String? ?? 'Web';
          final appVersion = data['appVersion'] as String? ?? 'Unknown';

          return {
            'deviceName': browserName ?? 'Unknown Browser',
            'deviceModel': platformName,
            'osVersion': appVersion,
          };
        } catch (fallbackError) {
          // If fallback also fails, return default web values
          debugPrint(
            '[SessionTracking] Fallback extraction failed: $fallbackError',
          );
          return {
            'deviceName': 'Unknown Browser',
            'deviceModel': 'Web',
            'osVersion': 'Unknown',
          };
        }
      } else if (Platform.isAndroid) {
        // Android platform - extract from AndroidDeviceInfo
        // Try to access directly from AndroidDeviceInfo object first
        if (deviceData is AndroidDeviceInfo) {
          final model = deviceData.model.isNotEmpty
              ? deviceData.model
              : 'Unknown';
          final manufacturer = deviceData.manufacturer.isNotEmpty
              ? deviceData.manufacturer
              : (deviceData.brand.isNotEmpty ? deviceData.brand : '');
          final deviceName = manufacturer.isNotEmpty
              ? '$manufacturer $model'.trim()
              : model;

          // Access version directly from AndroidDeviceInfo
          final releaseVersion = deviceData.version.release.isNotEmpty
              ? deviceData.version.release
              : 'Unknown';
          final osVersion = releaseVersion != 'Unknown'
              ? 'Android $releaseVersion'
              : 'Unknown';

          return {
            'deviceName': deviceName,
            'deviceModel': model,
            'osVersion': osVersion,
          };
        }

        // Fallback: try to extract from serialized data map
        final data = deviceData.data as Map<String, dynamic>;
        final model =
            data['model'] as String? ?? data['device'] as String? ?? 'Unknown';
        final manufacturer =
            data['manufacturer'] as String? ?? data['brand'] as String? ?? '';
        final deviceName = manufacturer.isNotEmpty
            ? '$manufacturer $model'.trim()
            : model;

        // Try multiple ways to get version
        String osVersion = 'Unknown';

        // Method 1: Direct access from version map
        final versionData = data['version'];
        if (versionData != null) {
          if (versionData is Map<String, dynamic>) {
            final release = versionData['release'] as String?;
            if (release != null && release.isNotEmpty) {
              osVersion = 'Android $release';
            }
          }
        }

        // Method 2: Try nested access patterns
        if (osVersion == 'Unknown') {
          try {
            // Try accessing as nested map
            final versionMap = data['version'] as Map?;
            if (versionMap != null) {
              final release = versionMap['release'] as String?;
              if (release != null && release.isNotEmpty) {
                osVersion = 'Android $release';
              }
            }
          } catch (e) {
            debugPrint('[SessionTracking] Error accessing version map: $e');
          }
        }

        // Method 3: Try from deviceInfoMap structure (if passed differently)
        if (osVersion == 'Unknown' && data.containsKey('version')) {
          final versionObj = data['version'];
          if (versionObj is Map) {
            final release = versionObj['release'];
            if (release != null && release.toString().isNotEmpty) {
              osVersion = 'Android ${release.toString()}';
            }
          }
        }

        return {
          'deviceName': deviceName,
          'deviceModel': model,
          'osVersion': osVersion,
        };
      } else if (Platform.isIOS) {
        // iOS platform - extract from IosDeviceInfo
        // Try to access directly from IosDeviceInfo object first
        if (deviceData is IosDeviceInfo) {
          final name = deviceData.name.isNotEmpty
              ? deviceData.name
              : 'Unknown Device';
          final model = deviceData.model.isNotEmpty
              ? deviceData.model
              : 'Unknown';
          final systemVersion = deviceData.systemVersion.isNotEmpty
              ? deviceData.systemVersion
              : 'Unknown';
          final osVersion = systemVersion != 'Unknown'
              ? 'iOS $systemVersion'
              : 'Unknown';

          return {
            'deviceName': name,
            'deviceModel': model,
            'osVersion': osVersion,
          };
        }

        // Fallback: try to extract from serialized data map
        final data = deviceData.data as Map<String, dynamic>;
        final name = data['name'] as String? ?? 'Unknown Device';
        final model = data['model'] as String? ?? 'Unknown';
        final systemVersion = data['systemVersion'] as String? ?? 'Unknown';
        final osVersion = systemVersion != 'Unknown'
            ? 'iOS $systemVersion'
            : 'Unknown';

        return {
          'deviceName': name,
          'deviceModel': model,
          'osVersion': osVersion,
        };
      } else {
        // Other platforms
        return {
          'deviceName': 'Unknown Device',
          'deviceModel': 'Unknown',
          'osVersion': 'Unknown',
        };
      }
    } catch (e) {
      debugPrint('[SessionTracking] Error extracting device info: $e');
      print('[SessionTracking] Device data type: ${deviceData.runtimeType}');
      print('[SessionTracking] Device data: $deviceData');
      return {
        'deviceName': 'Unknown Device',
        'deviceModel': 'Unknown',
        'osVersion': 'Unknown',
      };
    }
  }

  Future<void> recordEvent({
    required String eventType,
    String? screenName,
    Map<String, dynamic>? metadata,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }

    if (!hasActiveSession) {
      await ensureSessionStarted(
        loginMethod: _pendingLoginMethod,
        entryPoint: 'event_auto_start',
      );
    }

    final sessionId = _sessionId.value;
    if (sessionId == null) {
      return;
    }

    try {
      final sessionRef = _firestore.collection('userSessions').doc(sessionId);
      final sessionDoc = await sessionRef.get();

      if (!sessionDoc.exists) {
        debugPrint('[SessionTracking] Session not found: $sessionId');
        return;
      }

      final sessionData = sessionDoc.data();
      if (sessionData == null) {
        return;
      }

      // Verify session belongs to current user
      if (sessionData['userId'] != user.uid) {
        debugPrint('[SessionTracking] Session does not belong to current user');
        return;
      }

      if (sessionData['isActive'] == false) {
        debugPrint('[SessionTracking] Session already ended');
        return;
      }

      final now = DateTime.now();
      final timestamp = Timestamp.fromDate(now);
      final startedAt =
          (sessionData['startedAt'] as Timestamp?)?.toDate() ?? now;
      final durationSeconds = now
          .difference(startedAt)
          .inSeconds
          .clamp(0, double.infinity)
          .toInt();

      final updates = <String, dynamic>{
        'lastActivityAt': timestamp,
        'updatedAt': timestamp,
        'durationSeconds': durationSeconds,
        'totalActions': FieldValue.increment(1),
      };

      if (eventType.isNotEmpty) {
        updates['actionCounts.$eventType'] = FieldValue.increment(1);
      }

      if (screenName != null) {
        updates['currentScreen'] = screenName;
      }

      if (metadata != null) {
        updates['metadata'] = metadata;
      }

      await sessionRef.update(updates);

      // CRITICAL: Verify user document exists before updating
      // This prevents errors and ensures we only update valid users
      final userDocRef = _firestore.collection('users').doc(user.uid);
      final userDoc = await userDocRef.get();

      if (!userDoc.exists) {
        debugPrint(
          '[SessionTracking] [WARNING] User document does not exist - skipping user update',
        );
        print('[SessionTracking] [WARNING] This prevents creating ghost users');
        return; // Don't create user document here
      }

      // Update user document - use update() which throws if document doesn't exist
      // NOTE: we DON'T update isOnline here to avoid conflicting with PresenceService
      // which properly handles background/foreground transitions.
      await userDocRef.update({'lastActiveAt': timestamp});

      _pendingLoginMethod = 'auto_restore';
    } catch (error) {
      // Handle specific error types
      if (error is FirebaseException && error.code == 'not-found') {
        debugPrint(
          '[SessionTracking] [WARNING] User document not found - cannot update',
        );
        print('[SessionTracking] [WARNING] This prevents creating ghost users');
        return; // Don't create user document
      }
      debugPrint('[SessionTracking] Event recording failed: $error');
    }
  }

  Future<void> endSession({String reason = 'manual_exit'}) async {
    final user = _auth.currentUser;
    final sessionId = _sessionId.value;
    if (sessionId == null || user == null) {
      _sessionId.value = null;
      return;
    }

    try {
      final sessionRef = _firestore.collection('userSessions').doc(sessionId);
      final sessionDoc = await sessionRef.get();

      if (!sessionDoc.exists) {
        debugPrint('[SessionTracking] Session not found: $sessionId');
        _sessionId.value = null;
        return;
      }

      final sessionData = sessionDoc.data();
      if (sessionData == null) {
        _sessionId.value = null;
        return;
      }

      // Verify session belongs to current user
      if (sessionData['userId'] != user.uid) {
        debugPrint('[SessionTracking] Session does not belong to current user');
        _sessionId.value = null;
        return;
      }

      if (sessionData['isActive'] == false) {
        debugPrint('[SessionTracking] Session already ended');
        _sessionId.value = null;
        return;
      }

      final now = DateTime.now();
      final timestamp = Timestamp.fromDate(now);
      final startedAt =
          (sessionData['startedAt'] as Timestamp?)?.toDate() ?? now;
      final durationSeconds = now
          .difference(startedAt)
          .inSeconds
          .clamp(0, double.infinity)
          .toInt();

      // Update session document
      await sessionRef.update({
        'isActive': false,
        'endedAt': timestamp,
        'updatedAt': timestamp,
        'durationSeconds': durationSeconds,
        'endReason': reason,
      });

      // CRITICAL: Verify user document exists before updating
      // This prevents errors and ensures we only update valid users
      final userDocRef = _firestore.collection('users').doc(user.uid);
      final userDoc = await userDocRef.get();

      if (!userDoc.exists) {
        debugPrint(
          '[SessionTracking] [WARNING] User document does not exist - skipping user update',
        );
        print('[SessionTracking] [WARNING] This prevents creating ghost users');
        _sessionId.value = null;
        return; // Don't create user document here
      }

      // Update user document - use update() which throws if document doesn't exist
      // NOTE: isOnline: false is handled by PresenceService.manualDisconnect()
      // during logout, or by lifecycle events.
      await userDocRef.update({
        'lastSeen': timestamp,
        'lastActiveAt': timestamp,
        'currentSessionId': FieldValue.delete(),
        'totalSessionDurationSeconds': FieldValue.increment(durationSeconds),
      });
    } catch (error) {
      // Handle specific error types
      if (error is FirebaseException && error.code == 'not-found') {
        debugPrint(
          '[SessionTracking] [WARNING] User document not found - cannot update',
        );
        print('[SessionTracking] [WARNING] This prevents creating ghost users');
      } else {
        debugPrint('[SessionTracking] Failed to end session: $error');
      }
    } finally {
      _sessionId.value = null;
    }
  }

  // Removed _startHeartbeatTimer() - no periodic heartbeats
  // Tracking only on specific events (screen views, user interactions, lifecycle changes)

  void _handleAuthChange(User? user) {
    if (user == null) {
      endSession(reason: 'auth_sign_out');
      return;
    }

    if (!hasActiveSession && !_isStarting.value) {
      ensureSessionStarted(
        loginMethod: _pendingLoginMethod,
        entryPoint: 'auth_change',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        // App going to background - track event (no heartbeat)
        recordEvent(eventType: 'app_background');
        break;
      case AppLifecycleState.resumed:
        // App resumed - track event (no heartbeat)
        recordEvent(eventType: 'app_foreground');
        break;
      case AppLifecycleState.detached:
        // App is being terminated - end session immediately
        endSession(reason: 'app_detached');
        break;
      case AppLifecycleState.hidden:
        // App is hidden - track event and end session
        recordEvent(eventType: 'app_hidden');
        endSession(reason: 'app_hidden');
        break;
    }
  }
}
