import 'package:flutter/material.dart';
import 'tutorial_gate_screen.dart';

class OnboardingTutorialScreen extends StatelessWidget {
  final Future<void> Function()? onVideoCompleted;
  final String title;
  final String description;
  final bool preventBack;

  const OnboardingTutorialScreen({
    super.key,
    this.onVideoCompleted,
    this.title = 'Watch Tutorial Video',
    this.description =
        'This video shows how to use GoSpeed Hub. We require it so every manager starts on the same page.',
    this.preventBack = false,
  });

  @override
  Widget build(BuildContext context) {
    return TutorialGateScreen(
      onVideoCompleted: onVideoCompleted,
      preventBackNavigation: preventBack,
      title: title,
      description: description,
      showSkipAction: true,
      pendingStatusText: 'You can skip this tutorial at any time.',
      completedStatusText: 'Tutorial complete! You can now continue.',
      primaryButtonText: 'Skip & Continue',
      primaryButtonTextWatched: 'Continue',
    );
  }
}
