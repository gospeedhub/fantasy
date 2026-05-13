import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:intl/intl.dart';
import '../utils/network_config.dart';
import 'state_clear_service.dart'; // Added for state clearing
import 'fcm_service.dart'; // Added for FCM token management
import 'notification_service.dart'; // Added for welcome notification
import 'activity_tracking_service.dart'; // Added for activity tracking
import 'session_tracking_service.dart';
import 'usage_logging_service.dart';
import 'toast_service.dart';
import 'presence_service.dart';
import '../routes/app_router.dart';
import '../models/account_restriction_details.dart';

/// Firestore `users/{uid}` fields that drive post-auth routing (tutorial vs home).
class FirestoreUserGate {
  const FirestoreUserGate({
    required this.isLoading,
    required this.hasUserDoc,
    required this.hasReferralProfile,
    required this.onboardingExplicitlyIncomplete,
  });

  final bool isLoading;
  final bool hasUserDoc;
  final bool hasReferralProfile;
  final bool onboardingExplicitlyIncomplete;

  bool get shouldShowOnboarding =>
      hasReferralProfile && onboardingExplicitlyIncomplete;

  bool get canEnterHome =>
      hasReferralProfile && !onboardingExplicitlyIncomplete;

  static FirestoreUserGate loggedOut() => const FirestoreUserGate(
    isLoading: false,
    hasUserDoc: false,
    hasReferralProfile: false,
    onboardingExplicitlyIncomplete: false,
  );

  static FirestoreUserGate loading() => const FirestoreUserGate(
    isLoading: true,
    hasUserDoc: false,
    hasReferralProfile: false,
    onboardingExplicitlyIncomplete: false,
  );

  static FirestoreUserGate fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snap,
  ) {
    if (!snap.exists || snap.data() == null) {
      return const FirestoreUserGate(
        isLoading: false,
        hasUserDoc: false,
        hasReferralProfile: false,
        onboardingExplicitlyIncomplete: false,
      );
    }
    final d = snap.data()!;
    final invite = d['inviteCode'];
    final hasRef = invite != null && invite.toString().trim().isNotEmpty;
    final oc = d['onboardingCompleted'];
    // Fallback: if onboarding flag is missing but referral profile exists, treat as incomplete.
    // This avoids skipping tutorial when some registration paths didn't write the field yet.
    final explicitIncomplete = hasRef && (oc != true);
    return FirestoreUserGate(
      isLoading: false,
      hasUserDoc: true,
      hasReferralProfile: hasRef,
      onboardingExplicitlyIncomplete: explicitIncomplete,
    );
  }
}

class AuthService extends GetxController {
  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final GoogleSignIn _googleSignIn;
  final StateClearService _stateClearService;
  final ToastService _toastService;
  final SessionTrackingService? _sessionTracking;
  final PresenceService? _presence;
  final FCMService? _fcm;
  final NotificationService? _notification;
  final ActivityTrackingService? _activityTracking;
  final UsageLoggingService? _usageLogging;

