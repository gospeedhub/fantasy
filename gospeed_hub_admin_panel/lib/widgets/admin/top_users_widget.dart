import 'package:flutter/material.dart';
import '../../models/admin/analytics_model.dart';

/// Widget displaying top users leaderboard
class TopUsersWidget extends StatelessWidget {
  final List<TopUser> users;
  final String category;
  final Function(String) onCategoryChanged;
  final bool isLoading;

  const TopUsersWidget({
    super.key,
    required this.users,
    required this.category,
    required this.onCategoryChanged,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Top Users',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              _buildCategorySelector(),
            ],
          ),
          const SizedBox(height: 16),
          if (isLoading)
            _buildSkeletonLoader()
          else if (users.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Text(
                  'No users found',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            )
          else
            ...users.asMap().entries.map((entry) {
              final index = entry.key;
              final user = entry.value;
              return _buildUserRow(user, index + 1);
            }).toList(),
        ],
      ),
    );
  }

  Widget _buildCategorySelector() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCategoryButton('Overall', 'overall'),
          _buildCategoryButton('Gameweek', 'gameweek'),
          _buildCategoryButton('Season', 'season'),
        ],
      ),
    );
  }

  Widget _buildCategoryButton(String label, String value) {
    final isSelected = category == value;
    return GestureDetector(
      onTap: () => onCategoryChanged(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected ? Colors.white : Colors.grey[700],
          ),
        ),
      ),
    );
  }

  Widget _buildUserRow(TopUser user, int rank) {
    final points = _getPointsForCategory(user);
    final trendIcon = _getTrendIcon(user.trend);
    final trendColor = _getTrendColor(user.trend);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          // Rank
          Container(
            width: 32,
            alignment: Alignment.center,
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: rank <= 3 ? Colors.blue : Colors.grey[600],
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Avatar
          CircleAvatar(
            radius: 20,
            backgroundImage: user.photoURL != null
                ? NetworkImage(user.photoURL!)
                : null,
            child: user.photoURL == null
                ? const Icon(Icons.person, size: 20)
                : null,
          ),
          const SizedBox(width: 12),
          // Name and email
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  user.email,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // Points and trend
          Row(
            children: [
              Text(
                points.toString(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(width: 8),
              if (trendIcon != null)
                Icon(
                  trendIcon,
                  size: 16,
                  color: trendColor,
                ),
            ],
          ),
        ],
      ),
    );
  }

  int _getPointsForCategory(TopUser user) {
    switch (category) {
      case 'gameweek':
        return user.gameweekPoints;
      case 'season':
        return user.seasonPoints;
      default:
        return user.overallPoints;
    }
  }

  IconData? _getTrendIcon(String trend) {
    switch (trend) {
      case 'up':
        return Icons.arrow_upward;
      case 'down':
        return Icons.arrow_downward;
      default:
        return null;
    }
  }

  Color _getTrendColor(String trend) {
    switch (trend) {
      case 'up':
        return Colors.green;
      case 'down':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildSkeletonLoader() {
    return _SkeletonLoader();
  }
}

/// Skeleton loader widget with shimmer effect
class _SkeletonLoader extends StatefulWidget {
  const _SkeletonLoader();

  @override
  State<_SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<_SkeletonLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(5, (index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              // Rank skeleton
              Container(
                width: 32,
                alignment: Alignment.center,
                child: _ShimmerBox(
                  width: 20,
                  height: 20,
                  borderRadius: 4,
                  animation: _controller,
                  delay: index * 0.1,
                ),
              ),
              const SizedBox(width: 12),
              // Avatar skeleton
              _ShimmerBox(
                width: 40,
                height: 40,
                borderRadius: 20,
                animation: _controller,
                delay: index * 0.1,
              ),
              const SizedBox(width: 12),
              // Name and email skeleton
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ShimmerBox(
                      width: double.infinity,
                      height: 16,
                      borderRadius: 4,
                      animation: _controller,
                      delay: index * 0.1,
                    ),
                    const SizedBox(height: 8),
                    _ShimmerBox(
                      width: 150,
                      height: 12,
                      borderRadius: 4,
                      animation: _controller,
                      delay: index * 0.1 + 0.05,
                    ),
                  ],
                ),
              ),
              // Points skeleton
              _ShimmerBox(
                width: 50,
                height: 16,
                borderRadius: 4,
                animation: _controller,
                delay: index * 0.1 + 0.1,
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Shimmer effect box
class _ShimmerBox extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;
  final AnimationController animation;
  final double delay;

  const _ShimmerBox({
    required this.width,
    required this.height,
    required this.borderRadius,
    required this.animation,
    required this.delay,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final value = (animation.value + delay) % 1.0;
        final opacity = 0.3 + (0.4 * (0.5 - (value - 0.5).abs()) * 2);
        
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.grey[300]!.withOpacity(opacity.clamp(0.3, 0.7)),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        );
      },
    );
  }
}

