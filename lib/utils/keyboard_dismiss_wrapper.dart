import 'package:flutter/material.dart';

/// Wraps any widget tree and dismisses the software keyboard
/// when the user taps outside an active input field.
class KeyboardDismissWrapper extends StatelessWidget {
  final Widget child;

  const KeyboardDismissWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // Intercept taps that are not handled by a descendant widget
      onTap: () => _dismissKeyboard(context),
      // Intercept drag starts so scrolling also dismisses the keyboard
      onPanDown: (_) => _dismissKeyboard(context),
      // Transparent behaviour so child hit-tests still fire normally
      behavior: HitTestBehavior.translucent,
      child: child,
    );
  }

  /// Removes focus from the current primary focus node, hiding the keyboard.
  void _dismissKeyboard(BuildContext context) {
    final currentFocus = FocusScope.of(context);
    if (!currentFocus.hasPrimaryFocus && currentFocus.focusedChild != null) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }
}