  AuthService({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    GoogleSignIn? googleSignIn,
    required StateClearService stateClearService,
    required ToastService toastService,
    SessionTrackingService? sessionTracking,
    PresenceService? presenceService,
    FCMService? fcmService,
    NotificationService? notificationService,
    ActivityTrackingService? activityTracking,
    UsageLoggingService? usageLogging,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _functions = functions ?? FirebaseFunctions.instance,
       _stateClearService = stateClearService,
       _toastService = toastService,
       _sessionTracking = sessionTracking,
       _presence = presenceService,
       _fcm = fcmService,
       _notification = notificationService,
       _activityTracking = activityTracking,
       _usageLogging = usageLogging,
       _googleSignIn =
           googleSignIn ??
           GoogleSignIn(
             scopes: ['email', 'profile'],
             hostedDomain: '', //
             clientId: kIsWeb
                 ? '282329571833-v5r1130mqe7ut83vsj6tu1muhi6c997q.apps.googleusercontent.com'
                 : null,
           );

  final Rx<User?> _user = Rx<User?>(null);
  final RxBool _isAdmin = false.obs;
  final RxBool _isLoading = false.obs;
  final RxString _inviteLink = ''.obs;
  final RxBool _isLoggingOut = false.obs;
  final RxBool _isSwitchingToAdmin = false.obs;
  final RxString _userName = 'User'.obs;
  final RxnString _blockedAccountMessage = RxnString();
  final RxnString _blockedAccountCode = RxnString();
  final Rxn<AccountRestrictionDetails> _blockedAccountDetails =
      Rxn<AccountRestrictionDetails>();
  String? _lastProcessedUid;
  bool _isEnforcingRestrictionFromSnapshot = false;

  /// Snapshot-driven gate for referral profile + mandatory app tutorial.
  final Rx<FirestoreUserGate> firestoreUserGate =
      FirestoreUserGate.loggedOut().obs;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSub;

  Rx<User?> get user => _user;
  RxBool get isAdmin => _isAdmin;
  RxBool get isLoading => _isLoading;
  RxString get inviteLink => _inviteLink;
  RxBool get isLoggingOut => _isLoggingOut;
  RxBool get isSwitchingToAdmin => _isSwitchingToAdmin;
  RxString get userName => _userName;
  RxnString get blockedAccountMessage => _blockedAccountMessage;
  RxnString get blockedAccountCode => _blockedAccountCode;
  Rxn<AccountRestrictionDetails> get blockedAccountDetails =>
      _blockedAccountDetails;

  /// Clears ban/suspension state used by UI presentation.
  void clearBlockedAccountPresentation() => _clearBlockedAccountState();

  ToastService get _toast => _toastService;
  StateClearService get _stateClear => _stateClearService;

  SessionTrackingService? get _sessionService =>
      _sessionTracking ??
      (Get.isRegistered<SessionTrackingService>()
          ? Get.find<SessionTrackingService>()
          : null);

  Future<void> _startSessionTracking(String method) async {
    final service = _sessionService;
    if (service == null) {
      return;
    }
    try {
      await service.startOrRefreshSession(
        loginMethod: method,
        entryPoint: 'auth_service',
      );
    } catch (e) {
      print('[WARNING] AuthService: Unable to start session tracking: $e');
    }
  }

  Future<void> _endSessionTracking(String reason) async {
    final service = _sessionService;
    if (service == null) {
      return;
    }
    try {
      await service.endSession(reason: reason);
    } catch (e) {
      print('[WARNING] AuthService: Unable to end session tracking: $e');
    }
  }

  void _clearBlockedAccountState() {
    _blockedAccountMessage.value = null;
    _blockedAccountCode.value = null;
    _blockedAccountDetails.value = null;
  }

  DateTime? _parseFirestoreInstant(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String _formatSuspendedUntilForUser(DateTime date) =>
      DateFormat.yMMMMd('en_US').format(date.toLocal());

  String? _formatDisplayDate(DateTime? date) =>
      date == null ? null : DateFormat.yMMMMd('en_US').format(date.toLocal());

  String? _sanitizeReason(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }

  Future<void> _enforceUserAccountAccessAfterSignIn(User? user) async {
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!userDoc.exists || userDoc.data() == null) return;

    final data = userDoc.data()!;
    final isBanned = data['isBanned'] == true;
    final isSuspended = data['isSuspended'] == true;
    final suspendedUntil = _parseFirestoreInstant(data['suspendedUntil']);
    final now = DateTime.now();
    final isActiveSuspension =
        isSuspended && (suspendedUntil == null || suspendedUntil.isAfter(now));

    if (!isBanned && !isActiveSuspension) return;

    final message = isBanned
        ? 'Your account is blocked. If you think this is a mistake, contact gospeedhub@gmail.com'
        : (suspendedUntil != null
              ? 'Your account is temporarily suspended until ${_formatSuspendedUntilForUser(suspendedUntil)}. If you have questions, feel free to contact gospeedhub@gmail.com'
              : 'Your account is temporarily suspended. If you have questions, feel free to contact gospeedhub@gmail.com');
    final code = isBanned ? 'account-banned' : 'account-suspended';
    final details = isBanned
        ? AccountRestrictionDetails.banned(
            summaryMessage: message,
            bannedOnDisplay: _formatDisplayDate(
              _parseFirestoreInstant(data['bannedAt']),
            ),
            reason: _sanitizeReason(data['banReason']),
          )
        : AccountRestrictionDetails.suspended(
            summaryMessage: message,
            suspendedOnDisplay: _formatDisplayDate(
              _parseFirestoreInstant(data['suspendedAt']),
            ),
            liftsOnDisplay: suspendedUntil == null
                ? null
                : _formatDisplayDate(suspendedUntil),
            reason: _sanitizeReason(data['suspensionReason']),
          );

    _blockedAccountCode.value = code;
    _blockedAccountMessage.value = message;
    _blockedAccountDetails.value = details;

    if (!Get.testMode) {
      try {
        // Force a visible redirect even when AuthWrapper is not the active route.
        Get.offAllNamed(AppRoutes.accountRestriction);
      } catch (e) {
        print(
          '[WARNING] AuthService: Failed to navigate to restriction route: $e',
        );
      }
    }

    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();

    throw FirebaseAuthException(code: code, message: message);
  }

  @override
  void onInit() {
    super.onInit();
    // Listen to full user changes so profile updates (displayName, photoURL)
    // propagate reactively across the app, not just sign-in/out events.
    _user.bindStream(_auth.userChanges());

    // Add debug listener and handle user state changes
    _user.listen((user) async {
      print(
        'AuthService: User state changed - user: ${user?.email}',
      ); // Debug print

      if (user != null) {
        try {
          // Enforce suspension/ban before any controller initialization or navigation side effects.
          await _enforceUserAccountAccessAfterSignIn(user);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'account-banned' || e.code == 'account-suspended') {
            print(
              '[INFO] AuthService: Blocked account detected during auth stream',
            );
            return;
          }
          print('[ERROR] AuthService: Auth stream FirebaseAuthException: $e');
          return;
        } catch (e) {
          print(
            '[ERROR] AuthService: Failed account access enforcement in auth stream: $e',
          );
          return;
        }

        if (user.uid == _lastProcessedUid) {
          print(
            'AuthService: User UID already active (${user.uid}), skipping re-initialization',
          );
          return;
        }
        
        _lastProcessedUid = user.uid;
        
      
        // We use displayName first, then email prefix, then 'Manager'
        _userName.value = user.displayName ?? 
                         (user.email != null ? user.email!.split('@')[0] : 'Manager');
        
        print('[INFO] AuthService: Atomic login for ${user.uid} - Initial name: ${_userName.value}');
        
        _bindUserDocumentListener(user.uid);
        _handleUserLogin(user);
      } else {
        _lastProcessedUid = null;
        _isEnforcingRestrictionFromSnapshot = false;
        _userDocSub?.cancel();
        _userDocSub = null;
        firestoreUserGate.value = FirestoreUserGate.loggedOut();
      }
    });
  }

  @override
  void onClose() {
    _userDocSub?.cancel();
    super.onClose();
  }

  void _bindUserDocumentListener(String uid) {
    _userDocSub?.cancel();
    firestoreUserGate.value = FirestoreUserGate.loading();
    _userDocSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(
          (snap) async {
            firestoreUserGate.value = FirestoreUserGate.fromSnapshot(snap);
            final data = snap.data();
            if (data != null) {
              final name = data['name'] ?? data['displayName'] ?? 'User';
              if (name != _userName.value) {
                _userName.value = name;
              }
            }
            if (data == null || _isEnforcingRestrictionFromSnapshot) return;

            final isBanned = data['isBanned'] == true;
            final isSuspended = data['isSuspended'] == true;
            final suspendedUntil = _parseFirestoreInstant(
              data['suspendedUntil'],
            );
            final now = DateTime.now();
            final isActiveSuspension =
                isSuspended &&
                (suspendedUntil == null || suspendedUntil.isAfter(now));

            if (!isBanned && !isActiveSuspension) return;

            final currentUser = _auth.currentUser;
            if (currentUser == null || currentUser.uid != uid) return;

            _isEnforcingRestrictionFromSnapshot = true;
            try {
              // Enforce immediately when admin updates account status mid-session.
              await _enforceUserAccountAccessAfterSignIn(currentUser);
            } on FirebaseAuthException catch (e) {
              if (e.code == 'account-banned' || e.code == 'account-suspended') {
                print(
                  '[INFO] AuthService: Restriction enforced from user snapshot',
                );
              } else {
                print(
                  '[ERROR] AuthService: Snapshot restriction FirebaseAuthException: $e',
                );
              }
            } catch (e) {
              print(
                '[ERROR] AuthService: Snapshot restriction enforcement failed: $e',
              );
            } finally {
              _isEnforcingRestrictionFromSnapshot = false;
            }
          },
          onError: (Object e) {
            print('[AuthService] User doc subscription error: $e');
            firestoreUserGate.value = FirestoreUserGate.loggedOut();
          },
        );
  }

  // Handle user login - reinitialize controllers for new user
  Future<void> _handleUserLogin(User user) async {
    try {
      print(
        '🔄 [AuthService] User logged in: ${user.email}, reinitializing controllers...',
      );

      // Reinitialize controllers      // 4. State reinitialization
      await _stateClear.reinitializeForNewUser();

      // Save FCM token to Firebase for logged-in user
      await _saveFCMTokenForUser(user.uid);

      // Check admin status
      await _checkAdminStatus(user);

      print(
        '[SUCCESS] [AuthService] Controllers reinitialized and FCM token saved for user: ${user.email}',
      );
    } catch (e) {
      print(
        '[ERROR] [AuthService] Error reinitializing controllers for user: $e',
      );
    }
  }

  // Check if current user is an admin
  Future<void> _checkAdminStatus(User user) async {
    try {
      final firestore = FirebaseFirestore.instance;

      // Try to get admin document using the user's UID as document ID
      var adminDoc = await firestore
          .collection('adminUsers')
          .doc(user.uid)
          .get();

      // If document doesn't exist with UID as document ID, try searching by userId field (fallback)
      if (!adminDoc.exists) {
        final querySnapshot = await firestore
            .collection('adminUsers')
            .where('userId', isEqualTo: user.uid)
            .limit(1)
            .get();

        if (querySnapshot.docs.isNotEmpty) {
          adminDoc = querySnapshot.docs.first;
        } else {
          // Try by email as last resort
          final emailQuery = await firestore
              .collection('adminUsers')
              .where('email', isEqualTo: user.email)
              .limit(1)
              .get();

          if (emailQuery.docs.isNotEmpty) {
            final foundDoc = emailQuery.docs.first;
            final adminData = foundDoc.data();

            if (adminData['userId'] == user.uid) {
              adminDoc = foundDoc;
            }
          }
        }
      }

      if (adminDoc.exists) {
        final data = adminDoc.data()!;
        final isActiveValue = data['isActive'];
        bool isActive = false;
        if (isActiveValue == true ||
            isActiveValue == 'true' ||
            (isActiveValue is bool && isActiveValue == true)) {
          isActive = true;
        }

        if (isActive &&
            (data['role'] == 'admin' || data['role'] == 'super_admin')) {
          isAdmin.value = true;
          print('[INFO] [AuthService] User identified as ADMIN');
        } else {
          isAdmin.value = false;
        }
      } else {
        isAdmin.value = false;
      }
    } catch (e) {
      print('[ERROR] [AuthService] Failed to check admin status: $e');
      isAdmin.value = false;
    }
  }

  // Save FCM token to Firebase for the logged-in user
  Future<void> _saveFCMTokenForUser(String userId) async {
    try {
      if (Get.isRegistered<FCMService>()) {
        final fcmService = Get.find<FCMService>();

        // Get current FCM token
        final currentToken = fcmService.fcmToken.value;

        if (currentToken.isNotEmpty) {
          print('[INFO] [AuthService] Saving FCM token for user: $userId');

          // Call the FCM service method to store token in Firestore
          await fcmService.storeTokenInFirestore(currentToken);

          print(
            '[SUCCESS] [AuthService] FCM token saved successfully for user: $userId',
          );

          // Send welcome notification after FCM token is registered
          await _sendWelcomeNotificationIfNeeded(userId);
        } else {
          print(
            '[WARNING] [AuthService] No FCM token available to save for user: $userId',
          );

          // Try to get a new token
          await fcmService.refreshToken();

          // Try again after getting token
          final newToken = fcmService.fcmToken.value;
          if (newToken.isNotEmpty) {
            await fcmService.storeTokenInFirestore(newToken);
            print(
              '[SUCCESS] [AuthService] FCM token obtained and saved for user: $userId',
            );
            await _sendWelcomeNotificationIfNeeded(userId);
          }
        }
      } else {
        print(
          '[WARNING] [AuthService] FCMService not registered, skipping FCM token save',
        );
      }
    } catch (e) {
      print(
        '[ERROR] [AuthService] Error saving FCM token for user $userId: $e',
      );
    }
  }

  // Send welcome notification if user is new (has signup bonus)
  Future<void> _sendWelcomeNotificationIfNeeded(String userId) async {
    try {
      // Check if this is a new user by checking if they have signup bonus
      // We'll call the backend endpoint which will check this
      if (Get.isRegistered<NotificationService>()) {
        final notificationService = Get.find<NotificationService>();
        final success = await notificationService.sendWelcomeNotification();

        if (success) {
          print(
            '[SUCCESS] [AuthService] Welcome notification sent successfully for user: $userId',
          );
        } else {
          print(
            '[INFO] [AuthService] Welcome notification not sent (already sent or user not eligible)',
          );
        }
      } else {
        print(
          '[WARNING] [AuthService] NotificationService not registered, skipping welcome notification',
        );
      }
    } catch (e) {
      print('[ERROR] [AuthService] Error sending welcome notification: $e');
      // Don't throw error - this shouldn't break the login flow
    }
  }

  // OTP (email) - request a code
  Future<bool> requestEmailOtp({required String email}) async {
    // Input validation
    if (email.trim().isEmpty) {
      throw FirebaseFunctionsException(
        code: 'invalid-argument',
        message: 'Email cannot be empty.',
      );
    }

    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email.trim())) {
      throw FirebaseFunctionsException(
        code: 'invalid-argument',
        message: 'Please enter a valid email address.',
      );
    }

