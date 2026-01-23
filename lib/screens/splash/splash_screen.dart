import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../services/app_launch_service.dart';
import '../../utils/responsive.dart';
import '../../theme/theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    Future.delayed(const Duration(seconds: 3), () {
      _navigateToNextScreen();
    });
  }

  void _navigateToNextScreen() {
    try {
      final AppLaunchService appLaunchService = Get.find<AppLaunchService>();
      final String nextRoute = appLaunchService.getNextRoute();

      Get.offAllNamed(nextRoute);
    } catch (e) {
      Get.offAllNamed('/onboarding');
    }
  }

  double _maxContentWidth(BuildContext context) {
    if (Responsive.isDesktop(context)) return 1100;
    if (Responsive.isTablet(context)) return 800;
    return double.infinity; // mobile untouched
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: _maxContentWidth(context)),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: Responsive.isMobile(context) ? 0 : 24,
            ),
            child: Column(
              children: [
                const Spacer(flex: 2),

                /// ---------------- LOGO + APP NAME ----------------
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: Responsive.isMobile(context)
                          ? 100
                          : Responsive.isTablet(context)
                          ? 120
                          : 140,
                      height: Responsive.isMobile(context)
                          ? 100
                          : Responsive.isTablet(context)
                          ? 120
                          : 140,
                      decoration: const BoxDecoration(shape: BoxShape.circle),
                      child: ClipOval(
                        child: Image.asset(
                          'lib/assets/applogo/icon.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ).animate().fadeIn(),

                    const SizedBox(height: 20),

                    Text(
                      "GoSpeed Hub",
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 22,
                          tablet: 26,
                          desktop: 30,
                        ),
                        fontWeight: FontWeight.bold,
                        color: AppTheme.getPrimaryColor(context),
                      ),
                    ).animate().fadeIn(delay: 800.ms),
                  ],
                ),

                const Spacer(flex: 3),

                /// ---------------- TAGLINE ----------------
                Padding(
                  padding: EdgeInsets.only(
                    bottom: Responsive.isMobile(context)
                        ? 60
                        : Responsive.isTablet(context)
                        ? 70
                        : 80, // slightly tighter on desktop
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Pick. ",
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 20,
                            tablet: 22,
                            desktop: 24,
                          ),
                          fontWeight: FontWeight.bold,
                          color: AppTheme.accentColor,
                        ),
                      ).animate().fadeIn(delay: 1200.ms),
                      Text(
                        "Play. ",
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 20,
                            tablet: 22,
                            desktop: 24,
                          ),
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ).animate().fadeIn(delay: 1600.ms),
                      Text(
                        "Win.",
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 20,
                            tablet: 22,
                            desktop: 24,
                          ),
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ).animate().fadeIn(delay: 2000.ms),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
