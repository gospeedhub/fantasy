import 'package:flutter/material.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/otp_countdown_timer.dart';
import '../../services/auth_service.dart';
import '../../screens/auth/reset_password_screen.dart';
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
        title: const Text('Forgot Password'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Center(
                child: Icon(
                  Icons.lock_reset,
                  size: 80,
                  color: Colors.green.withOpacity(0.7),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _codeSent ? 'Enter Verification Code' : 'Reset Your Password',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                _codeSent 
                  ? 'We sent a 6-digit code to $_userEmail. Enter it below to continue.'
                  : 'Enter your email address and we\'ll send you a verification code to reset your password.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              
                             if (!_codeSent) ...[
                 // Email Input
                 CustomTextField(
                   controller: emailController,
                   label: 'Email Address',
                   icon: Icons.email,
                   keyboardType: TextInputType.emailAddress,
                 ),
                 const SizedBox(height: 24),
                 Obx(() => CustomButton(
                   text: _authService.isLoading.value ? 'Sending...' : 'Send Verification Code',
                   onPressed: _authService.isLoading.value ? null : _onSendCode,
                 )),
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
                   Obx(() => CustomButton(
                     text: _authService.isLoading.value 
                         ? 'Sending...'
                         : _canResend 
                             ? 'Resend Code'
                             : 'Resend in ${_resendCooldown}s',
                     onPressed: (_authService.isLoading.value || !_canResend) ? null : _onResendCode,
                   )),
                 ],
                
                const SizedBox(height: 24),
                Obx(() => CustomButton(
                  text: 'Verify Code',
                  onPressed: _authService.isLoading.value ? null : _onVerifyCode,
                )),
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
        print('ForgotPasswordScreen: Initial OTP sent successfully, incrementing _timerResetCounter from $_timerResetCounter');
        setState(() {
          _codeSent = true;
          _userEmail = email;
          _timerResetCounter++; // Force new timer instance for initial OTP
        });
        print('ForgotPasswordScreen: _timerResetCounter incremented to $_timerResetCounter for initial OTP');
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
    
    final verificationId = await _authService.verifyPasswordResetOtp(_userEmail, code);
    if (verificationId != null) {
      // Navigate to reset password screen with email
      print('ForgotPasswordScreen: Navigating to reset-password with email: $_userEmail'); // Debug print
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


