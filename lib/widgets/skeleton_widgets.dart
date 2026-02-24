import 'package:flutter/material.dart';
import '../utils/responsive.dart';

/// Base skeleton widget with shimmer effect
class SkeletonWidget extends StatefulWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final EdgeInsets? margin;

  const SkeletonWidget({
    Key? key,
    this.width,
    this.height,
    this.borderRadius,
    this.margin,
  }) : super(key: key);

  @override
  State<SkeletonWidget> createState() => _SkeletonWidgetState();
}

class _SkeletonWidgetState extends State<SkeletonWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _animation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          margin: widget.margin,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? BorderRadius.circular(4),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: Theme.of(context).brightness == Brightness.dark
                  ? [
                      Colors.grey.shade700,
                      Colors.grey.shade600,
                      Colors.grey.shade700,
                    ]
                  : [
                      Colors.grey.shade300,
                      Colors.grey.shade100,
                      Colors.grey.shade300,
                    ],
              stops: [0.0, 0.5, 1.0],
              transform: ShimmerGradientTransform(_animation.value),
            ),
          ),
        );
      },
    );
  }
}

class ShimmerGradientTransform extends GradientTransform {
  final double value;

  ShimmerGradientTransform(this.value);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * (value - 1), 0, 0);
  }
}

/// Skeleton for list items (like player cards)
class ListItemSkeleton extends StatelessWidget {
  final double height;
  final EdgeInsets? padding;

  const ListItemSkeleton({Key? key, this.height = 80, this.padding})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: padding ?? const EdgeInsets.all(12),
      child: Row(
        children: [
          // Avatar skeleton
          SkeletonWidget(
            width: 48,
            height: 48,
            borderRadius: BorderRadius.circular(24),
          ),
          const SizedBox(width: 12),

          // Content skeleton
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SkeletonWidget(
                  height: 16,
                  width: double.infinity,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 8),
                SkeletonWidget(
                  height: 12,
                  width: 120,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),

          // Action skeleton
          SkeletonWidget(
            width: 60,
            height: 32,
            borderRadius: BorderRadius.circular(16),
          ),
        ],
      ),
    );
  }
}

/// Skeleton for card layouts
class CardSkeleton extends StatelessWidget {
  final double height;
  final EdgeInsets? padding;
  final Widget? child;

  const CardSkeleton({Key? key, this.height = 120, this.padding, this.child})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).colorScheme.surface,
      child: Container(
        height: height,
        padding: padding ?? const EdgeInsets.all(16),
        child:
            child ??
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonWidget(
                  height: 20,
                  width: double.infinity,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 12),
                SkeletonWidget(
                  height: 16,
                  width: 200,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 8),
                SkeletonWidget(
                  height: 16,
                  width: 150,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
      ),
    );
  }
}

/// Skeleton for prediction dashboard
class PredictionDashboardSkeleton extends StatelessWidget {
  const PredictionDashboardSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: Responsive.responsivePadding(context),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stats Header
              SkeletonWidget(
                height: 24,
                width: 200,
                borderRadius: BorderRadius.circular(4),
              ),
              SizedBox(height: Responsive.isMobile(context) ? 12.0 : 16.0),

