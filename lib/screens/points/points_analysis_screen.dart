import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../theme/theme.dart';
import '../../controllers/points_analysis_controller.dart';
import '../../models/points_analysis_model.dart' as analysis;

/// Professional Points Analysis Screen
/// Displays comprehensive user points data with consistent design
/// Uses standard AppBar for consistency with other screens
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
      backgroundColor: AppTheme.surfaceSoft,
      appBar: _buildAppBar(),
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

  /// Builds the standard AppBar for consistency with other screens
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
        title: Text(
          'Points Analysis',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
      foregroundColor: Colors.white,
        elevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: Colors.white),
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
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No Data Available',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Points analysis data will appear here once available',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[500],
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
                Tab(text: 'Performance', icon: Icon(Icons.trending_up)),
                Tab(text: 'History', icon: Icon(Icons.history)),
                Tab(text: 'Analytics', icon: Icon(Icons.analytics)),
              ],
            ),
          ),
          
          // Tab Views
            Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildOverviewTab(analysisData),
                _buildPerformanceTab(analysisData),
                _buildHistoryTab(analysisData),
                _buildAnalyticsTab(analysisData),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds professional header with rank and total points in a row
  Widget _buildProfessionalHeader(analysis.PointsAnalysisModel analysisData) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
              color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
              AppTheme.primaryColor,
            ),
          ),
          
          // Divider
          Container(
            height: 40,
            width: 1,
            color: Colors.grey[300],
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
          
          // Divider
          Container(
            height: 40,
            width: 1,
            color: Colors.grey[300],
          ),
          
          // Percentile Section
          Expanded(
            child: _buildHeaderItem(
                'Percentile',
              '${analysisData.comparison.percentile.toStringAsFixed(1)}%',
                Icons.trending_up,
              Colors.green[600]!,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds individual header item
  Widget _buildHeaderItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(
          icon,
          color: color,
          size: 24,
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  /// Builds Overview tab with comprehensive data
  Widget _buildOverviewTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Points Summary Cards
          _buildPointsSummary(analysisData),
          
          const SizedBox(height: 20),
          
          // Ranking Information
          _buildRankingInfo(analysisData),
          
          const SizedBox(height: 20),
          
          // Points Breakdown
          _buildPointsBreakdown(analysisData),
        ],
      ),
    );
  }

  /// Builds points summary cards
  Widget _buildPointsSummary(analysis.PointsAnalysisModel analysisData) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Points Summary',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildSummaryCard(
                'Weekly Average',
                '${(analysisData.totalPoints / (analysisData.weeklyPerformance.length > 0 ? analysisData.weeklyPerformance.length : 1)).toStringAsFixed(1)}',
                Icons.timeline,
                Colors.blue[600]!,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSummaryCard(
                'Best Week',
                '${analysisData.weeklyPerformance.isNotEmpty ? analysisData.weeklyPerformance.map((w) => w.points).reduce((a, b) => a > b ? a : b) : 0}',
                Icons.star,
                Colors.amber[600]!,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Builds summary card
  Widget _buildSummaryCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
        ),
        const SizedBox(height: 4),
        Text(
            title,
          style: GoogleFonts.poppins(
            fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
          ),
        ),
      ],
      ),
    );
  }

  /// Builds ranking information section
  Widget _buildRankingInfo(analysis.PointsAnalysisModel analysisData) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
      color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
              fontSize: 16,
                      fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _buildInfoRow('Total Users', '${analysisData.comparison.totalUsers}'),
          _buildInfoRow('Points Above Average', '${analysisData.comparison.pointsAboveAverage}'),
          _buildInfoRow('Points Below Leader', '${analysisData.comparison.pointsBelowLeader}'),
        ],
      ),
    );
  }

  /// Builds info row
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
            label,
                        style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[600],
                        ),
                      ),
                      Text(
            value,
                        style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
                        ),
                      ),
                    ],
      ),
    );
  }

  /// Builds points breakdown section
  Widget _buildPointsBreakdown(analysis.PointsAnalysisModel analysisData) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
              fontSize: 16,
                      fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _buildBreakdownItem('Team Performance', analysisData.breakdown.teamPoints, Icons.sports_soccer, Colors.blue),
          _buildBreakdownItem('Signup Bonus', analysisData.breakdown.signupBonus, Icons.card_giftcard, Colors.green),
          _buildBreakdownItem('Draft Bonus', analysisData.breakdown.draftBonus, Icons.edit, Colors.orange),
          _buildBreakdownItem('Referral Points', analysisData.breakdown.referralPoints, Icons.share, Colors.purple),
          _buildBreakdownItem('Prediction Points', analysisData.breakdown.predictionPoints, Icons.psychology, Colors.red),
          _buildBreakdownItem('Other Points', analysisData.breakdown.otherPoints, Icons.more_horiz, Colors.grey),
        ],
      ),
    );
  }

  /// Builds breakdown item
  Widget _buildBreakdownItem(String label, int points, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ),
          Text(
            '$points',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds Performance tab with team scores data
  Widget _buildPerformanceTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
            'Weekly Performance',
                  style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          
          // Performance Chart
          Container(
            height: 300,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: _buildPerformanceChart(analysisData),
          ),
          
          const SizedBox(height: 20),
          
          // Performance Statistics
          _buildPerformanceStats(analysisData),
        ],
      ),
    );
  }

  /// Builds performance chart using team scores data
  Widget _buildPerformanceChart(analysis.PointsAnalysisModel analysisData) {
    if (analysisData.weeklyPerformance.isEmpty) {
      return Center(
        child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
            Icon(
              Icons.timeline,
              size: 48,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
                Text(
              'No Performance Data Available',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                color: Colors.grey[600],
                  ),
                ),
            const SizedBox(height: 8),
                Text(
              'Performance data will appear here once team scores are available',
                  style: GoogleFonts.poppins(
                fontSize: 12,
                    color: Colors.grey[500],
                  ),
              textAlign: TextAlign.center,
                ),
              ],
            ),
      );
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(show: true),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: GoogleFonts.poppins(fontSize: 10),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Text(
                  'Week ${value.toInt()}',
                  style: GoogleFonts.poppins(fontSize: 10),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          LineChartBarData(
            spots: analysisData.weeklyPerformance.asMap().entries.map((entry) {
              return FlSpot(entry.key.toDouble() + 1, entry.value.points.toDouble());
            }).toList(),
            isCurved: true,
            color: AppTheme.primaryColor,
            barWidth: 3,
            dotData: FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.primaryColor.withOpacity(0.1),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds performance statistics
  Widget _buildPerformanceStats(analysis.PointsAnalysisModel analysisData) {
    if (analysisData.weeklyPerformance.isEmpty) {
      return const SizedBox.shrink();
    }

    final totalWeeks = analysisData.weeklyPerformance.length;
    final totalPoints = analysisData.weeklyPerformance.fold(0, (sum, week) => sum + week.points);
    final averagePoints = totalPoints / totalWeeks;
    final bestWeek = analysisData.weeklyPerformance.map((w) => w.points).reduce((a, b) => a > b ? a : b);
    final worstWeek = analysisData.weeklyPerformance.map((w) => w.points).reduce((a, b) => a < b ? a : b);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _buildInfoRow('Total Weeks', '$totalWeeks'),
          _buildInfoRow('Average Points', averagePoints.toStringAsFixed(1)),
          _buildInfoRow('Best Week', '$bestWeek'),
          _buildInfoRow('Worst Week', '$worstWeek'),
        ],
      ),
    );
  }

  /// Builds History tab with transaction history
  Widget _buildHistoryTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
            'Transaction History',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
              color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  
          if (analysisData.transactions.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.history,
                    size: 48,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No Transaction History',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Transaction history will appear here as you earn points',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ...analysisData.transactions.take(20).map((transaction) => _buildTransactionItem(transaction)),
        ],
      ),
    );
  }

  /// Builds transaction item
  Widget _buildTransactionItem(analysis.PointsTransaction transaction) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: transaction.points > 0 ? Colors.green[100] : Colors.red[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              transaction.points > 0 ? Icons.add : Icons.remove,
              color: transaction.points > 0 ? Colors.green[700] : Colors.red[700],
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.description,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatDate(transaction.date),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
              Text(
            '${transaction.points > 0 ? '+' : ''}${transaction.points}',
                style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: transaction.points > 0 ? Colors.green[700] : Colors.red[700],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds Analytics tab with charts
  Widget _buildAnalyticsTab(analysis.PointsAnalysisModel analysisData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
            'Points Analytics',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
              color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
          
          // Points Distribution Chart
          Container(
                    height: 300,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                  ),
                ],
              ),
            child: _buildPieChart(analysisData),
          ),
          
          const SizedBox(height: 20),
          
          // Additional Analytics
          _buildAdditionalAnalytics(analysisData),
        ],
      ),
    );
  }

  /// Builds pie chart for points distribution
  Widget _buildPieChart(analysis.PointsAnalysisModel analysisData) {
    final breakdown = analysisData.breakdown;
    final totalPoints = analysisData.totalPoints;
    
    if (totalPoints == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
        children: [
            Icon(
              Icons.pie_chart,
              size: 48,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
          Text(
              'No Data for Chart',
            style: GoogleFonts.poppins(
              fontSize: 16,
                color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

    final pieChartData = [
        PieChartSectionData(
          value: breakdown.teamPoints.toDouble(),
        title: 'Team\n${breakdown.teamPoints}',
        color: Colors.blue[600]!,
        radius: 60,
        titleStyle: GoogleFonts.poppins(
            fontSize: 12,
          fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        PieChartSectionData(
          value: breakdown.signupBonus.toDouble(),
        title: 'Signup\n${breakdown.signupBonus}',
        color: Colors.green[600]!,
        radius: 60,
        titleStyle: GoogleFonts.poppins(
            fontSize: 12,
          fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        PieChartSectionData(
          value: breakdown.draftBonus.toDouble(),
        title: 'Draft\n${breakdown.draftBonus}',
        color: Colors.orange[600]!,
        radius: 60,
        titleStyle: GoogleFonts.poppins(
            fontSize: 12,
          fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        PieChartSectionData(
          value: breakdown.referralPoints.toDouble(),
        title: 'Referral\n${breakdown.referralPoints}',
        color: Colors.purple[600]!,
        radius: 60,
        titleStyle: GoogleFonts.poppins(
            fontSize: 12,
          fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        PieChartSectionData(
          value: breakdown.predictionPoints.toDouble(),
        title: 'Prediction\n${breakdown.predictionPoints}',
        color: Colors.red[600]!,
        radius: 60,
        titleStyle: GoogleFonts.poppins(
            fontSize: 12,
          fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        PieChartSectionData(
          value: breakdown.otherPoints.toDouble(),
        title: 'Other\n${breakdown.otherPoints}',
        color: Colors.grey[600]!,
        radius: 60,
        titleStyle: GoogleFonts.poppins(
            fontSize: 12,
          fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
    ].where((section) => section.value > 0).toList();

    return PieChart(
      PieChartData(
        sections: pieChartData,
        centerSpaceRadius: 40,
        sectionsSpace: 2,
      ),
    );
  }

  /// Builds additional analytics section
  Widget _buildAdditionalAnalytics(analysis.PointsAnalysisModel analysisData) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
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
  Widget _buildInsightItem(String title, String value, String description, IconData icon, Color color) {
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
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  description,
                  style: GoogleFonts.poppins(
                  fontSize: 12,
                          color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Formats date for display
  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}