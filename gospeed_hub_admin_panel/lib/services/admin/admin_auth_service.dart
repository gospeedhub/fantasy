import 'dart:async';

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

/// Service for admin authentication and authorization
/// Handles admin login, role checking, and permission management
class AdminAuthService extends GetxController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
    clientId: kIsWeb
        ? '513615214821-rqunla6dbvo1o11ucdmfc7et27pb1d7g.apps.googleusercontent.com'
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

  /// Login with Google
  Future<bool> loginWithGoogle() async {
    try {
      isLoading.value = true;

      // 1. Trigger Google Sign In
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        isLoading.value = false;
        return false; // User cancelled
      }

      // 2. Perform Admin Check BEFORE Firebase Auth if possible, or right after.
      // Since we trust Google Auth, we can check email directly against our DB.
      final isAuthorized = await _isEmailAdmin(googleUser.email);
      if (!isAuthorized) {
        await _googleSignIn.signOut();
        ToastService.showError(
          'Access Denied: The email ${googleUser.email} is not authorized as an admin.',
        );
        isLoading.value = false;
        return false;
      }

      // 3. Obtain auth details
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 4. Sign in to Firebase
      await _auth.signInWithCredential(credential);

      // 5. Verify Admin Status via standard check
      await _checkAdminStatus();

      if (!isAdmin.value) {
        // If strict check failed (e.g. disabled account), sign out
        await logout();
        return false;
      }

      // Log successful login
      try {
        await _usageLogging?.logAction(
          'login_success',
          metadata: {'method': 'google'},
        );
      } catch (e) {
        print('Error logging login: $e');
      }

      return true;
    } catch (e) {
      print('Google Sign-In Error: $e');
      ToastService.showError('Failed to sign in with Google: $e');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  StreamSubscription<User?>? _authSubscription;

  final Rx<AdminUser?> currentAdmin = Rx<AdminUser?>(null);
  final RxBool isAdmin = false.obs;
  final RxBool isLoading = true.obs;
  final RxString adminDocumentId = ''.obs;

  final RxBool isLoggingOut = false.obs;

  @override
  void onInit() {
    super.onInit();
    isLoading.value = true;
    // Listen to Firebase auth state so we wait for the session to restore
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user == null) {
        currentAdmin.value = null;
        isAdmin.value = false;
        isLoading.value = false;
        adminDocumentId.value = '';
      } else {
        _checkAdminStatus();
      }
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
      isLoading.value = true;
      final user = _auth.currentUser;
      if (user == null) {
        isAdmin.value = false;
        currentAdmin.value = null;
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
        adminDocumentId.value = adminDoc.id;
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
          isAdmin.value = false;
          return;
        }

        if (!isActiveBool) {
          isAdmin.value = false;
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
            currentAdmin.value = AdminUser.fromJson(adminUserData);
            isAdmin.value = true;
          } catch (e) {
            print('AdminAuthService: Error parsing AdminUser: $e');
            // Try to set admin status based on raw data if AdminUser creation fails
            // This is a fallback to allow login even if model parsing fails
            if (isActiveBool && adminData['role'] != null) {
              isAdmin.value = true;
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

              currentAdmin.value = AdminUser(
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
              isAdmin.value = false;
            }
          }
        } else {
          isAdmin.value = false;
        }
      } else {
        isAdmin.value = false;
        adminDocumentId.value = '';
      }
    } catch (e) {
      isAdmin.value = false;
      currentAdmin.value = null;
      adminDocumentId.value = '';
    } finally {
      isLoading.value = false;
    }
  }

  /// Login as admin
  /// Uses direct Firebase Auth - simpler and faster
  /// Admin status is verified by checking Firestore adminUsers collection
  Future<bool> loginAsAdmin(String email, String password) async {
    try {
      isLoading.value = true;

      // Authenticate with Firebase Auth directly
      await _auth.signInWithEmailAndPassword(email: email, password: password);

      // Wait a bit for Firebase to sync
      await Future.delayed(const Duration(milliseconds: 500));

      // Verify admin status from Firestore
      await _checkAdminStatus();

      if (!isAdmin.value) {
        await _auth.signOut();
        return false;
      }

      // Log successful login
      try {
        await _usageLogging?.logAction(
          'login_success',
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
      isLoading.value = false;
    }
  }

  /// Logout admin
  Future<void> logout() async {
    isLoggingOut.value = true;

    // Update presence status BEFORE signing out
    // This ensures we have permission to write the 'offline' status
    try {
      if (Get.isRegistered<AdminPresenceService>()) {
        final presenceService = Get.find<AdminPresenceService>();
        await presenceService.prepareForLogout();
      }
    } catch (e) {
      print('Error updating presence during logout: $e');
    }

    await _auth.signOut();
    currentAdmin.value = null;
    isAdmin.value = false;
    adminDocumentId.value = '';

    // Reset logout flag after delay
    Future.delayed(const Duration(seconds: 2), () {
      isLoggingOut.value = false;
    });
  }

  /// Check if admin has specific permission
  bool hasPermission(String permission) {
    if (currentAdmin.value == null) return false;
    return currentAdmin.value!.permissions.contains(permission) ||
        currentAdmin.value!.role == 'super_admin';
  }

  /// Update admin profile (display name and optional password)
  Future<bool> updateProfile({String? displayName, String? newPassword}) async {
    try {
      isLoading.value = true;
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'updateAdminProfile',
      );

      final result = await callable.call({
        if (displayName != null) 'displayName': displayName,
        if (newPassword != null) 'newPassword': newPassword,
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
      isLoading.value = false;
    }
  }

  /// Check if admin has specific role or higher
  bool hasRole(String role) {
    if (currentAdmin.value == null) return false;
    final roleHierarchy = {
      'support': 1,
      'moderator': 2,
      'admin': 3,
      'super_admin': 4,
    };
    final currentRoleLevel = roleHierarchy[currentAdmin.value!.role] ?? 0;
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
    return '${uri.scheme}://$host/#/admin/reset-password';
  }

  /// Request a password reset link
  Future<bool> requestPasswordResetLink(String email) async {
    try {
      isLoading.value = true;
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
      isLoading.value = false;
    }
  }

  /// Verify a password reset token
  Future<bool> verifyPasswordResetToken(String email, String token) async {
    try {
      isLoading.value = true;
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
      isLoading.value = false;
    }
  }

  /// Reset password using verification doc (set by verifyPasswordResetToken)
  Future<bool> resetPassword(String email, String newPassword) async {
    try {
      isLoading.value = true;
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
      isLoading.value = false;
    }
  }
}
