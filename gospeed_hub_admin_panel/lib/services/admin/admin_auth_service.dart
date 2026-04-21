import 'dart:async';
import 'package:url_launcher/url_launcher.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart'; // For kIsWeb
import '../../models/admin/admin_user_model.dart';
import '../../services/admin/admin_presence_service.dart';
import '../../services/toast_service.dart';
import '../../services/admin/admin_error_handler.dart';
import '../../services/usage_logging_service.dart';
import '../../services/admin/admin_session_tracking_service.dart';
import '../../routes/app_router.dart';

/// Service for admin authentication and authorization
/// Handles admin login, role checking, and permission management
class AdminAuthService extends GetxController {
  static AdminAuthService get to => Get.find<AdminAuthService>();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  AdminAuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _googleSignIn =
           googleSignIn ??
           GoogleSignIn(
             scopes: ['email', 'profile'],
             clientId: kIsWeb
                 ? '282329571833-v5r1130mqe7ut83vsj6tu1muhi6c997q.apps.googleusercontent.com'
                 : null,
           );

  UsageLoggingService? get _usageLogging =>
      Get.isRegistered<UsageLoggingService>()
      ? Get.find<UsageLoggingService>()
      : null;

  /// Helper to check if email exists in adminUsers collection
  Future<bool> _isEmailAdmin(String email) async {
    try {
      final querySnapshot = await _firestore
          .collection('adminUsers')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      return querySnapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking admin email: $e');
      return false;
    }
  }

