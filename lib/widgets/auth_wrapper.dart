import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../screens/auth/login_screen.dart';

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

      // If user is logging out, show login screen and stay there
      if (isLoggingOut) {
        print(
          'AuthWrapper: User is logging out, showing login screen',
        ); // Debug print
        return const LoginScreen();
      }

      // Only navigate to home if user exists AND is not logging out
      if (user != null && !isLoggingOut) {
        // User is signed in, navigate to main screen first
        print('AuthWrapper: User signed in, navigating to main'); // Debug print
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.offAllNamed('/main');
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
        // User is not signed in or is logging out, show login screen
        print(
          'AuthWrapper: No user or logging out, showing login screen',
        ); // Debug print
        return const LoginScreen();
      }
    });
  }
}
