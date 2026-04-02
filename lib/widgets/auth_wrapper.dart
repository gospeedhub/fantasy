import 'package:flutter/foundation.dart'; // Add kIsWeb
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/deep_link_service.dart';
import '../services/app_launch_service.dart';
import '../routes/app_router.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/landing/landing_page_screen.dart';


class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthService authService = Get.find<AuthService>();
    final DeepLinkService deepLinkService = Get.find<DeepLinkService>();
    final AppLaunchService appLaunchService = Get.find<AppLaunchService>();

    return Obx(() {
      final user = authService.user.value;
      final isLoggingOut = authService.isLoggingOut.value;
      final isRegistrationInProgress =
          authService.isRegistrationInProgress.value;

      print(
        'AuthWrapper: User state changed - user: ${user?.email}, isLoggingOut: $isLoggingOut, isRegistrationInProgress: $isRegistrationInProgress',
      );

      if (isLoggingOut) {
        return kIsWeb ? const LandingPageScreen() : const LoginScreen();
      }

      // Only navigate to home if user exists AND is not logging out AND registration is not in progress
      if (user != null && !isLoggingOut && !isRegistrationInProgress) {
        if (user.uid.isEmpty) {
          return kIsWeb ? const LandingPageScreen() : const LoginScreen();
        }

        print('AuthWrapper: User signed in, navigating to home');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!authService.isLoggingOut.value) {
            Get.offAllNamed(AppRoutes.home);
          }
        });

        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          body: Center(
            child: TweenAnimationBuilder<Offset>(
              duration: const Duration(milliseconds: 1500),
              tween: Tween(begin: const Offset(0, 1), end: Offset.zero),
              curve: Curves.easeOut,
              builder: (context, offset, child) {
                return Transform.translate(offset: offset * 50, child: child);
              },
              child: Text(
                'Setting up your experience...',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        );
      } else {
        // Unauthenticated state - Decide which screen to show
        
        // Priority 1: Deep Link Navigation (only if onboarding is complete)
        final hasCode = deepLinkService.pendingInviteCode.value != null;
        final onboardingComplete = !appLaunchService.isFirstLaunch.value && 
                                  appLaunchService.hasCompletedOnboarding.value;

        if (hasCode && onboardingComplete && !kIsWeb) {
          print('AuthWrapper: Pending invite code detected and onboarding complete, showing RegisterScreen');
          return const RegisterScreen();
        }

        // Default: Show Login or Landing
        return kIsWeb ? const LandingPageScreen() : const LoginScreen();
      }
    });
  }
}
