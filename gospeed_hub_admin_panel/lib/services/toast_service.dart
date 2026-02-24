import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Service for displaying toast messages throughout the app
/// Uses fade in/out animations for smooth appearance
class ToastService {
  /// Show a success toast message — auto-dismisses after 2 s
  static void showSuccess(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.green,
      icon: Icons.check_circle,
      duration: const Duration(seconds: 2),
      dismissible: false,
    );
  }

  /// Show an error toast — stays on screen until the user taps ✕
  static void showError(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.red.shade700,
      icon: Icons.error_outline,
      duration: const Duration(
        seconds: 6,
      ), // used only as fade-out delay fallback
      dismissible: true,
    );
  }

  /// Show an info toast message — auto-dismisses after 2 s
  static void showInfo(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.blueAccent,
      icon: Icons.info_outline,
      duration: const Duration(seconds: 2),
      dismissible: false,
    );
  }

  /// Show a warning toast message — auto-dismisses after 3 s
  static void showWarning(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.orange,
      icon: Icons.warning_amber_rounded,
      duration: const Duration(seconds: 3),
      dismissible: false,
    );
  }

  /// Show a custom toast message with specified parameters
  static void show(
    String message, {
    Duration duration = const Duration(seconds: 2),
    Color? backgroundColor,
    Color? textColor,
    IconData? icon,
    bool dismissible = false,
  }) {
    _showFadeToast(
      message: message,
      backgroundColor: backgroundColor ?? Colors.black87,
      icon: icon,
      duration: duration,
      textColor: textColor,
      dismissible: dismissible,
    );
  }

  /// Internal method to show fade in/out toast
  static void _showFadeToast({
    required String message,
    required Color backgroundColor,
    required Duration duration,
    IconData? icon,
    Color? textColor,
    bool dismissible = false,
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
        dismissible: dismissible,
        onDismiss: () {
          if (overlayEntry.mounted) overlayEntry.remove();
        },
      ),
    );

    overlay.insert(overlayEntry);

    // Only auto-remove if not user-dismissible
    if (!dismissible) {
      Future.delayed(duration, () {
        if (overlayEntry.mounted) {
          overlayEntry.remove();
        }
      });
    }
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
  final bool dismissible;

  const _FadeToastWidget({
    required this.message,
    required this.backgroundColor,
    this.icon,
    required this.textColor,
    required this.duration,
    required this.onDismiss,
    required this.dismissible,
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

    // Fade in immediately
    _controller.forward();

    // Only schedule auto-fade-out when not dismissible
    if (!widget.dismissible) {
      Future.delayed(widget.duration - const Duration(milliseconds: 300), () {
        if (mounted) {
          _controller.reverse().then((_) {
            widget.onDismiss();
          });
        }
      });
    }
  }

  void _dismiss() {
    _controller.reverse().then((_) {
      widget.onDismiss();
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
      bottom: 50,
      left: 16,
      right: 16,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Material(
          color: Colors.transparent,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.85,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    // ignore: deprecated_member_use
                    color: Colors.black.withOpacity(0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: widget.textColor, size: 20),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Text(
                      widget.message,
                      style: TextStyle(
                        color: widget.textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (widget.dismissible) ...[
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: _dismiss,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close,
                          color: widget.textColor,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
