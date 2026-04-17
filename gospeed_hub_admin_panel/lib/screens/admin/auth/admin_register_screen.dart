import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart'
    show FirebaseFirestore, FieldValue, SetOptions, FirebaseException;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';

import '../../../services/admin/admin_invite_service.dart';
import '../../../services/admin/admin_auth_service.dart';
import '../../../services/toast_service.dart';
import '../../../theme/theme.dart';
import '../../../utils/responsive.dart';
import '../../../routes/app_router.dart';

/// Admin registration screen for web
/// Only accessible by existing admins or for initial setup
class AdminRegisterScreen extends StatefulWidget {
  const AdminRegisterScreen({super.key});

  @override
  State<AdminRegisterScreen> createState() => _AdminRegisterScreenState();
}

class _AdminRegisterScreenState extends State<AdminRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _roleController = TextEditingController();
  final AdminInviteService _inviteService = Get.find<AdminInviteService>();
  final AdminAuthService _authService = Get.find<AdminAuthService>();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
    hostedDomain: '',
    clientId: kIsWeb
        ? '282329571833-v5r1130mqe7ut83vsj6tu1muhi6c997q.apps.googleusercontent.com'
        : null,
  );

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _isGoogleSignInLoading = false;
  String _selectedRole = 'admin';
  String? _inviteToken;
  bool _isInviteValid = false;
  bool _isInviteLoading = true;

  final Map<String, List<String>> _rolePermissions = {
    'support': ['view_users', 'view_logs'],
    'moderator': ['view_users', 'view_logs', 'manage_users', 'view_awards'],
    'admin': [
      'view_users',
      'view_logs',
      'manage_users',
      'view_awards',
      'manage_awards',
      'view_analytics',
      'manage_data',
    ],
    'super_admin': ['*'],
  };

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _displayNameController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _initializeInvite();
  }

  Future<void> _initializeInvite() async {
    final token = _extractInviteToken();

    if (token == null || token.isEmpty) {
      setState(() {
        _isInviteLoading = false;
        _isInviteValid = false;
      });
      return;
    }

    setState(() {
      _isInviteLoading = true;
    });

    try {
      final invite = await _inviteService.getInvite(token);

      if (invite == null) {
        _showInvalidInviteMessage(
          'We could not find this invite. Please request a new link.',
          redirect: false,
        );
        return;
      }

      if (invite.used) {
        _showInvalidInviteMessage(
          'This invite link was already used. Ask the admin for a new invitation.',
          redirect: false,
        );
        return;
      }

      if (invite.isExpired) {
        final expiry = invite.expiresAt != null
            ? DateFormat.yMMMd().add_jm().format(invite.expiresAt!.toLocal())
            : 'earlier';
        _showInvalidInviteMessage(
          'This invite expired on $expiry. Request a fresh invite.',
          redirect: false,
        );
        return;
      }

      setState(() {
        _inviteToken = token;
        _isInviteValid = true;
        _emailController.text = invite.email;
        _selectedRole = invite.role;
        _isInviteLoading = false;
      });
    } catch (e) {
      final message = e is Exception
          ? 'Unable to validate invite. Please request a new link.'
          : 'Unexpected error while validating invite.';
      _showInvalidInviteMessage(message, redirect: false);
    }
  }

  String? _extractInviteToken() {
    final uri = Uri.base;
    final directToken = uri.queryParameters['token'];
    if (directToken != null && directToken.isNotEmpty) {
      return directToken;
    }

    final fragment = uri.fragment;
    if (fragment.contains('?')) {
      final queryPart = fragment.substring(fragment.indexOf('?') + 1);
      try {
        final fragmentParams = Uri.splitQueryString(queryPart);
        final fragmentToken = fragmentParams['token'];
        if (fragmentToken != null && fragmentToken.isNotEmpty) {
          return fragmentToken;
        }
      } catch (_) {
        // ignore fragment parsing issues
      }
    }

    final getToken = Get.parameters['token'];
    if (getToken != null && getToken.isNotEmpty) {
      return getToken;
    }

    return null;
  }

  void _showInvalidInviteMessage(String message, {bool redirect = true}) {
    ToastService.showError(message);
    setState(() {
      _isInviteValid = false;
      _isInviteLoading = false;
    });
    if (redirect) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          Get.offAllNamed(AppRoutes.adminLogin);
        }
      });
    }
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    // Set enrollment flag to prevent auto-logout during registration
    _authService.isEnrollmentInProgress.value = true;

    if (!_isInviteValid || _inviteToken == null) {
      ToastService.showError('This registration link is no longer valid.');
      _authService.isEnrollmentInProgress.value = false;
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final displayName = _displayNameController.text.trim();
      final role = _selectedRole;

      // Re-fetch and validate invite to ensure it's still valid
      final invite = await _inviteService.getInvite(_inviteToken!);

      // Validate invite exists and is still valid
      if (invite == null) {
        if (mounted) {
          ToastService.showError(
            'This invite link is no longer valid. Please request a new invitation.',
          );
        }
        return;
      }

      // Re-validate invite hasn't been used or expired since initial check
      if (invite.used) {
        if (mounted) {
          ToastService.showError(
            'This invite link was already used. Please request a new invitation.',
          );
        }
        return;
      }

      if (invite.isExpired) {
        final expiry = invite.expiresAt != null
            ? DateFormat.yMMMd().add_jm().format(invite.expiresAt!.toLocal())
            : 'earlier';
        if (mounted) {
          ToastService.showError(
            'This invite expired on $expiry. Please request a new invitation.',
          );
        }
        return;
      }

      // Validate email matches the invite email (security check)
      if (invite.email.toLowerCase() != email.toLowerCase()) {
        if (mounted) {
          ToastService.showError(
            'The email address does not match the invitation. Please use the email address that received the invitation.',
          );
        }
        return;
      }

      // Validate role matches the invite role (security check)
      if (invite.role != role) {
        if (mounted) {
          ToastService.showError(
            'The role does not match the invitation. Please refresh the page and try again.',
          );
        }
        return;
      }

      final FirebaseAuth auth = FirebaseAuth.instance;
      final FirebaseFirestore firestore = FirebaseFirestore.instance;
      User? currentUser = auth.currentUser;
      String userId;
      bool isExistingUser = false;

      // Check if user is already signed in and email matches
      if (currentUser != null &&
          currentUser.email?.toLowerCase() == email.toLowerCase()) {
        // User is already signed in with matching email - elevate role
        print(
          '[ADMIN REGISTER] User already signed in: $email (${currentUser.uid})',
        );
        userId = currentUser.uid;
        isExistingUser = true;

        // Update display name if provided and different
        if (displayName.isNotEmpty && currentUser.displayName != displayName) {
          await currentUser.updateDisplayName(displayName);
          await currentUser.reload();
        }
      } else {
        // Try to create new Firebase Auth account
        // If email already exists, sign in with provided password instead
        UserCredential? userCredential;
        try {
          userCredential = await auth.createUserWithEmailAndPassword(
            email: email,
            password: password,
          );
          userId = userCredential.user!.uid;
          isExistingUser = false;
          print(
            '[ADMIN REGISTER] Created Firebase Auth user: $email ($userId)',
          );
        } on FirebaseAuthException catch (e) {
          if (e.code == 'email-already-in-use') {
            // Account already exists - try to sign in with provided password
            // This allows normal users to become admins using their existing account
            print(
              '[ADMIN REGISTER] Email already exists, attempting to sign in: $email',
            );
            try {
              userCredential = await auth.signInWithEmailAndPassword(
                email: email,
                password: password,
              );
              userId = userCredential.user!.uid;
              isExistingUser = true;
              print(
                '[ADMIN REGISTER] Signed in with existing account: $email ($userId)',
              );
            } on FirebaseAuthException catch (signInError) {
              // Sign in failed - wrong password, no password (Google account), or other auth error
              if (mounted) {
                String errorMessage =
                    'An account with this email already exists. ';
                if (signInError.code == 'wrong-password' ||
                    signInError.code == 'invalid-credential') {
                  // Could be wrong password OR Google-only account (no password provider)
                  // Show the linking dialog to professionaly handle Google-only accounts
                  _showLinkingDialog(email, password);
                  return; // Stop execution, dialog will take over
                } else if (signInError.code == 'user-disabled') {
                  errorMessage +=
                      'This account has been disabled. Please contact support.';
                } else {
                  errorMessage +=
                      'Please sign in with your existing account first (use Google sign-in if you created account with Google), then accept the invite again.';
                }
                ToastService.showError(errorMessage);
              }
              return;
            }
          } else {
            // Re-throw other auth exceptions (weak-password, invalid-email, etc.)
            rethrow;
          }
        }

        // Update display name if provided and different
        // userCredential is guaranteed to be non-null at this point (either created or signed in)
        // If we reach here without throwing/returning, userCredential was successfully assigned
        if (displayName.isNotEmpty) {
          final currentDisplayName = userCredential.user?.displayName;
          if (currentDisplayName != displayName) {
            await userCredential.user?.updateDisplayName(displayName);
            await userCredential.user?.reload();
          }
        }
      }

      // Create or update adminUsers document in Firestore
      final adminUserData = <String, dynamic>{
        'userId': userId,
        'email': email.toLowerCase(),
        'displayName': displayName.isNotEmpty
            ? displayName
            : (auth.currentUser?.displayName ?? ''),
        'role': role,
        'permissions': _rolePermissions[role] ?? [],
        'isActive': true,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Only set createdAt for new admin users
      if (!isExistingUser) {
        adminUserData['createdAt'] = FieldValue.serverTimestamp();
      }

      // Add createdBy if available from invite
      if (invite.createdBy != null) {
        adminUserData['createdBy'] = invite.createdBy;
      }

      // Use set with merge to handle both new and existing cases
      // IMPORTANT: Only mark invite as used AFTER successfully creating adminUsers document
      try {
        await firestore
            .collection('adminUsers')
            .doc(userId)
            .set(adminUserData, SetOptions(merge: true));
        print(
          '[ADMIN REGISTER] ${isExistingUser ? 'Updated' : 'Created'} adminUsers document: $userId with role: $role',
        );

        // Also create/update a basic document in the 'users' collection
        // to ensure unified user counting and search works at scale.
        try {
          final userData = <String, dynamic>{
            'uid': userId,
            'email': email.toLowerCase(),
            'displayName': displayName.isNotEmpty
                ? displayName
                : (auth.currentUser?.displayName ?? ''),
            'userType': 'admin',
            'isAdmin': true,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          if (!isExistingUser) {
            userData['createdAt'] = FieldValue.serverTimestamp();
            userData['isSuspended'] = false;
            userData['isBanned'] = false;
          }
          await firestore
              .collection('users')
              .doc(userId)
              .set(userData, SetOptions(merge: true));
          print(
            '[ADMIN REGISTER] Unified user document created/updated in users collection for $userId',
          );
        } catch (e) {
          print(
            '[ADMIN REGISTER] WARNING: Failed to create unified user document: $e',
          );
        }
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          throw Exception(
            'Permission denied: Unable to create admin account. Please contact support.',
          );
        }
        // If adminUsers creation fails, do NOT mark invite as used
        // This allows the user to retry registration
        rethrow;
      }

      // Mark invite as used only after successful adminUsers document creation
      // If this fails, the user is already registered, so we log the error but don't fail registration
      try {
        await _inviteService.markInviteUsed(_inviteToken!, adminUserId: userId);
        print('[ADMIN REGISTER] Marked invite as used: $_inviteToken');
      } on FirebaseException catch (e) {
        // Log error but don't fail registration since adminUsers document was created successfully
        print(
          '[ADMIN REGISTER] WARNING: Failed to mark invite as used: ${e.code} - ${e.message}',
        );
        print(
          '[ADMIN REGISTER] User is registered but invite may need manual cleanup. Token: $_inviteToken',
        );
        // Don't rethrow - registration was successful, invite marking is just cleanup
      } catch (e) {
        // Catch any other errors when marking invite as used
        print(
          '[ADMIN REGISTER] WARNING: Unexpected error marking invite as used: $e',
        );
        // Don't rethrow - registration was successful
      }

      if (mounted) {
        ToastService.showSuccess(
          isExistingUser
              ? 'Your account has been elevated to admin role'
              : 'Admin account created successfully',
        );

        // Refresh admin authentication state
        await _authService.refreshAdminStatus();
        
        // Navigate to dashboard
        Get.offAllNamed(AppRoutes.adminDashboard);
      }
    } on FirebaseAuthException catch (e) {
      String message = 'An error occurred during registration';
      switch (e.code) {
        case 'weak-password':
          message =
              'The password provided is too weak. Please choose a stronger password.';
          break;
        case 'email-already-in-use':
          message =
              'An account with this email already exists. Please sign in first, then accept the invite again.';
          break;
        case 'invalid-email':
          message = 'Please provide a valid email address.';
          break;
        case 'network-request-failed':
          message =
              'Network error. Please check your internet connection and try again.';
          break;
        case 'too-many-requests':
          message =
              'Too many attempts. Please wait a few minutes and try again.';
          break;
        default:
          message = e.message ?? 'Registration failed. Please try again.';
      }
      if (mounted) {
        ToastService.showError(message);
      }
    } on FirebaseException catch (e) {
      String message = 'An error occurred during registration';
      switch (e.code) {
        case 'permission-denied':
          message =
              'Permission denied. Unable to complete registration. Please contact support for assistance.';
          break;
        case 'unavailable':
          message =
              'Service temporarily unavailable. Please try again in a few moments.';
          break;
        case 'deadline-exceeded':
          message =
              'Request timed out. Please check your internet connection and try again.';
          break;
        case 'resource-exhausted':
          message =
              'Service temporarily unavailable due to high demand. Please try again later.';
          break;
        case 'failed-precondition':
          message =
              'Invalid request. Please verify your invite link is still valid.';
          break;
        case 'aborted':
          message = 'Operation was cancelled. Please try again.';
          break;
        case 'out-of-range':
          message =
              'Invalid data provided. Please check your information and try again.';
          break;
        case 'unimplemented':
          message = 'This feature is not available. Please contact support.';
          break;
        case 'internal':
          message =
              'An internal error occurred. Please try again or contact support.';
          break;
        case 'unauthenticated':
          message = 'Authentication required. Please sign in and try again.';
          break;
        case 'not-found':
          message =
              'Resource not found. Please verify your invite link is valid.';
          break;
        case 'already-exists':
          message =
              'This admin account already exists. Please sign in instead.';
          break;
        case 'cancelled':
          message = 'Operation was cancelled. Please try again.';
          break;
        case 'data-loss':
          message = 'Data error occurred. Please try again or contact support.';
          break;
        default:
          message =
              e.message ??
              'An unexpected error occurred: ${e.code}. Please try again or contact support.';
      }
      print('[ADMIN REGISTER] FirebaseException: ${e.code} - ${e.message}');
      if (mounted) {
        ToastService.showError(message);
      }
    } catch (e) {
      print('[ADMIN REGISTER] Error: $e');
      String errorMessage = 'An unexpected error occurred during registration.';

      // Handle generic exceptions with more specific messages
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('permission') ||
          errorString.contains('denied')) {
        errorMessage =
            'Permission denied. Unable to complete registration. Please contact support.';
      } else if (errorString.contains('network') ||
          errorString.contains('connection')) {
        errorMessage =
            'Network error. Please check your internet connection and try again.';
      } else if (errorString.contains('timeout')) {
        errorMessage = 'Request timed out. Please try again.';
      } else if (errorString.contains('invalid') ||
          errorString.contains('format')) {
        errorMessage =
            'Invalid data provided. Please check your information and try again.';
      } else {
        errorMessage =
            'Registration failed: ${e.toString().split(':').last.trim()}. Please try again or contact support.';
      }

      if (mounted) {
        ToastService.showError(errorMessage);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      // Reset enrollment flag
      _authService.isEnrollmentInProgress.value = false;
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (!_isInviteValid || _inviteToken == null) {
      ToastService.showError('This registration link is no longer valid.');
      return;
    }

    // Set enrollment flag
    _authService.isEnrollmentInProgress.value = true;
    
    setState(() {
      _isGoogleSignInLoading = true;
    });

    try {
      // Re-validate invite
      final invite = await _inviteService.getInvite(_inviteToken!);

      if (invite == null || invite.used || invite.isExpired) {
        if (mounted) {
          ToastService.showError(
            'This invite link is no longer valid. Please request a new invitation.',
          );
        }
        return;
      }

      User? user;

      if (kIsWeb) {
        // Use Firebase Auth's native popup for Web to avoid redirect_uri_mismatch errors
        final googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');

        final UserCredential userCredential = await FirebaseAuth.instance
            .signInWithPopup(googleProvider);
        user = userCredential.user;
      } else {
        // Mobile flow using google_sign_in package
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

        if (googleUser == null) {
          // User cancelled Google sign-in
          if (mounted) {
            setState(() {
              _isGoogleSignInLoading = false;
            });
          }
          return;
        }

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        final FirebaseAuth auth = FirebaseAuth.instance;
        final userCredential = await auth.signInWithCredential(credential);
        user = userCredential.user;
      }

      if (user == null) {
        throw Exception('Failed to sign in with Google');
      }

      final FirebaseAuth auth = FirebaseAuth.instance;

      // Validate email matches invite email
      if (user.email?.toLowerCase() != invite.email.toLowerCase()) {
        await auth.signOut();
        if (mounted) {
          ToastService.showError(
            'The Google account email does not match the invitation email. Please use the Google account associated with ${invite.email}.',
          );
        }
        return;
      }

      final userId = user.uid;
      final displayName = _displayNameController.text.trim();
      final role = invite.role;
      final email = user.email!.toLowerCase();

      // Update display name if provided
      if (displayName.isNotEmpty && user.displayName != displayName) {
        await user.updateDisplayName(displayName);
        await user.reload();
      }

      final FirebaseFirestore firestore = FirebaseFirestore.instance;

      // Create or update adminUsers document
      final adminUserData = <String, dynamic>{
        'userId': userId,
        'email': email,
        'displayName': displayName.isNotEmpty
            ? displayName
            : (user.displayName ?? ''),
        'role': role,
        'permissions': _rolePermissions[role] ?? [],
        'isActive': true,
        'updatedAt': FieldValue.serverTimestamp(),
        'photoURL': user.photoURL,
      };

      // Check if adminUsers document already exists to determine if it's new or update
      final existingAdminDoc = await firestore
          .collection('adminUsers')
          .doc(userId)
          .get();
      final isExistingAdmin = existingAdminDoc.exists;

      if (!isExistingAdmin) {
        adminUserData['createdAt'] = FieldValue.serverTimestamp();
      }

      // Add createdBy if available from invite
      if (invite.createdBy != null) {
        adminUserData['createdBy'] = invite.createdBy;
      }

      try {
        await firestore
            .collection('adminUsers')
            .doc(userId)
            .set(adminUserData, SetOptions(merge: true));
        print(
          '[ADMIN REGISTER] ${isExistingAdmin ? 'Updated' : 'Created'} adminUsers document via Google: $email ($userId)',
        );

        // Also create/update a basic document in the 'users' collection
        try {
          final userData = <String, dynamic>{
            'uid': userId,
            'email': email,
            'displayName': displayName.isNotEmpty
                ? displayName
                : (user.displayName ?? ''),
            'userType': 'admin',
            'isAdmin': true,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          if (!isExistingAdmin) {
            userData['createdAt'] = FieldValue.serverTimestamp();
            userData['isSuspended'] = false;
            userData['isBanned'] = false;
          }
          await firestore
              .collection('users')
              .doc(userId)
              .set(userData, SetOptions(merge: true));
          print(
            '[ADMIN REGISTER] Unified user document created/updated via Google in users collection for $userId',
          );
        } catch (e) {
          print(
            '[ADMIN REGISTER] WARNING: Failed to create unified user document via Google: $e',
          );
        }
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          throw Exception(
            'Permission denied: Unable to create admin account. Please contact support.',
          );
        }
        rethrow;
      }

      // Mark invite as used
      try {
        await _inviteService.markInviteUsed(_inviteToken!, adminUserId: userId);
        print('[ADMIN REGISTER] Marked invite as used: $_inviteToken');
      } on FirebaseException catch (e) {
        print(
          '[ADMIN REGISTER] WARNING: Failed to mark invite as used: ${e.code} - ${e.message}',
        );
        // Don't fail registration - user is already registered
      }

      if (mounted) {
        // Refresh admin authentication state
        await _authService.refreshAdminStatus();
        
        // Navigate to dashboard
        Get.offAllNamed(AppRoutes.adminDashboard);
      }
    } catch (e) {
      print('[ADMIN REGISTER] Google sign-in error: $e');
      String errorMessage = 'Failed to register with Google. ';

      if (e.toString().contains('permission') ||
          e.toString().contains('denied')) {
        errorMessage += 'Permission denied. Please contact support.';
      } else if (e.toString().contains('network') ||
          e.toString().contains('connection')) {
        errorMessage +=
            'Network error. Please check your internet connection and try again.';
      } else {
        errorMessage += 'Please try again or contact support.';
      }

      if (mounted) {
        ToastService.showError(errorMessage);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGoogleSignInLoading = false;
        });
      }
      // Reset enrollment flag
      _authService.isEnrollmentInProgress.value = false;
    }
  }

  Future<void> _showLinkingDialog(String email, String password) async {
    return Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        backgroundColor: Colors.white,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Icon
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.account_circle_outlined,
                    color: Colors.blue,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                const Text(
                  'Account Already Exists',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),

                // Content
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                      height: 1.5,
                    ),
                    children: [
                      const TextSpan(text: 'An account with '),
                      TextSpan(
                        text: email,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const TextSpan(
                        text:
                            ' already exists and was likely created via Google. Choose how you would like to proceed:',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Actions
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Primary Option: Link
                    ElevatedButton.icon(
                      onPressed: () {
                        Get.back();
                        _handleLinking(email, password, shouldLink: true);
                      },
                      icon: SvgPicture.asset(
                        'lib/assets/svgs/google.svg',
                        height: 18,
                        width: 18,
                      ),
                      label: const Text('Link and Set Password'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E293B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: Divider(color: Colors.grey[300])),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: Colors.grey[300])),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Secondary Option: Just Google
                    OutlinedButton.icon(
                      onPressed: () {
                        Get.back();
                        _handleLinking(email, password, shouldLink: false);
                      },
                      icon: SvgPicture.asset(
                        'lib/assets/svgs/google.svg',
                        height: 18,
                        width: 18,
                      ),
                      label: const Text('Continue with Google'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1E293B),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextButton(
                      onPressed: () => Get.back(),
                      child: const Text('Maybe Later'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF64748B),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      barrierDismissible: true,
    );
  }

  Future<void> _handleLinking(
    String email,
    String password, {
    required bool shouldLink,
  }) async {
    // Set enrollment flag
    _authService.isEnrollmentInProgress.value = true;

    setState(() {
      _isLoading = true;
    });

    try {
      // 1. Authenticate with Google first
      User? user;
      if (kIsWeb) {
        final googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');
        final UserCredential userCredential = await FirebaseAuth.instance
            .signInWithPopup(googleProvider);
        user = userCredential.user;
      } else {
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) {
          setState(() => _isLoading = false);
          return;
        }
        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        final userCredential = await FirebaseAuth.instance.signInWithCredential(
          credential,
        );
        user = userCredential.user;
      }

      if (user == null) {
        throw Exception('Google authentication failed.');
      }

      // 2. Link the password if requested
      if (shouldLink) {
        try {
          // Check if password provider is already linked
          final isPasswordLinked = user.providerData.any(
            (p) => p.providerId == 'password',
          );

          if (isPasswordLinked) {
            await user.updatePassword(password);
            print('[ADMIN REGISTER] Updated existing password provider');
          } else {
            await _authService.linkAccountWithPassword(email, password);
            print('[ADMIN REGISTER] Linked new password provider');
          }
          ToastService.showSuccess('Password linked successfully');
        } catch (linkError) {
          print('[ADMIN REGISTER] Non-fatal linking error: $linkError');

          String warningMsg = 'Signed in with Google.';
          if (linkError is FirebaseAuthException &&
              linkError.code == 'email-already-in-use') {
            warningMsg +=
                ' Note: This account already has a different login method. Continuing with Google instead.';
          }
          ToastService.showInfo(warningMsg);
        }
      } else {
        ToastService.showInfo('Signed in with Google account');
      }

      // 3. Proceed with admin registration
      await _handleRegister();
    } catch (e) {
      print('[ADMIN REGISTER] Error during authentication flow: $e');
      ToastService.showError('Failed to complete registration: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      // Reset enrollment flag
      _authService.isEnrollmentInProgress.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final maxWidth = Responsive.isDesktop(context) ? 500.0 : double.infinity;

    if (_isInviteLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!_isInviteValid) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                'Invite link invalid',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.0),
                child: Text(
                  'Please request a new admin invite link from an existing administrator.',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Get.offAllNamed(AppRoutes.adminLogin),
                child: const Text('Back to Login'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: SingleChildScrollView(
          padding: Responsive.responsivePadding(context),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo header instead of Icon
                  ClipOval(
                    child: Image.asset(
                      'lib/assets/applogo/icon.png',
                      width: isMobile ? 100 : 120,
                      height: isMobile ? 100 : 120,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: isMobile ? 100 : 120,
                          height: isMobile ? 100 : 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(
                              context,
                            ).colorScheme.primary.withOpacity(0.1),
                          ),
                          child: Icon(
                            Icons.person_add,
                            size: isMobile ? 50 : 60,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Registering to GoSpeed Hub',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 28,
                        tablet: 32,
                        desktop: 36,
                      ),
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Create a new admin account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(context),
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Display name field
                  TextFormField(
                    controller: _displayNameController,
                    decoration: InputDecoration(
                      labelText: 'Display Name',
                      hintText: 'Enter your name',
                      prefixIcon: const Icon(Icons.person_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  // Email field
                  TextFormField(
                    controller: _emailController,
                    enabled: false,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      hintText: 'Invite email',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Role dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedRole,
                    decoration: InputDecoration(
                      labelText: 'Role',
                      prefixIcon: const Icon(Icons.badge_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'support',
                        child: Text('Support'),
                      ),
                      DropdownMenuItem(
                        value: 'moderator',
                        child: Text('Moderator'),
                      ),
                      DropdownMenuItem(value: 'admin', child: Text('Admin')),
                      DropdownMenuItem(
                        value: 'super_admin',
                        child: Text('Super Admin'),
                      ),
                    ],
                    onChanged: null,
                  ),
                  const SizedBox(height: 16),
                  // Password field
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      hintText: 'Enter your password',
                      prefixIcon: const Icon(Icons.lock_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password';
                      }
                      if (value.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  // Confirm password field
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      labelText: 'Confirm Password',
                      hintText: 'Confirm your password',
                      prefixIcon: const Icon(Icons.lock_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscureConfirmPassword = !_obscureConfirmPassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please confirm your password';
                      }
                      if (value != _passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  // Google Sign-In option (for users who created account with Google)
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: (_isGoogleSignInLoading || _isLoading)
                          ? null
                          : _handleGoogleSignIn,
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      icon: _isGoogleSignInLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : SvgPicture.asset(
                              'lib/assets/svgs/google.svg',
                              width: 20,
                              height: 20,
                            ),
                      label: Text(
                        _isGoogleSignInLoading
                            ? 'Signing in...'
                            : 'Sign in with Google',
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Divider with OR text
                  Row(
                    children: [
                      Expanded(child: Divider(color: Colors.grey.shade300)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Text(
                          'OR',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ),
                      Expanded(child: Divider(color: Colors.grey.shade300)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Register button (for email/password)
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: (_isLoading || _isGoogleSignInLoading)
                          ? null
                          : _handleRegister,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Sign Up'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Login link
                  TextButton(
                    onPressed: () {
                      Get.offNamed('/admin/login');
                    },
                    child: const Text('Already have an account? Login here'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
