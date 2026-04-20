import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../theme/theme.dart';
import '../../controllers/firebase_fantasy_rankings_controller.dart';
import '../../utils/responsive.dart';

/// Real-time Fantasy League Rankings Table Widget
/// Preserves the exact design of the original table while adding Firebase real-time updates
class RealTimeFantasyRankingsTable extends StatefulWidget {
  final String selectedViewType; // 'seasonal' or 'weekly'
  final int selectedWeek; // For weekly view
  final List<Map<String, dynamic>>?
  leaderboardData; // Pre-filtered leaderboard data
  final Function(String)? onViewTypeChanged;
  final Function(int)? onWeekChanged;

  const RealTimeFantasyRankingsTable({
    Key? key,
    required this.selectedViewType,
    required this.selectedWeek,
    this.leaderboardData,
    this.onViewTypeChanged,
    this.onWeekChanged,
  }) : super(key: key);

  @override
  State<RealTimeFantasyRankingsTable> createState() =>
      _RealTimeFantasyRankingsTableState();
}

class _RealTimeFantasyRankingsTableState
    extends State<RealTimeFantasyRankingsTable>
    with TickerProviderStateMixin {
  late final FirebaseFantasyRankingsController _controller;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // Current user info
  String _currentUserId = '';

  @override
  void initState() {
    super.initState();

    // Initialize controller
    try {
      _controller = Get.find<FirebaseFantasyRankingsController>();
    } catch (e) {
      _controller = Get.put(FirebaseFantasyRankingsController());
    }

    // Initialize animations
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _animationController.forward();
    _getCurrentUserInfo();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  /// Get current user information
  Future<void> _getCurrentUserInfo() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _currentUserId = user.uid;
        setState(() {});
      }
    } catch (e) {
      debugPrint(
        '[ERROR] RealTimeFantasyRankingsTable: Failed to get user info - $e',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppTheme.primaryColor.withOpacity(0.05),
                Theme.of(context).colorScheme.surface,
              ],
            ),
          ),
          child: Column(
            children: [
              // View Type Tab Bar
              _buildViewTypeTabBar(),

              // Week Selection removed - users navigate via "View All" button

              // Table Container
              _buildTableContainer(),
            ],
          ),
        ),
      ),
    );
  }

  /// Build view type tab bar (Seasonal/Weekly)
  Widget _buildViewTypeTabBar() {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 16.0
            : 24.0,
        vertical: Responsive.isMobile(context)
            ? 4.0
            : Responsive.isTablet(context)
            ? 8.0
            : 16.0,
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.surface,
              Theme.of(context).colorScheme.surface,
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
              blurRadius: 8,
              spreadRadius: 1,
              offset: const Offset(0, 3),
            ),
            BoxShadow(
              color: Theme.of(context).colorScheme.shadow.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          children: [
            // Seasonal Tab
            Expanded(
              child: InkWell(
                onTap: () => widget.onViewTypeChanged?.call('seasonal'),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    vertical: Responsive.isMobile(context)
                        ? 14.0
                        : Responsive.isTablet(context)
                        ? 12.0
                        : 18.0,
                  ),
                  decoration: BoxDecoration(
                    gradient: widget.selectedViewType == 'seasonal'
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Theme.of(context).colorScheme.primary,
                              Theme.of(context).colorScheme.primary.withOpacity(
                                0.85,
                              ),
                            ],
                          )
                        : null,
                    color: widget.selectedViewType == 'seasonal'
                        ? null
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: widget.selectedViewType == 'seasonal'
                        ? [
                            BoxShadow(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withOpacity(0.28),
                              blurRadius: 6,
                              spreadRadius: 1,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calendar_today,
                        color: widget.selectedViewType == 'seasonal'
                            ? Theme.of(context).colorScheme.surface
                            : Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                        size: Responsive.isMobile(context)
                            ? 18.0
                            : Responsive.isTablet(context)
                            ? 20.0
                            : 22.0,
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 10.0
                            : 12.0,
                      ),
                      Text(
                        'Seasonal',
                        style: GoogleFonts.poppins(
                          color: widget.selectedViewType == 'seasonal'
                              ? Theme.of(context).colorScheme.surface
                              : Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                          fontWeight: widget.selectedViewType == 'seasonal'
                              ? FontWeight.w700
                              : FontWeight.w600,
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 15,
                            tablet: 15,
                            desktop: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Weekly Tab
            Expanded(
              child: InkWell(
                onTap: () => widget.onViewTypeChanged?.call('weekly'),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    vertical: Responsive.isMobile(context)
                        ? 14.0
                        : Responsive.isTablet(context)
                        ? 12.0
                        : 18.0,
                  ),
                  decoration: BoxDecoration(
                    gradient: widget.selectedViewType == 'weekly'
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Theme.of(context).colorScheme.primary,
                              Theme.of(context).colorScheme.primary.withOpacity(
                                0.85,
                              ),
                            ],
                          )
                        : null,
                    color: widget.selectedViewType == 'weekly'
                        ? null
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: widget.selectedViewType == 'weekly'
                        ? [
                            BoxShadow(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withOpacity(0.28),
                              blurRadius: 6,
                              spreadRadius: 1,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.date_range,
                        color: widget.selectedViewType == 'weekly'
                            ? Theme.of(context).colorScheme.surface
                            : Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                        size: Responsive.isMobile(context)
                            ? 18.0
                            : Responsive.isTablet(context)
                            ? 20.0
                            : 22.0,
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 10.0
                            : 12.0,
                      ),
                      Text(
                        'Weekly',
                        style: GoogleFonts.poppins(
                          color: widget.selectedViewType == 'weekly'
                              ? Theme.of(context).colorScheme.surface
                              : Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                          fontWeight: widget.selectedViewType == 'weekly'
                              ? FontWeight.w700
                              : FontWeight.w600,
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 15,
                            tablet: 16,
                            desktop: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build real-time connection status indicator
  Widget _buildConnectionStatus() {
    return Obx(
      () => Container(
        margin: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context)
              ? 16.0
              : Responsive.isTablet(context)
              ? 20.0
              : 24.0,
          vertical: Responsive.isMobile(context)
              ? 4.0
              : Responsive.isTablet(context)
              ? 6.0
              : 8.0,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 20.0,
          vertical: Responsive.isMobile(context)
              ? 6.0
              : Responsive.isTablet(context)
              ? 8.0
              : 10.0,
        ),
        decoration: BoxDecoration(
          color: _controller.isConnected
              ? Colors.green.withOpacity(0.1)
              : Colors.red.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _controller.isConnected
                ? Colors.green.withOpacity(0.3)
                : Colors.red.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
              height: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
              decoration: BoxDecoration(
                color: _controller.isConnected ? Colors.green : Colors.red,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Text(
              _controller.isConnected ? 'Live Updates' : 'Offline',
              style: GoogleFonts.poppins(
                color: _controller.isConnected
                    ? Colors.green[700]
                    : Colors.red[700],
                fontWeight: FontWeight.w600,
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 12,
                  tablet: 13,
                  desktop: 14,
                ),
              ),
            ),
            if (_controller.lastUpdateTime.isNotEmpty) ...[
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 10.0
                    : 12.0,
              ),
              Text(
                '• ${_controller.lastUpdateTime}',
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 11,
                    tablet: 12,
                    desktop: 13,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Build the main table container
  Widget _buildTableContainer() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.05),
            blurRadius: 8,
            spreadRadius: 1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            // Fixed Table Header
            _buildTableHeader(),

            // Scrollable Rankings List
            _buildRankingsList(),
          ],
        ),
      ),
    );
  }

  /// Build table header
  Widget _buildTableHeader() {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 16.0
            : Responsive.isTablet(context)
            ? 20.0
            : 24.0,
        vertical: Responsive.isMobile(context)
            ? 12.0
            : Responsive.isTablet(context)
            ? 12.0
            : 20.0,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(
          Theme.of(context).brightness == Brightness.dark ? 0.2 : 0.1,
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      child: Column(
        children: [
          // Week title (only show for weekly view)
          if (widget.selectedViewType == 'weekly')
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                bottom: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Week ${widget.selectedWeek} Rankings',
                    style: GoogleFonts.poppins(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withOpacity(
                        0.15,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: TextButton(
                      onPressed: () {
                        // Navigate to all weeks screen with custom transition
                        Get.toNamed('/all-weeks-rankings')?.then(
                          (_) => _controller.resetViewToCurrentGameweek(),
                        );
                      },
                      child: Text(
                        'View All',
                        style: GoogleFonts.poppins(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 12,
                            tablet: 13,
                            desktop: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          // Column headers
          Row(
            children: [
              _buildHeaderCell(
                "Rank",
                Responsive.isMobile(context)
                    ? 40.0
                    : Responsive.isTablet(context)
                    ? 48.0
                    : 56.0,
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              _buildHeaderCell(
                "Pic",
                Responsive.isMobile(context)
                    ? 50.0
                    : Responsive.isTablet(context)
                    ? 60.0
                    : 70.0,
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              Expanded(
                child: Text(
                  "User Info",
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              _buildHeaderCell(
                widget.selectedViewType == 'seasonal' ? "Total" : "Points",
                Responsive.isMobile(context)
                    ? 50.0
                    : Responsive.isTablet(context)
                    ? 60.0
                    : 70.0,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Build header cell
  Widget _buildHeaderCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          color: Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w600,
          fontSize: Responsive.responsiveFontSize(
            context,
            mobile: 12,
            tablet: 13,
            desktop: 14,
          ),
        ),
      ),
    );
  }

  /// Build scrollable rankings list with real-time updates
  Widget _buildRankingsList() {
    return Obx(() {
      // Check for specific loading states
      if (widget.selectedViewType == 'seasonal' &&
          _controller.isSeasonalLoading) {
        return _buildLoadingState();
      }

      if (widget.selectedViewType == 'weekly' && _controller.isWeeklyLoading) {
        return _buildLoadingState();
      }

      // Get rankings data from controller
      List<FantasyRanking> rankings;

      if (widget.selectedViewType == 'seasonal') {
        rankings = _controller.seasonalRankings;
      } else {
        rankings = _controller.weeklyRankings;
      }

      if (rankings.isEmpty) {
        return _buildEmptyState();
      }

      // Show top 20 users in their natural order
      final processedRankings = _getTop20Rankings(rankings);

      return ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: processedRankings.length,
        itemBuilder: (context, index) {
          final ranking = processedRankings[index];
          final isCurrentUser = ranking.userId == _currentUserId;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: _buildRankingRow(
              ranking,
              index,
              isCurrentUser,
              totalLength: processedRankings.length,
            ),
          );
        },
      );
    });
  }

  /// Show top 20 users in their natural order
  List<FantasyRanking> _getTop20Rankings(List<FantasyRanking> rankings) {
    // Simply show top 20 users in their natural order
    return rankings.take(20).toList();
  }

  /// Get position change for a player safely
  RankChange? _getPlayerChange(FantasyRanking ranking) {
    try {
      return _controller.recentChanges.firstWhere(
        (change) => change.userId == ranking.userId,
      );
    } catch (e) {
      return null;
    }
  }

  /// Build individual ranking row with position change animations
  Widget _buildRankingRow(
    FantasyRanking ranking,
    int index,
    bool isCurrentUser, {
    int? totalLength,
  }) {
    // Safety check for ranking data
    if (ranking.userId.isEmpty) {
      return const SizedBox.shrink();
    }

    // Check for position changes
    final userId = ranking.userId;
    final hasPositionChange =
        userId.isNotEmpty &&
        _controller.recentChanges.any((change) => change.userId == userId);

    // Get the change safely
    final change = _getPlayerChange(ranking);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: index % 2 == 0
            ? Theme.of(context).colorScheme.surface
            : Theme.of(context).brightness == Brightness.dark
            ? AppTheme.primaryColor.withOpacity(0.05)
            : AppTheme.primaryColor.withOpacity(0.02),
        // Add subtle border for changed rows
        border: hasPositionChange && change != null
            ? Border.all(
                color: change.changeType == 'up'
                    ? Colors.green.withOpacity(0.3)
                    : Colors.red.withOpacity(0.3),
                width: 1,
              )
            : null,
        // Add subtle shadow for changed rows
        boxShadow: hasPositionChange && change != null
            ? [
                BoxShadow(
                  color: change.changeType == 'up'
                      ? Colors.green.withOpacity(0.1)
                      : Colors.red.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 16.0
            : Responsive.isTablet(context)
            ? 20.0
            : 24.0,
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 8.0
            : 16.0,
      ),
      child: Row(
        children: [
          // Rank with position change indicator
          SizedBox(
            width: Responsive.isMobile(context)
                ? 40.0
                : Responsive.isTablet(context)
                ? 48.0
                : 56.0,
            child: _buildRankWidget(ranking, isCurrentUser, hasPositionChange),
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),

          // Player Picture
          SizedBox(
            width: Responsive.isMobile(context)
                ? 50.0
                : Responsive.isTablet(context)
                ? 60.0
                : 70.0,
            child: CircleAvatar(
              radius: Responsive.isMobile(context)
                  ? 18.0
                  : Responsive.isTablet(context)
                  ? 22.0
                  : 26.0,
              backgroundColor: isCurrentUser
                  ? Colors.green.withOpacity(0.2)
                  : Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey[700]
                  : Colors.grey[300],
              child: Icon(
                Icons.person,
                color: isCurrentUser
                    ? Colors.green[700]
                    : Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[600],
                size: Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 24.0
                    : 28.0,
              ),
            ),
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),

          // Player Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ranking.userDisplayName,
                  style: GoogleFonts.poppins(
                    color: isCurrentUser
                        ? Colors.green[700]
                        : Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 2.0
                      : Responsive.isTablet(context)
                      ? 4.0
                      : 6.0,
                ),
                Text(
                  ranking.teamName,
                  style: GoogleFonts.poppins(
                    color: isCurrentUser
                        ? Colors.green[600]
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 11,
                      tablet: 12,
                      desktop: 13,
                    ),
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),

          // Points/Rating
          SizedBox(
            width: Responsive.isMobile(context)
                ? 50.0
                : Responsive.isTablet(context)
                ? 60.0
                : 70.0,
            child: Container(
              width: Responsive.isMobile(context)
                  ? 36.0
                  : Responsive.isTablet(context)
                  ? 44.0
                  : 52.0,
              height: Responsive.isMobile(context)
                  ? 36.0
                  : Responsive.isTablet(context)
                  ? 44.0
                  : 52.0,
              decoration: BoxDecoration(
                color: _getPercentileColor(index, totalLength ?? 1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  widget.selectedViewType == 'seasonal'
                      ? ranking.totalPoints.toString()
                      : ranking.gameweekPoints.toString(),
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build rank widget with position change animations
  Widget _buildRankWidget(
    FantasyRanking ranking,
    bool isCurrentUser,
    bool hasPositionChange,
  ) {
    final rank = ranking.rank;

    return Row(
      children: [
        Expanded(
          child: Text(
            rank == 0 ? "--" : rank.toString().padLeft(2, '0'),
            style: GoogleFonts.poppins(
              color: isCurrentUser
                  ? Colors.green[700]
                  : Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
            ),
          ),
        ),
        if (hasPositionChange) _buildPositionChangeIndicator(ranking),
      ],
    );
  }

  /// Build position change indicator
  Widget _buildPositionChangeIndicator(FantasyRanking ranking) {
    try {
      final userId = ranking.userId;
      if (userId.isEmpty) return const SizedBox.shrink();

      final change = _controller.recentChanges.firstWhere(
        (change) => change.userId == userId,
      );

      // Don't show indicator for recalculation changes or rank 1 (top position)
      if (change.changeType == 'recalculation' || change.newRank == 1) {
        return const SizedBox.shrink();
      }

      return AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: change.changeType == 'up' ? Colors.green : Colors.red,
          shape: BoxShape.circle,
        ),
        child: Icon(
          change.changeType == 'up'
              ? Icons.keyboard_arrow_up
              : Icons.keyboard_arrow_down,
          color: Colors.white,
          size: 12,
        ),
      );
    } catch (e) {
      // If no change found, return empty widget
      return const SizedBox.shrink();
    }
  }

  /// Build loading state
  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppTheme.primaryColor),
          const SizedBox(height: 16),
          Text(
            "Loading rankings...",
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  /// Build empty state
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            widget.selectedViewType == 'weekly'
                ? Icons.calendar_today
                : Icons.people,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            size: Responsive.isMobile(context)
                ? 48.0
                : Responsive.isTablet(context)
                ? 56.0
                : 64.0,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),
          Text(
            widget.selectedViewType == 'weekly'
                ? "No ranking on Week ${widget.selectedWeek}"
                : "No Users found",
            style: GoogleFonts.poppins(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 18,
              ),
              fontWeight: FontWeight.w500,
            ),
          ),
          if (widget.selectedViewType == 'weekly')
            Padding(
              padding: EdgeInsets.only(
                top: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              child: Text(
                "This week's rankings are not available yet",
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 12,
                    tablet: 13,
                    desktop: 14,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Get color based on percentile ranking (top 25% green, middle 75% blue, bottom 10% red)
  Color _getPercentileColor(int index, int totalLength) {
    if (totalLength == 0) return Colors.blue;

    final topCount = (totalLength * 0.25).ceil();
    final bottomCount = (totalLength * 0.10).ceil();

    if (index < topCount) return Colors.green;
    if (index >= totalLength - bottomCount) return Colors.red;
    return Colors.blue;
  }
}
