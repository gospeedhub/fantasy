import 'package:flutter/material.dart';
import 'package:get/get.dart';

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
      
      print('AuthWrapper: User state changed - user: ${user?.email}, isLoggingOut: $isLoggingOut'); // Debug print
      
      // If user is logging out, show login screen and stay there
      if (isLoggingOut) {
        print('AuthWrapper: User is logging out, showing login screen'); // Debug print
        return const LoginScreen();
      }
      
      // Only navigate to home if user exists AND is not logging out
      if (user != null && !isLoggingOut) {
        // User is signed in, navigate to home screen first
        print('AuthWrapper: User signed in, navigating to home'); // Debug print
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.offAllNamed('/home');
        });
        // Return loading indicator while navigation happens
        return const Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        );
      } else {
        // User is not signed in or is logging out, show login screen
        print('AuthWrapper: No user or logging out, showing login screen'); // Debug print
        return const LoginScreen();
      }
    });
  }
}
