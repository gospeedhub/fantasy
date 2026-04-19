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
    this.maxDataPoints =
        60, // Show last 60 data points (10 minutes at 10s intervals)
  });

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) {
      return const Center(
        child: Text('No data available', style: TextStyle(color: Colors.grey)),
      );
    }

    // Get the most recent metrics (limit to maxDataPoints)
    final List<ServerMetric> recentMetrics = metrics.length > maxDataPoints
        ? metrics.sublist(metrics.length - maxDataPoints)
        : List.from(metrics);
    
    // STRICT SORTING: Guarantee forward-progressing timeline to prevent line looping
    recentMetrics.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    // Base time for normalized X-axis
    final baseTimeMs = recentMetrics.first.timestamp.millisecondsSinceEpoch.toDouble();

    double getMetricValue(ServerMetric metric) {
      switch (metricType) {
        case 'cpu': // APP SPEED
          return metric.p95Latency;
        case 'memory': // FAILURE RATE
          return metric.errorRate;
        default:
          return metric.p95Latency;
      }
    }

    // Create spots for the line chart (X = minutes since baseTime)
    final spots = recentMetrics.map((metric) {
      final x = (metric.timestamp.millisecondsSinceEpoch - baseTimeMs) / 60000.0;
      return FlSpot(x, getMetricValue(metric));
    }).toList();

    // DYNAMIC INTERVAL: Aim for ~5 markers on the X-axis
    final totalDurationMinutes = (recentMetrics.last.timestamp.millisecondsSinceEpoch - 
                                 recentMetrics.first.timestamp.millisecondsSinceEpoch) / 60000.0;
    
    // Default to 10 minutes if duration is 0
    final dynamicInterval = totalDurationMinutes > 0 ? (totalDurationMinutes / 4.0) : 10.0;

    // Calculate max value for Y-axis dynamically
    double calculatedMax;
    if (recentMetrics.isNotEmpty) {
      final highest = recentMetrics
          .map(getMetricValue)
          .reduce((a, b) => a > b ? a : b);
      
      if (metricType == 'cpu') {
        calculatedMax = highest < 500 ? 1000.0 : highest * 1.3;
      } else {
        calculatedMax = highest < 10 ? 15.0 : (highest * 1.2).clamp(0.0, 100.0);
      }
    } else {
      calculatedMax = 100.0;
    }
    final maxValue = calculatedMax;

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
          horizontalInterval: metricType == 'cpu' ? 500 : 5,
          getDrawingHorizontalLine: (value) {
            final color = ServerMetricsController.getHealthColor(
              value,
              isCpu: metricType == 'cpu',
            );
            return FlLine(color: color.withOpacity(0.06), strokeWidth: 1);
          },
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: dynamicInterval, 
              getTitlesWidget: (value, meta) {
                // value is minutes since baseTime
                final date = DateTime.fromMillisecondsSinceEpoch(
                  (value * 60000 + baseTimeMs).toInt(),
                ).toLocal();
                
                // Use a more descriptive format if the span is large
                final isLongRange = totalDurationMinutes > 720; // > 12 hours
                final format = isLongRange ? 'h:mm a' : 'h:mm a';
                
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    DateFormat(format).format(date),
                    style: TextStyle(
                      fontSize: isLongRange ? 8 : 10,
                      color: Colors.black54,
                      fontWeight: isLongRange ? FontWeight.w500 : FontWeight.normal,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 45,
              getTitlesWidget: (value, meta) {
                final intValue = value.toInt();
                final interval = metricType == 'cpu' ? 500 : 5;
                
                if (intValue % interval == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      metricType == 'cpu' ? '${intValue}ms' : '$intValue%',
                      style: TextStyle(
                        fontSize: 10,
                        color: ServerMetricsController.getHealthColor(
                          value,
                          isCpu: metricType == 'cpu',
                        ),
                        fontWeight: FontWeight.bold,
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
        maxX: spots.isEmpty ? 1 : spots.last.x,
        minY: 0,
        maxY: maxValue,
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (touchedSpot) => Colors.black87,
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.all(10),
            tooltipBorder: BorderSide(color: chartColor, width: 2),
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              return touchedSpots.map((LineBarSpot touchedSpot) {
                // Find matching metric by finding element with closest timestamp
                final exactTimeMs = touchedSpot.x * 60000 + baseTimeMs;
                final metric = recentMetrics.reduce((a, b) {
                  return (a.timestamp.millisecondsSinceEpoch - exactTimeMs).abs() <
                         (b.timestamp.millisecondsSinceEpoch - exactTimeMs).abs() ? a : b;
                });

                final value = getMetricValue(metric);
                final time = DateFormat('h:mm:ss a').format(metric.timestamp.toLocal());
                final status = ServerMetricsController.getHealthStatus(
                  value,
                  isCpu: metricType == 'cpu',
                );
                final metricLabel = metricType == 'cpu' ? 'APP SPEED' : 'FAILURE RATE';
                final unit = metricType == 'cpu' ? 'ms' : '%';

                return LineTooltipItem(
                  '$metricLabel: ${value.toStringAsFixed(1)}$unit\n$time\nStatus: $status',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList();
            },
          ),
          getTouchedSpotIndicator:
              (LineChartBarData barData, List<int> spotIndexes) {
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
                          radius: 5,
                          color: Colors.white,
                          strokeWidth: 2,
                          strokeColor: dotColor,
                        );
                      },
                    ),
                  );
                }).toList();
              },
          touchSpotThreshold: 50,
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: false, // "Realistic" linear interpolation only
            color: chartColor,
            barWidth: 2,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true, // Show discrete measurement points
              getDotPainter: (spot, percent, barData, index) {
                final value = spot.y;
                final dotColor = ServerMetricsController.getHealthColor(
                  value,
                  isCpu: metricType == 'cpu',
                );
                return FlDotCirclePainter(
                  radius: 3,
                  color: dotColor,
                  strokeWidth: 1,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  chartColor.withOpacity(0.15),
                  chartColor.withOpacity(0.01),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
