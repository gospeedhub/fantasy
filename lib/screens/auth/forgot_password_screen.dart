import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/otp_countdown_timer.dart';
import '../../services/auth_service.dart';
import '../../screens/auth/reset_password_screen.dart';
import '../../theme/theme.dart';
import 'package:get/get.dart';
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
      appBar: AppBar(
        title: Text(
          'Forgot Password',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with better positioning
              const SizedBox(height: 20),
              Center(
                child: SvgPicture.asset(
                  'lib/assets/svgs/forgot_password.svg',
                  height: 120,
                  width: 120,
                ),
              ),
              const SizedBox(height: 32),
              Center(
                child: Text(
                  _codeSent ? 'Enter Verification Code' : 'Reset Your Password',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  _codeSent
                      ? 'We sent a 6-digit code to $_userEmail. Enter it below to continue.'
                      : 'Enter your email address and we\'ll send you a verification code to reset your password.',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 40),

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
                    durationInSeconds: 15 * 60, // 15 minutes (matching backend)
                    isActive: _codeSent,
                    resetTrigger: _timerResetCounter,
                    onExpired: () {
                      setState(() {
                        _codeSent = false;
                      });
                    },
                    onResend: () async {
                      if (!_canResend) {
                        Get.snackbar('Error', 'Please wait before resending');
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
                      onPressed: (_authService.isLoading.value || !_canResend)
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
    );
  }

  Future<void> _onSendCode() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      Get.snackbar('Error', 'Please enter your email address');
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
      Get.snackbar('Error', 'Please enter the verification code');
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
        Get.snackbar('Success', 'New verification code sent');
      } else {
        // Don't reset timer if there was an error (auth service returned false)
        print('Password reset OTP resending failed');
        Get.snackbar('Error', 'Failed to send new verification code');
      }
    } catch (e) {
      // Don't reset timer if there was an error
      print('Error resending password reset OTP: $e');
      Get.snackbar('Error', 'Failed to send new verification code');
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
