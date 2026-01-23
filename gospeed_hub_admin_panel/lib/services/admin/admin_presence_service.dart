import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../constants/firestore_collections.dart';
import '../../models/admin/admin_user_model.dart';
import 'admin_auth_service.dart';

/// Tracks admin online presence using Firebase Realtime Database
/// and mirrors the status into Firestore for querying from the admin panel.
class AdminPresenceService extends GetxService with WidgetsBindingObserver {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  StreamSubscription<AdminUser?>? _adminSubscription;
  StreamSubscription<String>? _docIdSubscription;
  StreamSubscription<DatabaseEvent>? _connectionSubscription;
  Timer? _heartbeatTimer;
  DatabaseReference? _statusRef;
  AdminUser? _currentAdmin;
  String? _currentAdminDocId;
  String? _currentAdminId;
  bool _isTracking = false;
  AdminAuthService? _adminAuthService;

  @override
  void onInit() {
    super.onInit();
    print('[AdminPresence] ========== onInit() called ==========');
    WidgetsBinding.instance.addObserver(this);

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
        print('[AdminPresence] [WARNING] Doc ID available but no current admin');
      }
    });

    print(
      '[AdminPresence] [INFO] _listenToAdminChanges() completed, listening to observables',
    );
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
      print('[AdminPresence] [ERROR] Cannot start tracking: missing admin or docId');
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

    final uid = _currentAdminId;

    if (uid == null) {
      print('[AdminPresence] [ERROR] No UID available, cannot track');
      _isTracking = false;
      return;
    }

    _statusRef = _database.ref('admin_status/$uid');
    print('[AdminPresence] Realtime DB ref: admin_status/$uid');

    // Mark online immediately (don't wait for connection check)
    print('[AdminPresence] Marking online immediately...');
    await _markOnline();

    _connectionSubscription?.cancel();
    _connectionSubscription = _database.ref('.info/connected').onValue.listen((
      event,
    ) async {
      final connected = event.snapshot.value == true;
      print('[AdminPresence] Realtime DB connection status: $connected');
      if (!connected) {
        print(
          '[AdminPresence] Realtime DB not connected, skipping onDisconnect setup',
        );
        return;
      }

      try {
        await _statusRef?.onDisconnect().set(
          _offlinePayload(ServerValue.timestamp),
        );
        print('[AdminPresence] [INFO] onDisconnect handler set up');
      } catch (e) {
        print('[AdminPresence] [WARNING] Error setting onDisconnect: $e');
      }

      // Mark online when connection is established
      print('[AdminPresence] Connection established, marking online...');
      await _markOnline();
    });

    // Start periodic heartbeat to keep status fresh (every 30 seconds)
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_isTracking &&
          _currentAdminId != null &&
          _currentAdminDocId != null) {
        print('[AdminPresence] Heartbeat: marking online...');
        _markOnline();
      } else {
        print(
          '[AdminPresence] Heartbeat: skipping (isTracking: $_isTracking, uid: $_currentAdminId, docId: $_currentAdminDocId)',
        );
      }
    });
    print('[AdminPresence] [INFO] Heartbeat timer started (30s interval)');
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

    // Stop heartbeat first
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    print('[AdminPresence] Heartbeat timer cancelled');

    // Mark offline before cleaning up
    if (_currentAdminId != null && _currentAdminDocId != null) {
      print('[AdminPresence] Marking offline before stopping tracking...');
      await _markOffline();
    }

    // Clean up subscriptions
    _connectionSubscription?.cancel();
    _connectionSubscription = null;
    _statusRef = null;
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

    // Update Realtime Database
    final payload = _onlinePayload(ServerValue.timestamp);
    try {
      if (_statusRef != null) {
        await _statusRef!.set(payload);
        print('[AdminPresence] [INFO] Marked online in Realtime DB: $uid');
      } else {
        print(
          '[AdminPresence] [WARNING] _statusRef is null, skipping Realtime DB update',
        );
      }
    } catch (e) {
      print('[AdminPresence] [ERROR] Error setting Realtime DB status: $e');
      print('[AdminPresence] Stack trace: ${StackTrace.current}');
    }

    // Update Firestore - this works for both NEW and EXISTING admin users
    try {
      final updateData = {
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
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
      print('[AdminPresence] [INFO] ========== FIRESTORE UPDATE END ==========');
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
        print('[AdminPresence] [WARNING] DOCUMENT NOT FOUND - trying to create...');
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
      print('[AdminPresence] [ERROR] Cannot mark offline: missing uid or docId');
      print('[AdminPresence] UID: $uid, Doc ID: $docId');
      return;
    }

    print(
      '[AdminPresence] [INFO] Attempting to mark offline for admin: $docId (UID: $uid)',
    );

    // Update Realtime Database
    try {
      if (_statusRef != null) {
        await _statusRef!.set(_offlinePayload(ServerValue.timestamp));
        print('[AdminPresence] [INFO] Marked offline in Realtime DB: $uid');
      } else {
        print(
          '[AdminPresence] [WARNING] _statusRef is null, skipping Realtime DB update',
        );
      }
    } catch (e) {
      print('[AdminPresence] [ERROR] Error setting Realtime DB offline: $e');
      print('[AdminPresence] Stack trace: ${StackTrace.current}');
    }

    // Update Firestore
    try {
      final updateData = {
        'isOnline': false,
        'lastSeen': FieldValue.serverTimestamp(),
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

  Map<String, Object?> _onlinePayload(Object timestamp) => {
    'state': 'online',
    'last_changed': timestamp,
  };

  Map<String, Object?> _offlinePayload(Object timestamp) => {
    'state': 'offline',
    'last_changed': timestamp,
  };

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    print('[AdminPresence] ========== App Lifecycle Changed ==========');
    print('[AdminPresence] New state: $state');
    print('[AdminPresence] Is tracking: $_isTracking');
    print('[AdminPresence] Current admin: ${_currentAdmin?.email ?? "null"}');
    print('[AdminPresence] Doc ID: ${_currentAdminDocId ?? "null"}');

    if (!_isTracking) {
      print('[AdminPresence] [WARNING] Not tracking, skipping lifecycle handling');
      return;
    }

    switch (state) {
      case AppLifecycleState.resumed:
        print('[AdminPresence] [INFO] App resumed - marking online');
        _markOnline();
        break;

      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        // For all background/termination states, mark offline immediately
        print(
          '[AdminPresence] [WARNING] App going to background/terminated ($state) - marking offline IMMEDIATELY',
        );
        // Mark offline immediately without waiting - fire and forget
        // This ensures the update happens even if the app is terminated
        _markOfflineImmediate();
        break;
    }
    print('[AdminPresence] ========== Lifecycle Change Handled ==========');
  }

  /// Mark offline immediately without waiting for async operations
  /// This is critical for app termination scenarios
  void _markOfflineImmediate() {
    final uid = _currentAdminId;
    final docId = _currentAdminDocId;

    if (uid == null || docId == null || docId.isEmpty) {
      print('[AdminPresence] [ERROR] Cannot mark offline: missing uid or docId');
      return;
    }

    print('[AdminPresence] [INFO] IMMEDIATE offline for admin: $docId (UID: $uid)');

    // Update Realtime Database immediately (synchronous where possible)
    if (_statusRef != null) {
      _statusRef!.set(_offlinePayload(ServerValue.timestamp)).catchError((e) {
        print('[AdminPresence] [ERROR] Error setting Realtime DB offline: $e');
      });
    }

    // Update Firestore immediately (fire and forget)
    final updateData = {
      'isOnline': false,
      'lastSeen': FieldValue.serverTimestamp(),
    };

    _firestore
        .collection(FirestoreCollections.adminUsers)
        .doc(docId)
        .set(updateData, SetOptions(merge: true))
        .catchError((e) {
          // Only log non-permission errors (permission errors are expected if rules don't allow offline updates)
          if (!e.toString().contains('permission-denied')) {
            print('[AdminPresence] [ERROR] Error updating Firestore offline: $e');
          }
        });

    print('[AdminPresence] [INFO] Immediate offline update initiated for: $docId');
  }

  /// Manual test function - call this to force update online status
  Future<void> testMarkOnline() async {
    print(
      '[AdminPresence] ========== TEST: Manual mark online called ==========',
    );
    if (!Get.isRegistered<AdminAuthService>()) {
      print('[AdminPresence] [ERROR] TEST FAILED: AdminAuthService not registered');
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
      _statusRef = _database.ref('admin_status/${currentAdmin.userId}');
      print(
        '[AdminPresence] TEST: Set _currentAdmin, _currentAdminId, _currentAdminDocId, and _statusRef',
      );
    }

    // Force mark online
    await _markOnline();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _adminSubscription?.cancel();
    _docIdSubscription?.cancel();
    _connectionSubscription?.cancel();
    _heartbeatTimer?.cancel();
    _stopTracking();
    super.onClose();
  }
}
