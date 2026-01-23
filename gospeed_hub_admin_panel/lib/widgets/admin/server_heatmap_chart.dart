import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/admin/server_metric_model.dart';
import '../../controllers/admin/server_metrics_controller.dart';

/// Real-time server performance heatmap chart
/// Shows CPU or Memory usage with color-coded health status
class ServerHeatmapChart extends StatelessWidget {
  final List<ServerMetric> metrics;
  final String metricType; // 'cpu' or 'memory'
  final int maxDataPoints; // Maximum number of data points to show

  const ServerHeatmapChart({
    super.key,
    required this.metrics,
    this.metricType = 'cpu',
    this.maxDataPoints = 60, // Show last 60 data points (10 minutes at 10s intervals)
  });

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) {
      return const Center(
        child: Text(
          'No data available',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    // Get the most recent metrics (limit to maxDataPoints)
    final recentMetrics = metrics.length > maxDataPoints
        ? metrics.sublist(metrics.length - maxDataPoints)
        : metrics;

    double getMetricValue(ServerMetric metric) {
      switch (metricType) {
        case 'cpu':
          return metric.cpuUsage;
        case 'memory':
          return metric.memoryUsage;
        default:
          return metric.cpuUsage;
      }
    }

    // Create spots for the line chart
    final spots = recentMetrics
        .asMap()
        .entries
        .map((entry) => FlSpot(
              entry.key.toDouble(),
              getMetricValue(entry.value),
            ))
        .toList();

    // Calculate max value for Y-axis
    final maxValue = recentMetrics.isNotEmpty
        ? (recentMetrics.map(getMetricValue).reduce((a, b) => a > b ? a : b) * 1.1).clamp(0.0, 100.0)
        : 100.0;

    // Get color based on current value
    final currentValue = recentMetrics.isNotEmpty
        ? getMetricValue(recentMetrics.last)
        : 0.0;
    final chartColor = ServerMetricsController.getHealthColor(
      currentValue,
      isCpu: metricType == 'cpu',
    );

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 20,
          getDrawingHorizontalLine: (value) {
            // Color-code grid lines based on threshold
            Color lineColor;
            if (value < 50) {
              lineColor = Colors.green.withOpacity(0.2);
            } else if (value < 80) {
              lineColor = Colors.orange.withOpacity(0.2);
            } else {
              lineColor = Colors.red.withOpacity(0.2);
            }
            return FlLine(
              color: lineColor,
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= recentMetrics.length) {
                  return const SizedBox.shrink();
                }
                // Show time labels for first, middle, and last points
                if (index == 0 ||
                    index == recentMetrics.length ~/ 2 ||
                    index == recentMetrics.length - 1) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      DateFormat('HH:mm:ss').format(recentMetrics[index].timestamp),
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.black54,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: 20,
              getTitlesWidget: (value, meta) {
                final intValue = value.toInt();
                if (intValue % 20 == 0 && intValue >= 0 && intValue <= 100) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      '$intValue%',
                      style: TextStyle(
                        fontSize: 10,
                        color: _getThresholdColor(intValue.toDouble()),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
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
        minX: 0,
        maxX: recentMetrics.isEmpty ? 1 : (recentMetrics.length - 1).toDouble(),
        minY: 0,
        maxY: maxValue,
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (touchedSpot) => Colors.black87,
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.all(8),
            tooltipBorder: BorderSide(color: chartColor, width: 2),
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              return touchedSpots.map((LineBarSpot touchedSpot) {
                final index = touchedSpot.x.toInt();
                if (index < 0 || index >= recentMetrics.length) {
                  return null;
                }
                final metric = recentMetrics[index];
                final value = getMetricValue(metric);
                final time = DateFormat('HH:mm:ss').format(metric.timestamp);
                final status = ServerMetricsController.getHealthStatus(
                  value,
                  isCpu: metricType == 'cpu',
                );
                final metricLabel = metricType.toUpperCase();
                
                return LineTooltipItem(
                  '$metricLabel: ${value.toStringAsFixed(1)}%\n$time\nStatus: $status',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList();
            },
          ),
          getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
            return spotIndexes.map((spotIndex) {
              final spot = barData.spots[spotIndex];
              final value = spot.y;
              final dotColor = ServerMetricsController.getHealthColor(
                value,
                isCpu: metricType == 'cpu',
              );
              
              return TouchedSpotIndicatorData(
                FlLine(color: dotColor, strokeWidth: 2),
                FlDotData(
                  getDotPainter: (spot, percent, barData, index) {
                    return FlDotCirclePainter(
                      radius: 6,
                      color: Colors.white,
                      strokeWidth: 3,
                      strokeColor: dotColor,
                    );
                  },
                ),
              );
            }).toList();
          },
          touchSpotThreshold: 50, // Distance in pixels to detect touch
        ),
        lineBarsData: [
          // Main line with gradient based on values
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: chartColor,
            barWidth: 3,
            dotData: const FlDotData(show: false), // No dots by default
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  chartColor.withOpacity(0.3),
                  chartColor.withOpacity(0.05),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Get color based on threshold value
  static Color _getThresholdColor(double value) {
    if (value < 50) return Colors.green;
    if (value < 80) return Colors.orange;
    return Colors.red;
  }
}

