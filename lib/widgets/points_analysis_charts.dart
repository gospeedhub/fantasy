import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../theme/theme.dart';
import '../../models/points_analysis_model.dart' as analysis;

/// Performance chart widget
/// Separates chart logic from main screen
class PerformanceChartWidget extends StatelessWidget {
  final List<analysis.WeeklyPerformance> weeklyPerformance;

  const PerformanceChartWidget({super.key, required this.weeklyPerformance});

  @override
  Widget build(BuildContext context) {
    debugPrint(
      '[DEBUG] PerformanceChartWidget: Building chart with ${weeklyPerformance.length} data points',
    );

    if (weeklyPerformance.isEmpty) {
      debugPrint(
        '[WARNING] PerformanceChartWidget: No weekly performance data available',
      );
      return _buildEmptyState();
    }

    debugPrint(
      '[INFO] PerformanceChartWidget: Weekly performance data: ${weeklyPerformance.map((w) => 'GW${w.gameweek}: ${w.points}pts').join(', ')}',
    );

    return Container(
      height: 300,
      padding: const EdgeInsets.all(16),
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
        children: [
          // Centered header
          Center(
            child: Text(
              'Weekly Performance Line Chart',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Line chart
          Expanded(child: LineChart(_buildChartData())),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Builder(
      builder: (context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.timeline,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No Performance Data Available',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Performance data will appear here once team scores are available',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  LineChartData _buildChartData() {
    // Calculate max value for proper Y-axis scaling
    final points = weeklyPerformance.map((w) => w.points).toList();
    final maxPoints = points.isEmpty
        ? 100
        : points.reduce((a, b) => a > b ? a : b);

    return LineChartData(
      gridData: FlGridData(show: true),
      titlesData: _buildTitlesData(),
      borderData: FlBorderData(show: true),
      lineBarsData: [_buildLineBarData()],
      minY: 0, // Always start Y-axis from 0
      maxY: maxPoints * 1.1, // Add 10% buffer above max value
    );
  }

  FlTitlesData _buildTitlesData() {
    return FlTitlesData(
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 40,
          getTitlesWidget: (value, meta) {
            return Builder(
              builder: (context) => Text(
                '${value.toInt()} pts',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            );
          },
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 20,
          getTitlesWidget: (value, meta) {
            if (value.toInt() >= 1 &&
                value.toInt() <= weeklyPerformance.length) {
              return Builder(
                builder: (context) => Text(
                  'GW${value.toInt()}',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return const Text('');
          },
        ),
      ),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    );
  }

  LineChartBarData _buildLineBarData() {
    return LineChartBarData(
      spots: weeklyPerformance.asMap().entries.map((entry) {
        return FlSpot(entry.key.toDouble() + 1, entry.value.points.toDouble());
      }).toList(),
      isCurved: true,
      color: AppTheme.darkPrimaryColor,
      barWidth: 3,
      dotData: FlDotData(show: true),
      belowBarData: BarAreaData(
        show: true,
        color: AppTheme.darkPrimaryColor.withOpacity(0.18),
      ),
    );
  }
}

/// Pie chart widget for points distribution
class PointsDistributionChart extends StatelessWidget {
  final analysis.PointsBreakdown breakdown;
  final int totalPoints;

  const PointsDistributionChart({
    super.key,
    required this.breakdown,
    required this.totalPoints,
  });

  @override
  Widget build(BuildContext context) {
    if (totalPoints == 0) {
      return _buildEmptyState();
    }

    return Container(
      height: 300,
      padding: const EdgeInsets.all(16),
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
        children: [
          // Centered header
          Center(
            child: Text(
              'Points Distribution',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Pie Chart
          Expanded(child: PieChart(_buildPieChartData())),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Builder(
      builder: (context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pie_chart,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No Data for Chart',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  PieChartData _buildPieChartData() {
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

    return PieChartData(
      sections: pieChartData,
      centerSpaceRadius: 40,
      sectionsSpace: 2,
    );
  }
}
