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
import '../screens/auth/account_restriction_screen.dart';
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
      final gate = authService.firestoreUserGate.value;
      final blockedDetails = authService.blockedAccountDetails.value;

      print(
        'AuthWrapper: User state changed - user: ${user?.email}, isLoggingOut: $isLoggingOut',
      );

      if (isLoggingOut) {
        return kIsWeb ? const LandingPageScreen() : const LoginScreen();
      }

      if (blockedDetails != null) {
        return AccountRestrictionScreen(
          details: blockedDetails,
          onBackToLogin: () {
            authService.clearBlockedAccountPresentation();
          },
        );
      }

      Widget loadingScaffold(String message) {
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
                message,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        );
      }

      // Authenticated: route using Firestore profile + onboardingCompleted
      if (user != null && !isLoggingOut) {
        if (user.uid.isEmpty) {
          return kIsWeb ? const LandingPageScreen() : const LoginScreen();
        }

        if (gate.isLoading) {
          return loadingScaffold('Loading your profile...');
        }

        if (!gate.hasReferralProfile) {
          return loadingScaffold('Completing account setup...');
        }

        if (gate.shouldShowOnboarding) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (authService.isLoggingOut.value) return;
            if (Get.currentRoute == AppRoutes.tutorialOnboarding) return;
            Get.offAllNamed(
              AppRoutes.tutorialOnboarding,
              arguments: {
                'preventBack': true,
                'title': 'Watch Tutorial Video',
                'description':
                    'This video shows how to use GoSpeed Hub. We require it so every manager starts on the same page.',
                'onVideoCompleted': () async {
                  await authService.completeOnboardingAndGoHome();
                },
              },
            );
          });
          return loadingScaffold('Preparing tutorial...');
        }

        print('AuthWrapper: User signed in, navigating to home');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!authService.isLoggingOut.value &&
              Get.currentRoute != AppRoutes.home) {
            Get.offAllNamed(AppRoutes.home);
          }
        });
        return loadingScaffold('Setting up your experience...');
      } else {
        // Unauthenticated state - Decide which screen to show

        // Priority 1: Deep Link Navigation (only if onboarding is complete)
        final hasCode = deepLinkService.pendingInviteCode.value != null;
        final onboardingComplete =
            !appLaunchService.isFirstLaunch.value &&
            appLaunchService.hasCompletedOnboarding.value;

        if (hasCode && onboardingComplete && !kIsWeb) {
          print(
            'AuthWrapper: Pending invite code detected and onboarding complete, showing RegisterScreen',
          );
          return const RegisterScreen();
        }

        // Default: Show Login or Landing
        return kIsWeb ? const LandingPageScreen() : const LoginScreen();
      }
    });
  }
}
