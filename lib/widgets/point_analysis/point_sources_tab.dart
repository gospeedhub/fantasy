import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../models/point_analysis_model.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:google_fonts/google_fonts.dart';

class PointSourcesTab extends StatelessWidget {
  final List<PointSource> pointSources;

  const PointSourcesTab({
    super.key,
    required this.pointSources,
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
              Expanded(child: _buildPieChart(context)),
              SizedBox(width: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0),
              Expanded(child: _buildPointSourceDetails(context)),
            ],
          );
        } else {
          // Mobile layout - stacked
          return SingleChildScrollView(
            child: Column(
              children: [
                _buildPieChart(context),
                SizedBox(height: Responsive.isMobile(context) ? 24.0 : Responsive.isTablet(context) ? 32.0 : 40.0),
                _buildPointSourceDetails(context),
              ],
            ),
          );
        }
      },
    );
  }

  Widget _buildPieChart(BuildContext context) {
    final positiveSources = pointSources
        .where((source) => source.points > 0)
        .toList();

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
                    Icons.pie_chart,
                    color: AppTheme.primaryColor,
                    size: Responsive.isMobile(context) ? 20.0 : Responsive.isTablet(context) ? 24.0 : 28.0,
                  ),
                ),
                SizedBox(width: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
                Expanded(
                  child: Text(
                    'Point Sources Distribution',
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
              'Breakdown of total points by category',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: Responsive.isMobile(context) ? 24.0 : Responsive.isTablet(context) ? 32.0 : 40.0),
            SizedBox(
              height: Responsive.isMobile(context) ? 300.0 : Responsive.isTablet(context) ? 350.0 : 400.0,
              child: PieChart(
                PieChartData(
                  sections: positiveSources.map((source) {
                    return PieChartSectionData(
                      value: source.points,
                      title: '${source.percentage.toStringAsFixed(1)}%',
                      color: source.color,
                      radius: 100,
                      titleStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      badgeWidget: _buildBadge(context, source.category),
                      badgePositionPercentageOffset: 1.3,
                    );
                  }).toList(),
                  centerSpaceRadius: 0,
                  sectionsSpace: 2,
                  pieTouchData: PieTouchData(
                    touchCallback: (FlTouchEvent event, pieTouchResponse) {
                      // Handle touch events if needed
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(BuildContext context, String text) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
        vertical: Responsive.isMobile(context) ? 4.0 : Responsive.isTablet(context) ? 6.0 : 8.0,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          color: Colors.white,
          fontSize: Responsive.responsiveFontSize(context, mobile: 10, tablet: 11, desktop: 12),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildPointSourceDetails(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Point Source Details',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Detailed breakdown with positive and negative contributors',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            ...pointSources.map((source) => _buildSourceItem(context, source)),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceItem(BuildContext context, PointSource source) {
    return Container(
      margin: EdgeInsets.only(
        bottom: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0,
      ),
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Row(
        children: [
          // Color indicator
          Container(
            width: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0,
            height: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0,
            decoration: BoxDecoration(
              color: source.color,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          SizedBox(width: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
          
          // Category name
          Expanded(
            child: Text(
              source.category,
              style: GoogleFonts.poppins(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w500,
                fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
              ),
            ),
          ),
          
          // Points and percentage
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${source.points >= 0 ? '+' : ''}${source.points.toStringAsFixed(1)}',
                style: GoogleFonts.poppins(
                  color: source.points >= 0 ? Colors.green[600] : Colors.red[600],
                  fontWeight: FontWeight.bold,
                  fontSize: Responsive.responsiveFontSize(context, mobile: 16, tablet: 17, desktop: 18),
                ),
              ),
              Text(
                '${source.percentage >= 0 ? '+' : ''}${source.percentage.toStringAsFixed(1)}%',
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
