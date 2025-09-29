import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/otp_countdown_timer.dart';
import '../../theme/theme.dart';
import '../../services/auth_service.dart';
import '../../controllers/referral_controller.dart';
import 'package:flutter/services.dart'; // Added for FilteringTextInputFormatter

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final nameController = TextEditingController();
  final referralCodeController = TextEditingController();
  final AuthService _authService = Get.find<AuthService>();
  late final ReferralController _referralController;
  final accent = AppTheme.accentColor;
  bool useOtp = false;
  bool is18 = false;
  bool showReferralField = false;
  bool _isLoading = false;
  bool _otpSent = false;
  bool _canResend = true;
  int _resendCooldown = 0;
  int _timerResetCounter = 0; // Counter to force new timer instance
  final otpController = TextEditingController();
  bool _obscurePassword = true; // Password visibility toggle
  bool _obscureConfirmPassword = true; // Confirm password visibility toggle

  @override
  void initState() {
    super.initState();
    // Ensure ReferralController is available
    try {
      _referralController = Get.find<ReferralController>();
    } catch (e) {
      print('ReferralController not available: $e');
      // This should not happen if properly initialized in main.dart
    }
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // App Logo
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      // Outer glow effect
                      BoxShadow(
                        color: accent.withOpacity(0.3),
                        blurRadius: 30,
                        spreadRadius: 5,
                        offset: const Offset(0, 0),
                      ),
                      // Inner glow effect
                      BoxShadow(
                        color: accent.withOpacity(0.2),
                        blurRadius: 20,
                        spreadRadius: 2,
                        offset: const Offset(0, 0),
                      ),
                      // Subtle depth shadow
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF001F65), // dark navy blue
                            Color(0xFF6895FD), // bright sky blue
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withOpacity(0.1),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'lib/assets/applogo/foreground.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Create Account',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Join the global fantasy league!',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),

                Padding(
                  padding: const EdgeInsets.all(5.0),
                  child: Column(
                    children: [
                      CustomTextField(
                        controller: nameController,
                        label: 'Name',
                        icon: Icons.person,
                        keyboardType: TextInputType.name,
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: emailController,
                        label: 'Email',
                        icon: Icons.email,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),
                      if (!useOtp) ...[
                        CustomTextField(
                          controller: passwordController,
                          label: 'Password',
                          icon: Icons.lock,
                          obscureText: _obscurePassword,
                          keyboardType: TextInputType.visiblePassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                              color: Colors.grey[600],
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          controller: confirmPasswordController,
                          label: 'Confirm Password',
                          icon: Icons.lock_outline,
                          obscureText: _obscureConfirmPassword,
                          keyboardType: TextInputType.visiblePassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirmPassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                              color: Colors.grey[600],
                            ),
                            onPressed: () {
                              setState(() {
                                _obscureConfirmPassword =
                                    !_obscureConfirmPassword;
                              });
                            },
                          ),
                        ),
                      ] else ...[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: CustomTextField(
                                    controller: otpController,
                                    label: '6-digit code',
                                    icon: Icons.pin,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton(
                                  onPressed: (_isLoading || !_canResend)
                                      ? null
                                      : () async {
                                          if (_isLoading || !_canResend) return;
                                          if (emailController.text
                                              .trim()
                                              .isEmpty) {
                                            Get.snackbar(
                                              'Error',
                                              'Please enter your email first',
                                            );
                                            return;
                                          }
                                          if (nameController.text
                                              .trim()
                                              .isEmpty) {
                                            Get.snackbar(
                                              'Error',
                                              'Please enter your name first',
                                            );
                                            return;
                                          }

                                          // Check if email already exists
                                          final emailExists = await _authService
                                              .checkEmailExists(
                                                emailController.text.trim(),
                                              );
                                          if (emailExists) {
                                            Get.snackbar(
                                              'Error',
                                              'An account with this email already exists. Please sign in instead.',
                                            );
                                            return;
                                          }

                                          setState(() {
                                            _isLoading = true;
                                          });
                                          try {
                                            final ok = await _authService
                                                .requestEmailOtp(
                                                  email: emailController.text
                                                      .trim(),
                                                );
                                            if (ok) {
                                              // Only start timer and cooldown on successful OTP sending
                                              print(
                                                'RegisterScreen: Initial OTP sent successfully, incrementing _timerResetCounter from $_timerResetCounter',
                                              );
                                              setState(() {
                                                _otpSent = true;
                                                _timerResetCounter++; // Force new timer instance for initial OTP
                                              });
                                              print(
                                                'RegisterScreen: _timerResetCounter incremented to $_timerResetCounter for initial OTP',
                                              );
                                              _startResendCooldown();
                                            } else {
                                              // Don't start timer if there was an error (auth service returned false)
                                              print('OTP sending failed');
                                            }
                                          } catch (e) {
                                            // Don't set _otpSent to true if there was an error
                                            // Don't start resend cooldown if there was an error
                                            print('Error sending OTP: $e');
                                          } finally {
                                            if (mounted) {
                                              setState(() {
                                                _isLoading = false;
                                              });
                                            }
                                          }
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _canResend
                                        ? accent
                                        : Colors.grey[400],
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  Colors.white,
                                                ),
                                          ),
                                        )
                                      : _otpSent
                                      ? (_canResend
                                            ? const Text('Resend')
                                            : Text(
                                                'Resend in ${_resendCooldown}s',
                                              ))
                                      : const Text('Send Code'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // OTP validation and help text
                            Builder(
                              builder: (context) {
                                final otpLength = otpController.text.length;
                                final email = emailController.text.trim();
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (otpLength > 0 && otpLength < 6)
                                      Text(
                                        'Enter ${6 - otpLength} more digit${6 - otpLength == 1 ? '' : 's'}',
                                        style: TextStyle(
                                          color: Colors.orange[700],
                                          fontSize: 12,
                                        ),
                                      ),
                                    if (otpLength == 6)
                                      Text(
                                        '✓ Code complete',
                                        style: TextStyle(
                                          color: Colors.green[700],
                                          fontSize: 12,
                                        ),
                                      ),
                                    // if (email.isNotEmpty && !_otpSent)
                                    //   Text(
                                    //     'Code will be sent to: $email',
                                    //     style: TextStyle(
                                    //       color: Colors.grey[600],
                                    //       fontSize: 11,
                                    //     ),
                                    //   ),
                                  ],
                                );
                              },
                            ),

                            // Countdown timer
                            if (_otpSent) ...[
                              const SizedBox(height: 12),
                              OtpCountdownTimer(
                                durationInSeconds: 10 * 60, // 10 minutes
                                isActive: _otpSent,
                                resetTrigger: _timerResetCounter,
                                onExpired: () {
                                  setState(() {
                                    _otpSent = false;
                                  });
                                },
                                onResend: () async {
                                  if (emailController.text.trim().isEmpty) {
                                    Get.snackbar(
                                      'Error',
                                      'Please enter your email first',
                                    );
                                    return;
                                  }
                                  if (nameController.text.trim().isEmpty) {
                                    Get.snackbar(
                                      'Error',
                                      'Please enter your name first',
                                    );
                                    return;
                                  }
                                  if (!_canResend) {
                                    Get.snackbar(
                                      'Error',
                                      'Please wait before resending',
                                    );
                                    return;
                                  }

                                  // Check if email already exists
                                  final emailExists = await _authService
                                      .checkEmailExists(
                                        emailController.text.trim(),
                                      );
                                  if (emailExists) {
                                    Get.snackbar(
                                      'Error',
                                      'An account with this email already exists. Please sign in instead.',
                                    );
                                    return;
                                  }

                                  try {
                                    final ok = await _authService
                                        .requestEmailOtp(
                                          email: emailController.text.trim(),
                                        );
                                    if (ok) {
                                      // Reset timer on successful resend by incrementing counter
                                      setState(() {
                                        _timerResetCounter++; // Force new timer instance
                                      });
                                      _startResendCooldown();
                                    } else {
                                      // Don't reset timer if there was an error (auth service returned false)
                                      print('OTP resending failed');
                                      Get.snackbar(
                                        'Error',
                                        'Failed to send new verification code',
                                      );
                                    }
                                  } catch (e) {
                                    // Don't reset timer if there was an error
                                    print('Error resending OTP: $e');
                                    Get.snackbar(
                                      'Error',
                                      'Failed to send new verification code',
                                    );
                                  }
                                },
                              ),
                            ],

                            // No expiry info shown before code is sent
                          ],
                        ),
                      ],
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            setState(() {
                              useOtp = !useOtp;
                              // Reset OTP state when switching modes
                              if (useOtp) {
                                _otpSent = false;
                                _canResend = true;
                                _resendCooldown = 0;
                                _timerResetCounter = 0; // Reset timer counter
                              }
                            });
                          },
                          child: Text(
                            useOtp ? 'Use password instead' : 'Use OTP instead',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Referral Code Section
                      Row(
                        children: [
                          Icon(Icons.card_giftcard, color: accent, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Have a referral code?',
                            style: GoogleFonts.poppins(
                              fontSize: 16,

                              color: accent,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => setState(
                              () => showReferralField = !showReferralField,
                            ),
                            child: Text(
                              showReferralField ? 'Hide' : 'Enter Code',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (showReferralField) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: CustomTextField(
                                controller: referralCodeController,
                                label: 'Referral Code (Optional)',
                                icon: Icons.redeem,
                                keyboardType: TextInputType.text,
                                textCapitalization:
                                    TextCapitalization.characters,
                                maxLength: 8,
                                onChanged: (value) {
                                  if (value.length == 8) {
                                    _validateReferralCode(value);
                                  } else {
                                    try {
                                      _referralController
                                          .clearValidationResult();
                                    } catch (e) {
                                      print(
                                        'Error clearing validation result: $e',
                                      );
                                    }
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Builder(
                              builder: (context) {
                                try {
                                  if (_referralController
                                      .isValidatingCode
                                      .value) {
                                    return const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    );
                                  }

                                  final result = _referralController
                                      .codeValidationResult
                                      .value;
                                  if (result != null) {
                                    return Icon(
                                      result['valid'] == true
                                          ? Icons.check_circle
                                          : Icons.error,
                                      color: result['valid'] == true
                                          ? Colors.green
                                          : Colors.red,
                                      size: 24,
                                    );
                                  }

                                  return const SizedBox(width: 24);
                                } catch (e) {
                                  print(
                                    'Error accessing referral controller: $e',
                                  );
                                  return const SizedBox(width: 24);
                                }
                              },
                            ),
                          ],
                        ),

                        // Show referrer info when code is valid
                        Builder(
                          builder: (context) {
                            try {
                              final result = _referralController
                                  .codeValidationResult
                                  .value;
                              if (result != null &&
                                  result['valid'] == true &&
                                  result['referrer'] != null) {
                                final referrer = result['referrer'];
                                return Container(
                                  margin: const EdgeInsets.only(top: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.green.withOpacity(0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundImage:
                                            referrer['photoURL'] != null
                                            ? NetworkImage(referrer['photoURL'])
                                            : null,
                                        child: referrer['photoURL'] == null
                                            ? Icon(
                                                Icons.person,
                                                size: 16,
                                                color: Colors.green,
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Invited by ${referrer['displayName']}',
                                          style: const TextStyle(
                                            color: Colors.green,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.verified,
                                        color: Colors.green,
                                        size: 16,
                                      ),
                                    ],
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            } catch (e) {
                              print('Error accessing referral controller: $e');
                              return const SizedBox.shrink();
                            }
                          },
                        ),
                      ],

                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Checkbox(
                            value: is18,
                            onChanged: (val) =>
                                setState(() => is18 = val ?? false),
                            activeColor: Colors.green,
                            checkColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'I am 18 years or above',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      CustomButton(
                        text: useOtp ? 'Sign up with OTP' : 'Sign up',
                        backgroundColor: accent,
                        textColor: Colors.white,
                        onPressed: _isLoading
                            ? null
                            : () async {
                                if (_isLoading) return;
                                setState(() {
                                  _isLoading = true;
                                });

                                try {
                                  if (useOtp) {
                                    await _handleOtpSignUp();
                                  } else {
                                    await _handleSignUp();
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() {
                                      _isLoading = false;
                                    });
                                  }
                                }
                              },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Already have an account?',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Get.toNamed('/login'),
                      child: Text(
                        'Sign in',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleSignUp() async {
    // Validation
    if (nameController.text.trim().isEmpty ||
        emailController.text.trim().isEmpty ||
        passwordController.text.isEmpty ||
        confirmPasswordController.text.isEmpty) {
      Get.snackbar('Error', 'Please fill in all fields');
      return;
    }

    if (passwordController.text != confirmPasswordController.text) {
      Get.snackbar('Error', 'Passwords do not match');
      return;
    }

    if (passwordController.text.length < 6) {
      Get.snackbar('Error', 'Password must be at least 6 characters long');
      return;
    }

    if (!is18) {
      Get.snackbar('Error', 'You must be 18 years or older to register');
      return;
    }

    // Validate referral code if provided
    final referralCode = referralCodeController.text.trim().toUpperCase();
    if (referralCode.isNotEmpty && referralCode.length == 8) {
      final isValid = await _referralController.validateInviteCodeForSignup(
        referralCode,
      );
      if (!isValid) {
        Get.snackbar(
          'Invalid Referral Code',
          'Please check your referral code and try again',
        );
        return;
      }
    }

    // First create Firebase account
    final result = await _authService.signUpWithEmailAndPassword(
      email: emailController.text.trim(),
      password: passwordController.text,
      displayName: nameController.text.trim(),
    );

    if (result != null) {
      // Then register in referral system
      final referralSuccess = await _referralController.registerWithReferral(
        displayName: nameController.text.trim(),
        referralCode: referralCode.isNotEmpty ? referralCode : null,
      );

      if (referralSuccess) {
        Get.snackbar(
          'Welcome!',
          'Account created successfully! You are now logged in.',
        );
        // Navigation is handled automatically by AuthWrapper listening to user state changes
      } else {
        Get.snackbar(
          'Account Created',
          'Your account was created but there was an issue with the referral system. You can still use the app normally.',
        );
      }
    }
  }

  Future<void> _handleOtpSignUp() async {
    // Enhanced validation
    if (nameController.text.trim().isEmpty) {
      Get.snackbar('Error', 'Please enter your name');
      return;
    }

    if (emailController.text.trim().isEmpty) {
      Get.snackbar('Error', 'Please enter your email address');
      return;
    }

    if (!is18) {
      Get.snackbar('Error', 'You must be 18 years or older to register');
      return;
    }

    if (otpController.text.trim().isEmpty) {
      Get.snackbar('Error', 'Please enter the verification code');
      return;
    }

    if (otpController.text.trim().length != 6) {
      Get.snackbar('Error', 'Please enter the complete 6-digit code');
      return;
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(otpController.text.trim())) {
      Get.snackbar('Error', 'Code must contain only numbers');
      return;
    }

    print(
      'RegisterScreen: Starting OTP sign up for email: ${emailController.text.trim()}',
    ); // Debug print

    // Validate referral code if provided
    final referralCode = referralCodeController.text.trim().toUpperCase();
    if (referralCode.isNotEmpty && referralCode.length == 8) {
      try {
        final isValid = await _referralController.validateInviteCodeForSignup(
          referralCode,
        );
        if (!isValid) {
          Get.snackbar(
            'Invalid Referral Code',
            'Please check your referral code and try again',
          );
          return;
        }
        print(
          'RegisterScreen: Referral code validated successfully: $referralCode',
        ); // Debug print
      } catch (e) {
        print(
          'RegisterScreen: Referral code validation error: $e',
        ); // Debug print
        Get.snackbar(
          'Error',
          'Failed to validate referral code. Please try again.',
        );
        return;
      }
    }

    try {
      final cred = await _authService.verifyEmailOtp(
        email: emailController.text.trim(),
        code: otpController.text.trim(),
        displayName: nameController.text.trim(),
        referralCode: referralCode.isNotEmpty ? referralCode : null,
        isSignUp: true, // This is sign-up, not sign-in
      );

      if (cred != null) {
        print(
          'RegisterScreen: OTP sign up successful for: ${cred.user?.email}',
        ); // Debug print

        // Register in referral system
        try {
          final referralSuccess = await _referralController
              .registerWithReferral(
                displayName: nameController.text.trim(),
                referralCode: referralCode.isNotEmpty ? referralCode : null,
              );

          if (referralSuccess) {
            Get.snackbar('Welcome!', 'Account created successfully!');
            print(
              'RegisterScreen: Referral registration successful',
            ); // Debug print
          } else {
            Get.snackbar(
              'Account Created',
              'Your account was created but there was an issue with the referral system. You can still use the app normally.',
            );
            print(
              'RegisterScreen: Referral registration failed',
            ); // Debug print
          }
        } catch (e) {
          print(
            'RegisterScreen: Referral registration error: $e',
          ); // Debug print
          Get.snackbar(
            'Account Created',
            'Your account was created but there was an issue with the referral system. You can still use the app normally.',
          );
        }

        // Navigation is handled automatically by AuthWrapper listening to user state changes
        // But only if we're on the /auth route
        if (Get.currentRoute == '/auth') {
          print(
            'RegisterScreen: On /auth route, AuthWrapper should handle navigation',
          ); // Debug print
        } else {
          print(
            'RegisterScreen: NOT on /auth route, manual navigation needed',
          ); // Debug print
          // If we're not on /auth route, manually navigate to home
          Get.offAllNamed('/home');
        }
      } else {
        print(
          'RegisterScreen: OTP sign up failed - no result returned',
        ); // Debug print
        Get.snackbar(
          'Error',
          'Account creation failed. Please check your code and try again.',
        );
      }
    } catch (e) {
      print('RegisterScreen: OTP sign up error: $e'); // Debug print
      Get.snackbar('Error', 'Account creation failed: $e');
    }
  }

  void _validateReferralCode(String code) async {
    if (code.length == 8) {
      await _referralController.validateInviteCodeForSignup(code);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    otpController.dispose();
    referralCodeController.dispose();
    super.dispose();
  }
}
