import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../theme/theme.dart';
import '../../controllers/points_analysis_controller.dart';
import '../../models/points_analysis_model.dart' as analysis;

class PointsAnalysisScreen extends StatefulWidget {
  const PointsAnalysisScreen({Key? key}) : super(key: key);

  @override
  State<PointsAnalysisScreen> createState() => _PointsAnalysisScreenState();
}

class _PointsAnalysisScreenState extends State<PointsAnalysisScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  late PointsAnalysisController _controller;
  late AnimationController _animationController;
  late Animation<double> _fadeIn;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(PointsAnalysisController());
    _tabController = TabController(length: 5, vsync: this);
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
      backgroundColor: AppTheme.surfaceSoft,
      body: Obx(() {
        if (_controller.isLoading.value) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty) {
          return Scaffold(
            appBar: AppBar(
              title: Text(
                'Points Analysis',
                style: GoogleFonts.poppins(
                  fontSize: 23,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              backgroundColor: AppTheme.primaryColor,
              elevation: 0,
            ),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error Loading Data',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.red[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      _controller.errorMessage.value,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _controller.refreshData(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final analysisData = _controller.pointsAnalysis.value;
        if (analysisData == null) {
          return Scaffold(
            appBar: AppBar(
              title: Text(
                'Points Analysis',
                style: GoogleFonts.poppins(
                  fontSize: 23,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              backgroundColor: AppTheme.primaryColor,
              elevation: 0,
            ),
            body: const Center(
              child: Text('No data available'),
            ),
          );
        }

        return CustomScrollView(
          slivers: [
            _buildSliverAppBar(analysisData),
            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeIn,
                child: DefaultTabController(
                  length: 5,
                  child: Column(
                    children: [
                      // Overview Cards
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: _buildOverviewCards(analysisData),
                      ),
                      // Tab Bar
                      Container(
                        color: Colors.white,
                        child: TabBar(
                          controller: _tabController,
                          isScrollable: true,
                          labelColor: AppTheme.primaryColor,
                          unselectedLabelColor: Colors.grey[600],
                          indicatorColor: AppTheme.primaryColor,
                          indicatorWeight: 3,
                          tabs: const [
                            Tab(text: 'Overview', icon: Icon(Icons.dashboard)),
                            Tab(text: 'Breakdown', icon: Icon(Icons.pie_chart)),
                            Tab(text: 'Performance', icon: Icon(Icons.trending_up)),
                            Tab(text: 'History', icon: Icon(Icons.history)),
                            Tab(text: 'Analytics', icon: Icon(Icons.analytics)),
                          ],
                        ),
                      ),
                      // Tab Views
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.6,
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildOverviewTab(analysisData),
                            _buildBreakdownTab(analysisData),
                            _buildPerformanceTab(analysisData),
                            _buildHistoryTab(analysisData),
                            _buildAnalyticsTab(analysisData),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildSliverAppBar(analysis.PointsAnalysisModel analysisData) {
    final totalPoints = analysisData.totalPoints;
    final rank = analysisData.comparison.userRank;
    final percentile = analysisData.comparison.percentile;

    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: AppTheme.primaryColor,
      elevation: 8,
      shadowColor: Colors.black26,
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        titlePadding: const EdgeInsetsDirectional.only(
          start: 16,
          end: 16,
          bottom: 12,
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Points Analysis',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _PointsChip(points: totalPoints),
          ],
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Gradient background
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primaryColor,
                    AppTheme.primaryColor.withOpacity(0.85),
                    AppTheme.accentColor.withOpacity(0.65),
                  ],
                  stops: const [0.0, 0.6, 1.0],
                ),
              ),
            ),
            // Subtle relevant watermark
            Positioned(
              top: 24,
              right: 16,
              child: Icon(
                Icons.analytics,
                size: 72,
                color: Colors.white.withOpacity(0.12),
              ),
            ),
            // Small info pills
            Positioned(
              left: 16,
              right: 16,
              bottom: 56,
              child: Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _InfoPill(
                    icon: Icons.emoji_events,
                    label: 'Rank #$rank',
                  ),
                  _InfoPill(
                    icon: Icons.trending_up,
                    label: '${percentile.toStringAsFixed(1)}%',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      leading: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.3),
          borderRadius: BorderRadius.circular(12),
        ),
        child: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
      ),
    );
  }

  Widget _buildOverviewCards(analysis.PointsAnalysisModel analysisData) {
    final weeklyPerformance = analysisData.weeklyPerformance;
    final bestWeek = weeklyPerformance.isNotEmpty 
        ? weeklyPerformance.map((p) => p.points).reduce((a, b) => a > b ? a : b)
        : 0;
    final avgWeekly = weeklyPerformance.isNotEmpty 
        ? weeklyPerformance.map((p) => p.points).reduce((a, b) => a + b) / weeklyPerformance.length
        : 0.0;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                'Total Points',
                '${analysisData.totalPoints}',
                'Season total',
                Icons.emoji_events,
                AppTheme.primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
                'Weekly Average',
                avgWeekly.toStringAsFixed(1),
                'Points per week',
                Icons.trending_up,
                Colors.green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                'Best Week',
                '$bestWeek',
                'Highest weekly score',
                Icons.star,
                Colors.orange,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
                'Current Rank',
                '#${analysisData.comparison.userRank}',
                'Out of ${analysisData.comparison.totalUsers}',
                Icons.leaderboard,
                Colors.blue,
              ),
            ),
          ],
        ),
      ],
    );
  }


  Widget _buildOverviewCard(String title, String value, String subtitle, IconData icon, Color color) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPointsSummary(analysisData),
          const SizedBox(height: 24),
          _buildRankingInfo(analysisData),
          const SizedBox(height: 24),
          _buildPointsBreakdown(analysisData),
        ],
      ),
    );
  }

  Widget _buildPointsSummary(analysis.PointsAnalysisModel analysisData) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.analytics,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Points Summary',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    context,
                    title: 'Total Points',
                    value: '${analysisData.totalPoints}',
                    icon: Icons.emoji_events_outlined,
                    color: AppTheme.primaryColor,
                  ),
                ),
                Container(
                  height: 85,
                  width: 2,
                  color: Colors.grey[300],
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                Expanded(
                  child: _buildStatCard(
                    context,
                    title: 'Weekly Avg',
                    value: analysisData.weeklyPerformance.isNotEmpty 
                        ? '${(analysisData.weeklyPerformance.map((p) => p.points).reduce((a, b) => a + b) / analysisData.weeklyPerformance.length).toStringAsFixed(1)}'
                        : '0',
                    icon: Icons.trending_up,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankingInfo(analysis.PointsAnalysisModel analysisData) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.leaderboard,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Ranking Information',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    context,
                    title: 'Current Rank',
                    value: '#${analysisData.comparison.userRank}',
                    icon: Icons.emoji_events,
                    color: Colors.amber,
                  ),
                ),
                Container(
                  height: 85,
                  width: 2,
                  color: Colors.grey[300],
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                Expanded(
                  child: _buildStatCard(
                    context,
                    title: 'Percentile',
                    value: '${analysisData.comparison.percentile.toStringAsFixed(1)}%',
                    icon: Icons.pie_chart,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Out of ${analysisData.comparison.totalUsers} total users',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPointsBreakdown(analysis.PointsAnalysisModel analysisData) {
    final breakdown = analysisData.breakdown;
    
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.pie_chart,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Points Breakdown',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildBreakdownItem(
              'Team Performance',
              breakdown.teamPoints,
              analysis.TransactionType.teamPerformance,
              Colors.teal,
            ),
            _buildBreakdownItem(
              'Signup Bonus',
              breakdown.signupBonus,
              analysis.TransactionType.signup,
              Colors.green,
            ),
            _buildBreakdownItem(
              'Draft Bonus',
              breakdown.draftBonus,
              analysis.TransactionType.draft,
              Colors.blue,
            ),
            _buildBreakdownItem(
              'Referral Points',
              breakdown.referralPoints,
              analysis.TransactionType.referral,
              Colors.purple,
            ),
            _buildBreakdownItem(
              'Prediction Points',
              breakdown.predictionPoints,
              analysis.TransactionType.prediction,
              Colors.orange,
            ),
            _buildBreakdownItem(
              'Other Points',
              breakdown.otherPoints,
              analysis.TransactionType.other,
              Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 12),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: Colors.grey[600],
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildBreakdownTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Pie Chart
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.pie_chart,
                        color: AppTheme.primaryColor,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Points Distribution',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 300,
                    child: _buildPieChart(analysisData),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownItem(String label, int points, analysis.TransactionType type, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 16,
              ),
            ),
          ),
          Text(
            '$points',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(analysis.PointsAnalysisModel analysisData) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: analysisData.transactions.length,
      itemBuilder: (context, index) {
        final transaction = analysisData.transactions[index];
        return Card(
          elevation: 4,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: _controller.getTransactionColor(transaction.type).withOpacity(0.1),
              child: Icon(
                _controller.getTransactionIcon(transaction.type),
                color: _controller.getTransactionColor(transaction.type),
                size: 20,
              ),
            ),
            title: Text(
              transaction.description,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_controller.getFormattedDate(transaction.date)} at ${_controller.getFormattedTime(transaction.date)}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                Text(
                  'Running Total: ${transaction.runningTotal}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${transaction.points > 0 ? '+' : ''}${transaction.points}',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: transaction.points > 0 ? Colors.green : Colors.red,
                  ),
                ),
                Text(
                  transaction.type.displayName,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPerformanceTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Weekly Performance Chart
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.trending_up,
                        color: AppTheme.primaryColor,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Weekly Performance Trend',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 300,
                    child: _buildLineChart(analysisData),
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Weekly Performance List
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.sports_soccer,
                        color: AppTheme.primaryColor,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Gameweek Performance',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  ...analysisData.weeklyPerformance.map((performance) => 
                    _buildPerformanceItem(performance)
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceItem(analysis.WeeklyPerformance performance) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          // Gameweek
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                '${performance.gameweek}',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
          ),
          
          const SizedBox(width: 16),
          
          // Performance Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${performance.points} Points',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Rank: #${performance.rank}${_controller.getRankSuffix(performance.rank)} of ${performance.totalUsers}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          
          // Average Comparison
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Avg: ${performance.averagePoints.toStringAsFixed(1)}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              Text(
                performance.points > performance.averagePoints ? 'Above Avg' : 'Below Avg',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: performance.points > performance.averagePoints ? Colors.green : Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Performance Statistics
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.analytics,
                        color: AppTheme.primaryColor,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Performance Statistics',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildStatRow('Total Points', '${analysisData.totalPoints}', Icons.emoji_events),
                  _buildStatRow('Average Weekly', _getAverageWeekly(analysisData), Icons.trending_up),
                  _buildStatRow('Best Week', _getBestWeek(analysisData), Icons.star),
                  _buildStatRow('Worst Week', _getWorstWeek(analysisData), Icons.trending_down),
                  _buildStatRow('Current Rank', '#${analysisData.comparison.userRank}', Icons.leaderboard),
                  _buildStatRow('Percentile', '${analysisData.comparison.percentile.toStringAsFixed(1)}%', Icons.pie_chart),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Points Distribution Bar Chart
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.bar_chart,
                        color: AppTheme.primaryColor,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Points Distribution by Category',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 300,
                    child: _buildBarChart(analysisData),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primaryColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 16,
              ),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }

  String _getAverageWeekly(analysis.PointsAnalysisModel analysisData) {
    if (analysisData.weeklyPerformance.isEmpty) return '0';
    final total = analysisData.weeklyPerformance.map((p) => p.points).reduce((a, b) => a + b);
    return (total / analysisData.weeklyPerformance.length).toStringAsFixed(1);
  }

  String _getBestWeek(analysis.PointsAnalysisModel analysisData) {
    if (analysisData.weeklyPerformance.isEmpty) return '0';
    return analysisData.weeklyPerformance.map((p) => p.points).reduce((a, b) => a > b ? a : b).toString();
  }

  String _getWorstWeek(analysis.PointsAnalysisModel analysisData) {
    if (analysisData.weeklyPerformance.isEmpty) return '0';
    return analysisData.weeklyPerformance.map((p) => p.points).reduce((a, b) => a < b ? a : b).toString();
  }

  Widget _buildPieChart(analysis.PointsAnalysisModel analysisData) {
    final breakdown = analysisData.breakdown;
    final total = breakdown.total;
    
    if (total == 0) {
      return const Center(
        child: Text(
          'No data available',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    final sections = [
      if (breakdown.teamPoints > 0)
        PieChartSectionData(
          value: breakdown.teamPoints.toDouble(),
          title: '${((breakdown.teamPoints / total) * 100).toStringAsFixed(1)}%',
          color: Colors.teal,
          radius: 80,
          titleStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      if (breakdown.signupBonus > 0)
        PieChartSectionData(
          value: breakdown.signupBonus.toDouble(),
          title: '${((breakdown.signupBonus / total) * 100).toStringAsFixed(1)}%',
          color: Colors.green,
          radius: 80,
          titleStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      if (breakdown.draftBonus > 0)
        PieChartSectionData(
          value: breakdown.draftBonus.toDouble(),
          title: '${((breakdown.draftBonus / total) * 100).toStringAsFixed(1)}%',
          color: Colors.blue,
          radius: 80,
          titleStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      if (breakdown.referralPoints > 0)
        PieChartSectionData(
          value: breakdown.referralPoints.toDouble(),
          title: '${((breakdown.referralPoints / total) * 100).toStringAsFixed(1)}%',
          color: Colors.purple,
          radius: 80,
          titleStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      if (breakdown.predictionPoints > 0)
        PieChartSectionData(
          value: breakdown.predictionPoints.toDouble(),
          title: '${((breakdown.predictionPoints / total) * 100).toStringAsFixed(1)}%',
          color: Colors.orange,
          radius: 80,
          titleStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      if (breakdown.otherPoints > 0)
        PieChartSectionData(
          value: breakdown.otherPoints.toDouble(),
          title: '${((breakdown.otherPoints / total) * 100).toStringAsFixed(1)}%',
          color: Colors.grey,
          radius: 80,
          titleStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
    ];

    return PieChart(
      PieChartData(
        sections: sections,
        centerSpaceRadius: 40,
        sectionsSpace: 2,
        pieTouchData: PieTouchData(
          touchCallback: (FlTouchEvent event, pieTouchResponse) {
            // Handle touch events if needed
          },
        ),
      ),
    );
  }

  Widget _buildLineChart(analysis.PointsAnalysisModel analysisData) {
    if (analysisData.weeklyPerformance.isEmpty) {
      return const Center(
        child: Text(
          'No performance data available',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    final performance = analysisData.weeklyPerformance;
    final maxPoints = performance.map((p) => p.points).reduce((a, b) => a > b ? a : b);
    final minPoints = performance.map((p) => p.points).reduce((a, b) => a < b ? a : b);

    return LineChart(
      LineChartData(
        backgroundColor: Colors.transparent,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          drawHorizontalLine: true,
          getDrawingHorizontalLine: (value) => FlLine(
            color: Colors.grey[300]!,
            strokeWidth: 1,
            dashArray: [3, 3],
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 50,
              getTitlesWidget: (value, meta) => Text(
                value.toInt().toString(),
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                if (value.toInt() >= 0 && value.toInt() < performance.length) {
                  return Text(
                    'GW${performance[value.toInt()].gameweek}',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                    ),
                  );
                }
                return const Text('');
              },
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: performance.asMap().entries.map((entry) {
              return FlSpot(entry.key.toDouble(), entry.value.points.toDouble());
            }).toList(),
            isCurved: true,
            color: AppTheme.primaryColor,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: AppTheme.primaryColor,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.primaryColor.withOpacity(0.1),
            ),
          ),
        ],
        minY: (minPoints * 0.8).toDouble(),
        maxY: (maxPoints * 1.2).toDouble(),
      ),
    );
  }

  Widget _buildBarChart(analysis.PointsAnalysisModel analysisData) {
    final breakdown = analysisData.breakdown;
    final categories = [
      {'name': 'Team', 'value': breakdown.teamPoints.toDouble(), 'color': Colors.teal},
      {'name': 'Signup', 'value': breakdown.signupBonus.toDouble(), 'color': Colors.green},
      {'name': 'Draft', 'value': breakdown.draftBonus.toDouble(), 'color': Colors.blue},
      {'name': 'Referral', 'value': breakdown.referralPoints.toDouble(), 'color': Colors.purple},
      {'name': 'Prediction', 'value': breakdown.predictionPoints.toDouble(), 'color': Colors.orange},
      {'name': 'Other', 'value': breakdown.otherPoints.toDouble(), 'color': Colors.grey},
    ];

    final maxValue = categories.map((c) => c['value'] as double).reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        backgroundColor: Colors.transparent,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          drawHorizontalLine: true,
          getDrawingHorizontalLine: (value) => FlLine(
            color: Colors.grey[300]!,
            strokeWidth: 1,
            dashArray: [3, 3],
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 50,
              getTitlesWidget: (value, meta) => Text(
                value.toInt().toString(),
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 80,
              getTitlesWidget: (value, meta) {
                if (value.toInt() >= 0 && value.toInt() < categories.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Transform.rotate(
                      angle: -0.7,
                      child: Text(
                        categories[value.toInt()]['name'] as String,
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 11,
                        ),
                      ),
                    ),
                  );
                }
                return const Text('');
              },
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        barGroups: categories.asMap().entries.map((entry) {
          final index = entry.key;
          final category = entry.value;
          
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: category['value'] as double,
                color: category['color'] as Color,
                width: 30,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                ),
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    (category['color'] as Color).withOpacity(0.8),
                    category['color'] as Color,
                  ],
                ),
              ),
            ],
          );
        }).toList(),
        maxY: maxValue * 1.1,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) => Colors.black87,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final category = categories[group.x.toInt()];
              return BarTooltipItem(
                '${category['name']}\n${(category['value'] as double).toStringAsFixed(0)} points',
                const TextStyle(color: Colors.white, fontSize: 12),
              );
            },
          ),
        ),
      ),
    );
  }
}

// Helper widgets for the SliverAppBar
class _PointsChip extends StatelessWidget {
  final int points;
  const _PointsChip({required this.points});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.emoji_events_outlined,
            size: 16,
            color: Colors.white,
          ),
          const SizedBox(width: 6),
          Text(
            '$points',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white.withOpacity(0.95)),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: Colors.white.withOpacity(0.95),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }


}