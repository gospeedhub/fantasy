import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/otp_countdown_timer.dart';
import '../../theme/theme.dart';
import '../../services/auth_service.dart';
import '../../controllers/referral_controller.dart';
import '../../services/toast_service.dart';
import '../../utils/responsive.dart';
import '../../routes/app_router.dart';
import '../../services/deep_link_service.dart';
import '../../services/app_launch_service.dart';

class LoginScreen extends StatefulWidget {
  final bool isDialog;
  final VoidCallback? onSwitchToRegister;

  const LoginScreen({
    super.key,
    this.isDialog = false,
    this.onSwitchToRegister,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final referralCodeController = TextEditingController();
  final AuthService _authService = Get.find<AuthService>();
  late final ReferralController _referralController;
  final accent = AppTheme.accentColor;
  bool useOtp = false;
  bool showReferralField = false;
  bool _isLoading = false;
  bool _isGoogleSignInLoading = false; // New loading state for Google Sign-In
  bool _isAppleSignInLoading = false; // New loading state for Apple Sign-In
  bool _otpSent = false;
  bool _canResend = true;
  int _resendCooldown = 0;
  int _timerResetCounter = 0; // Counter to force new timer instance
  final otpController = TextEditingController();
  final displayNameController = TextEditingController();
  bool _obscurePassword = true; // Password visibility toggle

  // Validation state variables
  String? _emailError;
  String? _passwordError;
  String? _otpError;
  String? _authInlineError;

  @override
  void initState() {
    super.initState();

    // Ensure ReferralController is available and initialize it
    if (!Get.isRegistered<ReferralController>()) {
      Get.lazyPut(() => ReferralController());
    }
    _referralController = Get.find<ReferralController>();

    // Mark app as ready for upgrader dialog
    if (Get.isRegistered<AppLaunchService>()) {
      Get.find<AppLaunchService>().setAppReady();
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
                          color: Theme.of(
                            context,
                          ).colorScheme.shadow.withOpacity(0.1),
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
                    'Welcome Back!',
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
                    'Sign in to your account',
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
                      onPressed: () => _handleAppleSignIn(),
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
                            onPressed: () => _handleAppleSignIn(),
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
                          key: const Key('login_email_field'),
                          controller: emailController,
                          label: 'Email',
                          icon: Icons.email,
                          keyboardType: TextInputType.emailAddress,
                          errorText: _emailError,
                          onChanged: (_) {
                            if (_emailError != null ||
                                _authInlineError != null) {
                              setState(() {
                                _emailError = null;
                                _authInlineError = null;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        if (!useOtp) ...[
                          CustomTextField(
                            key: const Key('login_password_field'),
                            controller: passwordController,
                            label: 'Password',
                            icon: Icons.lock,
                            obscureText: _obscurePassword,
                            keyboardType: TextInputType.visiblePassword,
                            errorText: _passwordError,
                            onChanged: (_) {
                              if (_passwordError != null ||
                                  _authInlineError != null) {
                                setState(() {
                                  _passwordError = null;
                                  _authInlineError = null;
                                });
                              }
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
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    useOtp = !useOtp;
                                    // Reset OTP state when switching modes
                                    if (useOtp) {
                                      _otpSent = false;
                                      _canResend = true;
                                      _resendCooldown = 0;
                                      _timerResetCounter =
                                          0; // Reset timer counter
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
                              TextButton(
                                onPressed: () =>
                                    Get.toNamed('/forgot-password'),
                                child: Text(
                                  'Forgot Password?',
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
                                      errorText: _otpError,
                                      onChanged: (_) {
                                        if (_otpError != null ||
                                            _authInlineError != null) {
                                          setState(() {
                                            _otpError = null;
                                            _authInlineError = null;
                                          });
                                        }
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
                                            if (_isLoading || !_canResend) {
                                              return;
                                            }

                                            // Validate email first
                                            if (emailController.text
                                                .trim()
                                                .isEmpty) {
                                              setState(
                                                () => _emailError =
                                                    'Please enter your email first.',
                                              );
                                              return;
                                            } else {
                                              setState(
                                                () => _emailError = null,
                                              );
                                            }

                                            setState(() {
                                              _isLoading = true;
                                            });

                                            try {
                                              await _authService
                                                  .requestEmailOtp(
                                                    email: emailController.text
                                                        .trim(),
                                                  );

                                              // Only start timer and cooldown on successful OTP sending
                                              print(
                                                'LoginScreen: Initial OTP sent successfully, incrementing _timerResetCounter from $_timerResetCounter',
                                              );
                                              setState(() {
                                                _otpSent = true;
                                                _timerResetCounter++; // Force new timer instance for initial OTP
                                              });
                                              print(
                                                'LoginScreen: _timerResetCounter incremented to $_timerResetCounter for initial OTP',
                                              );
                                              _startResendCooldown();
                                            } on FirebaseFunctionsException catch (
                                              e
                                            ) {
                                              setState(
                                                () => _emailError =
                                                    e.message ??
                                                    'Unable to send OTP.',
                                              );
                                            } catch (e) {
                                              // Don't set _otpSent to true if there was an error
                                              // Don't start resend cooldown if there was an error
                                              print('Error sending OTP: $e');
                                              setState(
                                                () => _emailError =
                                                    'Failed to send code. Please try again.',
                                              );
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
                                    if (!_canResend) {
                                      ToastService.showWarning(
                                        'Please wait before resending.',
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
                                        print(
                                          'LoginScreen: OTP resend successful, incrementing _timerResetCounter from $_timerResetCounter',
                                        );
                                        setState(() {
                                          _timerResetCounter++; // Force new timer instance
                                        });
                                        print(
                                          'LoginScreen: _timerResetCounter incremented to $_timerResetCounter',
                                        );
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

                          // Referral Code Section for OTP sign-in
                          const SizedBox(height: 15),
                          Row(
                            children: [
                              Icon(
                                Icons.card_giftcard,
                                color: accent,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Have a referral code?',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,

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
                                  ).copyWith(inherit: false),
                                ),
                              ),
                            ],
                          ),

                          if (showReferralField) ...[
                            const SizedBox(height: 15),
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
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Builder(
                              builder: (context) {
                                final referralCode = referralCodeController.text
                                    .trim();
                                if (referralCode.isNotEmpty &&
                                    referralCode.length == 8) {
                                  return Row(
                                    children: [
                                      Icon(
                                        _referralController
                                                    .codeValidationResult
                                                    .value?['valid'] ==
                                                true
                                            ? Icons.check_circle
                                            : Icons.error,
                                        color:
                                            _referralController
                                                    .codeValidationResult
                                                    .value?['valid'] ==
                                                true
                                            ? Colors.green
                                            : Colors.red,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _referralController
                                                      .codeValidationResult
                                                      .value?['valid'] ==
                                                  true
                                              ? 'Valid referral code'
                                              : 'Invalid referral code',
                                          style: TextStyle(
                                            color:
                                                _referralController
                                                        .codeValidationResult
                                                        .value?['valid'] ==
                                                    true
                                                ? Colors.green
                                                : Colors.red,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                          ],
                        ],
                        // Navigation button for OTP mode
                        if (useOtp) ...[
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                setState(() {
                                  useOtp = !useOtp;
                                  // Reset OTP state when switching to password mode
                                  _otpSent = false;
                                  _canResend = true;
                                  _resendCooldown = 0;
                                  _timerResetCounter = 0; // Reset timer counter
                                });
                              },
                              child: Text(
                                'Use password instead',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ).copyWith(inherit: false),
                              ),
                            ),
                          ),
                        ],
                        if (_authInlineError != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.error.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Theme.of(
                                  context,
                                ).colorScheme.error.withOpacity(0.35),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: RichText(
                                    text: TextSpan(
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.error,
                                      ),
                                      children: [
                                        ..._buildSupportInlineSpans(
                                          context,
                                          _authInlineError!,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 15),
                        SizedBox(
                          width: double.infinity,
                          child: CustomButton(
                            key: const Key('login_signin_button'),
                            text: _isLoading
                                ? (useOtp ? 'Verifying...' : 'Signing in...')
                                : (useOtp ? 'Sign in with OTP' : 'Sign in'),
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
                                        await _handleOtpSignIn();
                                      } else {
                                        await _handleEmailSignIn();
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
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
                  Container(
                    padding: Responsive.responsiveVerticalPadding(context),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don't have an account?",
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            if (widget.isDialog) {
                              widget.onSwitchToRegister?.call();
                            } else {
                              Get.offNamed(AppRoutes.register);
                            }
                          },
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              horizontal: Responsive.responsiveSpacing(context),
                              vertical:
                                  Responsive.responsiveSpacing(context) * 0.5,
                            ),
                          ),
                          child: Text(
                            'Sign up',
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
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showGoogleSignInDialog() {
    // Login should not ask for age/referral again; proceed directly.
    _handleGoogleSignIn();
  }

  void _validateReferralCode(String code) async {
    if (code.length == 8) {
      try {
        await _referralController.validateInviteCodeForSignup(code);
      } catch (e) {
        print('Referral validation error: $e');
        // Don't show error to user, just log it
      }
    }
  }

  void _applyBlockedInlineErrorIfPresent() {
    if (!mounted) return;
    final blockedMessage = _authService.blockedAccountMessage.value;
    if (blockedMessage != null && blockedMessage.trim().isNotEmpty) {
      setState(() {
        _authInlineError = blockedMessage;
      });
    }
  }

  void _navigateToRestrictionScreenIfPresent() {
    if (!mounted) return;
    final details = _authService.blockedAccountDetails.value;
    if (details == null) {
      _applyBlockedInlineErrorIfPresent();
      return;
    }

    if (widget.isDialog) {
      Navigator.of(context).pop();
    }

    Get.offAllNamed(AppRoutes.accountRestriction);
  }

  Future<void> _openSupportEmail() async {
    final emailUri = Uri(
      scheme: 'mailto',
      path: 'gospeedhub@gmail.com',
      query: 'subject=Account Access Support',
    );
    final launched = await launchUrl(emailUri);
    if (!launched) {
      ToastService.showError('Could not open email app.');
    }
  }

  List<InlineSpan> _buildSupportInlineSpans(
    BuildContext context,
    String message,
  ) {
    const supportEmail = 'gospeedhub@gmail.com';
    final index = message.indexOf(supportEmail);
    if (index < 0) {
      return [TextSpan(text: message)];
    }

    final before = message.substring(0, index);
    final after = message.substring(index + supportEmail.length);

    return [
      TextSpan(text: before),
      TextSpan(
        text: supportEmail,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.error,
          decoration: TextDecoration.underline,
        ),
        recognizer: TapGestureRecognizer()..onTap = _openSupportEmail,
      ),
      TextSpan(text: after),
    ];
  }

  Future<void> _handleEmailSignIn() async {
    bool hasError = false;

    // Clear previous errors
    setState(() {
      _emailError = null;
      _passwordError = null;
      _authInlineError = null;
    });

    if (emailController.text.trim().isEmpty) {
      setState(() => _emailError = 'Please enter your email');
      hasError = true;
    }

    if (passwordController.text.isEmpty) {
      setState(() => _passwordError = 'Please enter your password');
      hasError = true;
    }

    if (hasError) return;

    print('LoginScreen: Starting email sign in...'); // Debug print

    try {
      final result = await _authService.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
      if (!mounted) return;

      print(
        'LoginScreen: Sign in result: ${result?.user?.email}',
      ); // Debug print

      // Clear pending invite code upon successful login
      if (result != null) {
        Get.find<DeepLinkService>().consumePendingInviteCode();
      } else {
        _navigateToRestrictionScreenIfPresent();
      }
      print('LoginScreen: Current route: ${Get.currentRoute}'); // Debug print

      // Navigation is handled automatically by AuthWrapper listening to user state changes
      // But only if we're on the /auth route
      if (Get.currentRoute == AppRoutes.auth) {
        print(
          'LoginScreen: On /auth route, AuthWrapper should handle navigation',
        ); // Debug print
      } else {
        print(
          'LoginScreen: NOT on /auth route, manual navigation needed',
        ); // Debug print
        if (result != null) {
          Get.offAllNamed(AppRoutes.auth);
        }
      }
    } on FirebaseAuthException catch (e) {
      print('LoginScreen: Auth error: ${e.code}');
      if (!mounted) return;
      if (e.code == 'account-banned' || e.code == 'account-suspended') {
        _navigateToRestrictionScreenIfPresent();
        return;
      }
      setState(() {
        switch (e.code) {
          case 'user-not-found':
          case 'invalid-email':
          case 'user-disabled':
            _emailError = _getErrorMessage(e.code);
            break;
          case 'wrong-password':
            _passwordError = _getErrorMessage(e.code);
            break;
          default:
            _emailError = _getErrorMessage(e.code); // Default to email field
            // Or show toast for complex global errors
            if (e.code == 'too-many-requests') {
              ToastService.showError(
                'Too many attempts. Please try again later.',
              );
            }
        }
      });
    } catch (e) {
      print('LoginScreen: Unexpected error: $e');
      ToastService.showError('An unexpected error occurred. Please try again.');
    }
  }

  String _getErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No user found for that email.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'invalid-email':
        return 'Please provide a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      default:
        return 'An error occurred. Please check your credentials.';
    }
  }

  /// Handles the complete Google Sign-In authentication flow.
  ///
  /// This method performs the following operations:
  /// 1. Validates age requirement (18+ years)
  /// 2. Sets loading state for UI feedback
  /// 3. Validates referral code if provided
  /// 4. Calls AuthService to perform Google authentication
  /// 5. Handles success and error scenarios
  /// 6. Provides comprehensive error handling and user feedback
  ///
  /// The method includes performance timing measurements and detailed logging
  /// the authentication process
  Future<void> _handleGoogleSignIn() async {
    print('[INFO] [LoginScreen] Starting Google Sign-In handler...');

    // Set loading state to show spinner on Google button
    setState(() {
      _isGoogleSignInLoading = true;
      _authInlineError = null;
    });

    try {
      final referralCode = referralCodeController.text.trim().toUpperCase();
      print(
        '[INFO] [LoginScreen] Referral code: ${referralCode.isEmpty ? "None" : referralCode}',
      );

      // Validate referral code if provided
      if (referralCode.isNotEmpty) {
        if (referralCode.length != 8) {
          ToastService.showError('Referral code must be 8 characters long.');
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
            return;
          }
        } catch (e) {
          print('Referral code validation error: $e');
          ToastService.showError(
            'Failed to validate referral code. Please try again.',
          );
          return;
        }
      }

      print('[INFO] [LoginScreen] Calling AuthService.signInWithGoogle()...');
      final authServiceStopwatch = Stopwatch()..start();

      // Pre-sign-in cleanup: MUST be navigate: false to stay on this screen
      await _authService.signOut(navigate: false);

      // Sign in with Google
      final result = await _authService.signInWithGoogle();

      final authServiceTime = authServiceStopwatch.elapsedMilliseconds;
      print(
        '[TIMING] [LoginScreen] AuthService.signInWithGoogle() completed in ${authServiceTime}ms',
      );

      if (result != null) {
        print(
          '[SUCCESS] [LoginScreen] Google Sign-In successful, processing result...',
        );
        final isNewUser = result.additionalUserInfo?.isNewUser ?? false;

        if (isNewUser) {
          print(
            '[INFO] [LoginScreen] New Google user — server registration before tutorial',
          );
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
          // EXISTING USER: Only fetch referral stats, don't register
          try {
            await _referralController.loadReferralStats();
            print(
              'Google sign-in: Existing user signed in, referral stats loaded',
            );
          } catch (e) {
            print('Error loading referral stats for existing user: $e');
          }

          // Clear pending invite code upon successful Google login for existing user
          Get.find<DeepLinkService>().consumePendingInviteCode();

          Get.offAllNamed(AppRoutes.auth);
        }
      } else {
        // Sign-in cancelled or failed
        _navigateToRestrictionScreenIfPresent();
      }
    } catch (e) {
      print('Google Sign-in error: $e');
      _navigateToRestrictionScreenIfPresent();
    } finally {
      // Reset loading state
      if (mounted) {
        setState(() {
          _isGoogleSignInLoading = false;
        });
      }
    }
  }

  /// Handles the Apple Sign-In authentication flow.
  Future<void> _handleAppleSignIn() async {
    print('[INFO] [LoginScreen] Starting Apple Sign-In handler...');

    setState(() {
      _isAppleSignInLoading = true;
      _authInlineError = null;
    });

    try {
      final referralCode = referralCodeController.text.trim().toUpperCase();
      print(
        '[INFO] [LoginScreen] Referral code: ${referralCode.isEmpty ? "None" : referralCode}',
      );

      // Validate referral code if provided
      if (referralCode.isNotEmpty) {
        if (referralCode.length != 8) {
          ToastService.showError('Referral code must be 8 characters long.');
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
            return;
          }
        } catch (e) {
          print('Referral code validation error: $e');
          ToastService.showError(
            'Failed to validate referral code. Please try again.',
          );
          return;
        }
      }

      print('[INFO] [LoginScreen] Calling AuthService.signInWithApple()...');
      final authServiceStopwatch = Stopwatch()..start();

      // Pre-sign-in cleanup: MUST be navigate: false to stay on this screen
      await _authService.signOut(navigate: false);

      // Sign in with Apple
      final result = await _authService.signInWithApple();

      final authServiceTime = authServiceStopwatch.elapsedMilliseconds;
      print(
        '[TIMING] [LoginScreen] AuthService.signInWithApple() completed in ${authServiceTime}ms',
      );

      if (result != null) {
        final isNewUser = result.additionalUserInfo?.isNewUser ?? false;

        if (isNewUser) {
          // Delete temporary auth user from Firebase database
          try {
            if (result.user != null) {
              await result.user!.delete();
            }
          } catch (e) {
            print('Error deleting temporary auth user: $e');
          }

          await _authService.signOut(navigate: false);

          ToastService.showError('No account found for this Apple ID. Please sign up first.');
          return;
        }

        // EXISTING USER: Only fetch referral stats
        try {
          await _referralController.loadReferralStats();
        } catch (e) {
          print('Error loading referral stats: $e');
        }

        // Clear pending invite code upon successful Apple login
        Get.find<DeepLinkService>().consumePendingInviteCode();

        // Wait for token to propagate before navigating
        // This prevents the "Partial Login" / "Permission Denied" errors on rapid sign-in
        await Future.delayed(const Duration(milliseconds: 300));

        // Navigate to main app
        print('[INFO] [LoginScreen] Navigating to Home after stable Apple Sign-In...');
        Get.offAllNamed(AppRoutes.auth);
      } else {
        // Sign-in cancelled or failed
        _navigateToRestrictionScreenIfPresent();
      }
    } catch (e, stack) {
      print('[ERROR] [LoginScreen] Apple Sign-In handler error: $e');
      print('Stack trace: $stack');

      // Detailed error handling for the user
      String errorMsg = 'Apple Sign-In failed. Please try again.';
      if (e.toString().contains('canceled')) {
        return; // User cancelled, no need for toast
      }

      ToastService.showError(errorMsg);
    } finally {
      if (mounted) {
        setState(() {
          _isAppleSignInLoading = false;
        });
      }
    }
  }

  Future<void> _handleOtpSignIn() async {
    final email = emailController.text.trim();
    final code = otpController.text.trim();
    final referralCode = referralCodeController.text.trim().toUpperCase();
    bool hasError = false;

    // Clear previous errors
    setState(() {
      _emailError = null;
      _otpError = null;
      _authInlineError = null;
    });

    // Enhanced validation
    if (email.isEmpty) {
      setState(() => _emailError = 'Please enter your email');
      hasError = true;
    }

    if (code.isEmpty) {
      setState(() => _otpError = 'Please enter the code');
      hasError = true;
    } else if (code.length != 6) {
      setState(() => _otpError = 'Code must be 6 digits');
      hasError = true;
    } else if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      setState(() => _otpError = 'Numbers only');
      hasError = true;
    }

    if (hasError) return;

    // Validate referral code if provided
    if (referralCode.isNotEmpty) {
      if (referralCode.length != 8) {
        ToastService.showError('Referral code must be 8 characters long.');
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
          return;
        }
        print(
          'LoginScreen: Referral code validated successfully: $referralCode',
        ); // Debug print
      } catch (e) {
        print('LoginScreen: Referral code validation error: $e'); // Debug print
        ToastService.showError(
          'Failed to validate referral code. Please try again.',
        );
        return;
      }
    }

    print(
      'LoginScreen: Starting OTP sign in for email: $email, referralCode: $referralCode',
    ); // Debug print

    try {
      final result = await _authService.verifyEmailOtp(
        email: email,
        code: code,
        referralCode: referralCode.isNotEmpty ? referralCode : null,
        isSignUp: false, // This is sign-in, not sign-up
      );
      if (!mounted) return;

      if (result != null) {
        print(
          'LoginScreen: OTP sign in successful for: ${result.user?.email}',
        ); // Debug print

        // Check if this is a new user or existing user by checking if account exists
        final isNewUser = result.additionalUserInfo?.isNewUser ?? false;

        if (isNewUser) {
          // NEW USER: Register in referral system
          try {
            final referralSuccess = await _referralController
                .registerWithReferral(
                  displayName: result.user?.displayName ?? (result.user?.email != null ? result.user!.email!.split('@')[0] : ''),
                  referralCode: referralCode.isNotEmpty ? referralCode : null,
                );

            if (referralSuccess) {
              // Registration successful! Clear pending invite code.
              Get.find<DeepLinkService>().consumePendingInviteCode();

              if (referralCode.isNotEmpty) {
                // ToastService.showSuccess('Account created successfully with referral bonus!');
              } else {
                // ToastService.showSuccess('Account created successfully! You are now registered in the referral system.');
              }
              print(
                'LoginScreen: Referral registration successful for new user',
              ); // Debug print
            } else {
              ToastService.showInfo(
                'Your account was created but there was an issue with the referral system. You can still use the app normally.',
              );
              print(
                'LoginScreen: Referral registration failed for new user',
              ); // Debug print
            }
          } catch (e) {
            print(
              'LoginScreen: Referral registration error for new user: $e',
            ); // Debug print
            ToastService.showInfo(
              'Your account was created but there was an issue with the referral system. You can still use the app normally.',
            );
          }
        } else {
          // EXISTING USER: Only fetch referral stats, don't register
          try {
            await _referralController.loadReferralStats();
            // ToastService.showSuccess('Signed in successfully with OTP!');
            print(
              'LoginScreen: Existing user signed in with OTP, referral stats loaded',
            );
          } catch (e) {
            print(
              'LoginScreen: Error loading referral stats for existing user: $e',
            );
            // ToastService.showSuccess('Signed in successfully with OTP!');
          }

          // Clear pending invite code upon successful OTP login for existing user
          Get.find<DeepLinkService>().consumePendingInviteCode();
        }

        // Navigation is handled automatically by AuthWrapper listening to user state changes
        // But only if we're on the /auth route
        if (Get.currentRoute == AppRoutes.auth) {
          print(
            'LoginScreen: On /auth route, AuthWrapper should handle navigation',
          ); // Debug print
        } else {
          print(
            'LoginScreen: NOT on /auth route, manual navigation needed',
          ); // Debug print
          // If we're not on /auth route, manually navigate to main (not /home)
          // to ensure bottom navigation bar is visible
          Get.offAllNamed(AppRoutes.auth);
        }
      } else {
        print(
          'LoginScreen: OTP sign in failed - no result returned',
        ); // Debug print
        _navigateToRestrictionScreenIfPresent();
        final blockedMessage = _authService.blockedAccountMessage.value;
        if (blockedMessage == null || blockedMessage.trim().isEmpty) {
          ToastService.showError(
            'Sign in failed. Please check your code and try again.',
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'account-banned' || e.code == 'account-suspended') {
        if (!mounted) return;
        _navigateToRestrictionScreenIfPresent();
      } else {
        ToastService.showError('Sign in failed. Please try again.');
      }
    } on FirebaseFunctionsException catch (e) {
      print('LoginScreen: Firestore/Function error: ${e.code} - ${e.message}');
      if (!mounted) return;
      setState(() {
        // Map common errors to fields
        if (e.code == 'invalid-argument' ||
            e.message?.contains('code') == true) {
          _otpError = e.message ?? 'Invalid verification code.';
        } else if (e.message?.contains('email') == true) {
          _emailError = e.message ?? 'Invalid email address.';
        } else {
          // General error fallbacks to toast if it doesn't fit a field perfectly,
          // or assign to OTP field as it's the final step
          _otpError = e.message ?? 'Authentication failed.';
        }
      });
    } catch (e, stack) {
      print('[ERROR] [LoginScreen] OTP sign-in unexpected error: $e');
      print('Stack trace: $stack');
      ToastService.showError('Sign in failed. Please try again.');
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    otpController.dispose();
    referralCodeController.dispose();
    displayNameController.dispose();
    super.dispose();
  }
}

// Social Sign-in Dialog Widget "used in registration sreen"

class SocialSignInDialog extends StatefulWidget {
  final bool isSignUpFlow;
  final bool initialIs18;
  final bool initialShowReferralField;
  final String? initialInviteCode;
  final String providerName;
  final TextEditingController referralCodeController;
  final ReferralController referralController;
  final Color accent;
  final Function(bool, bool) onContinue;

  const SocialSignInDialog({
    super.key,
    required this.isSignUpFlow,
    required this.initialIs18,
    required this.initialShowReferralField,
    this.initialInviteCode,
    required this.providerName,
    required this.referralCodeController,
    required this.referralController,
    required this.accent,
    required this.onContinue,
  });

  @override
  State<SocialSignInDialog> createState() => _SocialSignInDialogState();
}

class _SocialSignInDialogState extends State<SocialSignInDialog> {
  late bool is18;
  late bool showReferralField;
  bool _isReferralCodeValid = false;
  String _validatedReferralCode = '';

  @override
  void initState() {
    super.initState();
    is18 = widget.initialIs18;
    showReferralField = widget.initialShowReferralField;

    // Clear any previous validation results to ensure clean state
    try {
      widget.referralController.clearValidationResult();
    } catch (e) {
      print('Error clearing validation result on dialog init: $e');
    }

    // Auto-fill referral code if provided from deep link
    if (widget.initialInviteCode != null &&
        widget.initialInviteCode!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            showReferralField = true;
            widget.referralCodeController.text = widget.initialInviteCode!
                .toUpperCase();
          });
          _validateReferralCode(widget.initialInviteCode!.toUpperCase());
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header with X button
          Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 20.0, 20.0, 0.0),
            child: Row(
              children: [
                const Spacer(),

                IconButton(
                  onPressed: () {
                    // Clear validation result before closing
                    try {
                      widget.referralController.clearValidationResult();
                    } catch (e) {
                      print(
                        'Error clearing validation result on modal close: $e',
                      );
                    }
                    Navigator.of(context).pop();
                  },
                  icon: Icon(
                    Icons.close,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  iconSize: 28,
                ),
              ],
            ),
          ),

          // Title and description
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Column(
              children: [
                Text(
                  'Complete Your Profile',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 24,
                      tablet: 26,
                      desktop: 28,
                    ),
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: Responsive.responsiveSpacing(context)),
                Text(
                  widget.isSignUpFlow
                      ? 'To finish creating your account with ${widget.providerName}, please provide the following information:'
                      : 'To continue signing in with ${widget.providerName}, please confirm the following:',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 16,
                      tablet: 17,
                      desktop: 18,
                    ),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Content
          Flexible(
            child: SingleChildScrollView(
              padding: Responsive.responsiveHorizontalPadding(context),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isMobile(context)
                      ? double.infinity
                      : Responsive.isTablet(context)
                      ? 500
                      : 450,
                ),
                child: Column(
                  children: [
                    // Age verification
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      child: Row(
                        children: [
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
                                color: Theme.of(context).colorScheme.onSurface,
                              ).copyWith(inherit: false),
                            ),
                          ),
                          Checkbox(
                            value: is18,
                            onChanged: (val) {
                              setState(() {
                                is18 = val ?? false;
                              });
                            },
                            activeColor: Colors.green,
                            checkColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    if (widget.isSignUpFlow) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.card_giftcard,
                                  color: widget.accent,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Have a referral code?',
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 16,
                                        tablet: 17,
                                        desktop: 18,
                                      ),
                                      fontWeight: FontWeight.w600,
                                      color: widget.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () {
                                  setState(() {
                                    showReferralField = !showReferralField;
                                  });

                                  if (showReferralField) {
                                    try {
                                      widget.referralController
                                          .clearValidationResult();
                                    } catch (e) {
                                      print(
                                        'Error clearing validation result: $e',
                                      );
                                    }
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: showReferralField
                                      ? Theme.of(
                                          context,
                                        ).colorScheme.surfaceVariant
                                      : widget.accent,
                                  foregroundColor: showReferralField
                                      ? Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant
                                      : Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(
                                  showReferralField
                                      ? 'Hide Code'
                                      : 'Enter Code',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ).copyWith(inherit: false),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (showReferralField) ...[
                        const SizedBox(height: 16),
                        Container(
                          decoration: BoxDecoration(
                            color: widget.accent.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: widget.accent.withOpacity(0.2),
                            ),
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.redeem,
                                    color: widget.accent,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Referral Code',
                                    style: TextStyle(
                                      color: widget.accent,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: CustomTextField(
                                      controller: widget.referralCodeController,
                                      label:
                                          'Enter 8-character code (Optional)',
                                      icon: Icons.code,
                                      keyboardType: TextInputType.text,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      maxLength: 8,
                                      onChanged: (value) {
                                        if (value.length == 8) {
                                          _validateReferralCode(value);
                                        } else {
                                          try {
                                            widget.referralController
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
                                  // Show validation status based on local state
                                  if (widget
                                      .referralController
                                      .isValidatingCode
                                      .value)
                                    const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  else if (_isReferralCodeValid)
                                    Icon(
                                      Icons.check_circle,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      size: 24,
                                    )
                                  else if (_validatedReferralCode.isEmpty &&
                                      widget
                                          .referralCodeController
                                          .text
                                          .isNotEmpty)
                                    Icon(
                                      Icons.error,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.error,
                                      size: 24,
                                    )
                                  else
                                    const SizedBox(width: 24),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Show referrer info when code is valid
                        if (_isReferralCodeValid) ...[
                          Obx(() {
                            try {
                              final result = widget
                                  .referralController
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
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary.withOpacity(0.3),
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
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Invited by ${referrer['displayName']}',
                                          style: TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primary,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.verified,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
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
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Bottom continue button
          SafeArea(
            top: false,
            child: Padding(
              padding: Responsive.responsivePadding(
                context,
              ).copyWith(bottom: Responsive.isMobile(context) ? 32.0 : 40.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isMobile(context)
                      ? double.infinity
                      : Responsive.isTablet(context)
                      ? 500
                      : 450,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: !is18
                        ? null
                        : () {
                            // Clear validation result before closing
                            try {
                              widget.referralController.clearValidationResult();
                            } catch (e) {
                              print(
                                'Error clearing validation result on modal close: $e',
                              );
                            }

                            Navigator.of(context).pop();

                            // Pass the validated referral code to the main screen
                            if (showReferralField &&
                                _isReferralCodeValid &&
                                _validatedReferralCode.isNotEmpty) {
                              // Update the referral code controller with the validated code
                              widget.referralCodeController.text =
                                  _validatedReferralCode;
                              print(
                                'Modal: Passing validated referral code: $_validatedReferralCode',
                              );
                            }

                            widget.onContinue(is18, showReferralField);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.accent,
                      foregroundColor: Colors.white,
                      padding: Responsive.responsiveVerticalPadding(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Continue',
                      style: TextStyle(
                        inherit: false,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 16,
                          tablet: 17,
                          desktop: 18,
                        ),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _validateReferralCode(String code) async {
    if (code.length == 8) {
      try {
        print('Dialog: Validating referral code: $code');
        final isValid = await widget.referralController
            .validateInviteCodeForSignup(code);
        print('Dialog: Validation result: $isValid');

        // Store validation result locally
        setState(() {
          _isReferralCodeValid = isValid;
          _validatedReferralCode = isValid ? code.toUpperCase() : '';
        });

        print(
          'Dialog: Local validation state - Valid: $_isReferralCodeValid, Code: $_validatedReferralCode',
        );
      } catch (e) {
        print('Dialog: Referral validation error: $e');
        setState(() {
          _isReferralCodeValid = false;
          _validatedReferralCode = '';
        });
      }
    } else {
      setState(() {
        _isReferralCodeValid = false;
        _validatedReferralCode = '';
      });
    }
  }
}
