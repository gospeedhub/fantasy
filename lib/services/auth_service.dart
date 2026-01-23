import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../utils/network_config.dart';
import 'state_clear_service.dart'; // Added for state clearing
import 'fcm_service.dart'; // Added for FCM token management
import 'notification_service.dart'; // Added for welcome notification
import 'activity_tracking_service.dart'; // Added for activity tracking
import 'session_tracking_service.dart';
import 'usage_logging_service.dart';
import 'toast_service.dart';

class AuthService extends GetxController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
    hostedDomain: '', // Allow any domain
    // Use web client ID for Google Sign-In on web platform
    clientId: kIsWeb
        ? '513615214821-rqunla6dbvo1o11ucdmfc7et27pb1d7g.apps.googleusercontent.com'
        : null,
  );

  final Rx<User?> user = Rx<User?>(null);
  final RxBool isAdmin = false.obs; // Admin status
  final RxBool isLoading = false.obs;
  final RxString inviteLink = ''.obs;
  final RxBool isLoggingOut =
      false.obs; // Flag to prevent AuthWrapper interference

  SessionTrackingService? get _sessionService =>
      Get.isRegistered<SessionTrackingService>()
      ? Get.find<SessionTrackingService>()
      : null;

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

  @override
  void onInit() {
    super.onInit();
    // Listen to full user changes so profile updates (displayName, photoURL)
    // propagate reactively across the app, not just sign-in/out events.
    user.bindStream(_auth.userChanges());

    // Add debug listener and handle user state changes
    user.listen((user) {
      print(
        'AuthService: User state changed - user: ${user?.email}',
      ); // Debug print

      // Reinitialize controllers when user logs in
      if (user != null) {
        _handleUserLogin(user);
      }
    });

    // Pre-warm Google Sign-In service to reduce first-time delay
    _preWarmGoogleSignIn();
  }

  // Pre-warm Google Sign-In service to reduce initialization delay
  Future<void> _preWarmGoogleSignIn() async {
    try {
      print('[INFO] [AuthService] Pre-warming Google Sign-In service...');
      // This initializes the Google Sign-In service without showing UI
      await _googleSignIn.signInSilently();
      print('[SUCCESS] [AuthService] Google Sign-In service pre-warmed');
    } catch (e) {
      print(
        '[WARNING] [AuthService] Google Sign-In pre-warm failed (this is normal): $e',
      );
      // This is expected to fail if user is not signed in, but it initializes the service
    }
  }

  // Handle user login - reinitialize controllers for new user
  Future<void> _handleUserLogin(User user) async {
    try {
      print(
        '🔄 [AuthService] User logged in: ${user.email}, reinitializing controllers...',
      );

      // Reinitialize controllers for new user
      await StateClearService.reinitializeForNewUser();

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

            if (adminData != null && adminData['userId'] == user.uid) {
              adminDoc = foundDoc;
            }
          }
        }
      }

      if (adminDoc.exists) {
        final data = adminDoc.data();
        if (data != null) {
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
      ToastService.showError('Email cannot be empty.');
      return false;
    }

    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email.trim())) {
      ToastService.showError('Please enter a valid email address.');
      return false;
    }

    try {
      isLoading.value = true;
      final callable = _functions.httpsCallable('requestEmailOtp');
      await callable.call(<String, dynamic>{'email': email.trim()});
      ToastService.showSuccess('We sent a verification code to your email.');
      return true;
    } on FirebaseFunctionsException catch (e) {
      ToastService.showError(
        e.message ?? 'Unable to send OTP. Please try again.',
      );
      return false;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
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
    // Input validation
    if (email.trim().isEmpty) {
      ToastService.showError('Email cannot be empty.');
      return null;
    }

    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email.trim())) {
      ToastService.showError('Please enter a valid email address.');
      return null;
    }

    if (code.trim().isEmpty) {
      ToastService.showError('Verification code cannot be empty.');
      return null;
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(code.trim())) {
      ToastService.showError('Verification code must be 6 digits.');
      return null;
    }

    try {
      isLoading.value = true;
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
      if (displayName != null && displayName.isNotEmpty) {
        await cred.user?.updateDisplayName(displayName);
      }

      // Reset logout flag on successful login to ensure proper navigation
      isLoggingOut.value = false;
      print('AuthService: Reset isLoggingOut flag after successful OTP login');

      // Log auth event to usage logs
      try {
        if (Get.isRegistered<UsageLoggingService>()) {
          final usageLogging = Get.find<UsageLoggingService>();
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
    } on FirebaseFunctionsException catch (e) {
      ToastService.showError(
        e.message ?? 'Invalid or expired code. Please try again.',
      );
      return null;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      isLoading.value = false;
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
      ToastService.showError(
        e.message ?? 'Unable to check email. Please try again.',
      );
      return false;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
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
      isLoading.value = true;
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Update display name
      await credential.user?.updateDisplayName(displayName);

      // Log signup to usage logs
      try {
        if (Get.isRegistered<UsageLoggingService>()) {
          final usageLogging = Get.find<UsageLoggingService>();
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
        if (Get.isRegistered<UsageLoggingService>()) {
          final usageLogging = Get.find<UsageLoggingService>();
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

      ToastService.showError(message);
      return null;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // Email & Password Sign In
  Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      isLoading.value = true;
      print(
        'AuthService: Attempting sign in with email: $email',
      ); // Debug print

      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      print(
        'AuthService: Sign in successful - user: ${credential.user?.email}',
      ); // Debug print

      // Reset logout flag on successful login to ensure proper navigation
      isLoggingOut.value = false;
      print('AuthService: Reset isLoggingOut flag after successful login');

      await _startSessionTracking('email_password');

      // Log login to usage logs
      try {
        if (Get.isRegistered<UsageLoggingService>()) {
          final usageLogging = Get.find<UsageLoggingService>();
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
      print(
        'AuthService: Sign in failed with Firebase error: ${e.code}',
      ); // Debug print
      String message = 'An error occurred during sign in';

      switch (e.code) {
        case 'user-not-found':
          message = 'No user found for that email.';
          break;
        case 'wrong-password':
          message = 'Wrong password provided.';
          break;
        case 'invalid-email':
          message = 'Please provide a valid email address.';
          break;
        case 'user-disabled':
          message = 'This account has been disabled.';
          break;
        case 'too-many-requests':
          message = 'Too many attempts. Please try again later.';
          break;
      }

      ToastService.showError(message);
      return null;
    } catch (e) {
      print(
        'AuthService: Sign in failed with unexpected error: $e',
      ); // Debug print
      ToastService.showError('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // Get current Google user (if signed in to Google but not Firebase)
  Future<GoogleSignInAccount?> getCurrentGoogleUser() async {
    try {
      return await _googleSignIn.signInSilently();
    } catch (e) {
      print('[INFO] [AuthService] No current Google user: $e');
      return null;
    }
  }

  // Sign in with Google credentials silently (without showing account picker)
  Future<UserCredential?> signInWithGoogleCredential({
    required String accessToken,
    required String idToken,
  }) async {
    try {
      print(
        '[INFO] [AuthService] Signing in silently with stored Google credentials...',
      );
      isLoading.value = true;

      // Create credential from stored tokens
      final credential = GoogleAuthProvider.credential(
        accessToken: accessToken,
        idToken: idToken,
      );

      // Sign in to Firebase with the credential
      final result = await _auth
          .signInWithCredential(credential)
          .timeout(
            const Duration(seconds: 25),
            onTimeout: () {
              throw TimeoutException(
                'Firebase sign-in with stored credentials timed out after 25 seconds',
              );
            },
          );

      print('[SUCCESS] [AuthService] Silent sign-in successful');

      // Start session tracking
      await _startSessionTracking('google_silent');

      return result;
    } catch (e) {
      print('[ERROR] [AuthService] Silent sign-in failed: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // Google Sign In with enhanced timeout and retry logic
  Future<UserCredential?> signInWithGoogle() async {
    const int maxRetries = 3;
    int retryCount = 0;

    while (retryCount < maxRetries) {
      try {
        print(
          '[INFO] [Google Sign-In] Starting Google Sign-In process... (Attempt ${retryCount + 1}/$maxRetries)',
        );
        isLoading.value = true;

        // Step 1: Trigger the authentication flow
        print('[INFO] [Google Sign-In] Step 1: Connecting to Google...');
        final stopwatch = Stopwatch()..start();

        final GoogleSignInAccount? googleUser = await _googleSignIn
            .signIn()
            .timeout(
              const Duration(seconds: 45),
              onTimeout: () {
                print('⏰ [Google Sign-In] Step 1 TIMEOUT after 45 seconds');
                throw TimeoutException(
                  'Google Sign-In flow timed out after 45 seconds',
                );
              },
            );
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

        final GoogleSignInAuthentication googleAuth = await googleUser
            .authentication
            .timeout(
              const Duration(seconds: 25),
              onTimeout: () {
                print('⏰ [Google Sign-In] Step 2 TIMEOUT after 25 seconds');
                throw TimeoutException(
                  'Getting authentication details timed out after 25 seconds',
                );
              },
            );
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

        final result = await _auth
            .signInWithCredential(credential)
            .timeout(
              const Duration(seconds: 25),
              onTimeout: () {
                print('⏰ [Google Sign-In] Step 4 TIMEOUT after 25 seconds');
                throw TimeoutException(
                  'Firebase sign-in timed out after 25 seconds',
                );
              },
            );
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
        isLoggingOut.value = false;
        print(
          'AuthService: Reset isLoggingOut flag after successful Google login',
        );

        await _startSessionTracking('google');

        // Track login activity
        Get.find<ActivityTrackingService>().trackAuthActivity('google_login');

        // Log login to usage logs
        try {
          if (Get.isRegistered<UsageLoggingService>()) {
            final usageLogging = Get.find<UsageLoggingService>();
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
        String message = 'An error occurred during Google sign in';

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
        }

        // Only show toast on final attempt
        if (retryCount == maxRetries - 1) {
          ToastService.showError(message);
        }
        return null;
      } on TimeoutException catch (e) {
        print('⏰ [Google Sign-In] TIMEOUT ERROR: ${e.message}');
        retryCount++;

        if (retryCount < maxRetries) {
          print(
            '[INFO] [Google Sign-In] Retrying in 2 seconds... (Attempt ${retryCount + 1}/$maxRetries)',
          );
          // Show retry feedback to user
          ToastService.showInfo(
            'Retrying sign-in... (${retryCount + 1}/$maxRetries)',
          );
          await Future.delayed(const Duration(seconds: 2));
          continue;
        } else {
          // Show final failure message
          ToastService.showError(
            'Sign-in timed out after $maxRetries attempts. Please check your internet connection and try again.',
          );
          return null;
        }
      } catch (e) {
        print('[ERROR] [Google Sign-In] UNEXPECTED ERROR: $e');
        print('[ERROR] [Google Sign-In] Error type: ${e.runtimeType}');
        retryCount++;

        if (retryCount < maxRetries) {
          print(
            '[INFO] [Google Sign-In] Retrying in 2 seconds... (Attempt ${retryCount + 1}/$maxRetries)',
          );
          // Show retry feedback to user
          ToastService.showInfo(
            'Retrying sign-in... (${retryCount + 1}/$maxRetries)',
          );
          await Future.delayed(const Duration(seconds: 2));
          continue;
        } else {
          // Show final failure message
          ToastService.showError(
            'Unable to sign in after $maxRetries attempts. Please try again.',
          );
          return null;
        }
      } finally {
        isLoading.value = false;
        print('[INFO] [Google Sign-In] Process completed, loading state reset');
      }
    }

    return null;
  }

  // Sign Out with immediate UI feedback
  Future<void> signOut() async {
    try {
      print('[INFO] AuthService: Starting optimized sign out process...');

      // Log logout to usage logs before ending session
      try {
        if (Get.isRegistered<UsageLoggingService>()) {
          final usageLogging = Get.find<UsageLoggingService>();
          await usageLogging.logAction(
            'auth_logout',
            screen: 'app',
            metadata: {'userId': _auth.currentUser?.uid},
          );
        }
      } catch (e) {
        print('[WARNING] Failed to log logout to usage logs: $e');
      }

      await _endSessionTracking('sign_out');

      // Set logout flag to prevent AuthWrapper interference
      isLoggingOut.value = true;
      isAdmin.value = false;

      // Phase 1: Immediate UI feedback - navigate first
      print('[INFO] AuthService: Providing immediate UI feedback...');
      Get.offAllNamed('/auth');

      // Phase 2: Clear state progressively in background
      print('[INFO] AuthService: Clearing state progressively...');
      Future.microtask(() async {
        try {
          // Clear all user state including FCM tokens
          await StateClearService.clearAllUserState();

          // Sign out from Google and Firebase
          await _googleSignIn.signOut();
          await _auth.signOut();

          // Wait a moment for auth state to propagate
          await Future.delayed(const Duration(milliseconds: 500));

          // Clear logout flag after successful sign out
          isLoggingOut.value = false;

          print(
            '[SUCCESS] AuthService: Background sign out completed successfully',
          );
        } catch (e) {
          print('[ERROR] AuthService: Error in background sign out: $e');
          // If background sign out fails, try immediate clearing as fallback
          try {
            await StateClearService.clearAllUserState();
            await _googleSignIn.signOut();
            await _auth.signOut();

            // Wait a moment for auth state to propagate
            await Future.delayed(const Duration(milliseconds: 500));

            // Clear logout flag after fallback sign out
            isLoggingOut.value = false;

            print('[SUCCESS] AuthService: Fallback sign out completed');
          } catch (fallbackError) {
            print(
              '[ERROR] AuthService: Fallback sign out also failed: $fallbackError',
            );

            // Clear logout flag even on failure to prevent stuck state
            isLoggingOut.value = false;
          }
        }
      });

      print(
        '[SUCCESS] AuthService: Sign out initiated with immediate UI feedback',
      );

      print(
        '[SUCCESS] AuthService: Sign out initiated with immediate UI feedback',
      );
    } catch (e) {
      print('[ERROR] AuthService: Error during sign out initiation: $e');
      // Fallback to immediate clearing if progressive approach fails
      try {
        await StateClearService.clearAllUserState();
        await _googleSignIn.signOut();
        await _auth.signOut();

        // Wait a moment for auth state to propagate
        await Future.delayed(const Duration(milliseconds: 500));

        // Clear logout flag after fallback sign out
        isLoggingOut.value = false;

        Get.offAllNamed('/auth');
        print('[SUCCESS] AuthService: Fallback sign out completed');
      } catch (fallbackError) {
        print('[ERROR] AuthService: Complete sign out failure: $fallbackError');
        // Clear logout flag even on failure to prevent stuck state
        isLoggingOut.value = false;
        ToastService.showError('Error signing out. Please try again.');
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

  // Generate user invite link (via callable function)
  Future<String?> generateInviteLink() async {
    try {
      isLoading.value = true;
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
      isLoading.value = false;
    }
  }

  // Forgot password: send reset email
  Future<bool> sendPasswordResetEmail(String email) async {
    try {
      isLoading.value = true;
      await _auth.sendPasswordResetEmail(email: email.trim());
      ToastService.showSuccess(
        'Password reset email sent. Please check your inbox.',
      );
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
      ToastService.showError(message);
      return false;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Change password for logged-in email/password users
  Future<bool> updatePasswordWithReauth({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final u = _auth.currentUser;
      if (u == null) {
        ToastService.showError('You are not signed in.');
        return false;
      }
      final email = u.email;
      if (email == null) {
        ToastService.showError(
          'Your account does not support password changes.',
        );
        return false;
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
      return true;
    } on FirebaseAuthException catch (e) {
      String message = 'Unable to update password.';
      switch (e.code) {
        case 'wrong-password':
          message = 'Current password is incorrect.';
          break;
        case 'weak-password':
          message = 'The new password is too weak.';
          break;
        case 'requires-recent-login':
          message = 'Please reauthenticate and try again.';
          break;
        case 'user-mismatch':
        case 'user-not-found':
          message = 'Account issue detected. Please sign in again.';
          break;
      }
      ToastService.showError(message);
      return false;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
      return false;
    }
  }

  // New password reset with OTP: request code
  Future<bool> requestPasswordResetOtp(String email) async {
    try {
      isLoading.value = true;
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
      ToastService.showError('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // New password reset with OTP: verify code
  Future<String?> verifyPasswordResetOtp(String email, String code) async {
    try {
      isLoading.value = true;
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

      ToastService.showSuccess(
        'Code verified successfully. You can now reset your password.',
      );
      return verificationId;
    } on FirebaseFunctionsException catch (e) {
      ToastService.showError(
        e.message ?? 'Invalid or expired code. Please try again.',
      );
      return null;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // New password reset with OTP: reset password
  Future<bool> resetPasswordWithOtp(String email, String newPassword) async {
    try {
      isLoading.value = true;
      final callable = _functions.httpsCallable('resetPassword');
      await callable.call(<String, dynamic>{
        'email': email.trim(),
        'newPassword': newPassword.trim(),
      });

      ToastService.showSuccess(
        'Password reset successfully. You can now sign in with your new password.',
      );

      return true;
    } on FirebaseFunctionsException catch (e) {
      ToastService.showError(
        e.message ?? 'Unable to reset password. Please try again.',
      );
      return false;
    } catch (e) {
      ToastService.showError('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Delete user account and all associated data
  Future<bool> deleteAccount() async {
    try {
      print('[INFO] AuthService: Starting account deletion process');

      final user = _auth.currentUser;
      if (user == null) {
        print('[ERROR] AuthService: No authenticated user found');
        ToastService.showError('You are not signed in.');
        return false;
      }

      print('👤 AuthService: User found: ${user.email}');
      isLoading.value = true;

      // Get the ID token for authentication
      print('🔑 AuthService: Getting ID token...');
      final idToken = await user.getIdToken();
      if (idToken == null) {
        print('[ERROR] AuthService: Failed to get ID token');
        ToastService.showError('Unable to authenticate. Please try again.');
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
        await StateClearService.clearAllUserState();

        // Sign out from Google and Firebase (without calling signOut() to avoid double clearing)
        await _googleSignIn.signOut();
        await _auth.signOut();

        print(
          '[SUCCESS] AuthService: Account deletion and state clearing completed',
        );
        ToastService.showSuccess(
          'Your account and all associated data have been permanently deleted.',
        );
        Get.offAllNamed('/auth');
        return true;
      } else {
        final errorMessage =
            response['error']?.toString() ?? 'Failed to delete account';
        print('[ERROR] AuthService: Account deletion failed: $errorMessage');
        ToastService.showError(errorMessage);
        return false;
      }
    } catch (e) {
      print('[ERROR] AuthService: Exception during account deletion: $e');
      print('[ERROR] AuthService: Exception type: ${e.runtimeType}');
      ToastService.showError('An unexpected error occurred. Please try again.');
      return false;
    } finally {
      print('[INFO] AuthService: Account deletion process completed');
      isLoading.value = false;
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
}
