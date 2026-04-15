import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../widgets/main_app_bar.dart';
import '../../controllers/weekly_performance_controller.dart';
import '../../services/auth_service.dart';
import '../../widgets/skeleton_widgets.dart';
import '../../utils/responsive.dart';
import '../../routes/app_router.dart';

class TeamPerformanceScreen extends StatefulWidget {
  const TeamPerformanceScreen({Key? key}) : super(key: key);

  @override
  State<TeamPerformanceScreen> createState() => _TeamPerformanceScreenState();
}

class _TeamPerformanceScreenState extends State<TeamPerformanceScreen>
    with TickerProviderStateMixin {
  final WeeklyPerformanceController _weeklyController =
      Get.find<WeeklyPerformanceController>();
  final AuthService _authService = Get.find<AuthService>();

  late TabController _tabController;
  String _currentUserId = '';
  bool _isLoadingUser = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _getCurrentUserInfo();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentUserInfo() async {
    try {
      final user = _authService.user.value;
      if (user != null) {
        setState(() {
          _currentUserId = user.uid;
          _isLoadingUser = false;
        });

        // Load team performance data
        await _weeklyController.loadTeamHistory(_currentUserId);
      } else {
        setState(() {
          _isLoadingUser = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingUser = false;
      });
      print('Error getting current user: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingUser) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: MainAppBar(
        title: 'Team Performance',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.home,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Padding(
                padding: Responsive.responsivePadding(context),
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: AppTheme.primaryColor,
                  indicatorWeight: 3,
                  labelColor: AppTheme.primaryColor,
                  unselectedLabelColor: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant,
                  labelStyle: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 16,
                      tablet: 17,
                      desktop: 18,
                    ),
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    fontWeight: FontWeight.w400,
                  ),
                  tabs: [
                    Tab(
                      icon: Icon(
                        Icons.dashboard,
                        size: Responsive.isMobile(context)
                            ? 20.0
                            : Responsive.isTablet(context)
                            ? 24.0
                            : 28.0,
                      ),
                      text: 'Overview',
                    ),
                    Tab(
                      icon: Icon(
                        Icons.timeline,
                        size: Responsive.isMobile(context)
                            ? 20.0
                            : Responsive.isTablet(context)
                            ? 24.0
                            : 28.0,
                      ),
                      text: 'History',
                    ),
                    Tab(
                      icon: Icon(
                        Icons.analytics,
                        size: Responsive.isMobile(context)
                            ? 20.0
                            : Responsive.isTablet(context)
                            ? 24.0
                            : 28.0,
                      ),
                      text: 'Stats',
                    ),
                  ],
                ), // end TabBar
              ), // end Padding
            ), // end ConstrainedBox
          ), // end Center
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildOverviewTab(), _buildHistoryTab(), _buildStatsTab()],
      ),
    );
  }

  Widget _buildOverviewTab() {
    return Obx(() {
      if (_weeklyController.isLoading.value) {
        return _buildLoadingView();
      }

      final teamHistory = _weeklyController.teamHistory.value;
      if (teamHistory == null) {
        return _buildNoDataView();
      }

      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: SingleChildScrollView(
            padding: Responsive.responsivePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPerformanceSummary(teamHistory),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 32.0
                      : 40.0,
                ),
                _buildRankingSummary(teamHistory),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 32.0
                      : 40.0,
                ),
                _buildBestWorstWeeks(teamHistory),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 32.0
                      : 40.0,
                ),
                _buildRecentPerformance(),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildHistoryTab() {
    return Obx(() {
      if (_weeklyController.isLoading.value) {
        return _buildLoadingView();
      }

      final gameweekHistory = _weeklyController.getGameweekHistoryForChart();
      if (gameweekHistory.isEmpty) {
        return _buildNoDataView();
      }

      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: SingleChildScrollView(
            padding: Responsive.responsivePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPerformanceChart(gameweekHistory),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 32.0
                      : 40.0,
                ),
                _buildGameweekHistoryList(gameweekHistory),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildStatsTab() {
    return Obx(() {
      if (_weeklyController.isLoading.value) {
        return _buildLoadingView();
      }

      final teamHistory = _weeklyController.teamHistory.value;
      if (teamHistory == null) {
        return _buildNoDataView();
      }

      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: SingleChildScrollView(
            padding: Responsive.responsivePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailedStats(teamHistory),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 32.0
                      : 40.0,
                ),
                _buildPerformanceTrend(),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 32.0
                      : 40.0,
                ),
                _buildSeasonSummary(teamHistory),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildPerformanceSummary(Map<String, dynamic> teamHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Performance Summary',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Total Points',
                    '${_weeklyController.getTotalPoints()}',
                    Icons.star,
                    Colors.amber,
                  ),
                ),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 16.0
                      : 20.0,
                ),
                Expanded(
                  child: _buildStatCard(
                    'Average Points',
                    '${_weeklyController.getAveragePoints().toStringAsFixed(1)}',
                    Icons.trending_up,
                    Colors.green,
                  ),
                ),
              ],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Gameweeks',
                    '${teamHistory['totalGameweeks'] ?? 0}',
                    Icons.calendar_today,
                    Colors.blue,
                  ),
                ),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 16.0
                      : 20.0,
                ),
                Expanded(
                  child: _buildStatCard(
                    'Current Rank',
                    '${_weeklyController.getCurrentRank()}',
                    Icons.emoji_events,
                    Colors.purple,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankingSummary(Map<String, dynamic> teamHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ranking Summary',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Highest Rank',
                    '${_weeklyController.getHighestRank()}',
                    Icons.keyboard_arrow_up,
                    Colors.green,
                  ),
                ),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 16.0
                      : 20.0,
                ),
                Expanded(
                  child: _buildStatCard(
                    'Lowest Rank',
                    '${_weeklyController.getLowestRank()}',
                    Icons.keyboard_arrow_down,
                    Colors.red,
                  ),
                ),
              ],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Container(
              padding: Responsive.responsivePadding(context),
              decoration: BoxDecoration(
                color: _getTrendColor().withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _getTrendColor().withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    _getTrendIcon(),
                    color: _getTrendColor(),
                    size: Responsive.isMobile(context)
                        ? 24.0
                        : Responsive.isTablet(context)
                        ? 28.0
                        : 32.0,
                  ),
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Performance Trend',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          _getTrendText(),
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 16,
                              tablet: 17,
                              desktop: 18,
                            ),
                            fontWeight: FontWeight.bold,
                            color: _getTrendColor(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBestWorstWeeks(Map<String, dynamic> teamHistory) {
    final bestWeek = teamHistory['bestGameweek'];
    final worstWeek = teamHistory['worstGameweek'];

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Best & Worst Weeks',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: Responsive.responsivePadding(context),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.withOpacity(0.3)),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.trending_up,
                          color: Colors.green,
                          size: Responsive.isMobile(context)
                              ? 32.0
                              : Responsive.isTablet(context)
                              ? 36.0
                              : 40.0,
                        ),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 10.0
                              : 12.0,
                        ),
                        Text(
                          'Best Week',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          'GW ${bestWeek?['gameweek'] ?? 'Not available'}',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 18,
                              tablet: 20,
                              desktop: 22,
                            ),
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                        Text(
                          '${bestWeek?['points'] ?? 0} pts',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 16.0
                      : 20.0,
                ),
                Expanded(
                  child: Container(
                    padding: Responsive.responsivePadding(context),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.withOpacity(0.3)),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.trending_down,
                          color: Colors.red,
                          size: Responsive.isMobile(context)
                              ? 32.0
                              : Responsive.isTablet(context)
                              ? 36.0
                              : 40.0,
                        ),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 10.0
                              : 12.0,
                        ),
                        Text(
                          'Worst Week',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          'GW ${worstWeek?['gameweek'] ?? 'Not available'}',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 18,
                              tablet: 20,
                              desktop: 22,
                            ),
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                        Text(
                          '${worstWeek?['points'] ?? 0} pts',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentPerformance() {
    final gameweekHistory = _weeklyController.getGameweekHistoryForChart();
    final recentWeeks = gameweekHistory.length > 5
        ? gameweekHistory.sublist(gameweekHistory.length - 5)
        : gameweekHistory;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent Performance',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ...recentWeeks.asMap().entries.map(
              (entry) =>
                  _buildWeekRow(entry.value, entry.key, recentWeeks.length),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeekRow(
    Map<String, dynamic> week, [
    int? index,
    int? totalLength,
  ]) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      child: Row(
        children: [
          Container(
            width: Responsive.isMobile(context)
                ? 40.0
                : Responsive.isTablet(context)
                ? 48.0
                : 56.0,
            height: Responsive.isMobile(context)
                ? 40.0
                : Responsive.isTablet(context)
                ? 48.0
                : 56.0,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                'GW${week['gameweek']}',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 12,
                    tablet: 13,
                    desktop: 14,
                  ),
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${week['points']} points',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 16,
                      tablet: 17,
                      desktop: 18,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Rank: ${week['rank']}',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Container(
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
              color: (index != null && totalLength != null)
                  ? _getPercentileColor(index, totalLength)
                  : _getPointsColor(week['points']),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${week['points']}',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceChart(List<Map<String, dynamic>> gameweekHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Points Trend',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Container(
              height: Responsive.isMobile(context)
                  ? 200.0
                  : Responsive.isTablet(context)
                  ? 240.0
                  : 280.0,
              child: _buildSimpleChart(gameweekHistory),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleChart(List<Map<String, dynamic>> gameweekHistory) {
    if (gameweekHistory.isEmpty) {
      return Center(
        child: Text(
          'No data available',
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 14,
              tablet: 15,
              desktop: 16,
            ),
          ),
        ),
      );
    }

    final maxPoints = gameweekHistory
        .map((w) => w['points'] as int)
        .reduce((a, b) => a > b ? a : b);
    final minPoints = gameweekHistory
        .map((w) => w['points'] as int)
        .reduce((a, b) => a < b ? a : b);
    final range = maxPoints - minPoints;
    final rangeWithPadding = range > 0 ? range + 20 : 100;

    return LayoutBuilder(
      builder: (context, constraints) {
        final chartHeight = Responsive.isMobile(context)
            ? 200.0
            : Responsive.isTablet(context)
            ? 240.0
            : 280.0;
        return CustomPaint(
          size: Size(constraints.maxWidth, chartHeight),
          painter: ChartPainter(
            gameweekHistory,
            maxPoints,
            minPoints,
            rangeWithPadding,
          ),
        );
      },
    );
  }

  Widget _buildGameweekHistoryList(List<Map<String, dynamic>> gameweekHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'All Gameweeks',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ...gameweekHistory.asMap().entries.map(
              (entry) =>
                  _buildWeekRow(entry.value, entry.key, gameweekHistory.length),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailedStats(Map<String, dynamic> teamHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detailed Statistics',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            _buildStatRow('Total Points', '${teamHistory['totalPoints'] ?? 0}'),
            _buildStatRow(
              'Average Points',
              '${(teamHistory['averagePoints'] ?? 0).toStringAsFixed(1)}',
            ),
            _buildStatRow(
              'Total Gameweeks',
              '${teamHistory['totalGameweeks'] ?? 0}',
            ),
            _buildStatRow('Current Rank', '${teamHistory['currentRank'] ?? 0}'),
            _buildStatRow('Highest Rank', '${teamHistory['highestRank'] ?? 0}'),
            _buildStatRow('Lowest Rank', '${teamHistory['lowestRank'] ?? 0}'),
          ],
        ),
      ),
    );
  }

  Widget _buildPerformanceTrend() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Performance Analysis',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Container(
              padding: Responsive.responsivePadding(context),
              decoration: BoxDecoration(
                color: _getTrendColor().withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _getTrendColor().withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    _getTrendIcon(),
                    color: _getTrendColor(),
                    size: Responsive.isMobile(context)
                        ? 32.0
                        : Responsive.isTablet(context)
                        ? 36.0
                        : 40.0,
                  ),
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 16.0
                        : Responsive.isTablet(context)
                        ? 20.0
                        : 24.0,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Trend',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          _getTrendText(),
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 20,
                              tablet: 22,
                              desktop: 24,
                            ),
                            fontWeight: FontWeight.bold,
                            color: _getTrendColor(),
                          ),
                        ),
                        Text(
                          _getTrendDescription(),
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeasonSummary(Map<String, dynamic> teamHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Season Summary',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'You have participated in ${teamHistory['totalGameweeks'] ?? 0} gameweeks this season, '
              'accumulating a total of ${teamHistory['totalPoints'] ?? 0} points. '
              'Your average performance is ${(teamHistory['averagePoints'] ?? 0).toStringAsFixed(1)} points per gameweek.',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 16,
                  tablet: 17,
                  desktop: 18,
                ),
                color: Colors.grey[700],
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: color,
            size: Responsive.isMobile(context)
                ? 24.0
                : Responsive.isTablet(context)
                ? 28.0
                : 32.0,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 10.0
                : 12.0,
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 20,
                tablet: 22,
                desktop: 24,
              ),
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 6.0
                : 8.0,
          ),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 12,
                tablet: 13,
                desktop: 14,
              ),
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 18,
              ),
              color: Colors.grey[700],
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 18,
              ),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: ListView.builder(
          padding: Responsive.responsivePadding(context),
          itemCount: 5,
          itemBuilder: (context, index) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              child: const CardSkeleton(),
            );
          },
        ),
      ),
    );
  }

  Widget _buildNoDataView() {
    return Center(
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.analytics_outlined,
              size: Responsive.isMobile(context)
                  ? 64.0
                  : Responsive.isTablet(context)
                  ? 72.0
                  : 80.0,
              color: Colors.grey[400],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'No Performance Data',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Text(
              'Your team performance data will appear here once you start playing.',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Color _getTrendColor() {
    final trend = _weeklyController.getPerformanceTrend(_currentUserId);
    switch (trend) {
      case 'improving':
        return Colors.green;
      case 'declining':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  IconData _getTrendIcon() {
    final trend = _weeklyController.getPerformanceTrend(_currentUserId);
    switch (trend) {
      case 'improving':
        return Icons.trending_up;
      case 'declining':
        return Icons.trending_down;
      default:
        return Icons.trending_flat;
    }
  }

  String _getTrendText() {
    final trend = _weeklyController.getPerformanceTrend(_currentUserId);
    switch (trend) {
      case 'improving':
        return 'Improving';
      case 'declining':
        return 'Declining';
      default:
        return 'Stable';
    }
  }

  String _getTrendDescription() {
    final trend = _weeklyController.getPerformanceTrend(_currentUserId);
    switch (trend) {
      case 'improving':
        return 'Your performance is getting better';
      case 'declining':
        return 'Your performance needs attention';
      default:
        return 'Your performance is consistent';
    }
  }

  Color _getPointsColor(int points) {
    if (points >= 80) return Colors.green;
    if (points >= 60) return Colors.blue;
    if (points >= 40) return Colors.orange;
    return Colors.red;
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

class ChartPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final int maxPoints;
  final int minPoints;
  final int range;

  ChartPainter(this.data, this.maxPoints, this.minPoints, this.range);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final paint = Paint()
      ..color = AppTheme.primaryColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = AppTheme.primaryColor.withOpacity(0.1)
      ..style = PaintingStyle.fill;

    final pointPaint = Paint()
      ..color = AppTheme.primaryColor
      ..style = PaintingStyle.fill;

    final path = Path();
    final fillPath = Path();

    final stepX = size.width / (data.length - 1);
    final stepY = size.height / range;

    // Start the path
    final firstPoint = Offset(
      0,
      size.height - ((data.first['points'] as int) - minPoints) * stepY,
    );
    path.moveTo(firstPoint.dx, firstPoint.dy);
    fillPath.moveTo(firstPoint.dx, size.height);

    for (int i = 0; i < data.length; i++) {
      final x = i * stepX;
      final y = size.height - ((data[i]['points'] as int) - minPoints) * stepY;
      final point = Offset(x, y);

      if (i > 0) {
        path.lineTo(point.dx, point.dy);
      }
      fillPath.lineTo(point.dx, point.dy);

      // Draw point
      canvas.drawCircle(point, 4, pointPaint);
    }

    // Complete the fill path
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Draw filled area
    canvas.drawPath(fillPath, fillPaint);

    // Draw line
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
