import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/custom_button.dart';
import '../../services/auth_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:get/get.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final AuthService _authService = Get.find<AuthService>();

  // Use GetX reactive variables instead of setState
  final RxBool _obscureNewPassword = true.obs;
  final RxBool _obscureConfirmPassword = true.obs;
  final RxString _userEmail = ''.obs;
  final RxBool _isInitialized = false.obs;

  @override
  void initState() {
    super.initState();
    // Use a safer approach to get arguments
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeEmail();
    });
  }

  void _initializeEmail() {
    try {
      final args = Get.arguments;
      print('ResetPasswordScreen: Get.arguments = $args'); // Debug print
      print(
        'ResetPasswordScreen: Get.arguments type = ${args.runtimeType}',
      ); // Debug print

      if (args is String) {
        _userEmail.value = args;
      } else if (args is Map && args['email'] is String) {
        _userEmail.value = args['email'] as String;
      } else {
        _userEmail.value = '';
      }

      print(
        'ResetPasswordScreen: Received email: ${_userEmail.value}',
      ); // Debug print

      if (_userEmail.value.isEmpty) {
        // Keep user on this screen and show message instead of popping back
        print(
          'ResetPasswordScreen: No email provided, staying on screen',
        ); // Debug print
        ToastService.showError('Email missing. Please go back and try again.');
      } else {
        print(
          'ResetPasswordScreen: Email received, staying on screen',
        ); // Debug print
        _isInitialized.value = true; // Trigger rebuild to show the form
      }
    } catch (e) {
      print('ResetPasswordScreen: Error getting arguments: $e'); // Debug print
      _userEmail.value = '';
      ToastService.showError(
        'Failed to initialize password reset. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MainAppBar(
        title: 'Reset Password',
        showSearch: false,
        showStats: false,
        showProfile: false,
      ),
      body: SafeArea(
        child: Obx(() {
          // Show loading if email is not yet initialized
          if (!_isInitialized.value) {
            return const Center(child: CircularProgressIndicator());
          }

          return Center(
            child: SingleChildScrollView(
              padding: Responsive.responsivePadding(context),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isMobile(context)
                      ? double.infinity
                      : Responsive.isTablet(context)
                      ? 600
                      : 500,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Center(
                      child: SvgPicture.asset(
                        'lib/assets/svgs/create_new_password.svg',
                        width: Responsive.isMobile(context)
                            ? 80
                            : Responsive.isTablet(context)
                            ? 100
                            : 90,
                        height: Responsive.isMobile(context)
                            ? 80
                            : Responsive.isTablet(context)
                            ? 100
                            : 90,
                      ),
                    ),
                    SizedBox(height: Responsive.responsiveSpacing(context) * 3),
                    Text(
                      'Create New Password',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 24,
                          tablet: 28,
                          desktop: 32,
                        ),
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: Responsive.responsiveSpacing(context) * 2),
                    Text(
                      'Your password must be at least 6 characters long. Make it strong and unique!',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 16,
                          tablet: 18,
                          desktop: 20,
                        ),
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: Responsive.responsiveSpacing(context) * 3),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.email, size: 16, color: Colors.grey[600]),
                          const SizedBox(width: 8),
                          Text(
                            _userEmail.value,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // New Password Input
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.green.withOpacity(0.3),
                        ),
                      ),
                      child: TextField(
                        controller: newPasswordController,
                        obscureText: _obscureNewPassword.value,
                        keyboardType: TextInputType.visiblePassword,
                        decoration: InputDecoration(
                          labelText: 'New Password',
                          prefixIcon: Icon(Icons.lock, color: Colors.green),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureNewPassword.value
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                              color: Colors.grey[600],
                            ),
                            onPressed: () {
                              _obscureNewPassword.value =
                                  !_obscureNewPassword.value;
                            },
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Confirm Password Input
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.green.withOpacity(0.3),
                        ),
                      ),
                      child: TextField(
                        controller: confirmPasswordController,
                        obscureText: _obscureConfirmPassword.value,
                        keyboardType: TextInputType.visiblePassword,
                        decoration: InputDecoration(
                          labelText: 'Confirm New Password',
                          prefixIcon: Icon(
                            Icons.lock_outline,
                            color: Colors.green,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirmPassword.value
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                              color: Colors.grey[600],
                            ),
                            onPressed: () {
                              _obscureConfirmPassword.value =
                                  !_obscureConfirmPassword.value;
                            },
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Password Requirements
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.green.withOpacity(0.2),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Password Requirements:',
                            style: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 17,
                                desktop: 18,
                              ),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildRequirement(
                            'At least 6 characters',
                            newPasswordController.text.length >= 6,
                          ),
                          _buildRequirement('Passwords match', _passwordsMatch),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Reset Button
                    CustomButton(
                      text: 'Reset Password',
                      backgroundColor: AppTheme.accentColor,
                      textColor: Colors.white,
                      onPressed: _canResetPassword ? _onResetPassword : null,
                    ),

                    const SizedBox(height: 16),

                    // Back to Login
                    Center(
                      child: TextButton(
                        onPressed: () => Get.offAllNamed('/auth'),
                        child: Text(
                          'Back to Login',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 16,
                              tablet: 17,
                              desktop: 18,
                            ),
                            fontWeight: FontWeight.bold,
                            color: AppTheme.accentColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildRequirement(String text, bool isMet) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle : Icons.circle_outlined,
            size: 16,
            color: isMet ? Colors.green : Colors.grey[600],
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: isMet ? Colors.green : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  bool get _passwordsMatch {
    final newPass = newPasswordController.text;
    final confirmPass = confirmPasswordController.text;
    return newPass.isNotEmpty &&
        confirmPass.isNotEmpty &&
        newPass == confirmPass;
  }

  bool get _canResetPassword {
    return _userEmail.value.isNotEmpty &&
        newPasswordController.text.isNotEmpty &&
        confirmPasswordController.text.isNotEmpty &&
        newPasswordController.text.length >= 6 &&
        _passwordsMatch;
  }

  Future<void> _onResetPassword() async {
    if (!_canResetPassword) {
      ToastService.showError('Please ensure all requirements are met.');
      return;
    }

    if (_userEmail.value.isEmpty) {
      ToastService.showError(
        'Email not available. Please go back and try again.',
      );
      return;
    }

    final newPassword = newPasswordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();

    if (newPassword != confirmPassword) {
      ToastService.showError('Passwords do not match.');
      return;
    }

    if (newPassword.length < 6) {
      ToastService.showError('Password must be at least 6 characters long.');
      return;
    }

    final success = await _authService.resetPasswordWithOtp(
      _userEmail.value,
      newPassword,
    );
    if (success) {
      // Navigate to auth wrapper which will handle the login flow
      Get.offAllNamed('/auth');
    }
  }

  @override
  void dispose() {
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}
