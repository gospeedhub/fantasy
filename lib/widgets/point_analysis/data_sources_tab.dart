import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/point_analysis_model.dart';
import '../../theme/theme.dart';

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
                  color: Colors.grey[600],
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
    return Column(
      children: dataSources.map((source) => _buildDataSourceCard(source)).toList(),
    );
  }

  Widget _buildDataSourceCard(DataSource source) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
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
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _buildStatusBadge(source.status),
            ],
          ),
          const SizedBox(height: 16),
          
          // Details grid
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 600) {
                // Wide layout - 3 columns
                return Row(
                  children: [
                    Expanded(child: _buildDetailItem('Reliability', '${source.reliability}%')),
                    Expanded(child: _buildDetailItem('Last Updated', _formatDateTime(source.lastUpdated))),
                    Expanded(child: _buildDetailItem('Coverage', source.coverage)),
                  ],
                );
              } else {
                // Narrow layout - stacked
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildDetailItem('Reliability', '${source.reliability}%')),
                        Expanded(child: _buildDetailItem('Coverage', source.coverage)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDetailItem('Last Updated', _formatDateTime(source.lastUpdated)),
                  ],
                );
              }
            },
          ),
          
          // Reliability bar
          const SizedBox(height: 12),
          _buildReliabilityBar(source.reliability),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(DataSourceStatus status) {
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: indicatorColor.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: indicatorColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            statusText,
            style: TextStyle(
              color: indicatorColor,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildReliabilityBar(double reliability) {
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
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
              ),
            ),
            Text(
              '${reliability.toStringAsFixed(1)}%',
              style: TextStyle(
                color: barColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 6,
          decoration: BoxDecoration(
            color: Colors.grey[300],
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
                'Average Reliability',
                '${avgReliability.toStringAsFixed(1)}%',
                Icons.analytics,
                Colors.blue[400]!,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
                'Active Sources',
                '$activeCount/${dataSources.length}',
                Icons.check_circle,
                Colors.green[400]!,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                'Delayed Sources',
                delayedCount.toString(),
                Icons.access_time,
                Colors.orange[400]!,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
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

  Widget _buildOverviewCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 20,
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
