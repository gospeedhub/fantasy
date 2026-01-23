import 'package:flutter/material.dart';

/// Responsive utility class for handling different screen sizes
/// Supports mobile, tablet, and web layouts
class Responsive {
  /// Breakpoints for different device types
  static const double mobileBreakpoint = 600;
  static const double tabletBreakpoint =
      1300; // Increased to cover small laptops/large tablets
  static const double desktopBreakpoint = 1300; // Starts where tablet ends

  /// Get current screen width
  static double screenWidth(BuildContext context) {
    return MediaQuery.of(context).size.width;
  }

  /// Get current screen height
  static double screenHeight(BuildContext context) {
    return MediaQuery.of(context).size.height;
  }

  /// Check if current device is mobile
  static bool isMobile(BuildContext context) {
    return screenWidth(context) < mobileBreakpoint;
  }

  /// Check if current device is tablet (or small laptop)
  /// Represents the "Snap" zone where we use Bottom Nav to maximize content width
  static bool isTablet(BuildContext context) {
    final width = screenWidth(context);
    return width >= mobileBreakpoint && width < tabletBreakpoint;
  }

  /// Check if current device is desktop (Large screens with space for sidebars)
  static bool isDesktop(BuildContext context) {
    return screenWidth(context) >= desktopBreakpoint;
  }

  /// Get responsive padding based on screen size
  static EdgeInsets responsivePadding(BuildContext context) {
    if (isMobile(context)) {
      return const EdgeInsets.all(16.0);
    } else if (isTablet(context)) {
      return const EdgeInsets.all(20.0);
    } else {
      return const EdgeInsets.all(32.0);
    }
  }

  /// Get responsive horizontal padding
  static EdgeInsets responsiveHorizontalPadding(BuildContext context) {
    if (isMobile(context)) {
      return const EdgeInsets.symmetric(horizontal: 16.0);
    } else if (isTablet(context)) {
      return const EdgeInsets.symmetric(horizontal: 20.0);
    } else {
      return const EdgeInsets.symmetric(horizontal: 32.0);
    }
  }

  /// Get responsive vertical padding
  static EdgeInsets responsiveVerticalPadding(BuildContext context) {
    if (isMobile(context)) {
      return const EdgeInsets.symmetric(vertical: 16.0);
    } else if (isTablet(context)) {
      return const EdgeInsets.symmetric(vertical: 20.0);
    } else {
      return const EdgeInsets.symmetric(vertical: 32.0);
    }
  }

  /// Get responsive column count for grid layouts
  static int responsiveColumnCount(BuildContext context) {
    if (isMobile(context)) {
      return 1;
    } else if (isTablet(context)) {
      if (screenWidth(context) > 900) return 3;
      return 2;
    } else {
      return 3;
    }
  }

  /// Get responsive card width
  static double responsiveCardWidth(BuildContext context) {
    final width = screenWidth(context);
    if (isMobile(context)) {
      return width - 32; // Full width minus padding
    } else if (isTablet(context)) {
      // On tablet/small laptop we have more space now (95% width)
      final contentWidth = maxContentWidth(context);
      if (width > 900) {
        // Landscape Tablet / Small Laptop: 3 Columns
        return (contentWidth - 64) / 3;
      }
      // Portrait Tablet: 2 Columns
      return (contentWidth - 48) / 2;
    } else {
      // Desktop uses the floor of 850px, usually fits 3 cards
      final contentWidth = maxContentWidth(context);
      return (contentWidth - 64) / 3; // Three columns with gap
    }
  }

  /// Get responsive font size
  static double responsiveFontSize(
    BuildContext context, {
    double mobile = 14,
    double tablet = 14, // Reduced from 16 to match density request
    double desktop = 15, // Reduced from 17
  }) {
    if (isMobile(context)) {
      return mobile;
    } else if (isTablet(context)) {
      return tablet;
    } else {
      return desktop;
    }
  }

  /// Get responsive icon size
  static double responsiveIconSize(BuildContext context) {
    if (isMobile(context)) {
      return 20.0;
    } else if (isTablet(context)) {
      return 22.0;
    } else {
      return 28.0;
    }
  }

  /// Get responsive sidebar width
  static double sidebarWidth(BuildContext context) {
    if (!isDesktop(context)) {
      return 0; // No sidebar on mobile/tablet (use Bottom Nav)
    }
    return 280.0; // Fixed width for desktop sidebar
  }

  /// Get responsive max content width using "Adaptive UI" floors
  /// Follows the "Facebook Strategy": Never too small, never too large.
  static double maxContentWidth(BuildContext context) {
    final width = screenWidth(context);

    if (isMobile(context)) {
      return width; // Mobile: Full fluidity (100%)
    } else if (isTablet(context)) {
      // Tablet (600px - 1300px):
      // Now that tablets have a left sidebar, we need to constrain content width
      // so it doesn't collide or look too wide.
      if (MediaQuery.of(context).orientation == Orientation.landscape) {
        // Landscape: 60% width as per simplified layout request
        return (width * 0.50).clamp(600.0, 1000.0);
      }
      // Portrait: Use 95% of screen width since we rely on Bottom Nav (no sidebar).
      // Clamp between 600px (min safe) and 1000px.
      return (width * 0.95).clamp(400.0, 850.0);
    } else {
      // Desktop (>= 1300px):
      return (width * 0.40).clamp(700.0, 1000.0);
    }
  }

  /// Get responsive max content height for centered layouts
  static double maxContentHeight(BuildContext context) {
    final height = screenHeight(context);
    if (isMobile(context)) {
      return double.infinity; // Mobile full height
    } else if (isTablet(context)) {
      return height * 0.8;
    } else {
      return (height * 0.6).clamp(600.0, 1200.0);
    }
  }

  /// Get responsive grid cross axis count
  static int gridCrossAxisCount(
    BuildContext context, {
    int mobile = 1,
    int tablet = 2,
    int desktop = 3,
  }) {
    if (isMobile(context)) {
      return mobile;
    } else if (isTablet(context)) {
      if (screenWidth(context) > 900)
        return 3; // 3 columns for landscape tablet
      return tablet;
    } else {
      return desktop;
    }
  }

  /// Get responsive spacing
  static double responsiveSpacing(BuildContext context) {
    if (isMobile(context)) {
      return 8.0;
    } else if (isTablet(context)) {
      return 12.0;
    } else {
      return 16.0;
    }
  }

  /// A wrapper widget that centers content and constrains its width
  /// Automatically applies the "Adaptive UI" max width logic.
  static Widget centeredContainer({
    required Widget child,
    required BuildContext context,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidth(context)),
        child: child,
      ),
    );
  }
}
