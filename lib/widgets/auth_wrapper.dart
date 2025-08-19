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
      print('AuthWrapper: User state changed - user: ${user?.email}'); // Debug print
      
      if (user != null) {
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
        // User is not signed in, show login screen
        print('AuthWrapper: No user, showing login screen'); // Debug print
        return const LoginScreen();
      }
    });
  }
}
