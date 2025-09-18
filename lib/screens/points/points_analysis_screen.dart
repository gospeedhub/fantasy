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

  @override
  void initState() {
    super.initState();
    _controller = Get.put(PointsAnalysisController());
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      _controller.changeTab(_tabController.index);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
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
      body: Obx(() {
        if (_controller.isLoading.value) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty) {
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
                Text(
                  _controller.errorMessage.value,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => _controller.refreshData(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        final analysisData = _controller.pointsAnalysis.value;
        if (analysisData == null) {
          return const Center(
            child: Text('No data available'),
          );
        }

        return Column(
          children: [
            // Total Points Header
            _buildTotalPointsHeader(analysisData, _controller),
            
            // Tab Bar
            _buildTabBar(_controller),
            
            // Tab Content
            Expanded(
              child: _buildTabContent(analysisData, _controller),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildTotalPointsHeader(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.deepPurple.shade600,
            Colors.deepPurple.shade400,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        children: [
          // Total Points
          Text(
            controller.getFormattedTotalPoints(),
            style: GoogleFonts.poppins(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Total Points',
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 16),
          
          // Quick Stats
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildQuickStat(
                'Rank',
                '#${analysisData.comparison.userRank}${controller.getRankSuffix(analysisData.comparison.userRank)}',
                Icons.emoji_events,
              ),
              _buildQuickStat(
                'Percentile',
                controller.getPercentileText(analysisData.comparison.percentile),
                Icons.trending_up,
              ),
              _buildQuickStat(
                'Best Week',
                '${analysisData.weeklyPerformance.isNotEmpty ? analysisData.weeklyPerformance.map((p) => p.points).reduce((a, b) => a > b ? a : b) : 0}',
                Icons.star,
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Overview Cards
          _buildOverviewCards(analysisData, controller),
        ],
      ),
    );
  }

  Widget _buildOverviewCards(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    final breakdown = analysisData.breakdown;
    final weeklyPerformance = analysisData.weeklyPerformance;
    
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                'Team Performance',
                '${breakdown.teamPoints}',
                'Main source of points',
                Icons.sports_soccer,
                Colors.teal,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
                'Bonus Points',
                '${breakdown.signupBonus + breakdown.draftBonus + breakdown.referralPoints}',
                'Signup, draft & referral',
                Icons.card_giftcard,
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
                'Predictions',
                '${breakdown.predictionPoints}',
                'Prediction accuracy',
                Icons.psychology,
                Colors.orange,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
                'Weekly Avg',
                weeklyPerformance.isNotEmpty 
                  ? '${(weeklyPerformance.map((p) => p.points).reduce((a, b) => a + b) / weeklyPerformance.length).toStringAsFixed(1)}'
                  : '0',
                'Average weekly points',
                Icons.trending_up,
                Colors.blue,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverviewCard(String title, String value, String subtitle, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white70, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.white70,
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
              color: Colors.white,
            ),
          ),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              fontSize: 10,
              color: Colors.white60,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStat(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(
          icon,
          color: Colors.white70,
          size: 20,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildTabBar(PointsAnalysisController controller) {
    return Container(
      color: Colors.white,
      child: TabBar(
        controller: _tabController,
        indicatorColor: AppTheme.primaryColor,
        labelColor: AppTheme.primaryColor,
        unselectedLabelColor: Colors.grey[600],
        tabs: const [
          Tab(text: 'Breakdown', icon: Icon(Icons.pie_chart)),
          Tab(text: 'Performance', icon: Icon(Icons.trending_up)),
          Tab(text: 'History', icon: Icon(Icons.history)),
          Tab(text: 'Analytics', icon: Icon(Icons.analytics)),
        ],
      ),
    );
  }

  Widget _buildTabContent(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    switch (controller.selectedTabIndex.value) {
      case 0:
        return _buildBreakdownTab(analysisData, controller);
      case 1:
        return _buildPerformanceTab(analysisData, controller);
      case 2:
        return _buildHistoryTab(analysisData, controller);
      case 3:
        return _buildAnalyticsTab(analysisData, controller);
      default:
        return _buildBreakdownTab(analysisData, controller);
    }
  }

  Widget _buildBreakdownTab(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Points Breakdown Card
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Points Breakdown',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  _buildBreakdownItem(
                    'Team Performance',
                    analysisData.breakdown.teamPoints,
                    analysis.TransactionType.teamPerformance,
                    Colors.teal,
                  ),
                  _buildBreakdownItem(
                    'Signup Bonus',
                    analysisData.breakdown.signupBonus,
                    analysis.TransactionType.signup,
                    Colors.green,
                  ),
                  _buildBreakdownItem(
                    'Draft Bonus',
                    analysisData.breakdown.draftBonus,
                    analysis.TransactionType.draft,
                    Colors.blue,
                  ),
                  _buildBreakdownItem(
                    'Referral Points',
                    analysisData.breakdown.referralPoints,
                    analysis.TransactionType.referral,
                    Colors.purple,
                  ),
                  _buildBreakdownItem(
                    'Prediction Points',
                    analysisData.breakdown.predictionPoints,
                    analysis.TransactionType.prediction,
                    Colors.orange,
                  ),
                  _buildBreakdownItem(
                    'Other Points',
                    analysisData.breakdown.otherPoints,
                    analysis.TransactionType.other,
                    Colors.grey,
                  ),
                  
                  const Divider(),
                  
                  // Total
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${analysisData.breakdown.total}',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Pie Chart
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    'Points Distribution',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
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

  Widget _buildHistoryTab(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: analysisData.transactions.length,
      itemBuilder: (context, index) {
        final transaction = analysisData.transactions[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: controller.getTransactionColor(transaction.type).withOpacity(0.1),
              child: Icon(
                controller.getTransactionIcon(transaction.type),
                color: controller.getTransactionColor(transaction.type),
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
                  '${controller.getFormattedDate(transaction.date)} at ${controller.getFormattedTime(transaction.date)}',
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

  Widget _buildPerformanceTab(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Weekly Performance Chart
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    'Weekly Performance Trend',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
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
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gameweek Performance',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  ...analysisData.weeklyPerformance.map((performance) => 
                    _buildPerformanceItem(performance, controller)
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceItem(analysis.WeeklyPerformance performance, PointsAnalysisController controller) {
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
                  'Rank: #${performance.rank}${controller.getRankSuffix(performance.rank)} of ${performance.totalUsers}',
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

  Widget _buildAnalyticsTab(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Performance Statistics
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Performance Statistics',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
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
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    'Points Distribution by Category',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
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