import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart'; // Custom sports font
import 'package:flutter_animate/flutter_animate.dart';
import '../../services/app_launch_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    // Move to next screen after delay
    Future.delayed(const Duration(seconds: 5), () {
      _navigateToNextScreen();
    });
  }

  void _navigateToNextScreen() {
    try {
      final AppLaunchService appLaunchService = Get.find<AppLaunchService>();
      final String nextRoute = appLaunchService.getNextRoute();

      print('Splash Screen - Navigating to: $nextRoute');
      print('First Launch: ${appLaunchService.isFirstLaunch.value}');
      print(
        'Onboarding Completed: ${appLaunchService.hasCompletedOnboarding.value}',
      );

      Get.offAllNamed(nextRoute);
    } catch (e) {
      print('Error getting next route, defaulting to onboarding: $e');
      // Fallback to onboarding if service not available
      Get.offAllNamed('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF001F65), // dark navy blue
              Color(0xFF6895FD), // bright sky blue
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          children: [
            // Spacer to push content to center
            const Spacer(),

            // Centered Logo and App Name
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo Animation
                Image.asset(
                  'lib/assets/applogo/foreground.png',
                  height: 180,
                ).animate().fadeIn(),

                const SizedBox(height: 20),

                // App Name
                Text(
                  "Fantasy League",
                  style: GoogleFonts.poppins(
                    textStyle: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ).animate().fadeIn(delay: 800.ms),
              ],
            ),

            // Spacer to push tagline to bottom
            const Spacer(),

            // Tagline at bottom (Pick. Play. Win.)
            Padding(
              padding: const EdgeInsets.only(bottom: 60),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "Pick. ",
                    style: GoogleFonts.poppins(
                      textStyle: const TextStyle(
                        color: Color(0xFFEE3042),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ).animate().fadeIn(delay: 1200.ms),
                  Text(
                    "Play. ",
                    style: GoogleFonts.poppins(
                      textStyle: const TextStyle(
                        color: Colors.black,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ).animate().fadeIn(delay: 1600.ms),
                  Text(
                    "Win.",
                    style: GoogleFonts.poppins(
                      textStyle: const TextStyle(
                        color: Colors.yellowAccent,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ).animate().fadeIn(delay: 2000.ms),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
