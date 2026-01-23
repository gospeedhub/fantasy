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
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Header skeleton
          CardSkeleton(
            height: 100,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonWidget(
                  height: 24,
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

          const SizedBox(height: 16),

          // Stats cards skeleton
          Row(
            children: [
              Expanded(
                child: CardSkeleton(
                  height: 80,
                  child: Column(
                    children: [
                      SkeletonWidget(
                        height: 20,
                        width: 40,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 8),
                      SkeletonWidget(
                        height: 16,
                        width: 80,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CardSkeleton(
                  height: 80,
                  child: Column(
                    children: [
                      SkeletonWidget(
                        height: 20,
                        width: 40,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 8),
                      SkeletonWidget(
                        height: 16,
                        width: 80,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Action buttons skeleton
          CardSkeleton(
            height: 60,
            child: Row(
              children: [
                Expanded(
                  child: SkeletonWidget(
                    height: 40,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SkeletonWidget(
                    height: 40,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // List items skeleton
          ...List.generate(3, (index) => const ListItemSkeleton()),
        ],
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
        constraints: BoxConstraints(maxWidth: Responsive.maxContentWidth(context)),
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
