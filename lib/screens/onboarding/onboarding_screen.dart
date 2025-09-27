import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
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
      'title': 'Welcome to Fantasy League',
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
      // Check if AppLaunchService is available
      if (Get.isRegistered<AppLaunchService>()) {
        final AppLaunchService appLaunchService = Get.find<AppLaunchService>();

        // Mark first launch as complete
        appLaunchService.markFirstLaunchComplete();

        // Mark onboarding as completed
        appLaunchService.markOnboardingComplete();

        print(
          'Onboarding completed - First launch: ${appLaunchService.isFirstLaunch.value}, Onboarding: ${appLaunchService.hasCompletedOnboarding.value}',
        );
      } else {
        print('AppLaunchService not found, proceeding without saving state');
      }
    } catch (e) {
      print('Error completing onboarding: $e');
      // Continue anyway to prevent app from crashing
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Skip Button
            Padding(
              padding: const EdgeInsets.only(top: 16.0, right: 24.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.textSecondary,
                      textStyle: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),

            // Main Content
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemBuilder: (ctx, i) {
                  final slide = slides[i];
                  return OnboardingSlide(
                    title: slide['title'] ?? 'Title',
                    desc: slide['desc'] ?? 'Description',
                    lottieAsset:
                        slide['lottieAsset'] ??
                        'lib/assets/onboarding/pick_your_team.json',
                  );
                },
              ),
            ),

            // Bottom Section
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 32.0,
              ),
              child: Column(
                children: [
                  // Progress Indicator
                  CustomProgressIndicator(
                    currentIndex: _currentPage,
                    itemCount: slides.length,
                  ),

                  const SizedBox(height: 32),

                  // Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_currentPage == slides.length - 1) {
                          // Last slide - complete onboarding
                          _onGetStarted();
                        } else {
                          // Other slides - go to next slide
                          _controller.nextPage(
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeInOut,
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Theme.of(
                          context,
                        ).colorScheme.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        _currentPage == slides.length - 1
                            ? 'Get Started'
                            : 'Next',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
