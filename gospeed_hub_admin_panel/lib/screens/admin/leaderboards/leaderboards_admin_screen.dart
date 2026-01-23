import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../controllers/admin/leaderboards_controller.dart';

/// Professional leaderboards admin screen
class LeaderboardsAdminScreen extends StatelessWidget {
  const LeaderboardsAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Get.put(LeaderboardsController());
    
    return GetX<LeaderboardsController>(
      builder: (controller) {
        return SingleChildScrollView(
          padding: Responsive.responsivePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              _buildHeader(context),
              const SizedBox(height: 24),
              
              // Filters
              _buildFilters(context, controller),
              const SizedBox(height: 24),
              
              // Leaderboard content
              if (controller.isLoading.value)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(48.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (controller.errorMessage.value.isNotEmpty)
                _buildErrorState(context, controller)
              else if (controller.entries.isEmpty)
                _buildEmptyState(context)
              else
                _buildLeaderboardTable(context, controller),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              Text(
              'Leaderboards',
                style: TextStyle(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                  mobile: 28,
                  tablet: 32,
                  desktop: 36,
                  ),
                  fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'View and analyze user rankings',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context),
                color: Colors.black54,
              ),
            ),
          ],
        ),
        GetX<LeaderboardsController>(
          builder: (controller) => IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: controller.isLoading.value ? null : () => controller.refresh(),
            tooltip: 'Refresh',
          ),
        ),
      ],
    );
  }

  Widget _buildFilters(BuildContext context, LeaderboardsController controller) {
    final isMobile = Responsive.isMobile(context);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category filter and right-side filters in same row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Category',
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                      fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
                  isMobile
                      ? _buildCategoryDropdown(context, controller)
                      : _buildCategoryToggleButtons(context, controller),
                ],
              ),
            ),
            // Week, Engagement Metric, and Items filters on the right
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.selectedCategory.value == 'gameweek') ...[
                  _buildGameweekSelector(context, controller),
                  const SizedBox(width: 12),
                ],
                if (controller.selectedCategory.value == 'engagement') ...[
                  _buildEngagementMetricSelector(context, controller),
                  const SizedBox(width: 12),
                ],
                _buildItemsDropdown(context, controller),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCategoryDropdown(BuildContext context, LeaderboardsController controller) {
    return Obx(() => Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonFormField<String>(
        value: controller.selectedCategory.value,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
        items: const [
          DropdownMenuItem(value: 'seasonal', child: Text('Seasonal Rankings')),
          DropdownMenuItem(value: 'gameweek', child: Text('Week Rankings')),
          DropdownMenuItem(value: 'predictions', child: Text('Prediction Leaderboard')),
          DropdownMenuItem(value: 'referrals', child: Text('Referral Leaderboard')),
          DropdownMenuItem(value: 'engagement', child: Text('Engagement Leaderboard')),
        ],
        onChanged: (value) {
          if (value != null) controller.setCategory(value);
        },
      ),
    ));
  }

  Widget _buildCategoryToggleButtons(BuildContext context, LeaderboardsController controller) {
    return Obx(() => ToggleButtons(
      borderRadius: BorderRadius.circular(8),
      constraints: BoxConstraints(
        minHeight: 40,
        minWidth: Responsive.isDesktop(context) ? 140 : 100,
      ),
      isSelected: [
        controller.selectedCategory.value == 'seasonal',
        controller.selectedCategory.value == 'gameweek',
        controller.selectedCategory.value == 'predictions',
        controller.selectedCategory.value == 'referrals',
        controller.selectedCategory.value == 'engagement',
      ],
      color: Colors.black87,
      selectedColor: Colors.white,
      fillColor: AppTheme.accentColor,
      borderColor: Colors.grey[300]!,
      selectedBorderColor: AppTheme.accentColor,
      onPressed: (index) {
        final categories = ['seasonal', 'gameweek', 'predictions', 'referrals', 'engagement'];
        controller.setCategory(categories[index]);
      },
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Seasonal',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
            ),
          ),
        ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Week',
                style: TextStyle(
                  fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                ),
              ),
            ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Predictions',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Referrals',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Engagement',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
            ),
          ),
        ),
      ],
    ));
  }

  Widget _buildGameweekSelector(BuildContext context, LeaderboardsController controller) {
    return Obx(() {
      // Calculate width based on longest week text
      final longestWeek = controller.availableGameweeks.isNotEmpty
          ? controller.availableGameweeks.reduce((a, b) => a > b ? a : b)
          : 1;
      final longestText = 'Week $longestWeek';
      
      // Measure text width and add padding
      final textPainter = TextPainter(
        text: TextSpan(
          text: longestText,
          style: TextStyle(
            fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      
      // Width = text width + icon width + padding
      final calculatedWidth = textPainter.width + 48; // 48 for icon and padding
      final minWidth = 110.0; // Minimum width
      final maxWidth = 140.0; // Maximum width to prevent too wide
      final width = calculatedWidth.clamp(minWidth, maxWidth);
      
      return SizedBox(
        width: width,
        child: DropdownButtonFormField<int>(
          value: controller.selectedGameweek.value,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: AppTheme.accentColor),
            ),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
          ),
          dropdownColor: Colors.white, // White background for dropdown menu
          style: TextStyle(
            fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
            color: Colors.black87,
          ),
          icon: Icon(Icons.arrow_drop_down, color: Colors.black54),
          items: controller.availableGameweeks.map((week) {
            return DropdownMenuItem(
              value: week,
              child: Text(
                'Week $week',
                style: const TextStyle(color: Colors.black87),
              ),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) controller.setGameweek(value);
          },
          isExpanded: false, // Don't expand, let it size to content
        ),
      );
    });
  }

  Widget _buildEngagementMetricSelector(BuildContext context, LeaderboardsController controller) {
    return Obx(() {
      // Calculate width based on longest metric text
      final longestText = 'By Avg Stay';
      final textPainter = TextPainter(
        text: TextSpan(
          text: longestText,
          style: TextStyle(
            fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      
      final calculatedWidth = textPainter.width + 48;
      final minWidth = 120.0;
      final maxWidth = 160.0;
      final width = calculatedWidth.clamp(minWidth, maxWidth);
      
      return SizedBox(
        width: width,
        child: DropdownButtonFormField<String>(
          value: controller.engagementMetric.value,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: AppTheme.accentColor),
            ),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
          ),
          dropdownColor: Colors.white,
          style: TextStyle(
            fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
            color: Colors.black87,
          ),
          icon: Icon(Icons.arrow_drop_down, color: Colors.black54),
          items: const [
            DropdownMenuItem(
              value: 'duration',
              child: Text(
                'By Duration',
                style: TextStyle(color: Colors.black87),
              ),
            ),
            DropdownMenuItem(
              value: 'logins',
              child: Text(
                'By Logins',
                style: TextStyle(color: Colors.black87),
              ),
            ),
            DropdownMenuItem(
              value: 'avg',
              child: Text(
                'By Avg Stay',
                style: TextStyle(color: Colors.black87),
              ),
            ),
            DropdownMenuItem(
              value: 'actions',
              child: Text(
                'By Activity',
                style: TextStyle(color: Colors.black87),
              ),
            ),
          ],
          onChanged: (value) {
            if (value != null) controller.setEngagementMetric(value);
          },
          isExpanded: false,
        ),
      );
    });
  }

  Widget _buildItemsDropdown(BuildContext context, LeaderboardsController controller) {
    return Obx(() => SizedBox(
      width: 100,
      child: DropdownButtonFormField<int>(
        value: controller.displayLimit.value,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppTheme.accentColor),
          ),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          labelText: 'Items',
          labelStyle: TextStyle(
            fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
            color: Colors.black54,
          ),
        ),
        dropdownColor: Colors.white, // White background for dropdown menu
        style: TextStyle(
          fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
          color: Colors.black87,
        ),
        icon: Icon(Icons.arrow_drop_down, color: Colors.black54),
        items: const [
          DropdownMenuItem(
            value: 25,
            child: Text(
              '25',
              style: TextStyle(color: Colors.black87),
            ),
          ),
          DropdownMenuItem(
            value: 50,
            child: Text(
              '50',
              style: TextStyle(color: Colors.black87),
            ),
          ),
          DropdownMenuItem(
            value: 100,
            child: Text(
              '100',
              style: TextStyle(color: Colors.black87),
            ),
          ),
        ],
        onChanged: (value) {
          if (value != null) controller.setDisplayLimit(value);
        },
        isExpanded: true,
      ),
    ));
  }

  Widget _buildLeaderboardTable(BuildContext context, LeaderboardsController controller) {
    final isMobile = Responsive.isMobile(context);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Summary
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Showing ${controller.entries.length} of ${controller.totalUsers.value} users',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                color: Colors.black54,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        
        // Table header (desktop) or list (mobile)
        if (isMobile)
          _buildMobileList(context, controller)
        else
          _buildDesktopTable(context, controller),
      ],
    );
  }

  Widget _buildDesktopTable(BuildContext context, LeaderboardsController controller) {
    return Column(
      children: [
        // Table header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            border: Border(
              bottom: BorderSide(color: Colors.grey[300]!),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 60,
                child: Text(
                  'Rank',
                  style: TextStyle(
                    fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              const SizedBox(width: 16), // Spacing between Rank and User
              Expanded(
                flex: 3,
                child: Text(
                  'User',
                  style: TextStyle(
                    fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                    fontWeight: FontWeight.w600,
                  color: Colors.black87,
                  ),
                ),
              ),
              // Referred Users column (only for referrals category)
              if (controller.selectedCategory.value == 'referrals')
                Expanded(
                  flex: 2,
                  child: Text(
                    'Referred Users',
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              Expanded(
                flex: 2,
                child: Obx(() => Text(
                  _getPointsColumnHeader(controller),
                  style: TextStyle(
                    fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.right,
                )),
              ),
            ],
          ),
        ),
        
        // Table rows
        ...controller.entries.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          return _buildTableRow(context, controller, item, index);
        }).toList(),
      ],
    );
  }

  Widget _buildTableRow(
    BuildContext context,
    LeaderboardsController controller,
    LeaderboardEntry item,
    int index,
  ) {
    final isTopThree = item.rank <= 3;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Rank
          SizedBox(
            width: 60,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                if (isTopThree)
                  Text(
                    _getRankEmoji(item.rank),
                    style: const TextStyle(fontSize: 20),
                  )
                else
                  Text(
                    '#${item.rank}',
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
                      fontWeight: isTopThree ? FontWeight.bold : FontWeight.w500,
                      color: isTopThree ? AppTheme.accentColor : Colors.black87,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 16), // Spacing between Rank and User
          
          // User info
          Expanded(
            flex: 3,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.grey[200],
                  backgroundImage: item.photoURL != null
                      ? NetworkImage(item.photoURL!)
                      : null,
                  child: item.photoURL == null
                      ? Text(
                          item.displayName.isNotEmpty
                              ? item.displayName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black54,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayName,
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      // Don't show team name for referrals (network shown in separate column)
                      if (controller.selectedCategory.value != 'referrals' && 
                          item.teamName != null && 
                          item.teamName!.isNotEmpty)
                        Text(
                          item.teamName!,
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(context, mobile: 11, tablet: 12, desktop: 13),
                            color: Colors.black54,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          // Referred Users column (only for referrals category)
          if (controller.selectedCategory.value == 'referrals')
            Expanded(
              flex: 2,
              child: _buildReferredUsersCell(context, item),
            ),
          
          // Points
          Expanded(
            flex: 2,
            child: Text(
              _formatPoints(item.points, controller.selectedCategory.value),
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileList(BuildContext context, LeaderboardsController controller) {
    return Column(
      children: controller.entries.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        return _buildMobileListItem(context, controller, item, index);
      }).toList(),
    );
  }

  Widget _buildMobileListItem(
    BuildContext context,
    LeaderboardsController controller,
    LeaderboardEntry item,
    int index,
  ) {
    final isTopThree = item.rank <= 3;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[200]!),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          // Rank
          SizedBox(
            width: 50,
            child: isTopThree
                ? Text(
                    _getRankEmoji(item.rank),
                    style: const TextStyle(fontSize: 24),
                  )
                : Text(
                    '#${item.rank}',
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(context, mobile: 16, tablet: 18, desktop: 20),
                      fontWeight: FontWeight.bold,
                      color: AppTheme.accentColor,
                    ),
                  ),
          ),
          
          // User info
          Expanded(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.grey[200],
                  backgroundImage: item.photoURL != null
                      ? NetworkImage(item.photoURL!)
                      : null,
                  child: item.photoURL == null
                      ? Text(
                          item.displayName.isNotEmpty
                              ? item.displayName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black54,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayName,
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      // Show referred users for referrals category, team name for others
                      if (controller.selectedCategory.value == 'referrals')
                        _buildReferredUsersMobile(context, item)
                      else if (item.teamName != null && item.teamName!.isNotEmpty)
                        Text(
                          item.teamName!,
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                            color: Colors.black54,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          // Points
          Text(
            _formatPoints(item.points, controller.selectedCategory.value),
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(context, mobile: 16, tablet: 18, desktop: 20),
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  String _getRankEmoji(int rank) {
    switch (rank) {
      case 1:
        return '🥇';
      case 2:
        return '🥈';
      case 3:
        return '🥉';
      default:
        return '#$rank';
    }
  }

  String _formatPoints(int points, String category) {
    if (category == 'predictions' || category == 'referrals') {
      return '$points pts';
    }
    if (category == 'engagement') {
      // Format based on selected metric
      final controller = Get.find<LeaderboardsController>();
      switch (controller.engagementMetric.value) {
        case 'duration':
          // Format seconds as hours:minutes or just minutes if < 1 hour
          final hours = points ~/ 3600;
          final minutes = (points % 3600) ~/ 60;
          if (hours > 0) {
            return '${hours}h ${minutes}m';
          } else {
            return '${minutes}m';
          }
        case 'logins':
          return '$points logins';
        case 'avg':
          // Average session duration in minutes
          final minutes = points ~/ 60;
          return '${minutes}m avg';
        case 'actions':
          return '$points activity';
        default:
          return '$points';
      }
    }
    return points.toString();
  }

  Widget _buildReferredUsersCell(BuildContext context, LeaderboardEntry item) {
    final breakdown = item.breakdown;
    if (breakdown == null) return const SizedBox.shrink();
    
    final totalUsers = breakdown['totalNetwork'] as int? ?? 0;
    
    return Center(
      child: Text(
        totalUsers.toString(),
        style: TextStyle(
          fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildReferredUsersMobile(BuildContext context, LeaderboardEntry item) {
    final breakdown = item.breakdown;
    if (breakdown == null) return const SizedBox.shrink();
    
    final totalUsers = breakdown['totalNetwork'] as int? ?? 0;
    
    return Text(
      '$totalUsers referred users',
      style: TextStyle(
        fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
        color: Colors.black54,
      ),
      overflow: TextOverflow.ellipsis,
    );
  }

  String _getPointsColumnHeader(LeaderboardsController controller) {
    if (controller.selectedCategory.value == 'engagement') {
      switch (controller.engagementMetric.value) {
        case 'duration':
          return 'Time Online';
        case 'logins':
          return 'Logins';
        case 'avg':
          return 'Avg Stay';
        case 'actions':
          return 'Activity';
        default:
          return 'Points';
      }
    }
    return 'Points';
  }

  Widget _buildErrorState(BuildContext context, LeaderboardsController controller) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red[300],
            ),
            const SizedBox(height: 16),
            Text(
              'Error loading leaderboard',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 22),
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              controller.errorMessage.value,
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context),
                color: Colors.black54,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => controller.refresh(),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.leaderboard_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No data available',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 22),
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'There are no users in this leaderboard yet.',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context),
                color: Colors.black54,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

