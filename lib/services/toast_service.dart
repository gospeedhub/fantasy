import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../utils/responsive.dart';

/// Service for displaying toast messages throughout the app
/// Uses fade in/out animations for smooth appearance
class ToastService {
  /// Show a success toast message at the bottom of the screen
  static void showSuccess(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.green,
      icon: Icons.check_circle,
      duration: const Duration(seconds: 2),
    );
  }

  /// Show an error toast message at the bottom of the screen
  static void showError(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.red,
      icon: Icons.error_outline,
      duration: const Duration(seconds: 3),
    );
  }

  /// Show an info toast message at the bottom of the screen
  static void showInfo(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.blueAccent,
      icon: Icons.info_outline,
      duration: const Duration(seconds: 2),
    );
  }

  /// Show a warning toast message at the bottom of the screen
  static void showWarning(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.orange,
      icon: Icons.warning_amber_rounded,
      duration: const Duration(seconds: 3),
    );
  }

  /// Show a custom toast message with specified parameters
  static void show(
    String message, {
    Duration duration = const Duration(seconds: 2),
    Color? backgroundColor,
    Color? textColor,
    IconData? icon,
  }) {
    _showFadeToast(
      message: message,
      backgroundColor: backgroundColor ?? Colors.black87,
      icon: icon,
      duration: duration,
      textColor: textColor,
    );
  }

  /// Internal method to show fade in/out toast
  static void _showFadeToast({
    required String message,
    required Color backgroundColor,
    required Duration duration,
    IconData? icon,
    Color? textColor,
  }) {
    final overlay = Get.key.currentState?.overlay;
    if (overlay == null) return;

    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => _FadeToastWidget(
        message: message,
        backgroundColor: backgroundColor,
        icon: icon,
        textColor: textColor ?? Colors.white,
        duration: duration,
        onDismiss: () {
          overlayEntry.remove();
        },
      ),
    );

    overlay.insert(overlayEntry);

    // Auto remove after duration
    Future.delayed(duration, () {
      if (overlayEntry.mounted) {
        overlayEntry.remove();
      }
    });
  }
}

/// Widget that displays a toast with fade animation
class _FadeToastWidget extends StatefulWidget {
  final String message;
  final Color backgroundColor;
  final IconData? icon;
  final Color textColor;
  final Duration duration;
  final VoidCallback onDismiss;

  const _FadeToastWidget({
    required this.message,
    required this.backgroundColor,
    this.icon,
    required this.textColor,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_FadeToastWidget> createState() => _FadeToastWidgetState();
}

class _FadeToastWidgetState extends State<_FadeToastWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
        reverseCurve: Curves.easeIn,
      ),
    );

    // Start fade in
    _controller.forward();

    // Start fade out before duration ends
    Future.delayed(widget.duration - const Duration(milliseconds: 300), () {
      if (mounted) {
        _controller.reverse().then((_) {
          widget.onDismiss();
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 20,
      left: 0,
      right: 0,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Material(
          color: Colors.transparent,
          child: Center(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: Responsive.isMobile(context)
                    ? MediaQuery.of(context).size.width * 0.9
                    : 400, // Cap width on larger screens
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: widget.textColor, size: 20),
                    const SizedBox(width: 12),
                  ],
                  Flexible(
                    child: Text(
                      widget.message,
                      style: TextStyle(
                        color: widget.textColor,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      softWrap: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
