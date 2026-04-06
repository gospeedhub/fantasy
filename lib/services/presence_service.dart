import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../constants/firestore_collections.dart';
import 'network_service.dart';

/// Tracks user presence in real-time using Firebase Realtime Database
/// and mirrors the status into Firestore for querying from the admin panel.
class PresenceService extends GetxService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final NetworkService _networkService;

  static const _channel = MethodChannel('com.ifemwireless.gospeedhub/presence');

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<bool>? _networkSubscription;
  AppLifecycleState _currentAppState = AppLifecycleState.resumed;
  AppLifecycleListener? _lifecycleListener;
  String? _currentUserId;

  @override
  void onClose() {
    print('[PresenceService] onClose() called - cleaning up');
    _lifecycleListener?.dispose();
    _authSubscription?.cancel();
    _networkSubscription?.cancel();
    super.onClose();
  }

  @override
  void onInit() {
    super.onInit();
    print('[PresenceService] ========== onInit() called ==========');

    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        print('[PresenceService] Lifecycle Changed (Listener): $state');
        _currentAppState = state;
        if (_currentUserId != null) {
          if (state == AppLifecycleState.resumed) {
            _markOnline();
          } else if (state == AppLifecycleState.paused ||
              state == AppLifecycleState.inactive ||
              state == AppLifecycleState.hidden) {
            _markOfflineImmediate();
          }
        }
      },
    );

    // Find NetworkService (should be initialized in main.dart)
    try {
      _networkService = Get.find<NetworkService>();

      // Listen to network STABILITY changes
      _networkSubscription = _networkService.isStable.listen((isStable) {
        print('[PresenceService] Network stability changed: $isStable');
        if (isStable) {
          if (_currentUserId != null &&
              _currentAppState == AppLifecycleState.resumed) {
            print(
              '[PresenceService] Network stable & App resumed -> Marking Online',
            );
            _markOnline();
          }
        } else {
          if (_currentUserId != null) {
            print(
              '[PresenceService] Network UNSTABLE/OFFLINE -> Marking Offline',
            );
            _markOfflineImmediate();
          }
        }
      });
    } catch (e) {
      print('[PresenceService] [ERROR] Could not find NetworkService: $e');
    }

    // Check if user is already authenticated when service initializes
    final currentUser = _auth.currentUser;
    print(
      '[PresenceService] Current user on init: ${currentUser?.uid ?? "null"}',
    );
    print(
      '[PresenceService] Current user email: ${currentUser?.email ?? "null"}',
    );

    if (currentUser != null) {
      print(
        '[PresenceService] [SUCCESS] User already authenticated on init: ${currentUser.uid}',
      );
      // Delay slightly to ensure Firebase is fully ready
      Future.delayed(const Duration(milliseconds: 1000), () {
        print('[PresenceService] Starting tracking after delay...');
        _startTracking(currentUser.uid);
      });
    } else {
      print(
        '[PresenceService] [WARNING] No user authenticated on init, waiting for auth state change...',
      );
    }

    // React to auth state changes so presence tracking follows the session.
    _authSubscription = _auth.authStateChanges().listen(_handleAuthChange);

    // Set up native-to-flutter channel for backgrounding fallback
    _channel.setMethodCallHandler((call) async {
      print('[PresenceService] Native call received: ${call.method}');
      if (call.method == 'onBackground') {
        print('[PresenceService] Native BACKGROUND signal received');
        if (_currentUserId != null) {
          _markOfflineImmediate();
        }
      } else if (call.method == 'onForeground') {
        print('[PresenceService] Native FOREGROUND signal received');
        if (_currentUserId != null) {
          _markOnline();
        }
      }
    });
  }

  Future<void> _handleAuthChange(User? user) async {
    print('[PresenceService] ========== _handleAuthChange fired ==========');
    print('[PresenceService] User: ${user?.uid ?? "null"}');
    print('[PresenceService] Email: ${user?.email ?? "null"}');

    if (user == null) {
      print('[PresenceService] User signed out, stopping tracking');
      await _stopTracking();
      return;
    }

    // Only track presence for users with valid email (prevents ghost/unnamed users)
    if (user.email == null || user.email!.isEmpty) {
      print(
        '[PresenceService] [WARNING] Auth state changed but user has no email',
      );
      return;
    }

    // CRITICAL: Validate user before tracking presence
    final isAuthorized = await _validateUserAuthorization(user.uid);
    if (!isAuthorized) {
      print(
        '[PresenceService] [ERROR] User not authorized for presence tracking',
      );
      return;
    }

    _currentUserId = user.uid;
    print('[PresenceService] User logged in: ${user.uid}');

    // Sync UID to native side for termination hook
    _syncUidToNative(user.uid);

    // Mark online in Firestore
    await _markOnline();
  }

  Future<bool> _validateUserAuthorization(String uid) async {
    // Basic validation: user must at least exist in Firestore users collection
    // This also serves as a light heartbeat/check
    try {
      final doc = await _firestore
          .collection(FirestoreCollections.users)
          .doc(uid)
          .get();
      return doc.exists;
    } catch (e) {
      print('[PresenceService] [ERROR] Authorization check failed: $e');
      return false;
    }
  }

  Future<void> _startTracking(String uid) async {
    print('[PresenceService] _startTracking called for: $uid');

    // CRITICAL: Validate user before tracking presence
    final currentUser = _auth.currentUser;
    if (currentUser == null || currentUser.uid != uid) {
      print(
        '[PresenceService] [ERROR] Cannot track: Auth user mismatch or null',
      );
      return;
    }

    if (currentUser.email == null || currentUser.email!.isEmpty) {
      print(
        '[PresenceService] [WARNING] User has no email - skipping presence tracking',
      );
      return;
    }

    _currentUserId = uid;

    // CRITICAL: Sync UID to native for termination hook on app start
    await _syncUidToNative(uid);

    // Mark online immediately when tracking starts (app is active)
    print('[PresenceService] [SUCCESS] User validated - marking online');
    await _markOnline();

    print('[PresenceService] [SUCCESS] Tracking started - UID: $uid');
  }

  Future<void> _stopTracking() async {
    print('[PresenceService] ========== _stopTracking() called ==========');

    // 1. Mark offline immediately while we still have the context
    if (_currentUserId != null) {
      _markOfflineImmediate();
      _syncUidToNative(null);
    }

    _currentUserId = null;

    print('[PresenceService] [SUCCESS] Tracking stopped and cleaned up');
  }

  /// Manual disconnect (called before sign-out)
  Future<void> manualDisconnect() async {
    print('[PresenceService] manualDisconnect() called');
    final uid = _currentUserId;
    if (uid != null) {
      _syncUidToNative(null);
      await _markOffline();
    }
  }

  Future<void> _markOnline() async {
    final uid = _currentUserId;
    if (uid == null) return;

    print('[PresenceService] [INFO] Attempting to mark online for user: $uid');

    // update() only — user doc must exist (created by backend registration).
    try {
      final docRef = _firestore.collection(FirestoreCollections.users).doc(uid);
      final snap = await docRef.get();
      if (!snap.exists) {
        print(
          '[PresenceService] [WARNING] User doc missing; skip online presence ($uid)',
        );
        return;
      }
      await docRef.update({
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'platform': GetPlatform.isAndroid ? 'android' : 'ios',
        'presence_source': 'PresenceService',
      });

      print(
        '[PresenceService] [SUCCESS] Updated Firestore presence: ONLINE ($uid)',
      );
    } catch (e) {
      print(
        '[PresenceService] [ERROR] Error updating presence status in Firestore: $e',
      );
    }
  }

  Future<void> _markOffline() async {
    final uid = _currentUserId;
    if (uid == null) return;

    print('[PresenceService] [INFO] Attempting to mark offline for user: $uid');

    // Update Firestore
    try {
      final docRef = _firestore.collection(FirestoreCollections.users).doc(uid);
      final docSnapshot = await docRef.get();

      if (docSnapshot.exists) {
        await docRef.update({
          'isOnline': false,
          'lastSeen': FieldValue.serverTimestamp(),
        });
        print('[PresenceService] [SUCCESS] Marked offline in Firestore: $uid');
      }
    } catch (e) {
      print('[PresenceService] [ERROR] Error updating Firestore offline: $e');
    }
  }

  // Removed standard WidgetsBindingObserver method

  void _markOfflineImmediate() {
    final uid = _currentUserId;
    if (uid == null) return;

    print('[PresenceService] [INFO] IMMEDIATE offline for user: $uid');

    // CRITICAL: Update Firestore immediately (fire and forget)
    final docRef = _firestore.collection(FirestoreCollections.users).doc(uid);
    docRef
        .update({
          'isOnline': false,
          'lastSeen': FieldValue.serverTimestamp(),
          'presence_source': 'PresenceService_IMMEDIATE_OFFLINE',
        })
        .then((_) {
          print(
            '[PresenceService] [SUCCESS] Firestore immediate offline update completed ($uid)',
          );
        })
        .catchError((e) {
          print(
            '[PresenceService] [ERROR] Firestore immediate offline error: $e ($uid)',
          );
        });
  }

  Future<void> _syncUidToNative(String? uid) async {
    try {
      await _channel.invokeMethod('updateUid', {
        'uid': uid,
        'collection': FirestoreCollections.users,
      });
      print('[PresenceService] Synced UID to native: $uid (users)');
    } catch (e) {
      print('[PresenceService] Error syncing UID to native: $e');
    }
  }
}
