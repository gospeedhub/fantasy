import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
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
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => _controller.refreshData(),
          ),
        ],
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
            AppTheme.primaryColor,
            AppTheme.primaryColor.withOpacity(0.8),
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
                'Gameweeks',
                '${analysisData.weeklyPerformance.length}',
                Icons.calendar_today,
              ),
            ],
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
          Tab(text: 'History', icon: Icon(Icons.history)),
          Tab(text: 'Performance', icon: Icon(Icons.trending_up)),
          Tab(text: 'Comparison', icon: Icon(Icons.compare_arrows)),
        ],
      ),
    );
  }

  Widget _buildTabContent(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    switch (controller.selectedTabIndex.value) {
      case 0:
        return _buildBreakdownTab(analysisData, controller);
      case 1:
        return _buildHistoryTab(analysisData, controller);
      case 2:
        return _buildPerformanceTab(analysisData, controller);
      case 3:
        return _buildComparisonTab(analysisData, controller);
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
          
          // Pie Chart Placeholder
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
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Text(
                        '📊\nPie Chart\nComing Soon',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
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
              child: Text(
                transaction.type.icon,
                style: const TextStyle(fontSize: 20),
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
          // Weekly Performance Chart Placeholder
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
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Text(
                        '📈\nLine Chart\nComing Soon',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                    ),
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

  Widget _buildComparisonTab(analysis.PointsAnalysisModel analysisData, PointsAnalysisController controller) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Ranking Card
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    'Your Ranking',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildComparisonStat(
                        'Current Rank',
                        '#${analysisData.comparison.userRank}${controller.getRankSuffix(analysisData.comparison.userRank)}',
                        Icons.emoji_events,
                        AppTheme.primaryColor,
                      ),
                      _buildComparisonStat(
                        'Total Users',
                        '${analysisData.comparison.totalUsers}',
                        Icons.people,
                        Colors.blue,
                      ),
                      _buildComparisonStat(
                        'Percentile',
                        '${analysisData.comparison.percentile.toStringAsFixed(1)}%',
                        Icons.trending_up,
                        Colors.green,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Performance Comparison
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Performance Comparison',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  _buildComparisonItem(
                    'Points Above Average',
                    '${analysisData.comparison.pointsAboveAverage}',
                    Colors.green,
                    Icons.trending_up,
                  ),
                  _buildComparisonItem(
                    'Points Below Leader',
                    '${analysisData.comparison.pointsBelowLeader}',
                    Colors.orange,
                    Icons.trending_down,
                  ),
                  _buildComparisonItem(
                    'Performance Level',
                    controller.getPercentileText(analysisData.comparison.percentile),
                    AppTheme.primaryColor,
                    Icons.star,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonStat(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(
          icon,
          color: color,
          size: 32,
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonItem(String label, String value, Color color, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(
            icon,
            color: color,
            size: 20,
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
            value,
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
}