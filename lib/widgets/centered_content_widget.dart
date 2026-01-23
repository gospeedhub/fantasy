import 'package:flutter/material.dart';
import '../utils/responsive.dart';

/// A reusable widget for centering content with max-width constraints
/// Follows modern web design patterns for optimal readability on desktop/tablet
/// 
/// Usage:
/// ```dart
/// CenteredContent(
///   child: YourContentWidget(),
/// )
/// ```
class CenteredContent extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final double? maxWidth;
  final bool useSafeArea;

  const CenteredContent({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth,
    this.useSafeArea = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth ?? Responsive.maxContentWidth(context),
        ),
        child: padding != null
            ? Padding(
                padding: padding!,
                child: child,
              )
            : Padding(
                padding: Responsive.responsivePadding(context),
                child: child,
              ),
      ),
    );

    return useSafeArea ? SafeArea(child: content) : content;
  }
}

/// A reusable widget for scrollable centered content
/// Useful for screens with scrollable content that should be centered on desktop/tablet
class CenteredScrollContent extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final double? maxWidth;
  final ScrollPhysics? physics;
  final bool useSafeArea;

  const CenteredScrollContent({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth,
    this.physics,
    this.useSafeArea = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth ?? Responsive.maxContentWidth(context),
        ),
        child: SingleChildScrollView(
          physics: physics ?? const AlwaysScrollableScrollPhysics(),
          padding: padding ?? Responsive.responsivePadding(context),
          child: child,
        ),
      ),
    );

    return useSafeArea ? SafeArea(child: content) : content;
  }
}

