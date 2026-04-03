import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/otp_countdown_timer.dart';
import '../../services/auth_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import '../../routes/app_router.dart';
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
  bool _isVerifying = false;
  bool _isResending = false;
  bool _canResend = true;
  int _resendCooldown = 0;
  int _timerResetCounter = 0; // Counter to force new timer instance
  String _userEmail = '';
  String _lastAutoVerifiedCode = '';
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    otpController.addListener(_handleOtpChanged);
  }

  void _handleOtpChanged() {
    if (mounted) {
      setState(() {});
    }

    if (!_codeSent) return;
    final code = otpController.text.trim();
    if (code.length != 6) return;
    if (_isVerifying) return;
    if (code == _lastAutoVerifiedCode) return;

    _verifyCode(code: code, isAutoTriggered: true);
  }

  void _startResendCooldown() {
    _canResend = false;
    _resendCooldown = 60; // 1 minute cooldown
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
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
    final codeLength = otpController.text.trim().length;
    final canVerify = codeLength == 6 && !_isVerifying && !_isResending;
    final verifyButtonText = _isVerifying ? 'Verifying...' : 'Verify Code';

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
                      key: const Key('forgot_password_email_field'),
                      controller: emailController,
                      label: 'Email Address',
                      icon: Icons.email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 24),
                    Obx(
                      () => CustomButton(
                        key: const Key('forgot_password_send_button'),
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
                      key: const Key('forgot_password_otp_field'),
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
                            _isVerifying = false;
                            _lastAutoVerifiedCode = '';
                          });
                          otpController.clear();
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
                      CustomButton(
                        key: const Key('forgot_password_resend_button'),
                        text: _isResending
                            ? 'Sending...'
                            : _canResend
                            ? 'Resend Code'
                            : 'Resend in ${_resendCooldown}s',
                        backgroundColor: AppTheme.accentColor,
                        textColor: Colors.white,
                        onPressed: (_isResending || _isVerifying || !_canResend)
                            ? null
                            : _onResendCode,
                      ),
                    ],

                    const SizedBox(height: 24),
                    CustomButton(
                      key: const Key('forgot_password_verify_button'),
                      text: verifyButtonText,
                      backgroundColor: AppTheme.accentColor,
                      textColor: Colors.white,
                      onPressed: canVerify ? _onVerifyCode : null,
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed:
                            (_isVerifying || _isResending) ? null : _onBackToEmail,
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
        setState(() {
          _codeSent = true;
          _userEmail = email;
          _timerResetCounter++; // Force new timer instance for initial OTP
          _lastAutoVerifiedCode = '';
        });
        otpController.clear();
        _startResendCooldown();
      } else {
        // Don't start timer if there was an error (auth service returned false)
      }
    } catch (e) {
      // Don't start timer if there was an error
    }
  }

  Future<void> _onVerifyCode() async {
    final code = otpController.text.trim();
    if (code.isEmpty) {
      ToastService.showError('Please enter the verification code.');
      return;
    }
    if (code.length != 6) {
      ToastService.showError('Please enter the 6-digit verification code.');
      return;
    }
    await _verifyCode(code: code, isAutoTriggered: false);
  }

  Future<void> _verifyCode({
    required String code,
    required bool isAutoTriggered,
  }) async {
    if (_isVerifying) return;

    if (mounted) {
      setState(() {
        _isVerifying = true;
        _lastAutoVerifiedCode = code;
      });
    }
    final verificationId = await _authService.verifyPasswordResetOtp(
      _userEmail,
      code,
    );

    if (!mounted) return;
    setState(() {
      _isVerifying = false;
    });

    if (verificationId != null) {
      Get.toNamed(AppRoutes.resetPassword, arguments: _userEmail);
    } else if (!isAutoTriggered) {
      // Manual verify remains available after failed auto/manual attempts.
    }
  }

  Future<void> _onResendCode() async {
    if (_isResending || _isVerifying) return;

    setState(() {
      _isResending = true;
    });

    try {
      final ok = await _authService.requestPasswordResetOtp(_userEmail);
      if (ok) {
        // Reset timer on successful resend by incrementing counter
        setState(() {
          _timerResetCounter++; // Force new timer instance
          _lastAutoVerifiedCode = '';
        });
        otpController.clear();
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
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
        });
      }
    }
  }

  void _onBackToEmail() {
    setState(() {
      _codeSent = false;
      _userEmail = '';
      _timerResetCounter = 0; // Reset timer counter
      _isVerifying = false;
      _isResending = false;
      _lastAutoVerifiedCode = '';
    });
    otpController.clear();
  }

  @override
  void dispose() {
    otpController.removeListener(_handleOtpChanged);
    _resendTimer?.cancel();
    emailController.dispose();
    otpController.dispose();
    super.dispose();
  }
}
