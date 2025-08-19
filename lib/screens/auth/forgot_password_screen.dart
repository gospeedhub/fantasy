import 'package:flutter/material.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../../services/auth_service.dart';
import '../../screens/auth/reset_password_screen.dart';
import 'package:get/get.dart';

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
  String _userEmail = '';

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
                  text: 'Send Verification Code',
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
                Row(
                  children: [
                    Text(
                      'Didn\'t receive the code? ',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: _onResendCode,
                      child: const Text('Resend'),
                    ),
                  ],
                ),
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
    
    final ok = await _authService.requestPasswordResetOtp(email);
    if (ok) {
      setState(() {
        _codeSent = true;
        _userEmail = email;
      });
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
    final ok = await _authService.requestPasswordResetOtp(_userEmail);
    if (ok) {
      Get.snackbar('Success', 'New verification code sent');
    }
  }

  void _onBackToEmail() {
    setState(() {
      _codeSent = false;
      _userEmail = '';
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


