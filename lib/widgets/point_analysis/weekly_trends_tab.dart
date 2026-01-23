import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../models/point_analysis_model.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:google_fonts/google_fonts.dart';

class WeeklyTrendsTab extends StatelessWidget {
  final List<WeeklyPoints> weeklyData;

  const WeeklyTrendsTab({
    super.key,
    required this.weeklyData,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 768) {
          // Desktop/Tablet layout - side by side
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildAreaChart(context)),
              SizedBox(width: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0),
              Expanded(child: _buildStackedBarChart(context)),
            ],
          );
        } else {
          // Mobile layout - stacked
          return SingleChildScrollView(
            child: Column(
              children: [
                _buildAreaChart(context),
                SizedBox(height: Responsive.isMobile(context) ? 24.0 : Responsive.isTablet(context) ? 32.0 : 40.0),
                _buildStackedBarChart(context),
              ],
            ),
          );
        }
      },
    );
  }

  Widget _buildAreaChart(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(
                    Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.trending_up,
                    color: AppTheme.primaryColor,
                    size: Responsive.isMobile(context) ? 20.0 : Responsive.isTablet(context) ? 24.0 : 28.0,
                  ),
                ),
                SizedBox(width: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
                Expanded(
                  child: Text(
                    'Weekly Points Trend',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 22),
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
            Text(
              'Total points accumulation over time',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: Responsive.isMobile(context) ? 24.0 : Responsive.isTablet(context) ? 32.0 : 40.0),
            SizedBox(
              height: Responsive.isMobile(context) ? 300.0 : Responsive.isTablet(context) ? 350.0 : 400.0,
              child: LineChart(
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
                          if (value.toInt() >= 0 && value.toInt() < weeklyData.length) {
                            return Text(
                              'Week ${weeklyData[value.toInt()].week}',
                              style: GoogleFonts.poppins(
                                color: Colors.grey[600],
                                fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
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
                      spots: weeklyData.asMap().entries.map((entry) {
                        return FlSpot(entry.key.toDouble(), entry.value.totalPoints);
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
                  minY: 0,
                  maxY: weeklyData.map((w) => w.totalPoints).reduce((a, b) => a > b ? a : b) * 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStackedBarChart(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(
                    Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.bar_chart,
                    color: Colors.green,
                    size: Responsive.isMobile(context) ? 20.0 : Responsive.isTablet(context) ? 24.0 : 28.0,
                  ),
                ),
                SizedBox(width: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
                Expanded(
                  child: Text(
                    'Weekly Breakdown',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 22),
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
            Text(
              'Point sources by week',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: Responsive.isMobile(context) ? 24.0 : Responsive.isTablet(context) ? 32.0 : 40.0),
            SizedBox(
              height: Responsive.isMobile(context) ? 300.0 : Responsive.isTablet(context) ? 350.0 : 400.0,
              child: BarChart(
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
                          if (value.toInt() >= 0 && value.toInt() < weeklyData.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Transform.rotate(
                                angle: -0.7,
                                child: Text(
                                  'W${weeklyData[value.toInt()].week}',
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
                  barGroups: weeklyData.asMap().entries.map((entry) {
                    final index = entry.key;
                    final week = entry.value;
                    
                    return BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: week.goals,
                          color: AppTheme.primaryColor,
                          width: 8,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(4),
                            topRight: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: week.goals + week.assists,
                          color: Colors.green,
                          width: 8,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(4),
                            topRight: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: week.goals + week.assists + week.cleanSheets,
                          color: Colors.blue,
                          width: 8,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(4),
                            topRight: Radius.circular(4),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                  maxY: weeklyData.map((w) => w.totalPoints).reduce((a, b) => a > b ? a : b) * 1.1,
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (group) => Colors.black87,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final week = weeklyData[group.x.toInt()];
                        return BarTooltipItem(
                          'Week ${week.week}\nGoals: ${week.goals}\nAssists: ${week.assists}\nClean Sheets: ${week.cleanSheets}\nTotal: ${week.totalPoints}',
                          GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
