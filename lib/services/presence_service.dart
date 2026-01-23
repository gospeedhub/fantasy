import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../constants/firestore_collections.dart';
import 'network_service.dart';

// Web visibility API support - conditional import for web vs other platforms
import 'html_stub.dart'
    if (dart.library.html) 'dart:html'
    as html
    show document;

/// Tracks user presence in real-time using Firebase Realtime Database
/// and mirrors the status into Firestore for querying from the admin panel.
class PresenceService extends GetxService with WidgetsBindingObserver {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  late final NetworkService _networkService;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<bool>? _networkSubscription;
  DatabaseReference? _statusRef;
  String? _currentUserId;
  AppLifecycleState _currentAppState = AppLifecycleState.resumed;
  bool _isWebPageVisible = true;

  @override
  void onInit() {
    super.onInit();
    print('[PresenceService] ========== onInit() called ==========');
    WidgetsBinding.instance.addObserver(this);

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
    _authSubscription = _auth.authStateChanges().listen((user) async {
      print('[PresenceService] ========== authStateChanges fired ==========');
      print('[PresenceService] User: ${user?.uid ?? "null"}');
      print('[PresenceService] Email: ${user?.email ?? "null"}');

      if (user == null) {
        print('[PresenceService] User signed out, stopping tracking');
        await _stopTracking();
      } else {
        // CRITICAL: Validate user before tracking presence
        // Only track presence for users with valid email (prevents ghost/unnamed users)
        if (user.email == null || user.email!.isEmpty) {
          print(
            '[PresenceService] [WARNING] Auth state changed but user has no email',
          );
          print('[PresenceService] [WARNING] User UID: ${user.uid}');
          print(
            '[PresenceService] [WARNING] This may be an invalid/ghost user from hot reload or stale session',
          );
          print(
            '[PresenceService] [WARNING] Skipping presence tracking to prevent creating unnamed users',
          );
          print(
            '[PresenceService] [WARNING] Valid users should have email from proper authentication flow',
          );
          return; // Don't track presence for users without email
        }

        print(
          '[PresenceService] [SUCCESS] User signed in with valid email, starting tracking: ${user.uid}',
        );
        // Small delay to ensure everything is ready
        await Future.delayed(const Duration(milliseconds: 500));
        await _startTracking(user.uid);
      }
    });

    print(
      '[PresenceService] [SUCCESS] onInit() completed, listening to auth state changes',
    );

    // Setup web visibility detection for web platform
    if (kIsWeb) {
      _setupWebVisibilityDetection();
    }
  }

  /// Setup web page visibility detection using Page Visibility API
  void _setupWebVisibilityDetection() {
    if (!kIsWeb) return;

    try {
      // Use conditional compilation for web-only code
      _setupWebVisibilityDetectionImpl();
      print(
        '[PresenceService] [SUCCESS] Web visibility detection setup complete',
      );
    } catch (e) {
      print(
        '[PresenceService] [WARNING] Error setting up web visibility detection: $e',
      );
    }
  }

  void _setupWebVisibilityDetectionImpl() {
    if (!kIsWeb) return;

    // This code will only compile on web due to conditional import
    try {
      html.document.addEventListener('visibilitychange', (event) {
        final isVisible = !(html.document.hidden ?? false);
        final wasVisible = _isWebPageVisible;
        _isWebPageVisible = isVisible;

        print(
          '[PresenceService] Web visibility changed: $wasVisible -> $isVisible',
        );

        if (_currentUserId != null) {
          if (isVisible && !wasVisible) {
            print('[PresenceService] Web tab became visible - marking online');
            _markOnline();
          } else if (!isVisible && wasVisible) {
            print('[PresenceService] Web tab became hidden - marking offline');
            _markOfflineImmediate();
          }
        }
      });

      // Removed periodic web visibility check - using only visibility API events
    } catch (e) {
      print('[PresenceService] Web visibility API not available: $e');
    }
  }

