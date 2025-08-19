import 'package:flutter/material.dart';
import '../theme/theme.dart';

class CustomProgressIndicator extends StatelessWidget {
  final int currentIndex;
  final int itemCount;

  const CustomProgressIndicator({
    super.key,
    required this.currentIndex,
    required this.itemCount,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        itemCount,
        (i) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: i == currentIndex ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: i == currentIndex ? AppTheme.accentColor : Colors.grey,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}
