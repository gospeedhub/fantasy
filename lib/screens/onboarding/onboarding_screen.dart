import 'package:flutter/material.dart';
import 'package:get/get.dart';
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

  // TODO: Replace icons with custom SVG illustrations for better visual appeal
  // See TODOs in project for creating custom SVG assets for each slide
  final List<Map<String, dynamic>> slides = [
    {
      'title': 'Pick Your Team',
      'desc': 'Choose your favorite players and build your dream squad.',
      'icon': Icons.group_add, // TODO: Replace with custom SVG showing player selection
    },
    {
      'title': 'Compete & Score',
      'desc': 'Join leagues, compete with friends, and climb the leaderboard.',
      'icon': Icons.emoji_events, // TODO: Replace with custom SVG showing competition/leaderboard
    },
    {
      'title': 'Win Big',
      'desc': 'Win rewards and bragging rights as the ultimate manager!',
      'icon': Icons.military_tech, // TODO: Replace with custom SVG showing trophy/rewards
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
      final AppLaunchService appLaunchService = Get.find<AppLaunchService>();
      
      // Mark first launch as complete
      appLaunchService.markFirstLaunchComplete();
      
      // Mark onboarding as completed
      appLaunchService.markOnboardingComplete();
      
      print('Onboarding completed - First launch: ${appLaunchService.isFirstLaunch.value}, Onboarding: ${appLaunchService.hasCompletedOnboarding.value}');
    } catch (e) {
      print('Error completing onboarding: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _onSkip,
                    child: const Text('Skip'),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  itemBuilder: (ctx, i) => OnboardingSlide(
                    title: slides[i]['title']!,
                    desc: slides[i]['desc']!,
                    icon: slides[i]['icon']!,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              CustomProgressIndicator(
                currentIndex: _currentPage,
                itemCount: slides.length,
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (_currentPage == slides.length - 1) {
                      // Last slide - complete onboarding
                      _onGetStarted();
                    } else {
                      // Other slides - go to next slide
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _currentPage == slides.length - 1 ? 'Get Started' : 'Next',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
