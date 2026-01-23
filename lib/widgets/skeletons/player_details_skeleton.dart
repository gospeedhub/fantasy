import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../utils/responsive.dart';

/// Skeleton loading widget for Player Details Screen
class PlayerDetailsSkeleton extends StatelessWidget {
  const PlayerDetailsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: CustomScrollView(
        slivers: [
          _buildSkeletonAppBar(context),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.maxContentWidth(context),
                ),
                child: Padding(
                  padding: Responsive.responsivePadding(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoCardSkeleton(context),
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 24.0
                            : Responsive.isTablet(context)
                            ? 32.0
                            : 40.0,
                      ),
                      _buildStatsCardSkeleton(context),
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 24.0
                            : Responsive.isTablet(context)
                            ? 32.0
                            : 40.0,
                      ),
                      _buildDetailedStatsCardSkeleton(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonAppBar(BuildContext context) {
    return SliverAppBar(
      expandedHeight: Responsive.isMobile(context)
          ? 250.0
          : Responsive.isTablet(context)
          ? 280.0
          : 300.0,
      pinned: true,
      backgroundColor: Colors.grey[300],
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        title: _buildShimmer(
          context,
          Container(
            width: 140,
            height: 20,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        background: Container(
          color: Colors.grey[300],
          child: Center(
            child: _buildShimmer(
              context,
              Container(
                width: Responsive.isMobile(context)
                    ? 120.0
                    : Responsive.isTablet(context)
                    ? 140.0
                    : 160.0,
                height: Responsive.isMobile(context)
                    ? 120.0
                    : Responsive.isTablet(context)
                    ? 140.0
                    : 160.0,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCardSkeleton(BuildContext context) {
    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withOpacity(0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildShimmer(
              context,
              Container(
                width: 180,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ...List.generate(
              8,
              (index) => Padding(
                padding: EdgeInsets.symmetric(
                  vertical: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                child: Row(
                  children: [
                    _buildShimmer(
                      context,
                      Container(
                        width: Responsive.isMobile(context)
                            ? 100.0
                            : Responsive.isTablet(context)
                            ? 120.0
                            : 140.0,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildShimmer(
                        context,
                        Container(
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCardSkeleton(BuildContext context) {
    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withOpacity(0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildShimmer(
              context,
              Container(
                width: 180,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ...List.generate(
              2,
              (rowIndex) => Padding(
                padding: EdgeInsets.only(
                  bottom: rowIndex < 1
                      ? (Responsive.isMobile(context)
                            ? 16.0
                            : Responsive.isTablet(context)
                            ? 20.0
                            : 24.0)
                      : 0,
                ),
                child: Row(
                  children: List.generate(
                    3,
                    (colIndex) => Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: colIndex < 2
                              ? (Responsive.isMobile(context)
                                    ? 12.0
                                    : Responsive.isTablet(context)
                                    ? 16.0
                                    : 20.0)
                              : 0,
                        ),
                        child: _buildStatItemSkeleton(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItemSkeleton(BuildContext context) {
    return Container(
      height: Responsive.isMobile(context)
          ? 130.0
          : Responsive.isTablet(context)
          ? 150.0
          : 170.0,
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[600]!
              : Colors.grey[200]!,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildShimmer(
            context,
            Container(
              width: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 28.0
                  : 32.0,
              height: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 28.0
                  : 32.0,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                shape: BoxShape.circle,
              ),
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 10.0
                : 12.0,
          ),
          _buildShimmer(
            context,
            Container(
              width: 40,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 6.0
                : 8.0,
          ),
          _buildShimmer(
            context,
            Container(
              width: 70,
              height: 14,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailedStatsCardSkeleton(BuildContext context) {
    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withOpacity(0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildShimmer(
              context,
              Container(
                width: 180,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ...List.generate(
              10,
              (index) => Padding(
                padding: EdgeInsets.symmetric(
                  vertical: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _buildShimmer(
                        context,
                        Container(
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 1,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _buildShimmer(
                          context,
                          Container(
                            width: 40,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmer(BuildContext context, Widget child) {
    return Shimmer.fromColors(
      baseColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[700]!
          : Colors.grey[300]!,
      highlightColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[600]!
          : Colors.grey[100]!,
      child: child,
    );
  }
}
