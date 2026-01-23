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
        (i) => AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.symmetric(horizontal: 6),
          width: i == currentIndex ? 32 : 12,
          height: 8,
          decoration: BoxDecoration(
            color: i == currentIndex
                ? AppTheme.accentColor
                : AppTheme.accentColor.withOpacity(0.3),
            borderRadius: BorderRadius.circular(6),
            boxShadow: i == currentIndex
                ? [
                    BoxShadow(
                      color: AppTheme.accentColor.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}
