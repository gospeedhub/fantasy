import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../theme/theme.dart';
import '../../controllers/weekly_performance_controller.dart';

/// Real-time Fantasy League Rankings Table Widget
/// Preserves the exact design of the original table while adding Firebase real-time updates
class RealTimeFantasyRankingsTable extends StatefulWidget {
  final String selectedViewType; // 'seasonal' or 'weekly'
  final int selectedWeek; // For weekly view
  final Function(String)? onViewTypeChanged;
  final Function(int)? onWeekChanged;

  const RealTimeFantasyRankingsTable({
    Key? key,
    required this.selectedViewType,
    required this.selectedWeek,
    this.onViewTypeChanged,
    this.onWeekChanged,
  }) : super(key: key);

  @override
  State<RealTimeFantasyRankingsTable> createState() => _RealTimeFantasyRankingsTableState();
}

class _RealTimeFantasyRankingsTableState extends State<RealTimeFantasyRankingsTable>
    with TickerProviderStateMixin {
  late final WeeklyPerformanceController _controller;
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
      _controller = Get.find<WeeklyPerformanceController>();
    } catch (e) {
      _controller = Get.put(WeeklyPerformanceController());
    }

    // Initialize animations
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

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
      debugPrint('[ERROR] RealTimeFantasyRankingsTable: Failed to get user info - $e');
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
              colors: [AppTheme.primaryColor.withOpacity(0.05), Colors.white],
            ),
          ),
          child: Column(
            children: [
              // View Type Tab Bar
              _buildViewTypeTabBar(),
              
              // Week Selection (for weekly view)
              if (widget.selectedViewType == 'weekly') _buildWeekSelection(),
              
              // Real-time Connection Status
              _buildConnectionStatus(),
              
              // Table Container
              Expanded(
                child: _buildTableContainer(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Build view type tab bar (Seasonal/Weekly)
  Widget _buildViewTypeTabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFF5F5F5)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.primaryColor.withOpacity(0.15),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryColor.withOpacity(0.1),
              blurRadius: 8,
              spreadRadius: 1,
              offset: const Offset(0, 3),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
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
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: widget.selectedViewType == 'seasonal'
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppTheme.primaryColor,
                              AppTheme.primaryColor.withOpacity(0.8),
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
                              color: AppTheme.primaryColor.withOpacity(0.3),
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
                            ? Colors.white
                            : AppTheme.primaryColor.withOpacity(0.7),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Seasonal',
                        style: GoogleFonts.poppins(
                          color: widget.selectedViewType == 'seasonal'
                              ? Colors.white
                              : AppTheme.primaryColor.withOpacity(0.8),
                          fontWeight: widget.selectedViewType == 'seasonal'
                              ? FontWeight.w700
                              : FontWeight.w600,
                          fontSize: 15,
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
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: widget.selectedViewType == 'weekly'
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppTheme.primaryColor,
                              AppTheme.primaryColor.withOpacity(0.8),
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
                              color: AppTheme.primaryColor.withOpacity(0.3),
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
                            ? Colors.white
                            : AppTheme.primaryColor.withOpacity(0.7),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Weekly',
                        style: GoogleFonts.poppins(
                          color: widget.selectedViewType == 'weekly'
                              ? Colors.white
                              : AppTheme.primaryColor.withOpacity(0.8),
                          fontWeight: widget.selectedViewType == 'weekly'
                              ? FontWeight.w700
                              : FontWeight.w600,
                          fontSize: 15,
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

  /// Build week selection for weekly view
  Widget _buildWeekSelection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Previous Week Button
          InkWell(
            onTap: widget.selectedWeek > 1
                ? () => widget.onWeekChanged?.call(widget.selectedWeek - 1)
                : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: widget.selectedWeek > 1
                      ? AppTheme.primaryColor.withOpacity(0.3)
                      : Colors.grey[300]!,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chevron_left,
                    color: widget.selectedWeek > 1
                        ? AppTheme.primaryColor
                        : Colors.grey[400],
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Prev',
                    style: GoogleFonts.poppins(
                      color: widget.selectedWeek > 1
                          ? AppTheme.primaryColor
                          : Colors.grey[400],
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(width: 12),
          
          // Current Week Display
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primaryColor.withOpacity(0.1),
                    AppTheme.primaryColor.withOpacity(0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.primaryColor.withOpacity(0.2),
                ),
              ),
              child: Text(
                'Week ${widget.selectedWeek}',
                style: GoogleFonts.poppins(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          
          const SizedBox(width: 12),
          
          // Next Week Button
          InkWell(
            onTap: widget.selectedWeek < 10
                ? () => widget.onWeekChanged?.call(widget.selectedWeek + 1)
                : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: widget.selectedWeek < 10
                      ? AppTheme.primaryColor.withOpacity(0.3)
                      : Colors.grey[300]!,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Next',
                    style: GoogleFonts.poppins(
                      color: widget.selectedWeek < 10
                          ? AppTheme.primaryColor
                          : Colors.grey[400],
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right,
                    color: widget.selectedWeek < 10
                        ? AppTheme.primaryColor
                        : Colors.grey[400],
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build real-time connection status indicator
  Widget _buildConnectionStatus() {
    return Obx(() => Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _controller.isConnected.value
            ? Colors.green.withOpacity(0.1)
            : Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _controller.isConnected.value
              ? Colors.green.withOpacity(0.3)
              : Colors.red.withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: _controller.isConnected.value ? Colors.green : Colors.red,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _controller.isConnected.value ? 'Live Updates' : 'Offline',
            style: GoogleFonts.poppins(
              color: _controller.isConnected.value ? Colors.green[700] : Colors.red[700],
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          if (_controller.lastUpdateTime.value.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              '• ${_controller.lastUpdateTime.value}',
              style: GoogleFonts.poppins(
                color: Colors.grey[600],
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    ));
  }

  /// Build the main table container
  Widget _buildTableContainer() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.primaryColor.withOpacity(0.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
            Expanded(
              child: _buildRankingsList(),
            ),
          ],
        ),
      ),
    );
  }

  /// Build table header
  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.1),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      child: Row(
        children: [
          _buildHeaderCell("Rank", 40),
          const SizedBox(width: 8),
          _buildHeaderCell("Pic", 50),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              "User Info",
              style: TextStyle(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildHeaderCell(
            widget.selectedViewType == 'seasonal' ? "Total" : "Points",
            50,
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
          color: AppTheme.primaryColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  /// Build scrollable rankings list with real-time updates
  Widget _buildRankingsList() {
    return Obx(() {
      if (_controller.isLoading.value) {
        return _buildLoadingState();
      }

      if (_controller.errorMessage.value.isNotEmpty) {
        return _buildErrorState();
      }

      final rankings = widget.selectedViewType == 'seasonal'
          ? _controller.seasonalRankings
          : _controller.weeklyStandings;

      if (rankings.isEmpty) {
        return _buildEmptyState();
      }

      return ListView.builder(
        itemCount: rankings.length,
        itemBuilder: (context, index) {
          final player = rankings[index];
          final isCurrentUser = (player['userId']?.toString() ?? '') == _currentUserId;
          
          return AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: _buildRankingRow(player, index, isCurrentUser),
          );
        },
      );
    });
  }

  /// Get position change for a player safely
  RankingChange? _getPlayerChange(Map<String, dynamic> player) {
    try {
      final userId = player['userId'];
      if (userId == null) return null;
      
      return _controller.recentChanges.firstWhere(
        (change) => change.userId == userId,
      );
    } catch (e) {
      return null;
    }
  }

  /// Build individual ranking row with position change animations
  Widget _buildRankingRow(Map<String, dynamic> player, int index, bool isCurrentUser) {
    // Safety check for player data
    if (player.isEmpty) {
      return const SizedBox.shrink();
    }

    // Check for position changes
    final userId = player['userId'];
    final hasPositionChange = userId != null && _controller.recentChanges.any(
      (change) => change.userId == userId,
    );

    // Get the change safely
    final change = _getPlayerChange(player);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: index % 2 == 0
            ? Colors.white
            : AppTheme.primaryColor.withOpacity(0.02),
        // Add subtle border for changed rows
        border: hasPositionChange && change != null
            ? Border.all(
                color: change.isUp 
                    ? Colors.green.withOpacity(0.3)
                    : Colors.red.withOpacity(0.3),
                width: 1,
              )
            : null,
        // Add subtle shadow for changed rows
        boxShadow: hasPositionChange && change != null
            ? [
                BoxShadow(
                  color: change.isUp 
                      ? Colors.green.withOpacity(0.1)
                      : Colors.red.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Rank with position change indicator
          SizedBox(
            width: 40,
            child: _buildRankWidget(player, isCurrentUser, hasPositionChange),
          ),
          const SizedBox(width: 8),

          // Player Picture
          SizedBox(
            width: 50,
            child: CircleAvatar(
              radius: 18,
              backgroundColor: isCurrentUser
                  ? Colors.green.withOpacity(0.2)
                  : Colors.grey[300],
              child: Icon(
                Icons.person,
                color: isCurrentUser ? Colors.green[700] : Colors.grey[600],
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Player Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (player['userDisplayName']?.toString() ?? player['name']?.toString() ?? 'Unknown'),
                  style: GoogleFonts.poppins(
                    color: isCurrentUser ? Colors.green[700] : Colors.black87,
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Text(
                  (player['teamName']?.toString() ?? player['team']?.toString() ?? 'Unknown Team'),
                  style: GoogleFonts.poppins(
                    color: isCurrentUser ? Colors.green[600] : Colors.grey[600],
                    fontSize: 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Points/Rating
          SizedBox(
            width: 50,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _getRatingColor(
                  widget.selectedViewType == 'seasonal' 
                    ? (player['totalSeasonPoints'] ?? player['totalPoints'] ?? 0)
                    : (player['totalPoints'] ?? player['rating'] ?? 0)
                ),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  widget.selectedViewType == 'seasonal' 
                    ? (player['totalSeasonPoints'] ?? player['totalPoints'] ?? 0).toString()
                    : (player['totalPoints'] ?? player['rating'] ?? 0).toString(),
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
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
  Widget _buildRankWidget(Map<String, dynamic> player, bool isCurrentUser, bool hasPositionChange) {
    final rank = player['rank'] ?? 0;
    
    return Row(
      children: [
        Expanded(
          child: Text(
            rank.toString().padLeft(2, '0'),
            style: GoogleFonts.poppins(
              color: isCurrentUser ? Colors.green[700] : AppTheme.primaryColor,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        if (hasPositionChange) _buildPositionChangeIndicator(player),
      ],
    );
  }

  /// Build position change indicator
  Widget _buildPositionChangeIndicator(Map<String, dynamic> player) {
    try {
      final userId = player['userId'];
      if (userId == null) return const SizedBox.shrink();
      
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
          color: change.isUp ? Colors.green : Colors.red,
          shape: BoxShape.circle,
        ),
        child: Icon(
          change.isUp ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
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
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            color: AppTheme.primaryColor,
          ),
          SizedBox(height: 16),
          Text(
            "Loading rankings...",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  /// Build error state
  Widget _buildErrorState() {
    return Obx(() => Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline,
            color: Colors.grey,
            size: 48,
          ),
          const SizedBox(height: 16),
          Text(
            _controller.errorMessage.value,
            style: GoogleFonts.poppins(
              color: Colors.grey[600],
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              if (widget.selectedViewType == 'seasonal') {
                _controller.loadSeasonalRankings();
              } else {
                _controller.loadWeeklyStandings(widget.selectedWeek);
              }
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    ));
  }

  /// Build empty state
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            widget.selectedViewType == 'weekly' ? Icons.calendar_today : Icons.people,
            color: Colors.grey[400],
            size: 48,
          ),
          const SizedBox(height: 16),
          Text(
            widget.selectedViewType == 'weekly'
                ? "No ranking on Week ${widget.selectedWeek}"
                : "No Users found",
            style: GoogleFonts.poppins(
              color: Colors.grey[400],
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (widget.selectedViewType == 'weekly')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                "This week's rankings are not available yet",
                style: GoogleFonts.poppins(
                  color: Colors.grey[500],
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Get rating color based on points
  Color _getRatingColor(int? rating) {
    final points = rating ?? 0;
    if (points >= 1200) return Colors.green;
    if (points >= 1000) return Colors.blue;
    if (points >= 800) return Colors.orange;
    return Colors.red;
  }
}