              // Stats Grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: Responsive.gridCrossAxisCount(
                    context,
                    mobile: 2,
                    tablet: 2,
                    desktop: 4,
                  ),
                  mainAxisExtent: Responsive.isMobile(context) ? 140.0 : 170.0,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: 4,
                itemBuilder: (context, index) {
                  return Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline,
                        width: 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SkeletonWidget(
                            width: 48, // Icon background size
                            height: 48,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          const SizedBox(height: 10),
                          SkeletonWidget(
                            height: 20,
                            width: 60,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 6),
                          SkeletonWidget(
                            height: 12,
                            width: 80,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              SizedBox(height: Responsive.isMobile(context) ? 24.0 : 32.0),

              // Season Winner Section
              Container(
                width: double.infinity,
                padding: Responsive.responsivePadding(context),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        SkeletonWidget(
                          width: 40,
                          height: 40,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(width: 12),
                        SkeletonWidget(
                          height: 20,
                          width: 140,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Inner Box
                    Container(
                      padding: Responsive.responsivePadding(context),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey.withOpacity(0.1)
                            : Colors.grey.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).colorScheme.outline.withOpacity(0.2),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SkeletonWidget(
                                width: 24,
                                height: 24,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              const SizedBox(width: 10),
                              SkeletonWidget(
                                width: 120,
                                height: 18,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SkeletonWidget(
                            width: 100,
                            height: 12,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 6),
                          SkeletonWidget(
                            width: 120,
                            height: 12,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: Responsive.isMobile(context) ? 24.0 : 32.0),

              // Weekly Matches Section
              Container(
                width: double.infinity,
                padding: Responsive.responsivePadding(context),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        SkeletonWidget(
                          width: 40,
                          height: 40,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(width: 12),
                        SkeletonWidget(
                          height: 20,
                          width: 140,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const Spacer(),
                        SkeletonWidget(
                          height: 24,
                          width: 80,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // List of Matches
                    ...List.generate(
                      3,
                      (index) => Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: Responsive.responsivePadding(context),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey.withOpacity(0.1)
                              : Colors.grey.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(
                              context,
                            ).colorScheme.outline.withOpacity(0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: SkeletonWidget(
                                height: 16,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SkeletonWidget(
                              width: 60,
                              height: 24,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SkeletonWidget(
                                height: 16,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton for team list
class TeamListSkeleton extends StatelessWidget {
  const TeamListSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: 10,
          itemBuilder: (context, index) {
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: Theme.of(context).colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Team logo skeleton
                    SkeletonWidget(
                      width: 48,
                      height: 48,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(width: 16),

                    // Team info skeleton
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonWidget(
                            height: 18,
                            width: 150,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 8),
                          SkeletonWidget(
                            height: 14,
                            width: 100,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                    ),

                    // Stats skeleton
                    Column(
                      children: [
                        SkeletonWidget(
                          height: 16,
                          width: 40,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 4),
                        SkeletonWidget(
                          height: 12,
                          width: 30,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Skeleton for referral stats
class ReferralStatsSkeleton extends StatelessWidget {
  const ReferralStatsSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Header skeleton
          CardSkeleton(
            height: 120,
            child: Column(
              children: [
                SkeletonWidget(
                  height: 24,
                  width: 200,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        SkeletonWidget(
                          height: 20,
                          width: 40,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 4),
                        SkeletonWidget(
                          height: 14,
                          width: 60,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        SkeletonWidget(
                          height: 20,
                          width: 40,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 4),
                        SkeletonWidget(
                          height: 14,
                          width: 60,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Stats cards skeleton
          ...List.generate(
            4,
            (index) => CardSkeleton(
              height: 80,
              child: Row(
                children: [
                  SkeletonWidget(
                    width: 40,
                    height: 40,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SkeletonWidget(
                          height: 16,
                          width: 120,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 8),
                        SkeletonWidget(
                          height: 14,
                          width: 80,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                  SkeletonWidget(
                    height: 20,
                    width: 40,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton for player details
class PlayerDetailsSkeleton extends StatelessWidget {
  const PlayerDetailsSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        // App bar skeleton
        SliverAppBar(
          expandedHeight: 200,
          pinned: true,
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: Theme.of(context).brightness == Brightness.dark
                      ? [Colors.grey.shade700, Colors.grey.shade600]
                      : [Colors.grey.shade300, Colors.grey.shade200],
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SkeletonWidget(
                      width: 80,
                      height: 80,
                      borderRadius: BorderRadius.circular(40),
                    ),
                    const SizedBox(height: 16),
                    SkeletonWidget(
                      height: 24,
                      width: 150,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 8),
                    SkeletonWidget(
                      height: 16,
                      width: 100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Content skeleton
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Player info skeleton
                CardSkeleton(
                  height: 100,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonWidget(
                        height: 20,
                        width: double.infinity,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: SkeletonWidget(
                              height: 16,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: SkeletonWidget(
                              height: 16,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Stats skeleton
                CardSkeleton(
                  height: 200,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonWidget(
                        height: 20,
                        width: 100,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 16),
                      ...List.generate(
                        4,
                        (index) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              SkeletonWidget(
                                height: 16,
                                width: 80,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              const Spacer(),
                              SkeletonWidget(
                                height: 16,
                                width: 40,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Skeleton for prediction results
class PredictionResultSkeleton extends StatelessWidget {
  const PredictionResultSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: ListView.builder(
          padding: Responsive.responsivePadding(context),
          itemCount: 6,
          itemBuilder: (context, index) {
            return Container(
              margin: EdgeInsets.only(
                bottom: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.5),
                  width: 1,
                ),
              ),
              child: Padding(
                padding: Responsive.responsivePadding(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row (Icon + Title/Subtitle)
                    Row(
                      children: [
                        SkeletonWidget(
                          width: 40,
                          height: 40,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SkeletonWidget(
                                height: 18,
                                width: 140,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              const SizedBox(height: 6),
                              SkeletonWidget(
                                height: 14,
                                width: 100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Match Result / Prediction Details Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey.withOpacity(0.1)
                            : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          // Row 1: Match Result
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SkeletonWidget(
                                      height: 12,
                                      width: 80,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    const SizedBox(height: 8),
                                    SkeletonWidget(
                                      height: 16,
                                      width: 100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              // Status Icon
                              SkeletonWidget(
                                width: 24,
                                height: 24,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Row 2: Correct Score (Simulated)
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SkeletonWidget(
                                      height: 12,
                                      width: 90,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    const SizedBox(height: 8),
                                    SkeletonWidget(
                                      height: 16,
                                      width: 60,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              SkeletonWidget(
                                width: 24,
                                height: 24,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Footer Row (Points + Date)
                    Row(
                      children: [
                        SkeletonWidget(
                          height: 24,
                          width: 80,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(width: 12),
                        Spacer(),
                        SkeletonWidget(
                          height: 14,
                          width: 100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
