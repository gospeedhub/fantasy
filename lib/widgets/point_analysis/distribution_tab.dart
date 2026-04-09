import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../models/point_analysis_model.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:google_fonts/google_fonts.dart';

class DistributionTab extends StatelessWidget {
  final List<PointSource> pointSources;

  const DistributionTab({super.key, required this.pointSources});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(
                      Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.bar_chart,
                      color: Colors.blue,
                      size: Responsive.isMobile(context)
                          ? 20.0
                          : Responsive.isTablet(context)
                          ? 24.0
                          : 28.0,
                    ),
                  ),
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 12.0
                        : 16.0,
                  ),
                  Expanded(
                    child: Text(
                      'Points Distribution Analysis',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 18,
                          tablet: 20,
                          desktop: 22,
                        ),
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              Text(
                'Statistical analysis of point accumulation patterns',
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
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 24.0
                    : Responsive.isTablet(context)
                    ? 32.0
                    : 40.0,
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 400.0
                    : Responsive.isTablet(context)
                    ? 450.0
                    : 500.0,
                child: _buildDistributionChart(context),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 24.0
                    : Responsive.isTablet(context)
                    ? 32.0
                    : 40.0,
              ),
              _buildDistributionStats(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDistributionChart(BuildContext context) {
    final positiveSources = pointSources
        .where((source) => source.points > 0)
        .toList();

    return BarChart(
      BarChartData(
        backgroundColor: Colors.transparent,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          drawHorizontalLine: true,
          getDrawingHorizontalLine: (value) => FlLine(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.5),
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
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                if (value.toInt() >= 0 &&
                    value.toInt() < positiveSources.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Transform.rotate(
                      angle: -0.7,
                      child: Text(
                        positiveSources[value.toInt()].category,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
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
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: positiveSources.asMap().entries.map((entry) {
          final index = entry.key;
          final source = entry.value;

          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: source.points,
                color: source.color,
                width: 30,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                ),
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [source.color.withOpacity(0.8), source.color],
                ),
              ),
            ],
          );
        }).toList(),
        maxY:
            positiveSources
                .map((s) => s.points)
                .reduce((a, b) => a > b ? a : b) *
            1.1,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) => Colors.black87,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final source = positiveSources[group.x.toInt()];
              return BarTooltipItem(
                '${source.category}\n${source.points.toStringAsFixed(1)} points\n${source.percentage.toStringAsFixed(1)}%',
                const TextStyle(color: Colors.white, fontSize: 12),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDistributionStats(BuildContext context) {
    final positiveSources = pointSources
        .where((source) => source.points > 0)
        .toList();

    final totalPoints = positiveSources.fold(
      0.0,
      (sum, source) => sum + source.points,
    );
    final avgPoints = totalPoints / positiveSources.length;
    final maxSource = positiveSources.reduce(
      (a, b) => a.points > b.points ? a : b,
    );
    final minSource = positiveSources.reduce(
      (a, b) => a.points < b.points ? a : b,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Distribution Statistics',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppTheme.primaryColor,
            fontWeight: FontWeight.bold,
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
                context,
                'Average Points',
                avgPoints.toStringAsFixed(1),
                Icons.analytics,
                Colors.blue[400]!,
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
                context,
                'Highest Source',
                '${maxSource.category}\n${maxSource.points.toStringAsFixed(1)} pts',
                Icons.trending_up,
                Colors.green[400]!,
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
                context,
                'Lowest Source',
                '${minSource.category}\n${minSource.points.toStringAsFixed(1)} pts',
                Icons.trending_down,
                Colors.orange[400]!,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: color,
                size: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 6.0
                    : Responsive.isTablet(context)
                    ? 8.0
                    : 10.0,
              ),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