    try {
      _isLoading.value = true;
      final callable = _functions.httpsCallable('requestEmailOtp');
      await callable.call(<String, dynamic>{'email': email.trim()});
      _toast.success('We sent a verification code to your email.');
      return true;
    } catch (e) {
      // Propagate error to UI for inline display
      rethrow;
    } finally {
      _isLoading.value = false;
    }
  }

  // OTP (email) - verify code and sign in/up
  Future<UserCredential?> verifyEmailOtp({
    required String email,
    required String code,
    String? displayName,
    String? referralCode,
    required bool isSignUp, // New parameter to distinguish sign-up vs sign-in
  }) async {
    _clearBlockedAccountState();

    // Input validation
    if (email.trim().isEmpty) {
      throw FirebaseFunctionsException(
        code: 'invalid-argument',
        message: 'Email cannot be empty.',
      );
    }

    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email.trim())) {
      throw FirebaseFunctionsException(
        code: 'invalid-argument',
        message: 'Please enter a valid email address.',
      );
    }

    if (code.trim().isEmpty) {
      throw FirebaseFunctionsException(
        code: 'invalid-argument',
        message: 'Verification code cannot be empty.',
      );
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(code.trim())) {
      throw FirebaseFunctionsException(
        code: 'invalid-argument',
        message: 'Verification code must be 6 digits.',
      );
    }

    try {
      _isLoading.value = true;
      final callable = _functions.httpsCallable('verifyEmailOtp');
      final result = await callable.call(<String, dynamic>{
        'email': email.trim(),
        'code': code.trim(),
        'isSignUp': isSignUp, // Pass the sign-up flag
        if (displayName != null && displayName.isNotEmpty)
          'displayName': displayName.trim(),
        if (referralCode != null && referralCode.isNotEmpty)
          'inviteCode': referralCode.trim().toUpperCase(),
      });
      final customToken = (result.data as Map)['customToken'] as String;
      final cred = await _auth.signInWithCustomToken(customToken);
      await _enforceUserAccountAccessAfterSignIn(cred.user);
      if (displayName != null && displayName.isNotEmpty) {
        await cred.user?.updateDisplayName(displayName);
      }

      // Reset logout flag on successful login to ensure proper navigation
      _isLoggingOut.value = false;
      print('AuthService: Reset isLoggingOut flag after successful OTP login');

      // Log auth event to usage logs
      try {
        if (_usageLogging != null) {
          final usageLogging = _usageLogging;
          await usageLogging.logAction(
            isSignUp ? 'auth_signup' : 'auth_login',
            screen: isSignUp ? 'signup' : 'login',
            metadata: {'method': 'otp', 'email': email, 'isSignUp': isSignUp},
          );
        }
      } catch (e) {
        print('[WARNING] Failed to log OTP auth to usage logs: $e');
      }

      return cred;
    } catch (e) {
      // Propagate error to UI for inline display
      rethrow;
    } finally {
      _isLoading.value = false;
    }
  }

  // New method to check if email exists
  Future<bool> checkEmailExists(String email) async {
    try {
      final callable = _functions.httpsCallable('checkEmailExists');
      final result = await callable.call(<String, dynamic>{
        'email': email.trim(),
      });
      final exists = (result.data as Map)['exists'] as bool;
      return exists;
    } on FirebaseFunctionsException catch (e) {
      _toast.error(e.message ?? 'Unable to check email. Please try again.');
      return false;
    } catch (e) {
      _toast.error('An unexpected error occurred. Please try again.');
      return false;
    }
  }

  // Email & Password Sign Up
  Future<UserCredential?> signUpWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      _isLoading.value = true;
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Update display name
      await credential.user?.updateDisplayName(displayName);

      // Log signup to usage logs
      try {
        if (_usageLogging != null) {
          final usageLogging = _usageLogging;
          await usageLogging.logAction(
            'auth_signup',
            screen: 'signup',
            metadata: {'method': 'email_password', 'email': email},
          );
        }
      } catch (e) {
        print('[WARNING] Failed to log signup to usage logs: $e');
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      String message = 'An error occurred during sign up';

      switch (e.code) {
        case 'weak-password':
          message = 'The password provided is too weak.';
          break;
        case 'email-already-in-use':
          message = 'An account already exists for that email.';
          break;
        case 'invalid-email':
          message = 'Please provide a valid email address.';
          break;
      }

      // Log failed login attempt
      try {
        if (_usageLogging != null) {
          final usageLogging = _usageLogging;
          await usageLogging.logError(
            'Login failed: $message',
            screen: 'login',
            action: 'auth_login',
            metadata: {
              'method': 'email_password',
              'email': email,
              'errorCode': e.code,
            },
          );
        }
      } catch (logError) {
        print('[WARNING] Failed to log login error: $logError');
      }

      _toast.error(message);
      return null;
    } catch (e) {
      _toast.error('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      _isLoading.value = false;
    }
  }

  // Email & Password Sign In
  Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _clearBlockedAccountState();

    try {
      _isLoading.value = true;
      print(
        'AuthService: Attempting sign in with email: $email',
      ); // Debug print

      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _enforceUserAccountAccessAfterSignIn(credential.user);

      print(
        'AuthService: Sign in successful - user: ${credential.user?.email}',
      ); // Debug print

      // Reset logout flag on successful login to ensure proper navigation
      _isLoggingOut.value = false;
      print('AuthService: Reset isLoggingOut flag after successful login');

      await _startSessionTracking('email_password');

      // Log login to usage logs
      try {
        if (_usageLogging != null) {
          final usageLogging = _usageLogging;
          await usageLogging.logAction(
            'auth_login',
            screen: 'login',
            metadata: {'method': 'email_password', 'email': email},
          );
        }
      } catch (e) {
        print('[WARNING] Failed to log login to usage logs: $e');
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'account-banned' || e.code == 'account-suspended') {
        return null;
      }

      String message = 'Invalid email or password.';

      switch (e.code) {
        case 'user-not-found':
          message = 'No user found for that email.';
          break;
        case 'wrong-password':
          message = 'Wrong password provided.';
          break;
        case 'user-disabled':
          message = 'This account has been disabled.';
          break;
        case 'invalid-email':
          message = 'Please provide a valid email address.';
          break;
      }

      // Log failed login attempt
      try {
        if (_usageLogging != null) {
          final usageLogging = _usageLogging;
          await usageLogging.logError(
            'Login failed: $message',
            screen: 'login',
            action: 'auth_login',
            metadata: {
              'method': 'email_password',
              'email': email,
              'errorCode': e.code,
            },
          );
        }
      } catch (logError) {
        print('[WARNING] Failed to log login error: $logError');
      }

      _toast.error(message);
      return null;
    } catch (e) {
      _toast.error('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      _isLoading.value = false;
    }
  }

  // Google Sign In with enhanced logic
  Future<UserCredential?> signInWithGoogle() async {
    _clearBlockedAccountState();

    try {
      print('[INFO] [Google Sign-In] Starting Google Sign-In process...');
      _isLoading.value = true;

      // Step 1: Trigger the authentication flow
      print('[INFO] [Google Sign-In] Step 1: Connecting to Google...');
      final stopwatch = Stopwatch()..start();

      if (kIsWeb) {
        // Web-specific Google Sign-In using Firebase Auth native popup
        print('[INFO] [Google Sign-In] Using Firebase native popup for Web...');
        final googleProvider = GoogleAuthProvider();
        // Force account selection prompt on every login
        googleProvider.setCustomParameters({'prompt': 'select_account'});

        final result = await _auth.signInWithPopup(googleProvider);
        await _enforceUserAccountAccessAfterSignIn(result.user);

        final totalTime = stopwatch.elapsedMilliseconds;
        print(
          '[SUCCESS] [Google Sign-In] Web SUCCESS! Total time: ${totalTime}ms',
        );

        // Reset logout flag on successful login to ensure proper navigation
        _isLoggingOut.value = false;

        await _startSessionTracking('google');
        _activityTracking?.trackAuthActivity('google_login');

        try {
          if (_usageLogging != null) {
            final usageLogging = _usageLogging;
            await usageLogging.logAction(
              'auth_login',
              screen: 'login',
              metadata: {
                'method': 'google',
                'email': result.user?.email,
                'platform': 'web',
              },
            );
          }
        } catch (e) {
          print('[WARNING] Failed to log Google login to usage logs: $e');
        }

        return result;
      }

      // Mobile-specific Google Sign-In using google_sign_in package
      // Explicitly sign out before signing in to force account picker
      try {
        await _googleSignIn.signOut();
      } catch (e) {
        print('[INFO] [Google Sign-In] No active plugin session to clear');
      }

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      final step1Time = stopwatch.elapsedMilliseconds;
      print('[TIMING] [Google Sign-In] Step 1 completed in ${step1Time}ms');

      if (googleUser == null) {
        print('[ERROR] [Google Sign-In] User cancelled sign-in');
        return null;
      }

      print(
        '[SUCCESS] [Google Sign-In] Google user obtained: ${googleUser.email}',
      );

      // Step 2: Obtain the auth details from the request
      print('[INFO] [Google Sign-In] Step 2: Verifying credentials...');
      stopwatch.reset();

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final step2Time = stopwatch.elapsedMilliseconds;
      print('[TIMING] [Google Sign-In] Step 2 completed in ${step2Time}ms');

      print(
        '🔑 [Google Sign-In] Access token length: ${googleAuth.accessToken?.length ?? 0}',
      );
      print(
        '🆔 [Google Sign-In] ID token length: ${googleAuth.idToken?.length ?? 0}',
      );

      // Step 3: Create a new credential
      print('[INFO] [Google Sign-In] Step 3: Creating secure connection...');
      stopwatch.reset();

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final step3Time = stopwatch.elapsedMilliseconds;
      print('[TIMING] [Google Sign-In] Step 3 completed in ${step3Time}ms');

      // Step 4: Sign in to Firebase with the credential
      print('[INFO] [Google Sign-In] Step 4: Signing in to your account...');
      stopwatch.reset();

      final result = await _auth.signInWithCredential(credential);
      await _enforceUserAccountAccessAfterSignIn(result.user);
      final step4Time = stopwatch.elapsedMilliseconds;
      print('[TIMING] [Google Sign-In] Step 4 completed in ${step4Time}ms');

      final totalTime = step1Time + step2Time + step3Time + step4Time;
      print('[SUCCESS] [Google Sign-In] SUCCESS! Total time: ${totalTime}ms');
      print('[STATUS] [Google Sign-In] Performance breakdown:');
      print('   - Google Sign-In flow: ${step1Time}ms');
      print('   - Authentication details: ${step2Time}ms');
      print('   - Credential creation: ${step3Time}ms');
      print('   - Firebase sign-in: ${step4Time}ms');

      // Reset logout flag on successful login to ensure proper navigation
      _isLoggingOut.value = false;
      print(
        'AuthService: Reset isLoggingOut flag after successful Google login',
      );

      await _startSessionTracking('google');

      // Track login activity
      _activityTracking?.trackAuthActivity('google_login');

      // Log login to usage logs
      try {
        if (_usageLogging != null) {
          final usageLogging = _usageLogging;
          await usageLogging.logAction(
            'auth_login',
            screen: 'login',
            metadata: {'method': 'google', 'email': result.user?.email},
          );
        }
      } catch (e) {
        print('[WARNING] Failed to log Google login to usage logs: $e');
      }

      return result;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'account-banned' || e.code == 'account-suspended') {
        return null;
      }

      String message = 'An error occurred during Google sign in';
      if (e.code.isNotEmpty) {
        message = '$message (${e.code})';
      }

      switch (e.code) {
        case 'account-exists-with-different-credential':
          message =
              'An account already exists with the same email address but different sign-in credentials.';
          break;
        case 'invalid-credential':
          message = 'Invalid credentials provided.';
          break;
        case 'operation-not-allowed':
          message = 'Google sign in is not enabled.';
          break;
        case 'user-disabled':
          message = 'This account has been disabled.';
          break;
        case 'user-not-found':
          message = 'No user found for that email.';
          break;
        case 'network-request-failed':
          message = 'Network error. Please check your connection.';
          break;
        case 'popup-closed-by-user':
          _toast.info('Google sign-in was cancelled.');
          return null;
      }

      _toast.error(message);
      return null;
    } on TimeoutException catch (e) {
      print('⏰ [Google Sign-In] TIMEOUT ERROR: ${e.message}');

      // Attempt to sign out to clear any stuck state
      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      _toast.error(
        'Sign-in timed out. Please check your internet connection and try again.',
      );
      return null;
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled') {
        print(
          '[INFO] [Google Sign-In] User canceled the sign-in flow intentionally.',
        );
        ToastService.showInfo('Google sign-in was cancelled.');
        return null; // Silently exit, no error thrown
      } else if (e.code == 'network_error') {
        _toast.error(
          'Network error. Please check your internet connection and try again.',
        );
        return null;
      }

      print(
        '[ERROR] [Google Sign-In] Platform Exception: ${e.code} - ${e.message}',
      );

      // Attempt to sign out to clear any stuck state
      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      _toast.error('Unable to sign in. Please try again.');
      return null;
    } catch (e) {
      print('[ERROR] [Google Sign-In] UNEXPECTED ERROR: $e');
      print('[ERROR] [Google Sign-In] Error type: ${e.runtimeType}');

      // Attempt to sign out to clear any stuck state
      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      _toast.error('Unable to sign in. Please try again.');
      return null;
    } finally {
      _isLoading.value = false;
      print('[INFO] [Google Sign-In] Process completed, loading state reset');
    }
  }

  // Sign Out with immediate UI feedback
  Future<void> signOut({bool navigate = true}) async {
    try {
      _clearBlockedAccountState();
      print(
        '[INFO] AuthService: Starting optimized sign out process (testMode: ${Get.testMode})...',
      );

      // 1. Mark as logging out to prevent redirection loops
      isLoggingOut.value = true;
      isAdmin.value = false;

      // 2. Immediate navigation for responsiveness
      if (!Get.testMode && navigate) {
        Get.offAllNamed(kIsWeb ? AppRoutes.auth : AppRoutes.login);
      }

      // 3. Log logout if possible
      try {
        if (_usageLogging != null) {
          final usageLogging = _usageLogging;
          await usageLogging.logAction(
            'auth_logout',
            screen: 'app',
            metadata: {'userId': _auth.currentUser?.uid},
          );
        }
      } catch (e) {
        print('[WARNING] Failed to log logout: $e');
      }

      await _endSessionTracking('sign_out');

      // 4. Background cleanup
      Future.microtask(() async {
        try {
          // Disconnect presence while still authenticated
          if (Get.isRegistered<PresenceService>()) {
            await Get.find<PresenceService>().manualDisconnect();
          }

          // Clear local states
          await _stateClearService.clearAllUserState();

          // Sign out from providers
          await _googleSignIn.signOut();
          await _auth.signOut();

          // Wait for user property to update (Firebase auth state change)
          int pollCount = 0;
          while (user.value != null && pollCount < 10) {
            await Future.delayed(const Duration(milliseconds: 100));
            pollCount++;
          }

          print('[SUCCESS] AuthService: Background cleanup complete');
        } catch (e) {
          print('[ERROR] AuthService: Background sign out cleanup failed: $e');
        } finally {
          // Always reset the flag to allow future logins
          _isLoggingOut.value = false;
        }
      });
    } catch (e) {
      print('[ERROR] AuthService: Critical error during sign out: $e');
      _isLoggingOut.value = false;
      if (!Get.testMode && navigate) {
        Get.offAllNamed(kIsWeb ? AppRoutes.login : AppRoutes.login);
      }
    }
  }

  // Get current user (reactive via Rx<User?>)
  User? get currentUser => user.value;

  // Check if user is signed in (reactive)
  bool get isSignedIn => user.value != null;

  // Force refresh current user profile data and notify listeners
  Future<void> refreshCurrentUser() async {
    try {
      await _auth.currentUser?.reload();
      // Ensure Rx notifies dependents even if reference is the same
      user.refresh();
    } catch (_) {}
  }

  /// Client-only: mark Firestore onboarding done, then open home.
  Future<void> completeOnboardingAndGoHome() async {
    final u = _auth.currentUser;
    if (u == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(u.uid).update({
        'onboardingCompleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('[AuthService] completeOnboardingAndGoHome failed: $e');
      _toast.error('Could not finish onboarding. Please try again.');
      return;
    }
    if (!Get.testMode) {
      Get.offAllNamed(AppRoutes.home);
    }
  }

  // Generate user invite link (via callable function)
  Future<String?> generateInviteLink() async {
    try {
      _isLoading.value = true;
      final callable = _functions.httpsCallable('generateInviteLink');
      final result = await callable.call();
      final url = (result.data as Map)['url'] as String?;
      if (url != null) {
        inviteLink.value = url;
      }
      return url;
    } on Exception {
      ToastService.showError(
        'Failed to generate invite link. Please try again.',
      );
      return null;
    } finally {
      _isLoading.value = false;
    }
  }

  // Forgot password: send reset email
  Future<bool> sendPasswordResetEmail(String email) async {
    try {
      _isLoading.value = true;
      await _auth.sendPasswordResetEmail(email: email.trim());
      _toast.success('Password reset email sent. Please check your inbox.');
      return true;
    } on FirebaseAuthException catch (e) {
      String message = 'Unable to send password reset email.';
      switch (e.code) {
        case 'invalid-email':
          message = 'Please provide a valid email address.';
          break;
        case 'user-not-found':
          message = 'No user found for that email.';
          break;
        case 'missing-android-pkg-name':
        case 'missing-continue-uri':
        case 'missing-ios-bundle-id':
        case 'invalid-continue-uri':
        case 'unauthorized-continue-uri':
          message = 'Reset link configuration error. Please contact support.';
          break;
      }
      _toast.error(message);
      return false;
    } catch (e) {
      _toast.error('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Firebase Auth provider id for email/password is `password`.
  static bool userHasPasswordProvider(User? user) {
    if (user == null) return false;
    return user.providerData.any(
      (p) => p.providerId == EmailAuthProvider.EMAIL_PASSWORD_SIGN_IN_METHOD,
    );
  }

  static bool userHasGoogleProvider(User? user) {
    if (user == null) return false;
    return user.providerData.any(
      (p) => p.providerId == GoogleAuthProvider.GOOGLE_SIGN_IN_METHOD,
    );
  }

  /// Google sign-in only, with an email on the account — can link a password.
  static bool userCanAddPassword(User? user) {
    return userHasGoogleProvider(user) &&
        !userHasPasswordProvider(user) &&
        (user?.email != null && user!.email!.isNotEmpty);
  }

  // Change password for logged-in email/password users
  Future<String?> updatePasswordWithReauth({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final u = _auth.currentUser;
      if (u == null) {
        return 'You are not signed in.';
      }
      if (!userHasPasswordProvider(u)) {
        return 'Password sign-in is not set for this account. Use Add password if you sign in with Google.';
      }
      final email = u.email;
      if (email == null) {
        return 'Your account does not support password changes.';
      }

      // Reauthenticate
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await u.reauthenticateWithCredential(credential);

      // Update password
      await u.updatePassword(newPassword);
      ToastService.showSuccess('Password updated successfully.');
      return null; // Success
    } on FirebaseAuthException catch (e) {
      String message = 'Unable to update password.';
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          return 'Current password is incorrect.';
        case 'weak-password':
          return 'The new password is too weak.';
        case 'requires-recent-login':
          return 'Please reauthenticate and try again.';
        case 'user-mismatch':
        case 'user-not-found':
          return 'Account issue detected. Please sign in again.';
      }
      return e.message ?? message;
    } catch (e) {
      return 'An unexpected error occurred. Please try again.';
    }
  }

  /// Link email/password to the current user (e.g. Google-only accounts).
  Future<String?> linkPasswordToCurrentUser({
    required String newPassword,
  }) async {
    try {
      final u = _auth.currentUser;
      if (u == null) {
        return 'You are not signed in.';
      }
      if (userHasPasswordProvider(u)) {
        return 'A password is already set. Use Change password instead.';
      }
      final email = u.email?.trim();
      if (email == null || email.isEmpty) {
        return 'Your account has no email. Password sign-in cannot be added.';
      }

      final credential = EmailAuthProvider.credential(
        email: email,
        password: newPassword,
      );
      await u.linkWithCredential(credential);
      ToastService.showSuccess(
        'Password added. You can sign in with email or Google.',
      );
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
        case 'credential-already-in-use':
          return 'Account already used by another user.';
        case 'requires-recent-login':
          return 'For security, sign out, sign in with Google again, then add a password.';
        case 'weak-password':
          return 'The new password is too weak.';
        case 'provider-already-linked':
          return 'A password is already linked to this account.';
        default:
          return e.message ?? 'Unable to add password. Please try again.';
      }
    } catch (e) {
      return 'An unexpected error occurred. Please try again.';
    }
  }

  // New password reset with OTP: request code
  Future<bool> requestPasswordResetOtp(String email) async {
    try {
      _isLoading.value = true;
      final callable = _functions.httpsCallable('requestPasswordResetOtp');
      await callable.call(<String, dynamic>{'email': email.trim()});
      ToastService.showSuccess('Password reset code sent to your email.');
      return true;
    } on FirebaseFunctionsException catch (e) {
      ToastService.showError(
        e.message ?? 'Unable to send password reset code. Please try again.',
      );
      return false;
    } catch (e) {
      _toast.error('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  // New password reset with OTP: verify code
  Future<String?> verifyPasswordResetOtp(String email, String code) async {
    try {
      _isLoading.value = true;
      final callable = _functions.httpsCallable('verifyPasswordResetOtp');
      final result = await callable.call(<String, dynamic>{
        'email': email.trim(),
        'code': code.trim(),
      });

      print(
        'AuthService: Firebase function result: ${result.data}',
      ); // Debug print

      final verificationId = (result.data as Map)['verificationId'] as String;
      print(
        'AuthService: Extracted verificationId: $verificationId',
      ); // Debug print

      _toast.success(
        'Code verified successfully. You can now reset your password.',
      );
      return verificationId;
    } on FirebaseFunctionsException catch (e) {
      ToastService.showError(
        e.message ?? 'Invalid or expired code. Please try again.',
      );
      return null;
    } catch (e) {
      _toast.error('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      _isLoading.value = false;
    }
  }

  // New password reset with OTP: reset password
  Future<bool> resetPasswordWithOtp(String email, String newPassword) async {
    try {
      _isLoading.value = true;
      final callable = _functions.httpsCallable('resetPassword');
      await callable.call(<String, dynamic>{
        'email': email.trim(),
        'newPassword': newPassword.trim(),
      });

      _toast.success(
        'Password reset successfully. You can now sign in with your new password.',
      );

      return true;
    } on FirebaseFunctionsException catch (e) {
      _toast.error(e.message ?? 'Unable to check email. Please try again.');
      return false;
    } catch (e) {
      _toast.error('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  // Delete user account and all associated data
  Future<bool> deleteAccount() async {
    try {
      print('[INFO] AuthService: Starting account deletion process');

      final user = _auth.currentUser;
      if (user == null) {
        print('[ERROR] AuthService: No authenticated user found');
        _toastService.error('Email not registered. Please sign up.');
        return false;
      }

      print('👤 AuthService: User found: ${user.email}');
      _isLoading.value = true;

      // Get the ID token for authentication
      print('🔑 AuthService: Getting ID token...');
      final idToken = await user.getIdToken();
      if (idToken == null) {
        print('[ERROR] AuthService: Failed to get ID token');
        _toastService.error('Unable to authenticate. Please try again.');
        return false;
      }

      print('[SUCCESS] AuthService: ID token obtained successfully');

      // Make API call to delete account
      print('[NETWORK] AuthService: Making delete account API request...');
      final response = await _makeDeleteAccountRequest(idToken);

      print('[INFO] AuthService: API response received: $response');

      if (response['success'] == true) {
        print(
          '[SUCCESS] AuthService: Account deletion successful, clearing state and signing out...',
        );

        // Clear all user state after successful account deletion
        await _stateClearService.clearAllUserState();

        // Sign out from Google and Firebase (without calling signOut() to avoid double clearing)
        await _googleSignIn.signOut();
        await _auth.signOut();

        print(
          '[SUCCESS] AuthService: Account deletion and state clearing completed',
        );
        _toastService.success(
          'Your account and all associated data have been permanently deleted.',
        );
        Get.offAllNamed('/auth');
        return true;
      } else {
        final errorMessage =
            response['error']?.toString() ?? 'Failed to delete account';
        print('[ERROR] AuthService: Account deletion failed: $errorMessage');
        _toastService.error(errorMessage);
        return false;
      }
    } catch (e) {
      print('[ERROR] AuthService: Exception during account deletion: $e');
      print('[ERROR] AuthService: Exception type: ${e.runtimeType}');
      _toast.error('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      print('[INFO] AuthService: Account deletion process completed');
      _isLoading.value = false;
    }
  }

  // Helper method to make the delete account API request
  Future<Map<String, dynamic>> _makeDeleteAccountRequest(String idToken) async {
    try {
      // Use NetworkConfig to get the correct backend URL
      final backendUrl = NetworkConfig.backendUrl;
      final url = '$backendUrl/api/auth/delete-account';

      print('[NETWORK] AuthService: Making DELETE request to: $url');
      print(
        '[NETWORK] AuthService: Backend URL from NetworkConfig: $backendUrl',
      );
      print('🔑 AuthService: Using token: ${idToken.substring(0, 20)}...');

      // Test basic connectivity first
      print('[DEBUG] AuthService: Testing basic connectivity...');
      try {
        final testResponse = await http
            .get(
              Uri.parse('$backendUrl/health'),
              headers: {'Content-Type': 'application/json'},
            )
            .timeout(const Duration(seconds: 10));
        print(
          '[SUCCESS] AuthService: Backend connectivity test successful: ${testResponse.statusCode}',
        );
      } catch (testError) {
        print(
          '[ERROR] AuthService: Backend connectivity test failed: $testError',
        );
        return {
          'success': false,
          'error':
              'Cannot connect to backend server. Please check your internet connection and try again.',
        };
      }

      final response = await http
          .delete(
            Uri.parse(url),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
          )
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              print('⏰ AuthService: Request timeout after 30 seconds');
              throw Exception(
                'Request timeout - please check your internet connection',
              );
            },
          );

      print('📡 AuthService: Response status: ${response.statusCode}');
      print('📡 AuthService: Response body: ${response.body}');

      if (response.statusCode == 200) {
        final responseData = Map<String, dynamic>.from(
          json.decode(response.body),
        );
        print('[SUCCESS] AuthService: Success response parsed: $responseData');
        return responseData;
      } else {
        print(
          '[ERROR] AuthService: Error response status: ${response.statusCode}',
        );
        try {
          final errorBody = Map<String, dynamic>.from(
            json.decode(response.body),
          );
          final errorMessage =
              errorBody['error']?.toString() ?? 'Failed to delete account';
          print('[ERROR] AuthService: Error message: $errorMessage');
          return {'success': false, 'error': errorMessage};
        } catch (parseError) {
          print(
            '[ERROR] AuthService: Failed to parse error response: $parseError',
          );
          return {
            'success': false,
            'error': 'Server error (${response.statusCode}): ${response.body}',
          };
        }
      }
    } catch (e) {
      print('[ERROR] AuthService: Network request failed: $e');
      print('[ERROR] AuthService: Exception type: ${e.runtimeType}');

      String errorMessage = 'Network error: $e';
      if (e.toString().contains('SocketException')) {
        errorMessage =
            'Network connection failed. Please check your internet connection.';
      } else if (e.toString().contains('TimeoutException')) {
        errorMessage = 'Request timed out. Please try again.';
      } else if (e.toString().contains('FormatException')) {
        errorMessage = 'Invalid response from server.';
      }

      return {'success': false, 'error': errorMessage};
    }
  }

  /// Exchange a ticket for a custom token and sign in
  Future<bool> consumeTicket(String ticketId) async {
    try {
      _isLoading.value = true;
      final callable = _functions.httpsCallable('consumeSSOTicket');
      final result = await callable.call({'ticketId': ticketId});

      final token = result.data['token'];
      if (token == null) return false;

      return await signInWithCustomToken(token);
    } catch (e) {
      print('AuthService: Error consuming ticket: $e');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Sign in with a custom token (SSO)
  Future<bool> signInWithCustomToken(String token) async {
    try {
      _isLoading.value = true;
      await _auth.signInWithCustomToken(token);
      return true;
    } catch (e) {
      print('AuthService: SSO Error: $e');
      _toast.error('Session synchronization failed.');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Switch to Admin Panel using SSO Ticket
  Future<void> switchToAdminPanel() async {
    try {
      _isSwitchingToAdmin.value = true;
      _isLoading.value = true;

      final callable = _functions.httpsCallable('getSSOTicket');
      final result = await callable.call({'target': 'admin'});

      final ticketId = result.data['ticketId'];
      if (ticketId == null) {
        _toast.error('Authentication sync failed. Please try again.');
        _isSwitchingToAdmin.value = false;
        return;
      }

      final adminUrl = NetworkConfig.adminPanelUrl;
      final uri = Uri.parse(
        adminUrl,
      ).replace(path: '/portal-switch', queryParameters: {'ticket': ticketId});

      // launchUrl with _self to keep it in the same tab as requested
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, webOnlyWindowName: '_self');
      } else {
        _toast.error('Could not open the Admin Panel. Please check the URL.');
        _isSwitchingToAdmin.value = false;
      }
    } catch (e) {
      print('AuthService: Error switching to admin: $e');
      _toast.error('An error occurred during system switch.');
      _isSwitchingToAdmin.value = false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Generates a cryptographically secure random nonce for Apple Sign-In.
  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
    final random = Random.secure();
    return List.generate(
      length,
      (index) => charset[random.nextInt(charset.length)],
    ).join();
  }


  /// Apple Sign-In implementation.
  /// Apple Sign-In implementation.
  Future<UserCredential?> signInWithApple() async {
    try {
      _isLoading.value = true;
      // Start performance tracking
      _activityTracking?.trackAuthActivity('apple_login_attempt');
      _clearBlockedAccountState();

      UserCredential userCredential;

      if (!kIsWeb && Platform.isIOS) {
        // NATIVE IOS FLOW
        final appleCredential = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
        );

        final identityToken = appleCredential.identityToken;
        if (identityToken == null) {
          throw Exception('Apple identity token is null');
        }

        final oauthCredential = OAuthProvider('apple.com').credential(
          idToken: identityToken,
          accessToken: appleCredential.authorizationCode,
        );

        userCredential = await _auth.signInWithCredential(oauthCredential);

        // Handle name update for iOS if available
        if (userCredential.user != null &&
            (userCredential.user!.displayName == null ||
                userCredential.user!.displayName!.isEmpty)) {
          if (appleCredential.givenName != null ||
              appleCredential.familyName != null) {
            final fullName =
                '${appleCredential.givenName ?? ''} ${appleCredential.familyName ?? ''}'
                    .trim();
            if (fullName.isNotEmpty) {
              await userCredential.user!.updateDisplayName(fullName);
            }
          }
        }
      } else if (!kIsWeb && Platform.isAndroid) {
        // ANDROID FLOW (Official Firebase Provider - Now safe because manifest is fixed)
        final appleProvider = OAuthProvider('apple.com');
        appleProvider.addScope('email');
        appleProvider.addScope('name');
        
        try {
          userCredential = await _auth.signInWithProvider(appleProvider);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'web-context-already-presented') {
            print('[INFO] AuthService: Apple Sign-In session already active');
            return null;
          }
          rethrow;
        }
      } else {
        // WEB FLOW
        final appleProvider = OAuthProvider('apple.com');
        appleProvider.addScope('email');
        appleProvider.addScope('name');
        userCredential = await _auth.signInWithPopup(appleProvider);
      }

      await _enforceUserAccountAccessAfterSignIn(userCredential.user);

      // Start session tracking
      await _startSessionTracking('apple');
      _activityTracking?.trackAuthActivity('apple_login_success');

      // Reset logout flag
      _isLoggingOut.value = false;

      // Log auth event
      try {
        if (_usageLogging != null) {
          await _usageLogging!.logAction(
            'auth_login',
            screen: 'login',
            metadata: {'method': 'apple', 'email': userCredential.user?.email},
          );
        }
      } catch (_) {}

      return userCredential;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'web-context-already-presented') {
        print('[INFO] AuthService: Apple Sign-In session already active');
        return null;
      }

      // User friendly errors
      String userMessage =
          'Sign-in failed. Please check your settings and try again.';
      if (e.code == 'SIGN_IN_WITH_APPLE_NOT_SUPPORTED') {
        userMessage = 'Sign in with Apple is not supported on this device.';
      }

      _toast.error(userMessage);
      return null;
    } on PlatformException catch (e) {
      print(
        '[ERROR] AuthService: Apple Sign-In PlatformException: Code: ${e.code}, Message: ${e.message}, Details: ${e.details}',
      );

      // User friendly errors
      String userMessage =
          'Sign-in failed. Please check your settings and try again.';
      if (e.code == 'SIGN_IN_WITH_APPLE_NOT_SUPPORTED') {
        userMessage = 'Sign in with Apple is not supported on this device.';
      } else if (e.code ==
          'com.apple.AuthenticationServices.AuthorizationError') {
        userMessage = 'Apple authorization failed. Please try again.';
      }

      _toast.error(userMessage);
      return null;
    } on SignInWithAppleAuthorizationException catch (e) {
      print(
        '[ERROR] AuthService: Apple Authorization Exception: Code: ${e.code}, Message: ${e.message}',
      );

      if (e.code == AuthorizationErrorCode.canceled) {
        return null;
      }

      _toast.error('Apple Sign-In could not be completed. Please try again.');
      return null;
    } catch (e, stack) {
      print('[ERROR] AuthService: Unexpected Apple Sign-In error: $e');
      print('Stack trace: $stack');
      _toast.error('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      _isLoading.value = false;
    }
  }
}
