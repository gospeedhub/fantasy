import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math' as math;
import '../../theme/theme.dart';
import '../../models/points_analysis_model.dart' as analysis;

/// Performance chart widget with Elastic Timeline scaling
/// Logarithmically compresses gameweek gaps to preserve space while showing time scale reliably
class PerformanceChartWidget extends StatelessWidget {
  final List<analysis.WeeklyPerformance> weeklyPerformance;

  const PerformanceChartWidget({super.key, required this.weeklyPerformance});

  @override
  Widget build(BuildContext context) {
    if (weeklyPerformance.isEmpty) {
      return _buildEmptyState(context);
    }

    // Pre-calculate creative elastic coordinates for the X-axis
    final elasticX = _calculateElasticX(weeklyPerformance);

    return Container(
      height: 320,
      padding: const EdgeInsets.fromLTRB(12, 24, 16, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.12),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8.0, bottom: 20.0),
            child: Text(
              'Weekly Performance',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Expanded(
            child: LineChart(
              _buildChartData(context, elasticX),
              duration: const Duration(milliseconds: 400),
            ),
          ),
        ],
      ),
    );
  }

  /// Elastic Algorithm: Computes X coordinates based on logarithmic gap compression
  List<double> _calculateElasticX(List<analysis.WeeklyPerformance> data) {
    if (data.isEmpty) return [];
    List<double> xCoords = [0.0]; // Start at origin margin
    for (int i = 1; i < data.length; i++) {
      int gap = data[i].gameweek - data[i - 1].gameweek;
      // Growth: 1.0 (base) + log2(gap) - ensures progression is visible but space-efficient
      double elasticGap = gap <= 1 ? 1.0 : 1.0 + (math.log(gap) / math.log(2));
      xCoords.add(xCoords.last + elasticGap);
    }
    return xCoords;
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.1)),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.auto_graph_rounded, size: 48, color: Theme.of(context).colorScheme.primary.withOpacity(0.3)),
            const SizedBox(height: 16),
            Text(
              'Awaiting Gameweek Stats',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  LineChartData _buildChartData(BuildContext context, List<double> elasticX) {
    final points = weeklyPerformance.map((w) => w.points).toList();
    final maxPts = points.isEmpty ? 100 : points.reduce((a, b) => a > b ? a : b);
    final maxY = (maxPts * 1.15).toDouble();

    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: true,
        horizontalInterval: maxY / 5,
        verticalInterval: 1.0,
        getDrawingHorizontalLine: (val) => FlLine(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.06),
          strokeWidth: 1,
        ),
        getDrawingVerticalLine: (val) => FlLine(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.06),
          strokeWidth: 1,
        ),
      ),
      titlesData: _buildTitlesData(context, elasticX),
      borderData: FlBorderData(show: false),
      lineBarsData: [_buildLineBarData(context, elasticX)],
      minY: 0,
      maxY: maxY,
      minX: elasticX.first,
      maxX: elasticX.last,
      // Removed lineTouchData for a cleaner look unless user interacts
      clipData: FlClipData.all(),
    );
  }

  FlTitlesData _buildTitlesData(BuildContext context, List<double> elasticX) {
    return FlTitlesData(
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 42,
          getTitlesWidget: (value, meta) {
            if (value == 0) return const SizedBox.shrink();
            return Text(
              '${value.toInt()} pts',
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.8),
              ),
            );
          },
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 36,
          interval: 0.1, // Check every point
          getTitlesWidget: (value, meta) {
            // Find index matching current coordinate
            int idx = -1;
            for (int i = 0; i < elasticX.length; i++) {
              if ((elasticX[i] - value).abs() < 0.05) {
                idx = i;
                break;
              }
            }

            if (idx != -1) {
              return Padding(
                padding: const EdgeInsets.only(top: 12.0),
                child: Text(
                  'GW${weeklyPerformance[idx].gameweek}',
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    );
  }

  LineChartBarData _buildLineBarData(BuildContext context, List<double> elasticX) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return LineChartBarData(
      spots: weeklyPerformance.asMap().entries.map((e) {
        return FlSpot(elasticX[e.key], e.value.points.toDouble());
      }).toList(),
      isCurved: true,
      curveSmoothness: 0.35,
      preventCurveOverShooting: true,
      color: primaryColor,
      barWidth: 4,
      isStrokeCapRound: true,
      shadow: Shadow(
        color: primaryColor.withOpacity(0.4),
        blurRadius: 10,
        offset: const Offset(0, 5),
      ),
      dotData: FlDotData(
        show: true,
        getDotPainter: (spot, p, bar, i) => FlDotCirclePainter(
          radius: 5,
          color: Colors.white,
          strokeWidth: 3,
          strokeColor: primaryColor,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            primaryColor.withOpacity(0.18),
            primaryColor.withOpacity(0.0),
          ],
        ),
      ),
    );
  }
}

/// Pie chart widget for points distribution breakdown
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
      return _buildEmptyState(context);
    }

    return Container(
      height: 320,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.12),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Text(
            'Points Distribution',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 20),
          Expanded(child: PieChart(_buildPieChartData())),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.1)),
      ),
      child: Center(
        child: Text(
          'No activity breakdown available',
          style: GoogleFonts.poppins(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }

  PieChartData _buildPieChartData() {
    final List<PieChartSectionData> sections = [
      _section(breakdown.teamPoints, 'Team', Colors.blue[600]!),
      _section(breakdown.signupBonus, 'Signup', Colors.green[600]!),
      _section(breakdown.draftBonus, 'Draft', Colors.orange[600]!),
      _section(breakdown.referralPoints, 'Referral', Colors.purple[600]!),
      _section(breakdown.predictionPoints, 'Prediction', Colors.red[600]!),
      _section(breakdown.otherPoints, 'Other', Colors.grey[600]!),
    ].where((s) => s.value > 0).toList();

    return PieChartData(
      sections: sections,
      centerSpaceRadius: 40,
      sectionsSpace: 3,
      borderData: FlBorderData(show: false),
    );
  }

  PieChartSectionData _section(int value, String title, Color color) {
    return PieChartSectionData(
      value: value.toDouble(),
      title: '$title\n$value',
      color: color,
      radius: 65,
      titleStyle: GoogleFonts.poppins(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    );
  }
}
