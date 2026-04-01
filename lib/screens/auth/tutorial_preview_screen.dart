import 'package:flutter/material.dart';
import 'tutorial_gate_screen.dart';

class TutorialPreviewScreen extends StatelessWidget {
  final String title;
  final String description;

  const TutorialPreviewScreen({
    super.key,
    this.title = 'How to Play',
    this.description =
        'Watch this short tutorial to learn gameplay basics before you start.',
  });

  @override
  Widget build(BuildContext context) {
    return TutorialGateScreen(
      title: title,
      description: description,
      showSkipAction: false,
      pendingStatusText: 'Watch the tutorial to learn how the game works.',
      completedStatusText: 'You are all set. Close when you are ready.',
      primaryButtonText: 'Close',
      primaryButtonTextWatched: 'Close',
    );
  }
}
