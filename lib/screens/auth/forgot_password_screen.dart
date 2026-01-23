import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/otp_countdown_timer.dart';
import '../../services/auth_service.dart';
import '../../services/toast_service.dart';
import '../../screens/auth/reset_password_screen.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'dart:async';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final emailController = TextEditingController();
  final otpController = TextEditingController();
  final AuthService _authService = Get.find<AuthService>();

  bool _codeSent = false;
  bool _canResend = true;
  int _resendCooldown = 0;
  int _timerResetCounter = 0; // Counter to force new timer instance
  String _userEmail = '';

  @override
  void initState() {
    super.initState();
  }

  void _startResendCooldown() {
    _canResend = false;
    _resendCooldown = 60; // 1 minute cooldown
    Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_resendCooldown > 0) {
            _resendCooldown--;
          } else {
            _canResend = true;
            timer.cancel();
          }
        });
      } else {
        timer.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MainAppBar(
        title: 'Forgot Password',
        showSearch: false,
        showStats: false,
        showProfile: false,
      ),
      body: SafeArea(
        child: Center(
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
                  // Header with better positioning
                  SizedBox(height: Responsive.responsiveSpacing(context) * 2.5),
                  Center(
                    child: SvgPicture.asset(
                      'lib/assets/svgs/forgot_password.svg',
                      height: Responsive.isMobile(context)
                          ? 120
                          : Responsive.isTablet(context)
                          ? 140
                          : 120,
                      width: Responsive.isMobile(context)
                          ? 120
                          : Responsive.isTablet(context)
                          ? 140
                          : 120,
                    ),
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context) * 4),
                  Center(
                    child: Text(
                      _codeSent
                          ? 'Enter Verification Code'
                          : 'Reset Your Password',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 28,
                          tablet: 32,
                          desktop: 36,
                        ),
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[800],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context) * 2),
                  Center(
                    child: Text(
                      _codeSent
                          ? 'We sent a 6-digit code to $_userEmail. Enter it below to continue.'
                          : 'Enter your email address and we\'ll send you a verification code to reset your password.',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 16,
                          tablet: 18,
                          desktop: 20,
                        ),
                        fontWeight: FontWeight.w400,
                        color: Colors.grey[600],
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context) * 5),

                  if (!_codeSent) ...[
                    // Email Input
                    CustomTextField(
                      controller: emailController,
                      label: 'Email Address',
                      icon: Icons.email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 24),
                    Obx(
                      () => CustomButton(
                        text: _authService.isLoading.value
                            ? 'Sending...'
                            : 'Send Verification Code',
                        backgroundColor: AppTheme.accentColor,
                        textColor: Colors.white,
                        onPressed: _authService.isLoading.value
                            ? null
                            : _onSendCode,
                      ),
                    ),
                  ] else ...[
                    // OTP Input
                    CustomTextField(
                      controller: otpController,
                      label: 'Verification Code',
                      icon: Icons.security,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                    ),
                    const SizedBox(height: 16),

                    // Countdown timer and resend button
                    if (_codeSent) ...[
                      const SizedBox(height: 12),
                      OtpCountdownTimer(
                        durationInSeconds:
                            15 * 60, // 15 minutes (matching backend)
                        isActive: _codeSent,
                        resetTrigger: _timerResetCounter,
                        onExpired: () {
                          setState(() {
                            _codeSent = false;
                          });
                        },
                        onResend: () async {
                          if (!_canResend) {
                            ToastService.showWarning(
                              'Please wait before resending.',
                            );
                            return;
                          }
                          await _onResendCode();
                        },
                      ),
                      const SizedBox(height: 16),
                      // Manual resend button
                      Obx(
                        () => CustomButton(
                          text: _authService.isLoading.value
                              ? 'Sending...'
                              : _canResend
                              ? 'Resend Code'
                              : 'Resend in ${_resendCooldown}s',
                          backgroundColor: AppTheme.accentColor,
                          textColor: Colors.white,
                          onPressed:
                              (_authService.isLoading.value || !_canResend)
                              ? null
                              : _onResendCode,
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),
                    Obx(
                      () => CustomButton(
                        text: 'Verify Code',
                        backgroundColor: AppTheme.accentColor,
                        textColor: Colors.white,
                        onPressed: _authService.isLoading.value
                            ? null
                            : _onVerifyCode,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: _onBackToEmail,
                        child: const Text('Back to Email'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onSendCode() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      ToastService.showError('Please enter your email address.');
      return;
    }

    try {
      final ok = await _authService.requestPasswordResetOtp(email);
      if (ok) {
        // Only start timer and cooldown on successful OTP sending
        print(
          'ForgotPasswordScreen: Initial OTP sent successfully, incrementing _timerResetCounter from $_timerResetCounter',
        );
        setState(() {
          _codeSent = true;
          _userEmail = email;
          _timerResetCounter++; // Force new timer instance for initial OTP
        });
        print(
          'ForgotPasswordScreen: _timerResetCounter incremented to $_timerResetCounter for initial OTP',
        );
        _startResendCooldown();
      } else {
        // Don't start timer if there was an error (auth service returned false)
        print('Password reset OTP sending failed');
      }
    } catch (e) {
      // Don't start timer if there was an error
      print('Error sending password reset OTP: $e');
    }
  }

  Future<void> _onVerifyCode() async {
    final code = otpController.text.trim();
    if (code.isEmpty) {
      ToastService.showError('Please enter the verification code.');
      return;
    }

    final verificationId = await _authService.verifyPasswordResetOtp(
      _userEmail,
      code,
    );
    if (verificationId != null) {
      // Navigate to reset password screen with email
      print(
        'ForgotPasswordScreen: Navigating to reset-password with email: $_userEmail',
      ); // Debug print
      Get.to(() => const ResetPasswordScreen(), arguments: _userEmail);
    }
  }

  Future<void> _onResendCode() async {
    try {
      final ok = await _authService.requestPasswordResetOtp(_userEmail);
      if (ok) {
        // Reset timer on successful resend by incrementing counter
        setState(() {
          _timerResetCounter++; // Force new timer instance
        });
        _startResendCooldown();
        ToastService.showSuccess('New verification code sent.');
      } else {
        // Don't reset timer if there was an error (auth service returned false)
        print('Password reset OTP resending failed');
        ToastService.showError(
          'Failed to send new verification code. Please try again.',
        );
      }
    } catch (e) {
      // Don't reset timer if there was an error
      print('Error resending password reset OTP: $e');
      ToastService.showError(
        'Failed to send new verification code. Please try again.',
      );
    }
  }

  void _onBackToEmail() {
    setState(() {
      _codeSent = false;
      _userEmail = '';
      _timerResetCounter = 0; // Reset timer counter
    });
    otpController.clear();
  }

  @override
  void dispose() {
    emailController.dispose();
    otpController.dispose();
    super.dispose();
  }
}
