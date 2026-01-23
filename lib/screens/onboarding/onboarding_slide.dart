import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import '../../theme/theme.dart';

class OnboardingSlide extends StatelessWidget {
  final String title;
  final String desc;
  final String lottieAsset;

  const OnboardingSlide({
    super.key,
    required this.title,
    required this.desc,
    required this.lottieAsset,
  });

  double _contentMaxWidth(BuildContext context) {
    if (Responsive.isDesktop(context)) return 600; // center 50%
    if (Responsive.isTablet(context)) return 520;
    return double.infinity;
  }

  double _animationSize(BuildContext context) {
    if (Responsive.isDesktop(context)) return 280;
    if (Responsive.isTablet(context)) return 300;
    return 260;
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    // Ensure image doesn't take more than 35% of screen height to leave room for text
    final double maxSize = _animationSize(context);
    final double responsiveSize = maxSize > screenHeight * 0.35
        ? screenHeight * 0.35
        : maxSize;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _contentMaxWidth(context)),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.isMobile(context) ? 24 : 0,
            vertical: Responsive.isMobile(context) ? 16 : 0,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize:
                MainAxisSize.min, // Important for centering within ScrollView
            children: [
              /// ---------------- ANIMATION ----------------
              Container(
                width: responsiveSize,
                height: responsiveSize,
                decoration: BoxDecoration(
                  color: AppTheme.accentColor.withOpacity(0.05),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.accentColor.withOpacity(0.1),
                    width: 1,
                  ),
                ),
                padding: EdgeInsets.all(
                  responsiveSize * 0.08,
                ), // Responsive padding
                child: Lottie.asset(
                  lottieAsset,
                  fit: BoxFit.contain,
                  repeat: true,
                  animate: true,
                  errorBuilder: (context, error, stackTrace) {
                    return Icon(
                      Icons.sports_soccer,
                      size: responsiveSize * 0.4,
                      color: AppTheme.accentColor,
                    );
                  },
                ),
              ),

              SizedBox(
                height: screenHeight > 600 ? 32 : 16,
              ), // Responsive spacing
              /// ---------------- TITLE ----------------
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 24, // Slight reduction
                    tablet: 26, // Reduced from 28 for better fit
                    desktop: 28, // Reduced from 30
                  ),
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                  height: 1.25,
                ),
              ),

              const SizedBox(height: 12), // Reduced from 16
              /// ---------------- DESCRIPTION ----------------
              Text(
                desc,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 15,
                    tablet: 14,
                    desktop: 14,
                  ),
                  fontWeight: FontWeight.w400,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),

              SizedBox(height: Responsive.isMobile(context) ? 24 : 20),
            ],
          ),
        ),
      ),
    );
  }
}