  /// Sign in silently if a session already exists
  Future<bool> signInSilently() async {
    try {
      _isLoading.value = true;
      final User? user = _auth.currentUser;

      if (user != null) {
        await _checkAdminStatus();
        return _isAdmin.value;
      }

      // On Web, authStateChanges usually handles the session restoration.
      // If we are here, it means Firebase didn't restore it yet or it's gone.
      return false;
    } catch (e) {
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Login with Google
  Future<bool> loginWithGoogle() async {
    try {
      _isLoading.value = true;
      String? email;

      if (kIsWeb) {
        // Use Firebase Auth's native popup for Web to avoid redirect_uri_mismatch errors
        final googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');

        // Note: For silent sign-in on web, we generally rely on authStateChanges,
        // but if the user explicitly clicks "Sign in with Google", we show the popup.
        final UserCredential userCredential = await _auth.signInWithPopup(
          googleProvider,
        );
        email = userCredential.user?.email;
      } else {
        // Mobile flow using google_sign_in package
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) {
          _isLoading.value = false;
          return false; // User cancelled
        }
        email = googleUser.email;

        // Obtain auth details
        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;
        final OAuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        // Sign in to Firebase
        await _auth.signInWithCredential(credential);
      }

      if (email == null) {
        _isLoading.value = false;
        return false;
      }

      // 2. Perform Admin Check AFTER Firebase Auth.
      // Since we trust Google Auth, we can check email directly against our DB.
      final isAuthorized = await _isEmailAdmin(email);
      if (!isAuthorized) {
        // Sign out if not authorized
        if (kIsWeb) {
          await _auth.signOut();
        } else {
          await _googleSignIn.signOut();
          await _auth.signOut();
        }

        ToastService.showError(
          'Access Denied: The email $email is not authorized as an admin.',
        );
        _isLoading.value = false;
        return false;
      }

      // 3. Verify Admin Status via standard check
      await _checkAdminStatus();

      if (!_isAdmin.value) {
        // If strict check failed (e.g. disabled account), sign out
        await logout();
        return false;
      }

      // Log successful login
      try {
        await _usageLogging?.logAction(
          'login_success',
          screen: 'admin_login',
          metadata: {'method': 'google'},
        );
      } catch (e) {
        print('Error logging login: $e');
      }

      return true;
    } catch (e) {
      final error = e as FirebaseException;
      if (error.code == 'popup-closed-by-user') {
        ToastService.showError(
          'Failed to sign in with Google, popup closed by user',
        );
      } else {
        print('Google Sign-In Error: $e');
        ToastService.showError('Failed to sign in with Google');
      }
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  StreamSubscription<User?>? _authSubscription;

  final Rx<AdminUser?> _currentAdmin = Rx<AdminUser?>(null);
  final RxBool _isAdmin = false.obs;
  final RxBool _isLoading = true.obs;
  final RxString _adminDocumentId = ''.obs;
  final RxBool _isLoggingOut = false.obs;
  final RxBool _isInitialized = false.obs;
  final RxBool isEnrollmentInProgress = false.obs;
  final RxBool _isSwitchingToMainApp = false.obs;

  Rx<AdminUser?> get currentAdmin => _currentAdmin;
  RxBool get isAdmin => _isAdmin;
  RxBool get isLoading => _isLoading;
  RxString get adminDocumentId => _adminDocumentId;
  RxBool get isLoggingOut => _isLoggingOut;
  RxBool get isSwitchingToMainApp => _isSwitchingToMainApp;
  RxBool get isInitialized => _isInitialized;

  @override
  void onInit() {
    super.onInit();
    _isLoading.value = true;
    // Listen to Firebase auth state so we wait for the session to restore
    _authSubscription = _auth.authStateChanges().listen((user) async {
      if (user == null) {
        _currentAdmin.value = null;
        _isAdmin.value = false;
        _isLoading.value = false;
        _adminDocumentId.value = '';
      } else {
        await _checkAdminStatus();
      }
      _isInitialized.value = true;
    });
  }

  @override
  void onClose() {
    _authSubscription?.cancel();
    super.onClose();
  }

  /// Check if current user is an admin
  Future<void> _checkAdminStatus() async {
    try {
      _isLoading.value = true;
      final user = _auth.currentUser;
      if (user == null) {
        _isAdmin.value = false;
        _currentAdmin.value = null;
        return;
      }

      // Try to get admin document using the user's UID as document ID
      var adminDoc = await _firestore
          .collection('adminUsers')
          .doc(user.uid)
          .get();

      // If document doesn't exist with UID as document ID, try searching by userId field (fallback)
      if (!adminDoc.exists) {
        final querySnapshot = await _firestore
            .collection('adminUsers')
            .where('userId', isEqualTo: user.uid)
            .limit(1)
            .get();

        if (querySnapshot.docs.isNotEmpty) {
          adminDoc = querySnapshot.docs.first;
        } else {
          // Try by email as last resort
          final emailQuery = await _firestore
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

      if (adminDoc.exists && adminDoc.data() != null) {
        _adminDocumentId.value = adminDoc.id;
        final adminData = adminDoc.data()!;

        final isActiveValue = adminData['isActive'];
        final roleValue = adminData['role'];

        // Check isActive - handle various types
        bool isActiveBool = false;
        if (isActiveValue == true ||
            isActiveValue == 'true' ||
            (isActiveValue is bool && isActiveValue == true)) {
          isActiveBool = true;
        }

        // Validate required fields
        if (roleValue == null || roleValue.toString().trim().isEmpty) {
          _isAdmin.value = false;
          return;
        }

        if (!isActiveBool) {
          _isAdmin.value = false;
          return;
        }

        if (isActiveBool && roleValue != null) {
          // Prepare data for AdminUser, handling Firestore Timestamps
          // Prioritize Firestore displayName over Firebase Auth displayName
          final firestoreDisplayName = (adminData['displayName'] as String?)
              ?.trim();
          final authDisplayName = user.displayName?.trim();
          final resolvedDisplayName =
              (firestoreDisplayName != null && firestoreDisplayName.isNotEmpty)
              ? firestoreDisplayName
              : (authDisplayName != null && authDisplayName.isNotEmpty)
              ? authDisplayName
              : (user.email != null ? user.email!.split('@')[0] : 'Admin');

          final adminUserData = Map<String, dynamic>.from(adminData);
          adminUserData['userId'] = user.uid;
          adminUserData['email'] = user.email ?? adminData['email'] ?? '';
          adminUserData['displayName'] = resolvedDisplayName;
          adminUserData['photoURL'] = user.photoURL ?? adminData['photoURL'];
          adminUserData['role'] = roleValue ?? 'admin';
          adminUserData['isActive'] = isActiveBool;

          try {
            _currentAdmin.value = AdminUser.fromJson(adminUserData);
            _isAdmin.value = true;
          } catch (e) {
            print('AdminAuthService: Error parsing AdminUser: $e');
            // Try to set admin status based on raw data if AdminUser creation fails
            // This is a fallback to allow login even if model parsing fails
            if (isActiveBool && adminData['role'] != null) {
              _isAdmin.value = true;
              // Create a minimal AdminUser object
              // Prioritize Firestore displayName over Firebase Auth displayName
              final firestoreDisplayName = (adminData['displayName'] as String?)
                  ?.trim();
              final authDisplayName = user.displayName?.trim();
              final resolvedDisplayName =
                  (firestoreDisplayName != null &&
                      firestoreDisplayName.isNotEmpty)
                  ? firestoreDisplayName
                  : (authDisplayName != null && authDisplayName.isNotEmpty)
                  ? authDisplayName
                  : (user.email != null ? user.email!.split('@')[0] : 'Admin');

              _currentAdmin.value = AdminUser(
                userId: user.uid,
                email: user.email ?? adminData['email'] ?? '',
                displayName: resolvedDisplayName,
                photoURL: user.photoURL ?? adminData['photoURL'],
                role: adminData['role'] as String,
                permissions: List<String>.from(adminData['permissions'] ?? []),
                createdAt: DateTime.now(),
                isActive: true,
              );
            } else {
              _isAdmin.value = false;
            }
          }
        } else {
          _isAdmin.value = false;
          _handleStaleSession(user);
        }
      } else {
        _isAdmin.value = false;
        _adminDocumentId.value = '';
        _handleStaleSession(user);
      }
    } catch (e) {
      _isAdmin.value = false;
      _currentAdmin.value = null;
      _adminDocumentId.value = '';
    } finally {
      _isLoading.value = false;
    }
  }

  /// Invalidate stale admin session
  void _handleStaleSession(User user) {
    if (isEnrollmentInProgress.value) return;

    print(
      '[ADMIN AUTH] Stale session detected for ${user.email}. Logging out.',
    );
    logout();

    // Notify screen through Toast
    ToastService.showError(
      'Your admin session is no longer valid. Please sign in again.',
    );
  }

  /// Refresh admin status
  Future<bool> refreshAdminStatus({int maxRetries = 3}) async {
    int attempt = 0;
    while (attempt < maxRetries) {
      print(
        '[ADMIN AUTH] Refreshing admin status (Attempt ${attempt + 1}/$maxRetries)...',
      );
      await _checkAdminStatus();
      if (_isAdmin.value) {
        print('[ADMIN AUTH] Admin status confirmed after $attempt retries');
        return true;
      }
      attempt++;
      if (attempt < maxRetries) {
        // Wait between attempts
        await Future.delayed(Duration(milliseconds: 500 * attempt));
      }
    }
    print(
      '[ADMIN AUTH] Failed to confirm admin status after $maxRetries attempts',
    );
    return false;
  }

  /// Login as admin
  /// Uses direct Firebase Auth - simpler and faster
  /// Admin status is verified by checking Firestore adminUsers collection
  Future<bool> loginAsAdmin(String email, String password) async {
    try {
      _isLoading.value = true;

      // Authenticate with Firebase Auth directly
      await _auth.signInWithEmailAndPassword(email: email, password: password);

      // Wait a bit for Firebase to sync
      await Future.delayed(const Duration(milliseconds: 500));

      // Verify admin status from Firestore
      await _checkAdminStatus();

      if (!_isAdmin.value) {
        await _auth.signOut();
        return false;
      }

      // Log successful login
      try {
        await _usageLogging?.logAction(
          'login_success',
          screen: 'admin_login',
          metadata: {'method': 'email'},
        );
      } catch (e) {
        print('Error logging login: $e');
      }

      return true;
    } on FirebaseAuthException {
      // Sign out on auth error
      try {
        await _auth.signOut();
      } catch (_) {}
      rethrow; // Re-throw to be caught by UI for specific error messages
    } catch (_) {
      // Sign out on any error
      try {
        await _auth.signOut();
      } catch (_) {}
      rethrow; // Re-throw to be caught by UI for generic error messages
    } finally {
      _isLoading.value = false;
    }
  }

  /// Logout admin
  Future<void> logout() async {
    _isLoggingOut.value = true;

    // Update presence status BEFORE signing out
    // This ensures we have permission to write the 'offline' status
    // We use a timeout to ensure the UI doesn't hang if network is slow
    try {
      final List<Future> cleanupTasks = [];

      if (Get.isRegistered<AdminPresenceService>()) {
        cleanupTasks.add(Get.find<AdminPresenceService>().prepareForLogout());
      }

      if (Get.isRegistered<AdminSessionTrackingService>()) {
        cleanupTasks.add(
          Get.find<AdminSessionTrackingService>().endSession(reason: 'logout'),
        );
      }

      if (cleanupTasks.isNotEmpty) {
        // Wait for cleanup but timeout after 1 second to keep UI responsive
        await Future.wait(cleanupTasks).timeout(
          const Duration(milliseconds: 1000),
          onTimeout: () {
            print('Logout cleanup timed out, proceeding with sign out');
            return [];
          },
        );
      }
    } catch (e) {
      print('Error during logout cleanup: $e');
    }

    await _auth.signOut();
    _currentAdmin.value = null;
    _isAdmin.value = false;
    _adminDocumentId.value = '';

    // Reset logout flag after delay
    Future.delayed(const Duration(seconds: 2), () {
      _isLoggingOut.value = false;
    });
  }

  /// Link existing account with a password
  /// Used for Google-authenticated users who want to add a password login
  Future<bool> linkAccountWithPassword(String email, String password) async {
    try {
      _isLoading.value = true;
      final user = _auth.currentUser;

      if (user == null) {
        throw FirebaseAuthException(
          code: 'no-current-user',
          message: 'No user is currently signed in.',
        );
      }

      final AuthCredential credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      await user.linkWithCredential(credential);
      return true;
    } on FirebaseAuthException catch (e) {
      print('AdminAuthService: Error linking account: ${e.code}');
      rethrow;
    } catch (e) {
      print('AdminAuthService: Unexpected error linking account: $e');
      rethrow;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Check if admin has specific permission
  bool hasPermission(String permission) {
    if (currentAdmin.value == null) return false;
    return currentAdmin.value!.permissions.contains(permission) ||
        currentAdmin.value!.role == 'super_admin';
  }

  /// Update admin profile (display name, optional password, and optional photo URL)
  Future<bool> updateProfile({
    String? displayName,
    String? newPassword,
    String? photoURL,
  }) async {
    try {
      _isLoading.value = true;
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'updateAdminProfile',
      );

      final result = await callable.call({
        if (displayName != null) 'displayName': displayName,
        if (newPassword != null) 'newPassword': newPassword,
        if (photoURL != null) 'photoURL': photoURL,
      });

      if (result.data['ok'] == true) {
        // Refresh local admin data
        await _checkAdminStatus();
        return true;
      } else {
        ToastService.showError(
          result.data['message'] ?? 'Failed to update profile',
        );
        return false;
      }
    } catch (e) {
      print('Error updating profile: $e');
      ToastService.showError('Failed to update profile: $e');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Check if admin has specific role or higher
  bool hasRole(String role) {
    if (_currentAdmin.value == null) return false;
    final roleHierarchy = {
      'support': 1,
      'moderator': 2,
      'admin': 3,
      'super_admin': 4,
    };
    final currentRoleLevel = roleHierarchy[_currentAdmin.value!.role] ?? 0;
    final requiredRoleLevel = roleHierarchy[role] ?? 0;
    return currentRoleLevel >= requiredRoleLevel;
  }

  String? _buildResetBaseUrl() {
    if (!kIsWeb) return null;
    final uri = Uri.base;
    if (uri.scheme.isEmpty) return null;
    final host = uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
    if (host.isEmpty) return null;
    // We send them to the root or a specific reset page.
    // The link in email will be: baseUrl?resetToken=TOKEN&resetEmail=EMAIL
    return '${uri.scheme}://$host${AppRoutes.adminResetPassword}';
  }

  /// Request a password reset link
  Future<bool> requestPasswordResetLink(String email) async {
    try {
      _isLoading.value = true;
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'requestPasswordResetLink',
      );

      final baseUrl = _buildResetBaseUrl();

      final result = await callable.call({
        'email': email,
        if (baseUrl != null) 'baseUrl': baseUrl,
      });

      if (result.data['ok'] == true) {
        ToastService.showSuccess('Password reset link sent to $email');
        return true;
      }
      return false;
    } catch (e) {
      print('Error requesting reset link: $e');
      AdminErrorHandler.handleError(e, context: 'request password reset');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Verify a password reset token
  Future<bool> verifyPasswordResetToken(String email, String token) async {
    try {
      _isLoading.value = true;
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'verifyPasswordResetToken',
      );

      final result = await callable.call({'email': email, 'token': token});

      return result.data['ok'] == true;
    } catch (e) {
      print('Error verifying reset token: $e');
      AdminErrorHandler.handleError(e, context: 'verify reset token');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Reset password using verification doc (set by verifyPasswordResetToken)
  Future<bool> resetPassword(String email, String newPassword) async {
    try {
      _isLoading.value = true;
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'resetPassword',
      );

      final result = await callable.call({
        'email': email,
        'newPassword': newPassword,
      });

      if (result.data['ok'] == true) {
        ToastService.showSuccess(
          'Password reset successfully. You can now login.',
        );
        return true;
      }
      return false;
    } catch (e) {
      print('Error resetting password: $e');
      AdminErrorHandler.handleError(e, context: 'reset password');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Exchange a ticket for a custom token and sign in
  Future<bool> consumeTicket(String ticketId) async {
    try {
      _isLoading.value = true;
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'consumeSSOTicket',
      );
      final result = await callable.call({'ticketId': ticketId});

      final token = result.data['token'];
      if (token == null) return false;

      await _auth.signInWithCustomToken(token);
      await _checkAdminStatus();
      return _isAdmin.value;
    } catch (e) {
      print('AdminAuthService: Error consuming ticket: $e');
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
      await _checkAdminStatus();
      return _isAdmin.value;
    } catch (e) {
      print('AdminAuthService: SSO Error: $e');
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  /// Switch to Main App using SSO
  Future<void> switchToMainApp() async {
    try {
      _isSwitchingToMainApp.value = true;
      _isLoading.value = true;

      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'getSSOTicket',
      );
      final result = await callable.call({'target': 'main'});

      final ticketId = result.data['ticketId'];
      if (ticketId == null) {
        ToastService.showError('Authentication sync failed. Please try again.');
        _isSwitchingToMainApp.value = false;
        return;
      }

      final mainAppUrl = const String.fromEnvironment(
        'MAIN_APP_URL',
        defaultValue: 'https://gospeedhub.com',
      );

      final uri = Uri.parse(
        mainAppUrl,
      ).replace(path: '/portal-switch', queryParameters: {'ticket': ticketId});

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, webOnlyWindowName: '_self');
      } else {
        ToastService.showError(
          'Could not open the Main App. Please check the URL.',
        );
        _isSwitchingToMainApp.value = false;
      }
    } catch (e) {
      print('AdminAuthService: Error switching to app: $e');
      ToastService.showError('An error occurred during system switch.');
      _isSwitchingToMainApp.value = false;
    } finally {
      _isLoading.value = false;
    }
  }
}
