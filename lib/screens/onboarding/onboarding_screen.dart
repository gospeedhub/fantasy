import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import '../../widgets/progress_indicator.dart';
import 'onboarding_slide.dart';
import '../../theme/theme.dart';
import '../../services/app_launch_service.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  final List<Map<String, dynamic>> slides = [
    {
      'title': 'Welcome to GoSpeed Hub',
      'desc':
          'Start your journey by picking your favorite players and building a winning squad with smart strategies.',
      'lottieAsset': 'lib/assets/onboarding/pick_your_team.json',
    },
    {
      'title': 'Play, Score, Lead',
      'desc':
          'Compete with friends, predict match outcomes to earn points, and claim your spot at the top.',
      'lottieAsset': 'lib/assets/onboarding/compite_and_score.json',
    },
    {
      'title': 'Victory Awaits',
      'desc':
          'Win rewards and bragging rights for your fantasy football mastery!',
      'lottieAsset': 'lib/assets/onboarding/winbig.json',
    },
  ];

  void _onSkip() {
    _completeOnboarding();
    Get.offAllNamed('/auth');
  }

  void _onGetStarted() {
    _completeOnboarding();
    Get.offAllNamed('/auth');
  }

  void _completeOnboarding() {
    try {
      if (Get.isRegistered<AppLaunchService>()) {
        final AppLaunchService appLaunchService = Get.find<AppLaunchService>();
        appLaunchService.markFirstLaunchComplete();
        appLaunchService.markOnboardingComplete();
      }
    } catch (_) {}
  }

  double _contentMaxWidth(BuildContext context) {
    if (Responsive.isDesktop(context)) return 600; // ~50% center column
    if (Responsive.isTablet(context)) return 520;
    return double.infinity;
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            /// ---------------- SKIP BUTTON ----------------
            Padding(
              padding: EdgeInsets.only(
                top: Responsive.isMobile(context) ? 16 : 20,
                right: Responsive.isMobile(context) ? 20 : 24,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor:
                          Theme.of(context).colorScheme.onSurface,
                      textStyle: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 16,
                          tablet: 15,
                          desktop: 14,
                        ),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),

            /// ---------------- MAIN CONTENT (CENTER 50%) ----------------
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: _contentMaxWidth(context),
                  ),
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: slides.length,
                    onPageChanged: (i) => setState(() => _currentPage = i),
                    itemBuilder: (ctx, i) {
                      final slide = slides[i];
                      return OnboardingSlide(
                        title: slide['title'],
                        desc: slide['desc'],
                        lottieAsset: slide['lottieAsset'],
                      );
                    },
                  ),
                ),
              ),
            ),

            /// ---------------- BOTTOM SECTION ----------------
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: Responsive.isMobile(context) ? 20 : 24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: _contentMaxWidth(context),
                  ),
                  child: Column(
                    children: [
                      /// Progress Indicator
                      CustomProgressIndicator(
                        currentIndex: _currentPage,
                        itemCount: slides.length,
                      ),

                      const SizedBox(height: 28),

                      /// Action Button (Compact & Centered)
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? double.infinity
                            : Responsive.isTablet(context)
                                ? 360
                                : 320,
                        height:
                            Responsive.isMobile(context) ? 56 : 52,
                        child: ElevatedButton(
                          onPressed: () {
                            if (_currentPage == slides.length - 1) {
                              _onGetStarted();
                            } else {
                              _controller.nextPage(
                                duration:
                                    const Duration(milliseconds: 400),
                                curve: Curves.easeInOut,
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            _currentPage == slides.length - 1
                                ? 'Get Started'
                                : 'Next',
                            style: GoogleFonts.poppins(
                              fontSize:
                                  Responsive.responsiveFontSize(
                                context,
                                mobile: 17,
                                tablet: 16,
                                desktop: 15,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
