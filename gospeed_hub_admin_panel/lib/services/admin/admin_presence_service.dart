import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../constants/firestore_collections.dart';
import '../../models/admin/admin_user_model.dart';
import 'admin_auth_service.dart';
import 'admin_session_tracking_service.dart';

/// Tracks admin online presence using Firebase Realtime Database
/// and mirrors the status into Firestore for querying from the admin panel.
class AdminPresenceService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription<AdminUser?>? _adminSubscription;
  StreamSubscription<String>? _docIdSubscription;
  AppLifecycleListener? _lifecycleListener;
  AdminUser? _currentAdmin;
  String? _currentAdminId;
  String? _currentAdminDocId;
  bool _isTracking = false;
  AdminAuthService? _adminAuthService;
  AdminSessionTrackingService get _sessionTracking => Get.find<AdminSessionTrackingService>();
  static const _channel = MethodChannel('com.ifemwireless.gospeedhub/presence');

  String _platformLabel() {
    if (kIsWeb) return 'web';
    if (GetPlatform.isAndroid) return 'android';
    if (GetPlatform.isIOS) return 'ios';
    return 'unknown';
  }

  @override
  void onInit() {
    super.onInit();
    print('[AdminPresence] ========== onInit() called ==========');

    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        print('[AdminPresence] Lifecycle Changed (Listener): $state');
        if (!_isTracking) return;
        if (state == AppLifecycleState.resumed) {
          _markOnline();
          _sessionTracking.recordEvent(eventType: 'app_foreground');
        } else if (state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive ||
            state == AppLifecycleState.hidden) {
          _markOfflineImmediate();
          _sessionTracking.recordEvent(eventType: 'app_background');
        }
      },
    );

    // Delay slightly to ensure AdminAuthService is ready
    Future.delayed(const Duration(milliseconds: 500), () {
      _listenToAdminChanges();
    });
  }

  void _listenToAdminChanges() {
    print(
      '[AdminPresence] ========== _listenToAdminChanges() called ==========',
    );

    if (!Get.isRegistered<AdminAuthService>()) {
      print(
        '[AdminPresence] [WARNING] AdminAuthService not registered yet, retrying...',
      );
      // Retry after a delay
      Future.delayed(const Duration(seconds: 1), () {
        if (Get.isRegistered<AdminAuthService>()) {
          _listenToAdminChanges();
        } else {
          print(
            '[AdminPresence] [ERROR] AdminAuthService still not registered after retry',
          );
        }
      });
      return;
    }

    _adminAuthService = Get.find<AdminAuthService>();
    print('[AdminPresence] [INFO] AdminAuthService found');

    // Check if admin is already logged in when service initializes
    final currentAdmin = _adminAuthService!.currentAdmin.value;
    final currentDocId = _adminAuthService!.adminDocumentId.value;

    print(
      '[AdminPresence] Current admin on init: ${currentAdmin?.email ?? "null"}',
    );
    print(
      '[AdminPresence] Current doc ID on init: ${currentDocId.isEmpty ? "empty" : currentDocId}',
    );
    print(
      '[AdminPresence] AdminAuthService isLoading: ${_adminAuthService!.isLoading.value}',
    );

    if (currentAdmin != null && currentDocId.isNotEmpty) {
      print(
        '[AdminPresence] [INFO] Admin already logged in on init: ${currentAdmin.email}, docId: $currentDocId',
      );
      _currentAdmin = currentAdmin;
      _currentAdminId = currentAdmin.userId;
      _currentAdminDocId = currentDocId;

      // Delay slightly to ensure everything is ready
      Future.delayed(const Duration(milliseconds: 1000), () {
        print('[AdminPresence] Starting tracking after delay...');
        _startTracking();
      });
    } else {
      print('[AdminPresence] [WARNING] No admin logged in on init');
      if (currentAdmin == null) {
        print('[AdminPresence]   - currentAdmin is null');
      }
      if (currentDocId.isEmpty) {
        print('[AdminPresence]   - currentDocId is empty');
        // If admin exists but docId is empty, wait for it
        if (currentAdmin != null) {
          print('[AdminPresence]   - Waiting for adminDocumentId to be set...');
        }
      }
    }

    // Listen to admin user changes
    _adminSubscription = _adminAuthService!.currentAdmin.listen((admin) {
      print(
        '[AdminPresence] ========== currentAdmin observable changed ==========',
      );
      print('[AdminPresence] Admin: ${admin?.email ?? "null"}');
      print('[AdminPresence] Admin userId: ${admin?.userId ?? "null"}');
      _handleAdminChange(admin);
    });

    // Listen to document ID changes
    _docIdSubscription = _adminAuthService!.adminDocumentId.listen((docId) {
      print(
        '[AdminPresence] ========== adminDocumentId observable changed ==========',
      );
      print('[AdminPresence] Document ID: ${docId.isEmpty ? "empty" : docId}');
      print('[AdminPresence] Current admin: ${_currentAdmin?.email ?? "null"}');

      if (docId.isNotEmpty && _currentAdmin != null) {
        _currentAdminDocId = docId;
        if (!_isTracking) {
          print('[AdminPresence] Starting tracking with new doc ID...');
          _startTracking();
        } else {
          print(
            '[AdminPresence] Already tracking, updating presence with new doc ID...',
          );
          _markOnline();
        }
      } else if (docId.isEmpty) {
        print('[AdminPresence] Document ID is empty, stopping tracking');
        _currentAdminDocId = null;
        _stopTracking();
      } else {
        print(
          '[AdminPresence] [WARNING] Doc ID available but no current admin',
        );
      }
    });

    print(
      '[AdminPresence] [INFO] _listenToAdminChanges() completed, listening to observables',
    );

    // Set up native-to-flutter channel for backgrounding/foregrounding fallback
    _channel.setMethodCallHandler((call) async {
      print('[AdminPresence] Native call received: ${call.method}');
      if (call.method == 'onBackground') {
        print('[AdminPresence] Native BACKGROUND signal received');
        if (_isTracking && _currentAdminId != null) {
          _markOfflineImmediate();
        }
      } else if (call.method == 'onForeground') {
        print('[AdminPresence] Native FOREGROUND signal received');
        if (_isTracking && _currentAdminId != null) {
          _markOnline();
          _sessionTracking.recordEvent(eventType: 'app_foreground_native');
        }
      }
    });
  }

  Future<void> _handleAdminChange(AdminUser? admin) async {
    if (admin == null) {
      print('[AdminPresence] Admin logged out, stopping tracking');
      await _stopTracking();
      return;
    }

    _currentAdmin = admin;
    _currentAdminId = admin.userId;
    _currentAdminDocId = _adminAuthService?.adminDocumentId.value;

    print(
      '[AdminPresence] [INFO] Admin logged in: ${admin.email}, docId: $_currentAdminDocId',
    );

    // Only start tracking if we have the document ID
    if (_currentAdminDocId != null && _currentAdminDocId!.isNotEmpty) {
      await _startTracking();
    } else {
      print('[AdminPresence] Waiting for document ID...');
    }
  }

  Future<void> _startTracking() async {
    print('[AdminPresence] ========== _startTracking() called ==========');

    if (_isTracking) {
      print('[AdminPresence] [WARNING] Already tracking, skipping');
      return;
    }

    if (_currentAdmin == null ||
        _currentAdminDocId == null ||
        _currentAdminDocId!.isEmpty) {
      print(
        '[AdminPresence] [ERROR] Cannot start tracking: missing admin or docId',
      );
      print(
        '[AdminPresence]   - _currentAdmin: ${_currentAdmin?.email ?? "null"}',
      );
      print(
        '[AdminPresence]   - _currentAdminDocId: ${_currentAdminDocId ?? "null"}',
      );
      return;
    }

    print(
      '[AdminPresence] Starting presence tracking for admin: $_currentAdminDocId',
    );
    print('[AdminPresence] Admin email: ${_currentAdmin?.email}');
    print('[AdminPresence] Admin UID: $_currentAdminId');
    _isTracking = true;

    // SYNC TO NATIVE for termination hook
    _syncUidToNative(_currentAdminDocId);

    final uid = _currentAdminId;

    if (uid == null) {
      print('[AdminPresence] [ERROR] No UID available, cannot track');
      _isTracking = false;
      return;
    }

    // Mark online immediately
    print('[AdminPresence] Marking online immediately...');
    await _markOnline();
  }

  /// Prepare for logout by marking offline immediately while still authenticated
  Future<void> prepareForLogout() async {
    print('[AdminPresence] ========== prepareForLogout() called ==========');

    // 1. Mark offline explicitly
    // We do this first because we need valid auth to write to DB
    if (_isTracking && _currentAdminId != null && _currentAdminDocId != null) {
      print('[AdminPresence] Marking offline before logout...');
      await _markOffline();
    }

    // 2. Stop tracking and clean up
    await _stopTracking();
    print(
      '[AdminPresence] [INFO] Prepared for logout (marked offline and stopped tracking)',
    );
  }

  Future<void> _stopTracking() async {
    if (!_isTracking) {
      print('[AdminPresence] Not tracking, nothing to stop');
      return;
    }

    print('[AdminPresence] ========== _stopTracking() called ==========');
    print('[AdminPresence] Current admin: ${_currentAdmin?.email ?? "null"}');
    print('[AdminPresence] Doc ID: ${_currentAdminDocId ?? "null"}');

    // // Stop heartbeat first
    // _heartbeatTimer?.cancel();
    // _heartbeatTimer = null;
    // print('[AdminPresence] Heartbeat timer cancelled');

    // Mark offline before cleaning up
    if (_currentAdminId != null && _currentAdminDocId != null) {
      print('[AdminPresence] Marking offline before stopping tracking...');
      await _markOffline();
    }

    // SYNC TO NATIVE (clear)
    _syncUidToNative(null);

    _isTracking = false;
    _currentAdmin = null;
    _currentAdminId = null;
    _currentAdminDocId = null;

    print('[AdminPresence] [INFO] Tracking stopped and cleaned up');
  }

  Future<void> _markOnline() async {
    final uid = _currentAdminId;
    final docId = _currentAdminDocId;

    if (uid == null || docId == null || docId.isEmpty) {
      print('[AdminPresence] [ERROR] Cannot mark online: missing uid or docId');
      print(
        '[AdminPresence] UID: $uid, Doc ID: $docId, Is tracking: $_isTracking',
      );
      return;
    }

    print(
      '[AdminPresence] [INFO]  Attempting to mark online for admin: $docId (UID: $uid)',
    );

    // Update Firestore - this works for both NEW and EXISTING admin users
    try {
      final updateData = {
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
        'platform': _platformLabel(),
        'presence_source': 'AdminPresenceService',
      };

      print('[AdminPresence] ========== FIRESTORE UPDATE START ==========');
      print('[AdminPresence] Collection: ${FirestoreCollections.adminUsers}');
      print('[AdminPresence] Document ID: $docId');
      print('[AdminPresence] Update data: $updateData');
      print('[AdminPresence] Admin UID: $uid');

      // First, check if document exists
      final docRef = _firestore
          .collection(FirestoreCollections.adminUsers)
          .doc(docId);
      final docSnapshot = await docRef.get();
      print(
        '[AdminPresence] Document exists before update: ${docSnapshot.exists}',
      );

      if (docSnapshot.exists) {
        print(
          '[AdminPresence] Document data before update: ${docSnapshot.data()?.keys.toList()}',
        );
      }

      // Use set with merge: true - works for both new and existing documents
      print('[AdminPresence] Calling set() with merge: true...');
      await docRef.set(updateData, SetOptions(merge: true));
      print('[AdminPresence] [INFO] set() call completed without exception');

      print('[AdminPresence] [INFO] set() call completed without exception');
      print(
        '[AdminPresence] [INFO] ========== FIRESTORE UPDATE END ==========',
      );
    } catch (e, stackTrace) {
      print('[AdminPresence] [ERROR] ========== FIRESTORE ERROR ==========');
      print('[AdminPresence] [ERROR] Error updating Firestore: $e');
      print('[AdminPresence] Error type: ${e.runtimeType}');
      print('[AdminPresence] Error toString: ${e.toString()}');
      print('[AdminPresence] Full stack trace:');
      print(stackTrace);

      // Check for specific error types
      if (e.toString().contains('PERMISSION_DENIED') ||
          e.toString().contains('permission') ||
          e.toString().contains('Permission')) {
        print('[AdminPresence] [WARNING] PERMISSION ERROR DETECTED!');
        print(
          '[AdminPresence] Check Firestore security rules for adminUsers collection',
        );
      } else if (e.toString().contains('NOT_FOUND')) {
        print(
          '[AdminPresence] [WARNING] DOCUMENT NOT FOUND - trying to create...',
        );
        try {
          await _firestore
              .collection(FirestoreCollections.adminUsers)
              .doc(docId)
              .set({
                'userId': uid,
                'isOnline': true,
                'lastSeen': FieldValue.serverTimestamp(),
                'lastLoginAt': FieldValue.serverTimestamp(),
                'email': _currentAdmin?.email,
                'platform': _platformLabel(),
                'presence_source': 'AdminPresenceService_FALLBACK',
              });
          print('[AdminPresence] [INFO] Document created successfully');
        } catch (createError) {
          print(
            '[AdminPresence] [ERROR] Document creation also failed: $createError',
          );
        }
      }
      print('[AdminPresence] ========== ERROR END ==========');
    }
  }

  Future<void> _markOffline() async {
    final uid = _currentAdminId;
    final docId = _currentAdminDocId;

    if (uid == null || docId == null || docId.isEmpty) {
      print(
        '[AdminPresence] [ERROR] Cannot mark offline: missing uid or docId',
      );
      print('[AdminPresence] UID: $uid, Doc ID: $docId');
      return;
    }

    print(
      '[AdminPresence] [INFO] Attempting to mark offline for admin: $docId (UID: $uid)',
    );

    // Update Firestore
    try {
      final updateData = {
        'isOnline': false,
        'lastSeen': FieldValue.serverTimestamp(),
        'presence_source': 'AdminPresenceService_OFFLINE',
      };

      print('[AdminPresence] Updating Firestore document: adminUsers/$docId');
      print('[AdminPresence] Update data: $updateData');

      await _firestore
          .collection(FirestoreCollections.adminUsers)
          .doc(docId)
          .set(updateData, SetOptions(merge: true));

      print(
        '[AdminPresence] [INFO] Marked offline in Firestore: $docId (isOnline: false)',
      );
    } catch (e) {
      // Only log non-permission errors (permission errors are expected if rules don't allow offline updates)
      if (!e.toString().contains('permission-denied')) {
        print('[AdminPresence] [ERROR] Error updating Firestore offline: $e');
      }
      print('[AdminPresence] Stack trace: ${StackTrace.current}');
    }
  }

  // Removed standard WidgetsBindingObserver method

  /// Mark offline immediately without waiting for async operations
  /// This is critical for app termination scenarios
  void _markOfflineImmediate() {
    final uid = _currentAdminId;
    final docId = _currentAdminDocId;

    if (uid == null || docId == null || docId.isEmpty) {
      print(
        '[AdminPresence] [ERROR] Cannot mark offline: missing uid or docId',
      );
      return;
    }

    print(
      '[AdminPresence] [INFO] IMMEDIATE offline for admin: $docId (UID: $uid)',
    );

    // Update Firestore immediately (fire and forget)
    final updateData = {
      'isOnline': false,
      'lastSeen': FieldValue.serverTimestamp(),
      'platform': _platformLabel(),
      'presence_source': 'AdminPresenceService_IMMEDIATE_OFFLINE',
    };

    _firestore
        .collection(FirestoreCollections.adminUsers)
        .doc(docId)
        .set(updateData, SetOptions(merge: true))
        .catchError((e) {
          // Only log non-permission errors (permission errors are expected if rules don't allow offline updates)
          if (!e.toString().contains('permission-denied')) {
            print(
              '[AdminPresence] [ERROR] Error updating Firestore offline: $e',
            );
          }
        });

    print(
      '[AdminPresence] [INFO] Immediate offline update initiated for: $docId',
    );
  }

  /// Manual test function - call this to force update online status
  Future<void> testMarkOnline() async {
    print(
      '[AdminPresence] ========== TEST: Manual mark online called ==========',
    );
    if (!Get.isRegistered<AdminAuthService>()) {
      print(
        '[AdminPresence] [ERROR] TEST FAILED: AdminAuthService not registered',
      );
      return;
    }

    final adminAuthService = Get.find<AdminAuthService>();
    final currentAdmin = adminAuthService.currentAdmin.value;
    final currentDocId = adminAuthService.adminDocumentId.value;

    print(
      '[AdminPresence] TEST: Current admin: ${currentAdmin?.email ?? "null"}',
    );
    print(
      '[AdminPresence] TEST: Doc ID: ${currentDocId.isEmpty ? "empty" : currentDocId}',
    );
    print('[AdminPresence] TEST: Admin UID: ${currentAdmin?.userId ?? "null"}');

    if (currentAdmin == null || currentDocId.isEmpty) {
      print(
        '[AdminPresence] [ERROR] TEST FAILED: No admin logged in or doc ID missing',
      );
      return;
    }

    // Set current admin if not set
    if (_currentAdmin == null) {
      _currentAdmin = currentAdmin;
      _currentAdminId = currentAdmin.userId;
      _currentAdminDocId = currentDocId;
      print(
        '[AdminPresence] TEST: Set _currentAdmin, _currentAdminId, _currentAdminDocId',
      );
    }

    // Force mark online
    await _markOnline();
  }

  @override
  void onClose() {
    _lifecycleListener?.dispose();
    _adminSubscription?.cancel();
    _docIdSubscription?.cancel();
    _stopTracking();
    super.onClose();
  }

  Future<void> _syncUidToNative(String? docId) async {
    try {
      await _channel.invokeMethod('updateUid', {
        'uid': docId,
        'collection': 'adminUsers',
      });
      print('[AdminPresence] Synced UID to native: $docId (adminUsers)');
    } catch (e) {
      print('[AdminPresence] Error syncing UID to native: $e');
    }
  }
}
