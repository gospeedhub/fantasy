import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'package:flutter/services.dart'; // Added for FilteringTextInputFormatter
import 'package:flutter_svg/flutter_svg.dart';
import '../../widgets/legal_links_widget.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/referral_controller.dart';
import '../../services/auth_service.dart';
import '../../services/deep_link_service.dart';
import '../../theme/theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/otp_countdown_timer.dart';
import '../../services/toast_service.dart';
import '../../utils/responsive.dart';
import '../../utils/validators.dart';
import '../../routes/app_router.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  final bool isDialog;
  final VoidCallback? onSwitchToLogin;

  const RegisterScreen({
    super.key,
    this.isDialog = false,
    this.onSwitchToLogin,
  });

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
  bool _isGoogleSignInLoading = false; // New loading state for Google Sign-In
  bool _isAppleSignInLoading = false; // New loading state for Apple Sign-In
  bool _otpSent = false;
  bool _canResend = true;
  int _resendCooldown = 0;
  int _timerResetCounter = 0; // Counter to force new timer instance
  final otpController = TextEditingController();
  bool _obscurePassword = true; // Password visibility toggle
  bool _obscureConfirmPassword = true; // Confirm password visibility toggle

  // Validation state variables
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;
  String? _otpError;
  Worker? _linkWorker;

  @override
  void initState() {
    super.initState();

    // If user is already logged in, let AuthWrapper route (tutorial vs home).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_authService.user.value != null && !_authService.isLoggingOut.value) {
        Get.offAllNamed(AppRoutes.auth);
      }
    });

    // Ensure ReferralController is available and initialize it
    if (!Get.isRegistered<ReferralController>()) {
      Get.lazyPut(() => ReferralController());
    }
    _referralController = Get.find<ReferralController>();

    // Pre-fill referral code from a pending deep link
    _applyPendingInviteCode();

    // Listen for late-arriving codes from Play Store (background fetch)

    _linkWorker = ever(Get.find<DeepLinkService>().pendingInviteCode, (String? code) {
      if (mounted && code != null && referralCodeController.text.isEmpty) {
        _applyPendingInviteCode();
      }
    });
  }

  void _applyPendingInviteCode() {
    try {
      final deepLinkService = Get.find<DeepLinkService>();
      final code = deepLinkService.peekPendingInviteCode();
      if (code != null && code.isNotEmpty) {
        referralCodeController.text = code.toUpperCase();
        setState(() => showReferralField = true);
        _validateReferralCode(code.toUpperCase());
      }
    } catch (e) {
      print('[WARN] RegisterScreen: DeepLinkService not available: $e');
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

  String _getSignupRequirementMessage() {
    if (!is18) {
      return 'Please confirm you are 18 years or above to continue.';
    }
    return '';
  }

  bool _validateFields() {
    bool isValid = true;

    // Name validation
    if (nameController.text.trim().isEmpty) {
      setState(() => _nameError = 'Please enter your name');
      isValid = false;
    } else {
      setState(() => _nameError = null);
    }

    // Email validation
    final emailError = Validators.validateEmail(emailController.text.trim());
    if (emailError != null) {
      setState(() => _emailError = emailError);
      isValid = false;
    } else {
      setState(() => _emailError = null);
    }

    if (!useOtp) {
      // Password validation
      final passwordError = Validators.validatePassword(
        passwordController.text,
      );
      if (passwordError != null) {
        setState(() => _passwordError = passwordError);
        isValid = false;
      } else {
        setState(() => _passwordError = null);
      }

      // Confirm Password validation
      if (confirmPasswordController.text.isEmpty) {
        setState(() => _confirmPasswordError = 'Please confirm your password');
        isValid = false;
      } else if (passwordController.text != confirmPasswordController.text) {
        setState(() => _confirmPasswordError = 'Passwords do not match');
        isValid = false;
      } else {
        setState(() => _confirmPasswordError = null);
      }
    } else {
      // OTP validation
      if (otpController.text.trim().isEmpty) {
        setState(() => _otpError = 'Please enter the verification code.');
        isValid = false;
      } else if (otpController.text.trim().length != 6) {
        setState(() => _otpError = 'Please enter the complete 6-digit code.');
        isValid = false;
      } else if (!RegExp(r'^[0-9]{6}$').hasMatch(otpController.text.trim())) {
        setState(() => _otpError = 'Code must contain only numbers.');
        isValid = false;
      } else {
        setState(() => _otpError = null);
      }
    }

    if (!is18) {
      ToastService.showError('You must be 18 years or older to register.');
      isValid = false;
    }

    return isValid;
  }

  @override
  Widget build(BuildContext context) {
    final canAttemptSignup = is18 && !_isLoading;
    final showSignupReminder = !is18;
    return Scaffold(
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
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // App Logo
                  Container(
                    width: Responsive.isMobile(context)
                        ? 120
                        : Responsive.isTablet(context)
                        ? 140
                        : 120,
                    height: Responsive.isMobile(context)
                        ? 120
                        : Responsive.isTablet(context)
                        ? 140
                        : 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: accent.withOpacity(0.3),
                          blurRadius: 30,
                          spreadRadius: 5,
                          offset: const Offset(0, 0),
                        ),
                        BoxShadow(
                          color: accent.withOpacity(0.2),
                          blurRadius: 20,
                          spreadRadius: 2,
                          offset: const Offset(0, 0),
                        ),
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'lib/assets/applogo/icon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context) * 2),
                  Text(
                    'Create Account',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 28,
                        tablet: 32,
                        desktop: 36,
                      ),
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context)),
                  Text(
                    'Join GoSpeed Hub!',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 18,
                        desktop: 20,
                      ),
                      fontWeight: FontWeight.w400,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context) * 3),

                  // Google Sign-in button
                  if (Responsive.isMobile(context)) ...[
                    CustomButton(
                      text: 'Continue with Google',
                      leading: _isGoogleSignInLoading
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Theme.of(context).colorScheme.error,
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            )
                          : SvgPicture.asset(
                              'lib/assets/svgs/google.svg',
                              width: 24,
                              height: 24,
                            ),
                      onPressed: _isGoogleSignInLoading
                          ? null
                          : () => _showGoogleSignInDialog(),
                      isOutlined: true,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      textColor: Theme.of(context).colorScheme.onSurface,
                    ),
                    const SizedBox(height: 12),
                    CustomButton(
                      text: 'Continue with Apple',
                      leading: _isAppleSignInLoading
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            )
                          : SvgPicture.asset(
                              'lib/assets/svgs/apple.svg',
                              width: 24,
                              height: 24,
                              colorFilter: ColorFilter.mode(
                                Theme.of(context).colorScheme.onSurface,
                                BlendMode.srcIn,
                              ),
                            ),
                      onPressed: _isAppleSignInLoading
                          ? null
                          : () => _showAppleSignInDialog(),
                      isOutlined: true,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      textColor: Theme.of(context).colorScheme.onSurface,
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: CustomButton(
                            text: 'Continue with Google',
                            leading: _isGoogleSignInLoading
                                ? SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Theme.of(context).colorScheme.error,
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Theme.of(context).colorScheme.onSurface,
                                      ),
                                    ),
                                  )
                                : SvgPicture.asset(
                                    'lib/assets/svgs/google.svg',
                                    width: 24,
                                    height: 24,
                                  ),
                            onPressed: _isGoogleSignInLoading
                                ? null
                                : () => _showGoogleSignInDialog(),
                            isOutlined: true,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.surface,
                            textColor: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CustomButton(
                            text: 'Continue with Apple',
                            leading: _isAppleSignInLoading
                                ? SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Theme.of(context).colorScheme.onSurface,
                                      ),
                                    ),
                                  )
                                : SvgPicture.asset(
                                    'lib/assets/svgs/apple.svg',
                                    width: 24,
                                    height: 24,
                                    colorFilter: ColorFilter.mode(
                                      Theme.of(context).colorScheme.onSurface,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                            onPressed: _isAppleSignInLoading
                                ? null
                                : () => _showAppleSignInDialog(),
                            isOutlined: true,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.surface,
                            textColor: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),

                  // Divider with "or" text
                  SizedBox(height: Responsive.responsiveSpacing(context) * 3),
                  Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: Responsive.responsiveSpacing(context) * 2,
                        ),
                        child: Text(
                          'or',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context) * 3),
                  Padding(
                    padding: const EdgeInsets.all(5.0),
                    child: Column(
                      children: [
                        CustomTextField(
                          key: const Key('register_name_field'),
                          controller: nameController,
                          label: 'Name',
                          icon: Icons.person,
                          keyboardType: TextInputType.name,
                          errorText: _nameError,
                          onChanged: (_) {
                            if (_nameError != null)
                              setState(() => _nameError = null);
                          },
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          key: const Key('register_email_field'),
                          controller: emailController,
                          label: 'Email',
                          icon: Icons.email,
                          keyboardType: TextInputType.emailAddress,
                          errorText: _emailError,
                          onChanged: (_) {
                            if (_emailError != null)
                              setState(() => _emailError = null);
                          },
                        ),
                        const SizedBox(height: 16),
                        if (!useOtp) ...[
                          CustomTextField(
                            key: const Key('register_password_field'),
                            controller: passwordController,
                            label: 'Password',
                            icon: Icons.lock,
                            obscureText: _obscurePassword,
                            keyboardType: TextInputType.visiblePassword,
                            errorText: _passwordError,
                            onChanged: (_) {
                              if (_passwordError != null)
                                setState(() => _passwordError = null);
                            },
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
                            key: const Key('register_confirm_password_field'),
                            controller: confirmPasswordController,
                            label: 'Confirm Password',
                            icon: Icons.lock_outline,
                            obscureText: _obscureConfirmPassword,
                            keyboardType: TextInputType.visiblePassword,
                            errorText: _confirmPasswordError,
                            onChanged: (_) {
                              if (_confirmPasswordError != null)
                                setState(() => _confirmPasswordError = null);
                            },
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
                                      key: const Key('register_otp_field'),
                                      controller: otpController,
                                      label: '6-digit code',
                                      icon: Icons.pin,
                                      keyboardType: TextInputType.number,
                                      maxLength: 6,
                                      errorText: _otpError,
                                      onChanged: (_) {
                                        if (_otpError != null)
                                          setState(() => _otpError = null);
                                      },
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
                                            if (_isLoading || !_canResend)
                                              return;
                                            if (emailController.text
                                                .trim()
                                                .isEmpty) {
                                              ToastService.showError(
                                                'Please enter your email first.',
                                              );
                                              return;
                                            }
                                            if (nameController.text
                                                .trim()
                                                .isEmpty) {
                                              ToastService.showError(
                                                'Please enter your name first.',
                                              );
                                              return;
                                            }

                                            // Check if email already exists
                                            final emailExists =
                                                await _authService
                                                    .checkEmailExists(
                                                      emailController.text
                                                          .trim(),
                                                    );
                                            if (emailExists) {
                                              ToastService.showError(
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
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                      ToastService.showError(
                                        'Please enter your email first.',
                                      );
                                      return;
                                    }
                                    if (nameController.text.trim().isEmpty) {
                                      ToastService.showError(
                                        'Please enter your name first.',
                                      );
                                      return;
                                    }
                                    if (!_canResend) {
                                      ToastService.showWarning(
                                        'Please wait before resending.',
                                      );
                                      return;
                                    }

                                    // Check if email already exists
                                    final emailExists = await _authService
                                        .checkEmailExists(
                                          emailController.text.trim(),
                                        );
                                    if (emailExists) {
                                      ToastService.showError(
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
                                        ToastService.showError(
                                          'Failed to send new verification code. Please try again.',
                                        );
                                      }
                                    } catch (e) {
                                      // Don't reset timer if there was an error
                                      print('Error resending OTP: $e');
                                      ToastService.showError(
                                        'Failed to send new verification code. Please try again.',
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
                              useOtp
                                  ? 'Use password instead'
                                  : 'Use OTP instead',
                              style: GoogleFonts.poppins(
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 14,
                                  tablet: 15,
                                  desktop: 16,
                                ),
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ).copyWith(inherit: false),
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
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 16,
                                  tablet: 17,
                                  desktop: 18,
                                ),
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
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 14,
                                    tablet: 15,
                                    desktop: 16,
                                  ),
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ).copyWith(inherit: false),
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
                              Obx(() {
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
                              }),
                            ],
                          ),

                          // Show referrer info when code is valid
                          Obx(() {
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
                                            ? const Icon(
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
                                      const Icon(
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
                          }),
                        ],

                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Checkbox(
                              key: const Key('register_is18_checkbox'),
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
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 16,
                                    tablet: 17,
                                    desktop: 18,
                                  ),
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const LegalLinksWidget(isAuthScreen: true),
                        const SizedBox(height: 16),
                        CustomButton(
                          key: const Key('register_button'),
                          text: useOtp ? 'Sign up with OTP' : 'Sign up',
                          backgroundColor: accent,
                          textColor: Colors.white,
                          onPressed: !canAttemptSignup
                              ? null
                              : () async {
                                  if (_isLoading) return;

                                  if (!_validateFields()) {
                                    return;
                                  }

                                  setState(() {
                                    _isLoading = true;
                                  });

                                  try {
                                    try {
                                      final emailExists = await _authService
                                          .checkEmailExists(
                                            emailController.text.trim(),
                                          );

                                      if (emailExists) {
                                        ToastService.showError(
                                          'An account already exists for this email. Please sign in instead.',
                                        );
                                        return;
                                      }
                                    } catch (e) {
                                      print(
                                        'Error checking email existence: $e',
                                      );
                                      ToastService.showWarning(
                                        'Could not verify email availability. Proceeding with registration...',
                                      );
                                    }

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
                        if (showSignupReminder)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              _getSignupRequirementMessage(),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Already have an account?',
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          if (widget.isDialog) {
                            widget.onSwitchToLogin?.call();
                          } else {
                            Get.offNamed(AppRoutes.login);
                          }
                        },
                        child: Text(
                          'Sign in',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ).copyWith(inherit: false),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _handleSignUp() async {
    // Validate referral code if provided
    final referralCode = referralCodeController.text.trim().toUpperCase();
    if (referralCode.isNotEmpty && referralCode.length == 8) {
      final isValid = await _referralController.validateInviteCodeForSignup(
        referralCode,
      );
      if (!isValid) {
        ToastService.showError(
          'Invalid referral code. Please check and try again.',
        );
        return false;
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
        Get.find<DeepLinkService>().consumePendingInviteCode();
        print(
          '[INFO] [RegisterScreen] Registration successful, navigating to auth gate...',
        );
        Get.offAllNamed(AppRoutes.auth);
        return true;
      }
      ToastService.showError(
        'Account was created but setup could not finish. Please sign in and try again.',
      );
      await _authService.signOut(navigate: false);
      return false;
    }
    return false;
  }

  Future<bool> _handleOtpSignUp() async {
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
          ToastService.showError(
            'Please check your referral code and try again.',
          );
          return false;
        }
        print(
          'RegisterScreen: Referral code validated successfully: $referralCode',
        ); // Debug print
      } catch (e) {
        print(
          'RegisterScreen: Referral code validation error: $e',
        ); // Debug print
        ToastService.showError(
          'Failed to validate referral code. Please try again.',
        );
        return false;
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

        var referralSuccess = false;
        try {
          referralSuccess = await _referralController.registerWithReferral(
            displayName: nameController.text.trim(),
            referralCode: referralCode.isNotEmpty ? referralCode : null,
          );

          if (referralSuccess) {
            Get.find<DeepLinkService>().consumePendingInviteCode();
            print(
              'RegisterScreen: Referral registration successful',
            ); // Debug print
          }
        } catch (e) {
          print(
            'RegisterScreen: Referral registration error: $e',
          ); // Debug print
        }

        if (!referralSuccess) {
          ToastService.showError(
            'Account was created but setup could not finish. Please sign in and try again.',
          );
          await _authService.signOut(navigate: false);
          return false;
        }

        print(
          '[INFO] [RegisterScreen] OTP registration successful, navigating to auth gate...',
        );
        Get.offAllNamed(AppRoutes.auth);
        return true;
      } else {
        print(
          'RegisterScreen: OTP sign up failed - no result returned',
        ); // Debug print
        ToastService.showError(
          'Account creation failed. Please check your code and try again.',
        );
        return false;
      }
    } catch (e) {
      print('RegisterScreen: OTP sign up error: $e'); // Debug print
      ToastService.showError('Account creation failed. Please try again.');
      return false;
    }
  }

  void _validateReferralCode(String code) async {
    if (code.length == 8) {
      await _referralController.validateInviteCodeForSignup(code);
    }
  }

  void _showGoogleSignInDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SocialSignInDialog(
        isSignUpFlow: true,
        providerName: 'Google',
        initialIs18: is18,
        initialShowReferralField: showReferralField,
        initialInviteCode: referralCodeController.text,
        referralCodeController: referralCodeController,
        referralController: _referralController,
        accent: accent,
        onContinue: (bool confirmedIs18, bool confirmedShowReferral) {
          setState(() {
            is18 = confirmedIs18;
            showReferralField = confirmedShowReferral;
          });
          _handleGoogleSignIn();
        },
      ),
    );
  }

  void _showAppleSignInDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SocialSignInDialog(
        isSignUpFlow: true,
        providerName: 'Apple',
        initialIs18: is18,
        initialShowReferralField: showReferralField,
        initialInviteCode: referralCodeController.text,
        referralCodeController: referralCodeController,
        referralController: _referralController,
        accent: accent,
        onContinue: (bool confirmedIs18, bool confirmedShowReferral) {
          setState(() {
            is18 = confirmedIs18;
            showReferralField = confirmedShowReferral;
          });
          _handleAppleSignIn();
        },
      ),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    if (!is18) {
      ToastService.showError('You must be 18 years or older to register.');
      return;
    }

    setState(() {
      _isGoogleSignInLoading = true;
    });

    try {
      final referralCode = referralCodeController.text.trim().toUpperCase();

      // Validate referral code if provided
      if (referralCode.isNotEmpty) {
        if (referralCode.length != 8) {
          ToastService.showError('Referral code must be 8 characters long.');
          setState(() => _isGoogleSignInLoading = false);
          return;
        }
        try {
          final isValid = await _referralController.validateInviteCodeForSignup(
            referralCode,
          );
          if (!isValid) {
            ToastService.showError(
              'Please check your referral code and try again.',
            );
            setState(() => _isGoogleSignInLoading = false);
            return;
          }
        } catch (e) {
          print('Referral code validation error: $e');
          setState(() => _isGoogleSignInLoading = false);
          return;
        }
      }

      // Pre-sign-in cleanup: MUST be navigate: false to stay on this screen
      await _authService.signOut(navigate: false);

      // Sign in with Google
      final result = await _authService.signInWithGoogle();

      if (result != null) {
        final isNewUser = result.additionalUserInfo?.isNewUser ?? false;

        if (isNewUser) {
          final registrationResult = await _referralController
              .registerWithReferral(
                displayName: result.user?.displayName ?? (result.user?.email != null ? result.user!.email!.split('@')[0] : ''),
                referralCode:
                    referralCode.isNotEmpty ? referralCode : null,
              );

          if (!registrationResult) {
            ToastService.showError(
              'Could not finish account setup. Please try again.',
            );
            await _authService.signOut(navigate: false);
            return;
          }
          Get.find<DeepLinkService>().consumePendingInviteCode();
          Get.offAllNamed(AppRoutes.auth);
        } else {
          // EXISTING USER: Clear the temporary session but STAY on this screen
          // We set navigate: false to prevent AuthService from redirection to Login/Landing
          await _authService.signOut(navigate: false);

          ToastService.showError(
            'The account with this email address already exists, please sign in instead',
          );
          // Do NOT call widget.onSwitchToLogin?.call() as per user request to stay on register
        }
      } else {
        // Sign-in cancelled or failed
      }
    } catch (e) {
      print('Google Sign-in error: $e');
      ToastService.showError('Google sign-in failed. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isGoogleSignInLoading = false;
        });
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    setState(() {
      _isAppleSignInLoading = true;
    });

    try {
      final referralCode = referralCodeController.text.trim().toUpperCase();

      // Validate referral code if provided
      if (referralCode.isNotEmpty && referralCode.length == 8) {
        try {
          final isValid = await _referralController.validateInviteCodeForSignup(
            referralCode,
          );
          if (!isValid) {
            ToastService.showError(
              'Invalid referral code. Please check and try again.',
            );
            setState(() => _isAppleSignInLoading = false);
            return;
          }
        } catch (e) {
          print('Referral validation error: $e');
          setState(() => _isAppleSignInLoading = false);
          return;
        }
      }

      await _authService.signOut(navigate: false);

      final result = await _authService.signInWithApple();

      if (result != null) {
        final isNewUser = result.additionalUserInfo?.isNewUser ?? false;

        if (isNewUser) {
          final registrationResult = await _referralController
              .registerWithReferral(
                displayName: result.user?.displayName ?? (result.user?.email != null ? result.user!.email!.split('@')[0] : ''),
                referralCode: referralCode.isNotEmpty ? referralCode : null,
              );

          if (!registrationResult) {
            ToastService.showError(
              'Could not finish account setup. Please try again.',
            );
            await _authService.signOut(navigate: false);
            return;
          }
          Get.find<DeepLinkService>().consumePendingInviteCode();
          Get.offAllNamed(AppRoutes.auth);
        } else {
          // EXISTING USER
          await _authService.signOut(navigate: false);
          ToastService.showError(
            'An account with this email already exists. Please sign in instead.',
          );
        }
      }
    } catch (e, stack) {
      print('[ERROR] [RegisterScreen] Apple Sign-in unexpected error: $e');
      print('Stack trace: $stack');
      // Toast is already shown by AuthService for core failures
      if (!_isAppleSignInLoading) return; 
      ToastService.showError('Apple sign-in could not be completed. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isAppleSignInLoading = false;
        });
      }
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
    _linkWorker?.dispose();
    super.dispose();
  }
}
