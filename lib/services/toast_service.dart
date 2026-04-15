import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../utils/responsive.dart';

/// Service for displaying toast messages throughout the app
/// Uses fade in/out animations for smooth appearance
class ToastService extends GetxService {
  /// Show a success toast message at the bottom of the screen
  static void showSuccess(String message) {
    if (Get.isRegistered<ToastService>()) {
      Get.find<ToastService>().success(message);
    } else {
      // Fallback for tests or when NOT using GetX
      debugPrint('Toast Success: $message');
    }
  }

  /// Show an error toast message at the bottom of the screen
  static void showError(String message) {
    if (Get.isRegistered<ToastService>()) {
      Get.find<ToastService>().error(message);
    } else {
      debugPrint('Toast Error: $message');
    }
  }

  /// Show an info toast message at the bottom of the screen
  static void showInfo(String message) {
    if (Get.isRegistered<ToastService>()) {
      Get.find<ToastService>().info(message);
    } else {
      debugPrint('Toast Info: $message');
    }
  }

  /// Show a warning toast message at the bottom of the screen
  static void showWarning(String message) {
    if (Get.isRegistered<ToastService>()) {
      Get.find<ToastService>().warning(message);
    } else {
      debugPrint('Toast Warning: $message');
    }
  }

  /// Show a custom toast message with specified parameters
  static void show(
    String message, {
    Duration duration = const Duration(seconds: 3),
    Color? backgroundColor,
    Color? textColor,
    IconData? icon,
  }) {
    if (Get.isRegistered<ToastService>()) {
      Get.find<ToastService>().custom(
        message,
        duration: duration,
        backgroundColor: backgroundColor,
        textColor: textColor,
        icon: icon,
      );
    } else {
      debugPrint('Toast Custom: $message');
    }
  }

  /// Show compact success toast for copy actions.
  static void showCopyToast(String message) {
    if (Get.isRegistered<ToastService>()) {
      Get.find<ToastService>().copyToast(message);
    } else {
      debugPrint('Toast Copy: $message');
    }
  }

  // Instance methods for real usage
  void success(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.green,
      icon: Icons.check_circle,
      duration: const Duration(seconds: 3),
    );
  }

  void error(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.red,
      icon: Icons.error_outline,
      duration: const Duration(seconds: 6),
    );
  }

  void info(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.blueAccent,
      icon: Icons.info_outline,
      duration: const Duration(seconds: 4),
    );
  }

  void warning(String message) {
    _showFadeToast(
      message: message,
      backgroundColor: Colors.orange,
      icon: Icons.warning_amber_rounded,
      duration: const Duration(seconds: 5),
    );
  }

  void custom(
    String message, {
    Duration duration = const Duration(seconds: 3),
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

  void copyToast(String message) {
    final context = Get.context;
    final isDarkMode =
        context != null && Theme.of(context).brightness == Brightness.dark;
    final Color copyBackground = isDarkMode ? Colors.green.shade500 : Colors.green.shade600;

    _showFadeToast(
      message: message,
      backgroundColor: copyBackground,
      icon: Icons.check_circle,
      duration: const Duration(milliseconds: 1100),
      borderRadius: 18,
      maxWidth: 250,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      iconSize: 14,
      fontSize: 12,
      softWrap: false,
    );
  }

  /// Internal method to show fade in/out toast
  void _showFadeToast({
    required String message,
    required Color backgroundColor,
    required Duration duration,
    IconData? icon,
    Color? textColor,
    double borderRadius = 8,
    double? maxWidth,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    double iconSize = 20,
    double? fontSize,
    bool softWrap = true,
  }) {
    final overlay = Get.key.currentState?.overlay;
    if (overlay == null) {
      debugPrint('Toast (No Overlay): $message');
      return;
    }

    late OverlayEntry overlayEntry;
    bool isRemoved = false;
    void removeEntry() {
      if (!isRemoved) {
        try {
          isRemoved = true;
          overlayEntry.remove();
        } catch (e) {
          debugPrint('[ERROR] ToastService: Failed to remove overlay: $e');
        }
      }
    }

    overlayEntry = OverlayEntry(
      builder: (context) => _FadeToastWidget(
        message: message,
        backgroundColor: backgroundColor,
        icon: icon,
        textColor: textColor ?? Colors.white,
        duration: duration,
        borderRadius: borderRadius,
        maxWidth: maxWidth,
        padding: padding,
        iconSize: iconSize,
        fontSize: fontSize,
        softWrap: softWrap,
        onDismiss: removeEntry,
      ),
    );

    overlay.insert(overlayEntry);

    // Auto remove after duration
    Future.delayed(duration, () {
      removeEntry();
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
  final double borderRadius;
  final double? maxWidth;
  final EdgeInsetsGeometry padding;
  final double iconSize;
  final double? fontSize;
  final bool softWrap;
  final VoidCallback onDismiss;

  const _FadeToastWidget({
    required this.message,
    required this.backgroundColor,
    this.icon,
    required this.textColor,
    required this.duration,
    required this.borderRadius,
    required this.maxWidth,
    required this.padding,
    required this.iconSize,
    required this.fontSize,
    required this.softWrap,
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
    final topOffset = MediaQuery.of(context).padding.top + 16;

    return Positioned(
      top: topOffset,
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
                    : (widget.maxWidth ?? 400), // Cap width on larger screens
              ),
              padding: widget.padding,
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(widget.borderRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: widget.textColor, size: widget.iconSize),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.message,
                      style: TextStyle(
                        color: widget.textColor,
                        fontSize:
                            widget.fontSize ??
                            Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      softWrap: widget.softWrap,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
