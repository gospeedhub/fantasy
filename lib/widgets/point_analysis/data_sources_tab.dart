import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/point_analysis_model.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:google_fonts/google_fonts.dart';

class DataSourcesTab extends StatelessWidget {
  final List<DataSource> dataSources;

  const DataSourcesTab({
    super.key,
    required this.dataSources,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.storage,
                      color: Colors.blue,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Data Sources & Reliability',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Information about data providers and their current status',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              _buildDataSourcesList(),
              const SizedBox(height: 24),
              _buildReliabilityOverview(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDataSourcesList() {
    return Builder(
      builder: (context) => Column(
        children: dataSources.map((source) => _buildDataSourceCard(context, source)).toList(),
      ),
    );
  }

  Widget _buildDataSourceCard(BuildContext context, DataSource source) {
    return Container(
      margin: EdgeInsets.only(
        bottom: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0,
      ),
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with name and status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  source.name,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: Responsive.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 22),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _buildStatusBadge(context, source.status),
            ],
          ),
          SizedBox(height: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0),
          
          // Details grid
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 600) {
                // Wide layout - 3 columns
                return Row(
                  children: [
                    Expanded(child: _buildDetailItem(context, 'Reliability', '${source.reliability}%')),
                    Expanded(child: _buildDetailItem(context, 'Last Updated', _formatDateTime(source.lastUpdated))),
                    Expanded(child: _buildDetailItem(context, 'Coverage', source.coverage)),
                  ],
                );
              } else {
                // Narrow layout - stacked
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildDetailItem(context, 'Reliability', '${source.reliability}%')),
                        Expanded(child: _buildDetailItem(context, 'Coverage', source.coverage)),
                      ],
                    ),
                    SizedBox(height: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
                    _buildDetailItem(context, 'Last Updated', _formatDateTime(source.lastUpdated)),
                  ],
                );
              }
            },
          ),
          
          // Reliability bar
          SizedBox(height: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
          _buildReliabilityBar(context, source.reliability),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, DataSourceStatus status) {
    Color backgroundColor;
    Color indicatorColor;
    String statusText;

    switch (status) {
      case DataSourceStatus.active:
        backgroundColor = Colors.green.withOpacity(0.2);
        indicatorColor = Colors.green;
        statusText = 'Active';
        break;
      case DataSourceStatus.delayed:
        backgroundColor = Colors.orange.withOpacity(0.2);
        indicatorColor = Colors.orange;
        statusText = 'Delayed';
        break;
      case DataSourceStatus.offline:
        backgroundColor = Colors.red.withOpacity(0.2);
        indicatorColor = Colors.red;
        statusText = 'Offline';
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0,
        vertical: Responsive.isMobile(context) ? 6.0 : Responsive.isTablet(context) ? 8.0 : 10.0,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: indicatorColor.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
            height: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
            decoration: BoxDecoration(
              color: indicatorColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          SizedBox(width: Responsive.isMobile(context) ? 6.0 : Responsive.isTablet(context) ? 8.0 : 10.0),
          Text(
            statusText,
            style: GoogleFonts.poppins(
              color: indicatorColor,
              fontWeight: FontWeight.w600,
              fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: Responsive.isMobile(context) ? 4.0 : Responsive.isTablet(context) ? 6.0 : 8.0),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildReliabilityBar(BuildContext context, double reliability) {
    Color barColor;
    if (reliability >= 95) {
      barColor = Colors.green;
    } else if (reliability >= 90) {
      barColor = Colors.orange;
    } else {
      barColor = Colors.red;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Reliability Score',
              style: GoogleFonts.poppins(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
              ),
            ),
            Text(
              '${reliability.toStringAsFixed(1)}%',
              style: GoogleFonts.poppins(
                color: barColor,
                fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SizedBox(height: Responsive.isMobile(context) ? 6.0 : Responsive.isTablet(context) ? 8.0 : 10.0),
        Container(
          height: Responsive.isMobile(context) ? 6.0 : Responsive.isTablet(context) ? 8.0 : 10.0,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.35),
            borderRadius: BorderRadius.circular(3),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: reliability / 100,
            child: Container(
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReliabilityOverview(BuildContext context) {
    final avgReliability = dataSources.fold(0.0, (sum, source) => sum + source.reliability) / dataSources.length;
    final activeCount = dataSources.where((source) => source.status == DataSourceStatus.active).length;
    final delayedCount = dataSources.where((source) => source.status == DataSourceStatus.delayed).length;
    final offlineCount = dataSources.where((source) => source.status == DataSourceStatus.offline).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Overview Statistics',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppTheme.primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                context,
                'Average Reliability',
                '${avgReliability.toStringAsFixed(1)}%',
                Icons.analytics,
                Colors.blue[400]!,
              ),
            ),
            SizedBox(width: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
            Expanded(
              child: _buildOverviewCard(
                context,
                'Active Sources',
                '$activeCount/${dataSources.length}',
                Icons.check_circle,
                Colors.green[400]!,
              ),
            ),
          ],
        ),
        SizedBox(height: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                context,
                'Delayed Sources',
                delayedCount.toString(),
                Icons.access_time,
                Colors.orange[400]!,
              ),
            ),
            SizedBox(width: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
            Expanded(
              child: _buildOverviewCard(
                context,
                'Offline Sources',
                offlineCount.toString(),
                Icons.error,
                Colors.red[400]!,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverviewCard(BuildContext context, String title, String value, IconData icon, Color color) {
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
                size: Responsive.isMobile(context) ? 18.0 : Responsive.isTablet(context) ? 22.0 : 26.0,
              ),
              SizedBox(width: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: Responsive.responsiveFontSize(context, mobile: 20, tablet: 22, desktop: 24),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    return DateFormat('MMM d, y HH:mm').format(dateTime);
  }
}
