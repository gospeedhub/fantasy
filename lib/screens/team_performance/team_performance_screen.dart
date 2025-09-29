import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../controllers/weekly_performance_controller.dart';
import '../../services/auth_service.dart';
import '../../widgets/skeleton_widgets.dart';

class TeamPerformanceScreen extends StatefulWidget {
  const TeamPerformanceScreen({Key? key}) : super(key: key);

  @override
  State<TeamPerformanceScreen> createState() => _TeamPerformanceScreenState();
}

class _TeamPerformanceScreenState extends State<TeamPerformanceScreen>
    with TickerProviderStateMixin {
  final WeeklyPerformanceController _weeklyController =
      Get.find<WeeklyPerformanceController>();
  final AuthService _authService = AuthService();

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
      appBar: _buildAppBar(),
      body: TabBarView(
        controller: _tabController,
        children: [_buildOverviewTab(), _buildHistoryTab(), _buildStatsTab()],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text(
        'Team Performance',
        style: GoogleFonts.poppins(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      backgroundColor: AppTheme.primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: Colors.white),
      bottom: TabBar(
        controller: _tabController,
        indicatorColor: Colors.white,
        indicatorWeight: 3,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
        labelStyle: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        tabs: const [
          Tab(icon: Icon(Icons.dashboard, size: 20), text: 'Overview'),
          Tab(icon: Icon(Icons.timeline, size: 20), text: 'History'),
          Tab(icon: Icon(Icons.analytics, size: 20), text: 'Stats'),
        ],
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

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPerformanceSummary(teamHistory),
            const SizedBox(height: 24),
            _buildRankingSummary(teamHistory),
            const SizedBox(height: 24),
            _buildBestWorstWeeks(teamHistory),
            const SizedBox(height: 24),
            _buildRecentPerformance(),
          ],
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

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPerformanceChart(gameweekHistory),
            const SizedBox(height: 24),
            _buildGameweekHistoryList(gameweekHistory),
          ],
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

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailedStats(teamHistory),
            const SizedBox(height: 24),
            _buildPerformanceTrend(),
            const SizedBox(height: 24),
            _buildSeasonSummary(teamHistory),
          ],
        ),
      );
    });
  }

  Widget _buildPerformanceSummary(Map<String, dynamic> teamHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Performance Summary',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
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
                const SizedBox(width: 12),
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
            const SizedBox(height: 12),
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
                const SizedBox(width: 12),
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
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ranking Summary',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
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
                const SizedBox(width: 12),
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
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _getTrendColor().withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _getTrendColor().withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(_getTrendIcon(), color: _getTrendColor(), size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Performance Trend',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          _getTrendText(),
                          style: TextStyle(
                            fontSize: 16,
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
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Best & Worst Weeks',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.withOpacity(0.3)),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.trending_up, color: Colors.green, size: 32),
                        const SizedBox(height: 8),
                        Text(
                          'Best Week',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          'GW ${bestWeek?['gameweek'] ?? 'N/A'}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                        Text(
                          '${bestWeek?['points'] ?? 0} pts',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.withOpacity(0.3)),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.trending_down, color: Colors.red, size: 32),
                        const SizedBox(height: 8),
                        Text(
                          'Worst Week',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          'GW ${worstWeek?['gameweek'] ?? 'N/A'}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                        Text(
                          '${worstWeek?['points'] ?? 0} pts',
                          style: TextStyle(
                            fontSize: 14,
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
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent Performance',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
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
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                'GW${week['gameweek']}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${week['points']} points',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Rank: ${week['rank']}',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: (index != null && totalLength != null)
                  ? _getPercentileColor(index, totalLength)
                  : _getPointsColor(week['points']),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${week['points']}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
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
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Points Trend',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Container(height: 200, child: _buildSimpleChart(gameweekHistory)),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleChart(List<Map<String, dynamic>> gameweekHistory) {
    if (gameweekHistory.isEmpty) {
      return const Center(child: Text('No data available'));
    }

    final maxPoints = gameweekHistory
        .map((w) => w['points'] as int)
        .reduce((a, b) => a > b ? a : b);
    final minPoints = gameweekHistory
        .map((w) => w['points'] as int)
        .reduce((a, b) => a < b ? a : b);
    final range = maxPoints - minPoints;
    final rangeWithPadding = range > 0 ? range + 20 : 100;

    return CustomPaint(
      size: const Size(double.infinity, 200),
      painter: ChartPainter(
        gameweekHistory,
        maxPoints,
        minPoints,
        rangeWithPadding,
      ),
    );
  }

  Widget _buildGameweekHistoryList(List<Map<String, dynamic>> gameweekHistory) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'All Gameweeks',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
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
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detailed Statistics',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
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
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Performance Analysis',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _getTrendColor().withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _getTrendColor().withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(_getTrendIcon(), color: _getTrendColor(), size: 32),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Trend',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          _getTrendText(),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: _getTrendColor(),
                          ),
                        ),
                        Text(
                          _getTrendDescription(),
                          style: TextStyle(
                            fontSize: 12,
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
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Season Summary',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'You have participated in ${teamHistory['totalGameweeks'] ?? 0} gameweeks this season, '
              'accumulating a total of ${teamHistory['totalPoints'] ?? 0} points. '
              'Your average performance is ${(teamHistory['averagePoints'] ?? 0).toStringAsFixed(1)} points per gameweek.',
              style: TextStyle(
                fontSize: 16,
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 16, color: Colors.grey[700])),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      itemBuilder: (context, index) {
        return const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: CardSkeleton(),
        );
      },
    );
  }

  Widget _buildNoDataView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.analytics_outlined, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No Performance Data',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Your team performance data will appear here once you start playing.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
        ],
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
