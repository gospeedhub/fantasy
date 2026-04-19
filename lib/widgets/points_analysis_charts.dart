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
  final int currentGameweek;

  const PerformanceChartWidget({
    super.key, 
    required this.weeklyPerformance,
    required this.currentGameweek,
  });

  @override
  Widget build(BuildContext context) {
    if (weeklyPerformance.isEmpty) {
      return _buildEmptyState(context);
    }

    // Backfill missing weeks for realistic linear timeline scaling
    final continuousData = _getContinuousData(weeklyPerformance);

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
              _buildChartData(context, continuousData),
              duration: const Duration(milliseconds: 400),
            ),
          ),
        ],
      ),
    );
  }

  /// Mathematical Algorithm: Fills in missing gameweeks with 0 points to lock the axis logically
  List<analysis.WeeklyPerformance> _getContinuousData(List<analysis.WeeklyPerformance> data) {
    if (data.isEmpty) return [];
    
    final sortedData = List<analysis.WeeklyPerformance>.from(data)
      ..sort((a, b) => a.gameweek.compareTo(b.gameweek));
      
    // Use the actual global currentGameweek to ensure timeline accuracy, 
    // even if the user hasn't played/scored recently.
    int maxGW = math.max(sortedData.last.gameweek, currentGameweek);
    int minGW = sortedData.first.gameweek > 1 ? 1 : sortedData.first.gameweek;
    
    Map<int, analysis.WeeklyPerformance> gwMap = {
      for (var w in sortedData) w.gameweek: w
    };
    
    List<analysis.WeeklyPerformance> continuous = [];
    for (int i = minGW; i <= maxGW; i++) {
      if (gwMap.containsKey(i)) {
        continuous.add(gwMap[i]!);
      } else {
        continuous.add(analysis.WeeklyPerformance(
          gameweek: i, 
          points: 0,
          rank: 0,
          averagePoints: 0,
          totalUsers: 0
        ));
      }
    }
    return continuous;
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

  LineChartData _buildChartData(BuildContext context, List<analysis.WeeklyPerformance> continuousData) {
    final points = continuousData.map((w) => w.points).toList();
    final maxPts = points.isEmpty ? 100 : points.reduce((a, b) => a > b ? a : b);
    
    // Calculate a clean maximum Y value (rounded up to the nearest multiple of 20 or 10)
    // This solves the overlapping Y-axis labels problem (e.g. "60 pts" and "63 pts" colliding)
    int step = maxPts > 50 ? 20 : 10;
    int roundedMax = ((maxPts + (step * 0.2)) / step).ceil() * step;
    if (roundedMax == 0) roundedMax = step;
    
    final maxY = roundedMax.toDouble();
    final horizontalInterval = maxY / 5;

    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: true,
        horizontalInterval: horizontalInterval,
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
      titlesData: _buildTitlesData(context, continuousData, maxY),
      borderData: FlBorderData(show: false),
      lineBarsData: [_buildLineBarData(context, continuousData)],
      minY: 0,
      maxY: maxY,
      minX: continuousData.first.gameweek.toDouble(),
      maxX: continuousData.last.gameweek.toDouble(),
      clipData: FlClipData.all(),
    );
  }

  FlTitlesData _buildTitlesData(BuildContext context, List<analysis.WeeklyPerformance> continuousData, double maxY) {
    return FlTitlesData(
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 42,
          interval: maxY / 5, // Match the grid interval perfectly
          getTitlesWidget: (value, meta) {
            if (value == 0 || value > maxY) return const SizedBox.shrink();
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
          // Calculate interval so we don't crowd the axis
          interval: continuousData.length > 15 ? 5.0 : 1.0, 
          getTitlesWidget: (value, meta) {
            final gw = value.toInt();
            if (value != gw.toDouble()) return const SizedBox.shrink();
            
            // Always ensure the first is visible, and intermittent grids to prevent overlaps
            bool isFirst = gw == continuousData.first.gameweek;
            bool isMultiple = gw % (continuousData.length > 15 ? 5 : 2) == 0;
            
            if (isFirst || isMultiple) {
              return Padding(
                padding: const EdgeInsets.only(top: 12.0),
                child: Text(
                  'GW$gw',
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

  LineChartBarData _buildLineBarData(BuildContext context, List<analysis.WeeklyPerformance> continuousData) {
    final lineColor = Colors.green.shade500;

    return LineChartBarData(
      spots: continuousData.map((e) {
        return FlSpot(e.gameweek.toDouble(), e.points.toDouble());
      }).toList(),
      isCurved: true,
      curveSmoothness: 0.35,
      preventCurveOverShooting: true,
      color: lineColor,
      barWidth: 2.5,
      isStrokeCapRound: true,
      shadow: Shadow(
        color: lineColor.withOpacity(0.4),
        blurRadius: 10,
        offset: const Offset(0, 5),
      ),
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withOpacity(0.15),
            lineColor.withOpacity(0.0),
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