  /// Manual test function - call this to force update online status
  Future<void> testMarkOnline() async {
    print(
      '[PresenceService] ========== TEST: Manual mark online called ==========',
    );
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      print('[PresenceService] [ERROR] TEST FAILED: No user authenticated');
      return;
    }

    print('[PresenceService] TEST: User UID: ${currentUser.uid}');
    print('[PresenceService] TEST: User email: ${currentUser.email}');

    // Set current user ID if not set
    if (_currentUserId == null) {
      _currentUserId = currentUser.uid;
      _statusRef = _database.ref('status/${currentUser.uid}');
      print('[PresenceService] TEST: Set _currentUserId and _statusRef');
    }

    // Force mark online
    await _markOnline();
  }

  @override
  void onClose() {
    // Mark offline immediately when service is closing
    if (_currentUserId != null) {
      print('[PresenceService] Service closing - marking offline immediately');
      _markOfflineImmediate();
    }

    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    _networkSubscription?.cancel();
    super.onClose();
  }

  Future<void> _startTracking(String uid) async {
    print('[PresenceService] _startTracking called for: $uid');

    // CRITICAL: Validate user before tracking presence
    // Check if user has valid data (email or displayName) - prevents tracking ghost/unnamed users
    final currentUser = _auth.currentUser;
    if (currentUser == null || currentUser.uid != uid) {
      print(
        '[PresenceService] [ERROR] Cannot track: Auth user mismatch or null',
      );
      print(
        '[PresenceService] Current auth UID: ${currentUser?.uid ?? "null"}',
      );
      print('[PresenceService] Requested UID: $uid');
      return;
    }

    // Validate user has at least email (required for valid users)
    if (currentUser.email == null || currentUser.email!.isEmpty) {
      print(
        '[PresenceService] [WARNING] User has no email - this may be an invalid/ghost user',
      );
      print('[PresenceService] [WARNING] User UID: $uid');
      print(
        '[PresenceService] [WARNING] Skipping presence tracking to prevent creating ghost users',
      );
      print(
        '[PresenceService] [WARNING] Valid users should have email from proper registration/signup flow',
      );
      return; // Don't track presence for users without email
    }

    // Double-check: Verify user document exists and has valid data before tracking
    try {
      final userDoc = await _firestore
          .collection(FirestoreCollections.users)
          .doc(uid)
          .get();
      if (!userDoc.exists) {
        print(
          '[PresenceService] [WARNING] User document does not exist in Firestore for UID: $uid',
        );
        print('[PresenceService] [WARNING] Email: ${currentUser.email}');
        print(
          '[PresenceService] [WARNING] Skipping presence tracking - user must complete registration first',
        );
        return; // Don't track - user document should be created during registration, not here
      }

      // Check if user document has minimal required data (email)
      final userData = userDoc.data();
      final hasEmail =
          userData?['email'] != null &&
          (userData!['email'] as String).isNotEmpty;
      if (!hasEmail) {
        print(
          '[PresenceService] [WARNING] User document exists but has no email - invalid user data',
        );
        print(
          '[PresenceService] [WARNING] Skipping presence tracking to prevent issues',
        );
        return;
      }
    } catch (e) {
      print('[PresenceService] [ERROR] Error checking user document: $e');
      print(
        '[PresenceService] [WARNING] Skipping presence tracking due to error',
      );
      return; // Don't track if we can't verify user
    }

    _currentUserId = uid;

    // Mark online immediately when tracking starts (app is active)
    print('[PresenceService] [SUCCESS] User validated - marking online');
    await _markOnline();

    // Setup Realtime Database disconnect handler (fire-and-forget on disconnect)
    final databaseURL = _database.app.options.databaseURL;
    if (!kIsWeb || (databaseURL != null && databaseURL.isNotEmpty)) {
      try {
        _statusRef = _database.ref('status/$uid');

        // Set up disconnect handler only - no periodic checks
        try {
          await _statusRef?.onDisconnect().set(
            _offlinePayload(ServerValue.timestamp),
          );
          print(
            '[PresenceService] [SUCCESS] onDisconnect handler set up for Realtime DB',
          );
        } catch (e) {
          print('[PresenceService] [WARNING] Error setting onDisconnect: $e');
        }
      } catch (e) {
        print('[PresenceService] [WARNING] Realtime DB setup failed: $e');
      }
    }

    // NO HEARTBEAT - Presence updates only on lifecycle events
    print(
      '[PresenceService] [SUCCESS] Tracking started - using lifecycle events only (no heartbeat)',
    );
  }

  // Removed _setupFirestoreSyncOnDisconnect - not needed with lifecycle-only approach
  // Removed _setupNetworkConnectionMonitoring - not needed with lifecycle-only approach

  Future<void> _stopTracking() async {
    print('[PresenceService] ========== _stopTracking() called ==========');
    print('[PresenceService] Current user: ${_currentUserId ?? "null"}');

    // Mark offline immediately before cleaning up
    if (_currentUserId != null) {
      print(
        '[PresenceService] Marking offline immediately before stopping tracking...',
      );
      _markOfflineImmediate();
      // Also try the full async version for completeness
      _markOffline().catchError((e) {
        print('[PresenceService] [WARNING] Error in async markOffline: $e');
      });
    }

    // Cancel onDisconnect before clearing statusRef
    try {
      await _statusRef?.onDisconnect().cancel();
      print('[PresenceService] [SUCCESS] onDisconnect handler cancelled');
    } catch (e) {
      print('[PresenceService] [WARNING] Error cancelling onDisconnect: $e');
    }

    _statusRef = null;
    _currentUserId = null;

    print('[PresenceService] [SUCCESS] Tracking stopped and cleaned up');
  }

  Future<void> _markOnline() async {
    final uid = _currentUserId;
    if (uid == null) {
      print('[PresenceService] [ERROR] Cannot mark online: no UID');
      print('[PresenceService] _currentUserId is null');
      return;
    }

    print('[PresenceService] [INFO] Attempting to mark online for user: $uid');

    // Update Realtime Database
    final payload = _onlinePayload(ServerValue.timestamp);
    try {
      if (_statusRef != null) {
        await _statusRef!.set(payload);
        print('[PresenceService] [SUCCESS] Marked online in Realtime DB: $uid');
      } else {
        print(
          '[PresenceService] [WARNING] _statusRef is null, skipping Realtime DB update',
        );
      }
    } catch (e) {
      print('[PresenceService] [ERROR] Error setting Realtime DB status: $e');
      print('[PresenceService] Stack trace: ${StackTrace.current}');
    }

    // Update Firestore - ONLY update existing documents, NEVER create new ones
    // User documents should only be created during proper registration/signup flows
    try {
      final docRef = _firestore.collection(FirestoreCollections.users).doc(uid);

      // CRITICAL: Check if document exists FIRST - never create user documents here
      final docSnapshot = await docRef.get();

      if (!docSnapshot.exists) {
        // Document doesn't exist - this should not happen for valid users
        // Do NOT create the document - presence service should only update existing users
        print(
          '[PresenceService] [WARNING] User document does not exist for UID: $uid',
        );
        print(
          '[PresenceService] [WARNING] Email: ${_auth.currentUser?.email ?? "no email"}',
        );
        print(
          '[PresenceService] [WARNING] This user may not have completed registration or was deleted',
        );
        print(
          '[PresenceService] [WARNING] Skipping presence update - user documents should only be created during registration',
        );
        print(
          '[PresenceService] [WARNING] If this is a valid user, ensure they complete the signup/registration flow',
        );
        return; // Exit early - don't create the document
      }

      // Document exists - safe to update
      print(
        '[PresenceService] [SUCCESS] User document exists, updating presence status',
      );

      final updateData = {
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
      };

      // Use update() instead of set() - update() will throw if document doesn't exist
      // This ensures we never accidentally create documents
      await docRef.update(updateData);
      print(
        '[PresenceService] [SUCCESS] Successfully updated presence status to online',
      );
    } catch (e) {
      // Handle specific error types
      if (e is FirebaseException) {
        if (e.code == 'not-found') {
          // Document doesn't exist - this is expected for invalid/ghost users
          print(
            '[PresenceService] [WARNING] User document not found for UID: $uid',
          );
          print(
            '[PresenceService] [WARNING] Email: ${_auth.currentUser?.email ?? "no email"}',
          );
          print(
            '[PresenceService] [WARNING] This user may not have completed registration',
          );
          print(
            '[PresenceService] [WARNING] Presence service will not create user documents',
          );
          print(
            '[PresenceService] [WARNING] User must complete registration flow to create document',
          );
          // Do NOT create the document - this prevents ghost/unnamed users
          return;
        } else if (e.code == 'permission-denied') {
          print(
            '[PresenceService] [ERROR] Permission denied updating presence for user: $uid',
          );
          print('[PresenceService] Check Firestore security rules');
          return;
        }
      }

      // Log other errors but don't create documents
      print('[PresenceService] [ERROR] Error updating presence status: $e');
      print('[PresenceService] Error type: ${e.runtimeType}');
      // Don't rethrow - presence updates are non-critical
    }
  }

  Future<void> _markOffline() async {
    final uid = _currentUserId;
    if (uid == null) {
      print('[PresenceService] [ERROR] Cannot mark offline: no UID');
      return;
    }

    print('[PresenceService] [INFO] Attempting to mark offline for user: $uid');

    // Update Realtime Database
    try {
      if (_statusRef != null) {
        await _statusRef!.set(_offlinePayload(ServerValue.timestamp));
        print(
          '[PresenceService] [SUCCESS] Marked offline in Realtime DB: $uid',
        );
      } else {
        print(
          '[PresenceService] [WARNING] _statusRef is null, skipping Realtime DB update',
        );
      }
    } catch (e) {
      print('[PresenceService] [ERROR] Error setting Realtime DB offline: $e');
      print('[PresenceService] Stack trace: ${StackTrace.current}');
    }

    // Update Firestore - ONLY update existing documents, NEVER create new ones
    try {
      final docRef = _firestore.collection(FirestoreCollections.users).doc(uid);

      // CRITICAL: Check if document exists FIRST
      final docSnapshot = await docRef.get();

      if (!docSnapshot.exists) {
        // Document doesn't exist - don't create it
        print(
          '[PresenceService] [WARNING] User document does not exist for UID: $uid - skipping offline update',
        );
        return; // Exit early - don't create the document
      }

      // Document exists - safe to update
      final updateData = {
        'isOnline': false,
        'lastSeen': FieldValue.serverTimestamp(),
      };

      // Use update() instead of set() - ensures we never create documents
      await docRef.update(updateData);
      print(
        '[PresenceService] [SUCCESS] Marked offline in Firestore: $uid (isOnline: false)',
      );
    } catch (e) {
      if (e is FirebaseException && e.code == 'not-found') {
        // Document doesn't exist - expected for invalid users
        print(
          '[PresenceService] [WARNING] User document not found - cannot mark offline',
        );
        return;
      }
      print('[PresenceService] [ERROR] Error updating Firestore offline: $e');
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
    print('[PresenceService] ========== App Lifecycle Changed ==========');
    print('[PresenceService] Previous state: $_currentAppState');
    print('[PresenceService] New state: $state');
    print('[PresenceService] Current user: ${_currentUserId ?? "null"}');
    print('[PresenceService] Is tracking: ${_currentUserId != null}');

    // Update current app state
    _currentAppState = state;

    switch (state) {
      case AppLifecycleState.resumed:
        print('[PresenceService] [SUCCESS] App resumed - marking online');
        if (_currentUserId != null) {
          // Mark online when app comes back to foreground
          _markOnline();
        } else {
          print('[PresenceService] [WARNING] No user ID, cannot mark online');
        }
        break;

      case AppLifecycleState.inactive:
        // Inactive means app is transitioning - mark offline immediately to be safe
        // This handles cases where the app might be force-killed before reaching paused/detached
        print(
          '[PresenceService] [WARNING] App inactive - marking offline IMMEDIATELY (precautionary)',
        );
        if (_currentUserId != null) {
          _markOfflineImmediate();
        }
        break;

      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // For all background/termination states, mark offline immediately
        print(
          '[PresenceService] [WARNING] App going to background/terminated ($state) - marking offline IMMEDIATELY',
        );
        if (_currentUserId != null) {
          _markOfflineImmediate();
        } else {
          print('[PresenceService] [WARNING] No user ID, cannot mark offline');
        }
        break;

      case AppLifecycleState.hidden:
        // Hidden state (Flutter 3.13+) - mark offline
        print(
          '[PresenceService] [WARNING] App hidden - marking offline IMMEDIATELY',
        );
        if (_currentUserId != null) {
          _markOfflineImmediate();
        }
        break;
    }
    print('[PresenceService] ========== Lifecycle Change Handled ==========');
  }

  /// Mark offline immediately without waiting for async operations
  /// This is critical for app termination scenarios
  /// Updates both Realtime DB and Firestore instantly
  void _markOfflineImmediate() {
    final uid = _currentUserId;
    if (uid == null) {
      print('[PresenceService] [ERROR] Cannot mark offline: no UID');
      return;
    }

    print('[PresenceService] [INFO] IMMEDIATE offline for user: $uid');

    // Update Realtime Database immediately (fire and forget)
    if (_statusRef != null) {
      _statusRef!.set(_offlinePayload(ServerValue.timestamp)).catchError((e) {
        print(
          '[PresenceService] [ERROR] Error setting Realtime DB offline: $e',
        );
      });
    } else {
      print(
        '[PresenceService] [WARNING] _statusRef is null, creating new reference for offline update',
      );
      // Create a new reference if needed (for emergency offline marking)
      try {
        _database
            .ref('status/$uid')
            .set(_offlinePayload(ServerValue.timestamp))
            .catchError((e) {
              print(
                '[PresenceService] [ERROR] Error setting Realtime DB offline with new ref: $e',
              );
            });
      } catch (e) {
        print('[PresenceService] [ERROR] Exception creating new ref: $e');
      }
    }

    // CRITICAL: Update Firestore immediately (fire and forget - don't wait)
    // Use update() directly - it will fail if document doesn't exist, preventing ghost user creation
    // This is more immediate than checking first, which is critical for app termination scenarios
    final docRef = _firestore.collection(FirestoreCollections.users).doc(uid);

    final updateData = {
      'isOnline': false,
      'lastSeen': FieldValue.serverTimestamp(),
      'currentSessionId': FieldValue.delete(),
    };

    // Update directly - fire and forget, don't wait for response
    // update() will throw if document doesn't exist, which prevents creating ghost users
    docRef
        .update(updateData)
        .then((_) {
          print(
            '[PresenceService] [SUCCESS] Firestore offline update completed for: $uid',
          );
        })
        .catchError((e) {
          if (e is FirebaseException) {
            if (e.code == 'not-found') {
              // Document doesn't exist - expected for invalid/ghost users
              print(
                '[PresenceService] [WARNING] User document not found for UID: $uid - cannot mark offline',
              );
              print(
                '[PresenceService] [WARNING] This prevents creating ghost users - document should exist for valid users',
              );
            } else if (e.code == 'permission-denied') {
              print(
                '[PresenceService] [ERROR] Permission denied updating presence for user: $uid',
              );
              print('[PresenceService] Check Firestore security rules');
            } else {
              print(
                '[PresenceService] [ERROR] Error updating Firestore offline: $e',
              );
            }
          } else {
            print(
              '[PresenceService] [ERROR] Error updating Firestore offline: $e',
            );
          }
        });

    print(
      '[PresenceService] [SUCCESS] Immediate offline update initiated for: $uid (Realtime DB)',
    );
  }
}
