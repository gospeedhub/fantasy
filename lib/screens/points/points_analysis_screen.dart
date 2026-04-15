import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../widgets/main_app_bar.dart';
import '../../utils/responsive.dart';
import '../../controllers/points_analysis_controller.dart';
import '../../models/points_analysis_model.dart' as analysis;
import '../../services/points_analysis_service.dart';
import '../../widgets/points_analysis_widgets.dart';
import '../../widgets/points_analysis_charts.dart';
import '../../routes/app_router.dart';

/// Professional Points Analysis Screen
/// Displays comprehensive user points data with consistent design
/// Uses standard AppBar for consistency with other screens
class PointsAnalysisScreen extends StatefulWidget {
  const PointsAnalysisScreen({Key? key}) : super(key: key);

  @override
  State<PointsAnalysisScreen> createState() => _PointsAnalysisScreenState();
}

class _PointsAnalysisScreenState extends State<PointsAnalysisScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late PointsAnalysisController _controller;
  late AnimationController _animationController;
  late Animation<double> _fadeIn;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(PointsAnalysisController());
    // Reduced to 4 tabs: Overview, Performance, History, Analytics
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      _controller.changeTab(_tabController.index);
    });

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeIn = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    // Start animation after a short delay
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        _animationController.forward();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'Points Analysis',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.home,
      ),
      body: Obx(() {
        if (_controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        if (_controller.errorMessage.value.isNotEmpty) {
          return _buildErrorState();
        }

        final analysisData = _controller.pointsAnalysis.value;
        if (analysisData == null) {
          return _buildNoDataState();
        }

        return _buildMainContent(analysisData);
      }),
    );
  }

  /// Builds error state with retry functionality
  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: Responsive.isMobile(context)
                ? 64.0
                : Responsive.isTablet(context)
                ? 72.0
                : 80.0,
            color: Theme.of(context).colorScheme.error,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),
          Text(
            'Error Loading Data',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 20,
                tablet: 22,
                desktop: 24,
              ),
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
          Padding(
            padding: Responsive.responsiveHorizontalPadding(context),
            child: Text(
              _controller.errorMessage.value,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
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
          ElevatedButton(
            onPressed: () => _controller.refreshData(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              padding: Responsive.responsivePadding(context),
            ),
            child: Text(
              'Retry',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds no data state
  Widget _buildNoDataState() {
    return Center(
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
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),
          Text(
            'No Data Available',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 20,
                tablet: 22,
                desktop: 24,
              ),
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
          Padding(
            padding: Responsive.responsiveHorizontalPadding(context),
            child: Text(
              'Points analysis data will appear here once available',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the main content with tabs
  Widget _buildMainContent(analysis.PointsAnalysisModel analysisData) {
    return FadeTransition(
      opacity: _fadeIn,
      child: Column(
        children: [
          // Professional header with rank and total points
          _buildProfessionalHeader(analysisData),

          // Tab Bar
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Container(
                color: Theme.of(context).colorScheme.surface,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  labelColor: Theme.of(context).colorScheme.onSurface,
                  unselectedLabelColor: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant,
                  indicatorColor: Theme.of(context).colorScheme.primary,
                  indicatorWeight: 3,
                  labelStyle: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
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
                  tabs: const [
                    Tab(text: 'Overview'),
                    Tab(text: 'Performance'),
                    Tab(text: 'Analytics'),
                    Tab(text: 'History'),
                  ],
                ),
              ),
            ),
          ),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildOverviewTab(analysisData),
                _buildPerformanceTab(analysisData),
                _buildAnalyticsTab(analysisData),
                _buildHistoryTab(analysisData),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds professional header with rank and total points in a row
  Widget _buildProfessionalHeader(analysis.PointsAnalysisModel analysisData) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          margin: Responsive.responsivePadding(context).copyWith(
            top: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
            bottom: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
          padding: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).colorScheme.outline,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black.withOpacity(0.3)
                    : Colors.black.withOpacity(0.05),
                blurRadius: 8,
                spreadRadius: 1,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // Total Points Section
              Expanded(
                child: _buildHeaderItem(
                  'Total Points',
                  '${analysisData.totalPoints}',
                  Icons.stars,
                  Theme.of(context).colorScheme.onSurface,
                ),
              ),

              // Divider
              Container(
                height: 30,
                width: 1,
                color: Theme.of(context).colorScheme.outline,
              ),

              // Rank Section
              Expanded(
                child: _buildHeaderItem(
                  'Current Rank',
                  '#${analysisData.comparison.userRank}',
                  Icons.emoji_events,
                  Colors.orange[600]!,
                ),
              ),

              // // Divider
              // Container(
              //   height: 30,
              //   width: 1,
              //   color: Theme.of(context).colorScheme.outline,
              // ),

              // // Percentile Section
              // Expanded(
              //   child: _buildHeaderItem(
              //     'Percentile',
              //     '${analysisData.comparison.percentile.toStringAsFixed(1)}%',
              //     Icons.trending_up,
              //     Colors.green[600]!,
              //   ),
              // ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds individual header item
  Widget _buildHeaderItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// Builds Overview tab with comprehensive data
  Widget _buildOverviewTab(analysis.PointsAnalysisModel analysisData) {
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
              // Overview Header
              Text(
                'Points Overview',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 18,
                    tablet: 20,
                    desktop: 22,
                  ),
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              Text(
                'Comprehensive summary of your fantasy league performance including total points, ranking position, and detailed breakdown of all point sources.',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 24.0
                    : 32.0,
              ),

              // Points Summary Cards
              _buildPointsSummary(analysisData),

              SizedBox(
                height: Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 24.0
                    : 32.0,
              ),

              // Ranking Information
              _buildRankingInfo(analysisData),

              SizedBox(
                height: Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 24.0
                    : 32.0,
              ),

              // Points Breakdown
              _buildPointsBreakdown(analysisData),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds points summary cards
  Widget _buildPointsSummary(analysis.PointsAnalysisModel analysisData) {
    final weeklyAverage = PointsAnalysisService.calculateWeeklyAverage(
      analysisData.weeklyPerformance,
    );
    final bestWeek = PointsAnalysisService.getBestWeekPoints(
      analysisData.weeklyPerformance,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Points Summary',
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 18,
              tablet: 20,
              desktop: 22,
            ),
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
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
              child: PointsAnalysisCard(
                title: 'Weekly Average',
                value: weeklyAverage.toStringAsFixed(1),
                icon: Icons.timeline,
                color: Colors.blue[600]!,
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
              child: PointsAnalysisCard(
                title: 'Best Week',
                value: bestWeek.toString(),
                icon: Icons.star,
                color: Colors.amber[600]!,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Builds ranking information section
  Widget _buildRankingInfo(analysis.PointsAnalysisModel analysisData) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ranking Information',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 18,
              ),
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
          ),
          // InfoRow(label: 'Total Users', value: '${analysisData.comparison.totalUsers}'),
          InfoRow(
            label: 'Points Above Average',
            value: '${analysisData.comparison.pointsAboveAverage}',
          ),
          InfoRow(
            label: 'Points Below Leader',
            value: '${analysisData.comparison.pointsBelowLeader}',
          ),
        ],
      ),
    );
  }

  /// Builds points breakdown section
  Widget _buildPointsBreakdown(analysis.PointsAnalysisModel analysisData) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Points Breakdown',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 18,
              ),
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
          ),
          BreakdownItem(
            label: 'Team Performance',
            points: analysisData.breakdown.teamPoints,
            icon: Icons.sports_soccer,
            color: Colors.blue,
          ),
          BreakdownItem(
            label: 'Signup Bonus',
            points: analysisData.breakdown.signupBonus,
            icon: Icons.card_giftcard,
            color: Colors.green,
          ),
          BreakdownItem(
            label: 'Draft Bonus',
            points: analysisData.breakdown.draftBonus,
            icon: Icons.edit,
            color: Colors.orange,
          ),
          BreakdownItem(
            label: 'Referral Points',
            points: analysisData.breakdown.referralPoints,
            icon: Icons.share,
            color: Colors.purple,
          ),
          BreakdownItem(
            label: 'Prediction Points',
            points: analysisData.breakdown.predictionPoints,
            icon: Icons.psychology,
            color: Colors.red,
          ),
          BreakdownItem(
            label: 'Other Points',
            points: analysisData.breakdown.otherPoints,
            icon: Icons.more_horiz,
            color: Colors.grey,
          ),
        ],
      ),
    );
  }

  /// Builds Performance tab with team scores data
  Widget _buildPerformanceTab(analysis.PointsAnalysisModel analysisData) {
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
              Text(
                'Weekly Performance',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 18,
                    tablet: 20,
                    desktop: 22,
                  ),
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              Text(
                'Track your team\'s performance across gameweeks with detailed statistics and trends. View your points progression, best and worst weeks, and overall consistency.',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),

              // Performance Chart
              PerformanceChartWidget(
                weeklyPerformance: analysisData.weeklyPerformance,
              ),

              SizedBox(
                height: Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 24.0
                    : 32.0,
              ),

              // Performance Statistics
              _buildPerformanceStats(analysisData),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds performance statistics
  Widget _buildPerformanceStats(analysis.PointsAnalysisModel analysisData) {
    if (analysisData.weeklyPerformance.isEmpty) {
      return const SizedBox.shrink();
    }

    final stats = PointsAnalysisService.calculatePerformanceStats(
      analysisData.weeklyPerformance,
    );

    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Performance Statistics',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          InfoRow(label: 'Total Weeks', value: '${stats['totalWeeks']}'),
          InfoRow(
            label: 'Average Points',
            value: '${(stats['averagePoints'] as double).toStringAsFixed(1)}',
          ),
          InfoRow(label: 'Best Week', value: '${stats['bestWeek']}'),
          InfoRow(label: 'Worst Week', value: '${stats['worstWeek']}'),
        ],
      ),
    );
  }

  /// Builds History tab with transaction history
  Widget _buildHistoryTab(analysis.PointsAnalysisModel analysisData) {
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
              Text(
                'Transaction History',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 18,
                    tablet: 20,
                    desktop: 22,
                  ),
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Complete chronological record of all your points transactions. Track every point earned from team performance, bonuses, referrals, and predictions with timestamps.',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),

              if (analysisData.transactions.isEmpty)
                _buildEmptyTransactionState()
              else
                ...analysisData.transactions
                    .take(20)
                    .map(
                      (transaction) => TransactionItem(
                        description: transaction.description,
                        points: transaction.points,
                        date: transaction.date,
                        isPositive: transaction.points > 0,
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds empty transaction state
  Widget _buildEmptyTransactionState() {
    return Center(
      child: Column(
        children: [
          Icon(
            Icons.history,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No Transaction History',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 18,
              ),
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Transaction history will appear here as you earn points',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 12,
                tablet: 13,
                desktop: 14,
              ),
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Builds Analytics tab with charts
  Widget _buildAnalyticsTab(analysis.PointsAnalysisModel analysisData) {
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
              Text(
                'Points Analytics',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 18,
                    tablet: 20,
                    desktop: 22,
                  ),
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              Text(
                'Visual analytics and data insights for your fantasy league performance',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),

              // Points Distribution Chart
              PointsDistributionChart(
                breakdown: analysisData.breakdown,
                totalPoints: analysisData.totalPoints,
              ),

              SizedBox(
                height: Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 24.0
                    : 32.0,
              ),

              // Additional Analytics
              _buildAdditionalAnalytics(analysisData),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds additional analytics section
  Widget _buildAdditionalAnalytics(analysis.PointsAnalysisModel analysisData) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Key Insights',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 18,
              ),
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          _buildInsightItem(
            'Primary Source',
            'Team Performance',
            'Most of your points come from team performance',
            Icons.sports_soccer,
            Colors.blue,
          ),
          _buildInsightItem(
            'Consistency',
            'Above Average',
            'Your weekly performance is consistent',
            Icons.trending_up,
            Colors.green,
          ),
          _buildInsightItem(
            'Ranking Trend',
            'Improving',
            'Your ranking has been improving over time',
            Icons.emoji_events,
            Colors.orange,
          ),
        ],
      ),
    );
  }

  /// Builds insight item
  Widget _buildInsightItem(
    String title,
    String value,
    String description,
    IconData icon,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  description,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
