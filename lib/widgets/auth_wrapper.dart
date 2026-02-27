import 'package:flutter/foundation.dart'; // Add kIsWeb
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../screens/auth/login_screen.dart';
import '../screens/landing/landing_page_screen.dart'; // Add LandingPageScreen
import '../routes/app_router.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthService authService = Get.find<AuthService>();

    return Obx(() {
      final user = authService.user.value;

      final isLoggingOut = authService.isLoggingOut.value;

      print(
        'AuthWrapper: User state changed - user: ${user?.email}, isLoggingOut: $isLoggingOut',
      ); // Debug print

      if (isLoggingOut) {
        print(
          'AuthWrapper: User is logging out, showing ${kIsWeb ? 'landing page' : 'login screen'}',
        ); // Debug print
        return kIsWeb ? const LandingPageScreen() : const LoginScreen();
      }

      // Only navigate to home if user exists AND is not logging out
      if (user != null && !isLoggingOut) {
        // User is signed in, check if it's a valid session (optional check but safer)
        if (user.uid.isEmpty) {
          return kIsWeb ? const LandingPageScreen() : const LoginScreen();
        }

        print('AuthWrapper: User signed in, navigating to home'); // Debug print
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // Double check logout flag before final navigation
          if (!authService.isLoggingOut.value) {
            Get.offAllNamed(AppRoutes.home);
          }
        });
        // Return simple loading screen while navigation happens
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          body: Center(
            child: TweenAnimationBuilder<Offset>(
              duration: const Duration(milliseconds: 1500),
              tween: Tween(begin: const Offset(0, 1), end: Offset.zero),
              curve: Curves.easeOut, // smoother effect
              builder: (context, offset, child) {
                return Transform.translate(
                  offset: offset * 50, // slide distance (50px)
                  child: child,
                );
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
        // User is not signed in or is logging out, show landing page for web or login screen for mobile
        print(
          'AuthWrapper: No user or logging out, showing ${kIsWeb ? 'landing page' : 'login screen'}',
        ); // Debug print
        return kIsWeb ? const LandingPageScreen() : const LoginScreen();
      }
    });
  }
}
