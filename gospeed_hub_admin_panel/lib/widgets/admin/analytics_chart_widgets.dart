import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/theme.dart';
import '../../models/admin/session_analytics_models.dart';
import '../../models/admin/api_usage_model.dart';
import '../../models/admin/server_metric_model.dart';

/// Reusable metric card widget following the design pattern
class MetricChartCard extends StatelessWidget {
  final String title;
  final String value;
  final String? changePercent;
  final bool isPositiveChange;
  final Widget chart;
  final String? subtitle;

  const MetricChartCard({
    super.key,
    required this.title,
    required this.value,
    this.changePercent,
    this.isPositiveChange = true,
    required this.chart,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          // Value and change indicator
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
              if (changePercent != null) ...[
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPositiveChange
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                      size: 16,
                      color: isPositiveChange ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      changePercent!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isPositiveChange ? Colors.green : Colors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
          const SizedBox(height: 20),
          // Chart
          SizedBox(height: 120, child: chart),
        ],
      ),
    );
  }
}

/// Helper to format date for chart X-axis
String formatChartDate(DateTime date, String groupBy) {
  switch (groupBy) {
    case 'month':
      return DateFormat.MMM().format(date);
    case 'week':
      return DateFormat('MMM d').format(date);
    case 'hour':
      return DateFormat('h a').format(date); 
    default: // 'day'
      return DateFormat('MMM d').format(date);
  }
}

/// Helper to format date with day of week for better clarity
/// Fill in missing periods with zero values to ensure smooth curves
/// Always samples by day for smooth curves, regardless of groupBy
List<SessionAnalyticsBucket> _fillMissingPeriods(
  List<SessionAnalyticsBucket> buckets,
  DateTime rangeStart,
  DateTime rangeEnd,
  String groupBy,
) {
  if (buckets.isEmpty) return buckets;

  // Create a map of existing buckets by period key
  // The key depends on groupBy: day uses day key, week uses week start, month uses month
  final Map<String, SessionAnalyticsBucket> bucketMap = {};
  for (var bucket in buckets) {
    String key;
    if (groupBy == 'day') {
      key =
          '${bucket.periodStart.year}-${bucket.periodStart.month.toString().padLeft(2, '0')}-${bucket.periodStart.day.toString().padLeft(2, '0')}';
    } else if (groupBy == 'week') {
      // Use week start (Monday) for matching
      final weekStart = bucket.periodStart.subtract(
        Duration(days: bucket.periodStart.weekday - 1),
      );
      key =
          '${weekStart.year}-${weekStart.month.toString().padLeft(2, '0')}-${weekStart.day.toString().padLeft(2, '0')}';
    } else if (groupBy == 'month') {
      // Use month key for matching
      key =
          '${bucket.periodStart.year}-${bucket.periodStart.month.toString().padLeft(2, '0')}';
    } else if (groupBy == 'hour') {
      // Use hour key for matching
      key =
          '${bucket.periodStart.year}-${bucket.periodStart.month.toString().padLeft(2, '0')}-${bucket.periodStart.day.toString().padLeft(2, '0')}-${bucket.periodStart.hour.toString().padLeft(2, '0')}';
    } else {
      key = bucket.periodStart.toIso8601String();
    }
    bucketMap[key] = bucket;
  }

  // Generate all periods in the range (inclusive of both start and end dates)
  // Always sample by day for smooth curves, regardless of groupBy
  final List<SessionAnalyticsBucket> filledBuckets = [];
  final isHourly = groupBy == 'hour';

  // Use exact start date (normalized to hour/day as appropriate)
  DateTime current = isHourly
      ? DateTime(rangeStart.year, rangeStart.month, rangeStart.day, rangeStart.hour)
      : DateTime(rangeStart.year, rangeStart.month, rangeStart.day);

  // Use exact end date
  // For daily/etc, add 1 day to make inclusive. For hourly, add 1 hour to ensure current hour is included.
  final end = isHourly
      ? DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day, rangeEnd.hour).add(const Duration(hours: 1))
      : DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day).add(const Duration(days: 1));

  // For monthly grouping, interpolate between months for smooth curves
  if (groupBy == 'month') {
    // Get all unique months in the range
    final Map<String, SessionAnalyticsBucket> monthBuckets = {};
    for (var bucket in buckets) {
      final monthKey =
          '${bucket.periodStart.year}-${bucket.periodStart.month.toString().padLeft(2, '0')}';
      monthBuckets[monthKey] = bucket;
    }

    // Create a list of months in the range with their values
    final List<Map<String, dynamic>> monthData = [];
    DateTime monthCurrent = DateTime(rangeStart.year, rangeStart.month, 1);
    final monthEnd = DateTime(rangeEnd.year, rangeEnd.month + 1, 1);

    while (monthCurrent.isBefore(monthEnd)) {
      final monthKey =
          '${monthCurrent.year}-${monthCurrent.month.toString().padLeft(2, '0')}';
      final bucket = monthBuckets[monthKey];
      monthData.add({
        'month': monthCurrent,
        'bucket': bucket,
        'value': bucket != null ? _getMetricValue(bucket) : 0.0,
      });
      monthCurrent = DateTime(monthCurrent.year, monthCurrent.month + 1, 1);
    }

    // For each day in the range, interpolate between months
    while (current.isBefore(end)) {
      final daysInMonth = DateTime(current.year, current.month + 1, 0).day;
      final dayOfMonth = current.day;

      // Find current month index
      final currentMonthIndex = monthData.indexWhere(
        (m) =>
            (m['month'] as DateTime).year == current.year &&
            (m['month'] as DateTime).month == current.month,
      );

      if (currentMonthIndex >= 0) {
        final currentMonthBucket =
            monthData[currentMonthIndex]['bucket'] as SessionAnalyticsBucket?;
        final currentValue = monthData[currentMonthIndex]['value'] as double;

        if (currentMonthBucket != null) {
          // Calculate progress through the month (0.0 to 1.0)
          final progress = (dayOfMonth - 1) / (daysInMonth - 1);

          // Interpolate with adjacent months
          double interpolatedValue = currentValue;

          if (currentMonthIndex > 0 &&
              currentMonthIndex < monthData.length - 1) {
            // We have both previous and next months - interpolate between them
            final prevValue =
                monthData[currentMonthIndex - 1]['value'] as double;
            final nextValue =
                monthData[currentMonthIndex + 1]['value'] as double;

            // Linear interpolation: blend from prev to current in first half, current to next in second half
            if (progress < 0.5) {
              interpolatedValue =
                  prevValue + (currentValue - prevValue) * (progress * 2);
            } else {
              interpolatedValue =
                  currentValue +
                  (nextValue - currentValue) * ((progress - 0.5) * 2);
            }
          } else if (currentMonthIndex > 0) {
            // Only previous month - blend from previous to current
            final prevValue =
                monthData[currentMonthIndex - 1]['value'] as double;
            interpolatedValue =
                prevValue + (currentValue - prevValue) * progress;
          } else if (currentMonthIndex < monthData.length - 1) {
            // Only next month - blend from current to next
            final nextValue =
                monthData[currentMonthIndex + 1]['value'] as double;
            interpolatedValue =
                currentValue + (nextValue - currentValue) * progress;
          }

          filledBuckets.add(
            _createInterpolatedBucket(
              currentMonthBucket,
              current,
              interpolatedValue,
            ),
          );
        } else {
          // No data for this month
          filledBuckets.add(
            SessionAnalyticsBucket(
              periodStart: current,
              sessionCount: 0,
              loginCount: 0,
              uniqueUsers: 0,
              avgDurationSeconds: 0,
              totalDurationSeconds: 0,
            ),
          );
        }
      } else {
        // Month not in range
        filledBuckets.add(
          SessionAnalyticsBucket(
            periodStart: current,
            sessionCount: 0,
            loginCount: 0,
            uniqueUsers: 0,
            avgDurationSeconds: 0,
            totalDurationSeconds: 0,
          ),
        );
      }

      current = current.add(const Duration(days: 1));
    }
  } else {
    // For day and week grouping, use the original logic
    while (current.isBefore(end)) {
      String key;
      // Calculate the key based on groupBy to match backend buckets
      if (groupBy == 'day') {
        key =
            '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}';
      } else if (groupBy == 'week') {
        // Match to week start (Monday)
        final weekStart = current.subtract(Duration(days: current.weekday - 1));
        key =
            '${weekStart.year}-${weekStart.month.toString().padLeft(2, '0')}-${weekStart.day.toString().padLeft(2, '0')}';
      } else if (groupBy == 'hour') {
        key =
            '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}-${current.hour.toString().padLeft(2, '0')}';
      } else {
        key = current.toIso8601String();
      }

      if (bucketMap.containsKey(key)) {
        // Use the matched bucket, but update periodStart to current day for smooth daily sampling
        final matchedBucket = bucketMap[key]!;
        filledBuckets.add(
          SessionAnalyticsBucket(
            periodStart: current, // Use current day for smooth daily sampling
            sessionCount: matchedBucket.sessionCount,
            loginCount: matchedBucket.loginCount,
            uniqueUsers: matchedBucket.uniqueUsers,
            avgDurationSeconds: matchedBucket.avgDurationSeconds,
            totalDurationSeconds: matchedBucket.totalDurationSeconds,
          ),
        );
      } else {
        // Create empty bucket for missing period
        filledBuckets.add(
          SessionAnalyticsBucket(
            periodStart: current,
            sessionCount: 0,
            loginCount: 0,
            uniqueUsers: 0,
            avgDurationSeconds: 0,
            totalDurationSeconds: 0,
          ),
        );
      }

      // Move to next period
      current = current.add(isHourly ? const Duration(hours: 1) : const Duration(days: 1));
    }
  }

  return filledBuckets;
}

/// Helper function to get a metric value from a bucket (for interpolation)
/// Returns sessionCount as the primary metric for interpolation
double _getMetricValue(SessionAnalyticsBucket bucket) {
  return bucket.sessionCount.toDouble();
}

/// Helper function to create an interpolated bucket with adjusted values
SessionAnalyticsBucket _createInterpolatedBucket(
  SessionAnalyticsBucket originalBucket,
  DateTime periodStart,
  double interpolatedValue,
) {
  // Calculate the ratio of interpolation
  final ratio = originalBucket.sessionCount > 0
      ? interpolatedValue / originalBucket.sessionCount
      : 0.0;

  return SessionAnalyticsBucket(
    periodStart: periodStart,
    sessionCount: interpolatedValue.round(),
    loginCount: (originalBucket.loginCount * ratio).round(),
    uniqueUsers: (originalBucket.uniqueUsers * ratio).round(),
    avgDurationSeconds:
        originalBucket.avgDurationSeconds, // Keep original average
    totalDurationSeconds: (originalBucket.totalDurationSeconds * ratio).round(),
  );
}

String formatChartDateWithDay(DateTime date, String groupBy) {
  switch (groupBy) {
    case 'month':
      return DateFormat('MMM d').format(date); // "Dec 1"
    case 'week':
      return DateFormat('E d').format(date); // "Mon 1"
    case 'hour':
      return DateFormat('h a').format(date); // "2 PM"
    default: // 'day'
      return DateFormat('MMM d').format(date); // "Dec 1"
  }
}

/// Helper to calculate change percentage
String? calculateChangePercent(int current, int previous) {
  if (previous == 0) return null;
  final change = ((current - previous) / previous * 100);
  final isPositive = change >= 0;
  return '${isPositive ? '+' : ''}${change.toStringAsFixed(1)}%';
}

/// Session Duration Trends Chart
class SessionDurationChart extends StatelessWidget {
  final List<SessionAnalyticsBucket> buckets;
  final String groupBy;
  final DateTime rangeStart;
  final DateTime rangeEnd;

  const SessionDurationChart({
    super.key,
    required this.buckets,
    required this.groupBy,
    required this.rangeStart,
    required this.rangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    // Fill in missing periods to ensure smooth curves
    final filledBuckets = _fillMissingPeriods(
      buckets,
      rangeStart,
      rangeEnd,
      groupBy,
    );

    if (filledBuckets.isEmpty) {
      return const Center(
        child: Text('No data available', style: TextStyle(color: Colors.grey)),
      );
    }

    final currentAvg = filledBuckets.isNotEmpty
        ? filledBuckets
                  .map((b) => b.avgDurationSeconds)
                  .reduce((a, b) => a + b) /
              filledBuckets.length
        : 0.0;

    // Calculate previous period average from first half of data
    final previousAvg = filledBuckets.length > 1
        ? filledBuckets
                  .sublist(0, filledBuckets.length ~/ 2)
                  .map((b) => b.avgDurationSeconds)
                  .reduce((a, b) => a + b) /
              (filledBuckets.length ~/ 2)
        : currentAvg * 0.9;

    final spots = filledBuckets
        .asMap()
        .entries
        .map(
          (entry) => FlSpot(
            entry.key.toDouble(),
            entry.value.avgDurationSeconds.toDouble(),
          ),
        )
        .toList();

    final maxDuration = filledBuckets.isNotEmpty
        ? filledBuckets
                  .map((b) => b.avgDurationSeconds)
                  .reduce((a, b) => a > b ? a : b)
                  .toDouble() *
              1.2
        : 100.0;

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxDuration / 4).clamp(1.0, double.infinity),
          getDrawingHorizontalLine: (value) =>
              FlLine(color: Colors.grey[200]!, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: groupBy == 'month'
                  ? (filledBuckets.length <= 10
                        ? 1
                        : (filledBuckets.length / 10).ceil().toDouble())
                  : (filledBuckets.length <= 7
                        ? 1
                        : (filledBuckets.length / 7).ceil().toDouble()),
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= filledBuckets.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    formatChartDateWithDay(
                      filledBuckets[index].periodStart,
                      groupBy,
                    ),
                    style: TextStyle(
                      fontSize: groupBy == 'month' ? 11 : 10,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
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
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '${(value / 60).toStringAsFixed(0)}m',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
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
        maxX: filledBuckets.isEmpty ? 1 : (filledBuckets.length - 1).toDouble(),
        minY: 0,
        maxY: maxDuration,
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: true,
          touchSpotThreshold: 20, // Larger threshold for easier hover detection
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              if (touchedSpots.isEmpty) return [];
              return touchedSpots
                  .map((LineBarSpot touchedSpot) {
                    final index = touchedSpot.x.toInt();
                    if (index < 0 || index >= filledBuckets.length) {
                      return null;
                    }
                    final bucket = filledBuckets[index];
                    final durationMinutes = (bucket.avgDurationSeconds / 60)
                        .toStringAsFixed(1);
                    return LineTooltipItem(
                      '${formatChartDate(bucket.periodStart, groupBy)}\n$durationMinutes min',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    );
                  })
                  .where((item) => item != null)
                  .cast<LineTooltipItem>()
                  .toList();
            },
            getTooltipColor: (touchedSpot) => Colors.black87,
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
          ),
        ),
        lineBarsData: [
          // Current period
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35, // Smooth curve interpolation
            preventCurveOverShooting:
                true, // Prevent overshooting for better curves
            color: AppTheme.accentColor,
            barWidth: 3,
            isStrokeCapRound: true, // Rounded line caps for smoother appearance
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.accentColor.withOpacity(0.15),
            ),
          ),
          // Previous period comparison (dashed line)
          LineChartBarData(
            spots: spots.map((spot) => FlSpot(spot.x, previousAvg)).toList(),
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true,
            color: Colors.grey[400]!,
            barWidth: 2,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            dashArray: [5, 5],
          ),
        ],
      ),
    );
  }
}

/// Unique Users Over Time Chart
class UniqueUsersChart extends StatelessWidget {
  final List<SessionAnalyticsBucket> buckets;
  final String groupBy;
  final DateTime rangeStart;
  final DateTime rangeEnd;

  const UniqueUsersChart({
    super.key,
    required this.buckets,
    required this.groupBy,
    required this.rangeStart,
    required this.rangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    // Fill in missing periods to ensure smooth curves
    final filledBuckets = _fillMissingPeriods(
      buckets,
      rangeStart,
      rangeEnd,
      groupBy,
    );

    if (filledBuckets.isEmpty) {
      return const Center(
        child: Text('No data available', style: TextStyle(color: Colors.grey)),
      );
    }

    final currentAvg = filledBuckets.isNotEmpty
        ? filledBuckets.map((b) => b.uniqueUsers).reduce((a, b) => a + b) /
              filledBuckets.length
        : 0.0;
    // Calculate previous period average from first half of data
    final previousAvg = filledBuckets.length > 1
        ? filledBuckets
                  .sublist(0, filledBuckets.length ~/ 2)
                  .map((b) => b.uniqueUsers)
                  .reduce((a, b) => a + b) /
              (filledBuckets.length ~/ 2)
        : currentAvg * 0.85;

    final spots = filledBuckets
        .asMap()
        .entries
        .map(
          (entry) =>
              FlSpot(entry.key.toDouble(), entry.value.uniqueUsers.toDouble()),
        )
        .toList();

    final maxUsers = filledBuckets.isNotEmpty
        ? filledBuckets
                  .map((b) => b.uniqueUsers)
                  .reduce((a, b) => a > b ? a : b)
                  .toDouble() *
              1.2
        : 10.0;

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxUsers / 3).clamp(1.0, double.infinity),
          getDrawingHorizontalLine: (value) =>
              FlLine(color: Colors.grey[200]!, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: groupBy == 'month'
                  ? (filledBuckets.length <= 10
                        ? 1
                        : (filledBuckets.length / 10).ceil().toDouble())
                  : (filledBuckets.length <= 7
                        ? 1
                        : (filledBuckets.length / 7).ceil().toDouble()),
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= filledBuckets.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    formatChartDateWithDay(
                      filledBuckets[index].periodStart,
                      groupBy,
                    ),
                    style: TextStyle(
                      fontSize: groupBy == 'month' ? 11 : 10,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    value.toInt().toString(),
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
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
        maxX: filledBuckets.isEmpty ? 1 : (filledBuckets.length - 1).toDouble(),
        minY: 0,
        maxY: maxUsers,
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: true,
          touchSpotThreshold: 20, // Larger threshold for easier hover detection
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              if (touchedSpots.isEmpty) return [];
              return touchedSpots
                  .map((LineBarSpot touchedSpot) {
                    final index = touchedSpot.x.toInt();
                    if (index < 0 || index >= filledBuckets.length) {
                      return null;
                    }
                    final bucket = filledBuckets[index];
                    return LineTooltipItem(
                      '${formatChartDate(bucket.periodStart, groupBy)}\n${bucket.uniqueUsers} users',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    );
                  })
                  .where((item) => item != null)
                  .cast<LineTooltipItem>()
                  .toList();
            },
            getTooltipColor: (touchedSpot) => Colors.black87,
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true,
            color: Colors.green.shade700,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: Colors.green.withOpacity(0.15),
            ),
          ),
          LineChartBarData(
            spots: spots.map((spot) => FlSpot(spot.x, previousAvg)).toList(),
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true,
            color: Colors.grey[400]!,
            barWidth: 2,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            dashArray: [5, 5],
          ),
        ],
      ),
    );
  }
}

/// API Usage Trends Chart
class ApiUsageTrendsChart extends StatelessWidget {
  final List<ApiUsageLog> logs;
  final DateTime rangeStart;
  final DateTime rangeEnd;

  const ApiUsageTrendsChart({
    super.key,
    required this.logs,
    required this.rangeStart,
    required this.rangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bar_chart_outlined, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              'No data available',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[700],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    final duration = rangeEnd.difference(rangeStart);
    final isHourly = duration.inHours <= 25;
    final isWeekly = !isHourly && duration.inDays <= 8;

    // Use a map to store values to ensure we have a continuous timeline
    final Map<String, int> groupedValues = {};
    final DateFormat keyFormat = isHourly 
        ? DateFormat('yyyy-MM-dd HH:00') 
        : DateFormat('yyyy-MM-dd');

    // Initialize all slots with 0 to ensure "realistic" continuous line
    if (isHourly) {
      DateTime current = rangeStart;
      current = DateTime(current.year, current.month, current.day, current.hour);
      while (current.isBefore(rangeEnd) || current.isAtSameMomentAs(rangeEnd)) {
        groupedValues[keyFormat.format(current)] = 0;
        current = current.add(const Duration(hours: 1));
      }
    } else {
      DateTime current = rangeStart;
      current = DateTime(current.year, current.month, current.day);
      while (current.isBefore(rangeEnd) || current.isAtSameMomentAs(rangeEnd)) {
        groupedValues[keyFormat.format(current)] = 0;
        current = current.add(const Duration(days: 1));
      }
    }

    // Fill in actual data
    for (final log in logs) {
      final key = keyFormat.format(log.requestTime);
      if (groupedValues.containsKey(key)) {
        groupedValues[key] = groupedValues[key]! + 1;
      }
    }

    final sortedKeys = groupedValues.keys.toList()..sort();
    final dataPoints = sortedKeys.map((key) => groupedValues[key]!).toList();

    final currentAvg = dataPoints.isNotEmpty
        ? dataPoints.reduce((a, b) => a + b) / dataPoints.length
        : 0.0;
    
    final previousAvg = dataPoints.length > 1
        ? dataPoints.sublist(0, dataPoints.length ~/ 2).reduce((a, b) => a + b) / (dataPoints.length ~/ 2)
        : currentAvg * 0.9;

    final spots = dataPoints
        .asMap()
        .entries
        .map((entry) => FlSpot(entry.key.toDouble(), entry.value.toDouble()))
        .toList();

    final maxRequests = dataPoints.isNotEmpty
        ? dataPoints.reduce((a, b) => a > b ? a : b).toDouble() * 1.5
        : 10.0;

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxRequests / 4).clamp(1.0, double.infinity),
          getDrawingHorizontalLine: (value) =>
              FlLine(color: Colors.grey[200]!, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: sortedKeys.length <= 8
                  ? 1
                  : sortedKeys.length <= 16
                      ? 2
                      : sortedKeys.length <= 32
                          ? 4
                          : (sortedKeys.length / 8).ceil().toDouble(),
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= sortedKeys.length) {
                  return const SizedBox.shrink();
                }
                
                final date = DateTime.parse(sortedKeys[index]);
                String label;
                if (isHourly) {
                  label = DateFormat('h a').format(date); // e.g., 3 PM
                } else if (isWeekly) {
                  label = DateFormat('E d').format(date); // e.g., Mon/15
                } else {
                  label = DateFormat('MMM d').format(date); // e.g., Apr/4
                }

                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 9,
                      color: Colors.black.withOpacity(0.6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                if (value == meta.max) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    value.toInt().toString(),
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.black.withOpacity(0.4),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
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
        maxX: sortedKeys.isEmpty ? 1 : (sortedKeys.length - 1).toDouble(),
        minY: 0,
        maxY: maxRequests < 5 ? 5 : maxRequests,
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: true,
          touchSpotThreshold: 20,
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              if (touchedSpots.isEmpty) return [];
              return touchedSpots.map((LineBarSpot touchedSpot) {
                final index = touchedSpot.x.toInt();
                if (index < 0 || index >= sortedKeys.length) return null;
                
                final key = sortedKeys[index];
                final date = DateTime.parse(key);
                final requests = dataPoints[index];
                
                String dateDisplay;
                if (isHourly) {
                  dateDisplay = DateFormat('MMM d, h:mm a').format(date);
                } else if (isWeekly) {
                  dateDisplay = DateFormat('EEEE, MMM d').format(date);
                } else {
                  dateDisplay = DateFormat('MMM d, yyyy').format(date);
                }
                
                return LineTooltipItem(
                  '$dateDisplay\n',
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                  children: [
                    TextSpan(
                      text: '$requests requests',
                      style: TextStyle(
                        color: Colors.blue.shade100,
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                      ),
                    ),
                  ],
                );
              }).whereType<LineTooltipItem>().toList();
            },
            getTooltipColor: (touchedSpot) => Colors.black87,
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.all(12),
            tooltipMargin: 16,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true,
            color: Colors.blue.shade700,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  Colors.blue.shade700.withOpacity(0.2),
                  Colors.blue.shade700.withOpacity(0.0),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          // Background baseline average
          LineChartBarData(
            spots: spots.map((spot) => FlSpot(spot.x, previousAvg)).toList(),
            isCurved: false,
            color: Colors.grey.withOpacity(0.3),
            barWidth: 1.5,
            dotData: const FlDotData(show: false),
            dashArray: [5, 5],
          ),
        ],
      ),
    );
  }
}

/// Server Performance Metrics Chart
class ServerPerformanceChart extends StatelessWidget {
  final List<ServerMetric> metrics;
  final String metricType; // 'cpu', 'memory', 'responseTime', 'errorRate'

  const ServerPerformanceChart({
    super.key,
    required this.metrics,
    this.metricType = 'cpu',
  });

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) {
      return const Center(
        child: Text('No data available', style: TextStyle(color: Colors.grey)),
      );
    }

    // Sort by timestamp
    final sortedMetrics = List<ServerMetric>.from(metrics)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    double getMetricValue(ServerMetric metric) {
      switch (metricType) {
        case 'cpu':
          return metric.cpuUsage;
        case 'memory':
          return metric.memoryUsage;
        case 'responseTime':
          return metric.apiResponseTime;
        case 'errorRate':
          return metric.errorRate;
        default:
          return metric.cpuUsage;
      }
    }

    final currentAvg = sortedMetrics.isNotEmpty
        ? sortedMetrics.map(getMetricValue).reduce((a, b) => a + b) /
              sortedMetrics.length
        : 0.0;
    final previousAvg = sortedMetrics.length > 1
        ? sortedMetrics
                  .sublist(0, sortedMetrics.length ~/ 2)
                  .map(getMetricValue)
                  .reduce((a, b) => a + b) /
              (sortedMetrics.length ~/ 2)
        : currentAvg * 0.95;

    final spots = sortedMetrics
        .asMap()
        .entries
        .map(
          (entry) => FlSpot(entry.key.toDouble(), getMetricValue(entry.value)),
        )
        .toList();

    final maxValue = sortedMetrics.isNotEmpty
        ? sortedMetrics.map(getMetricValue).reduce((a, b) => a > b ? a : b) *
              1.2
        : 100.0;

    Color getChartColor() {
      switch (metricType) {
        case 'cpu':
          return Colors.orange;
        case 'memory':
          return Colors.blue;
        case 'responseTime':
          return Colors.purple;
        case 'errorRate':
          return Colors.red;
        default:
          return Colors.orange;
      }
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxValue / 4).clamp(1.0, double.infinity),
          getDrawingHorizontalLine: (value) =>
              FlLine(color: Colors.grey[200]!, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 ||
                    index >= sortedMetrics.length ||
                    index % 2 != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    DateFormat('HH:mm').format(sortedMetrics[index].timestamp),
                    style: const TextStyle(fontSize: 9, color: Colors.black54),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        minX: 0,
        maxX: sortedMetrics.isEmpty ? 1 : (sortedMetrics.length - 1).toDouble(),
        minY: 0,
        maxY: maxValue,
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: true,
          touchSpotThreshold: 20, // Larger threshold for easier hover detection
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              if (touchedSpots.isEmpty) return [];
              return touchedSpots
                  .map((LineBarSpot touchedSpot) {
                    final index = touchedSpot.x.toInt();
                    if (index < 0 || index >= sortedMetrics.length) {
                      return null;
                    }
                    final metric = sortedMetrics[index];
                    final value = getMetricValue(metric);
                    String unit = '';
                    String label = '';
                    switch (metricType) {
                      case 'cpu':
                        label = 'CPU Usage';
                        unit = '%';
                        break;
                      case 'memory':
                        label = 'Memory Usage';
                        unit = '%';
                        break;
                      case 'responseTime':
                        label = 'Response Time';
                        unit = 'ms';
                        break;
                      case 'errorRate':
                        label = 'Error Rate';
                        unit = '%';
                        break;
                    }
                    return LineTooltipItem(
                      '${DateFormat('MMM d, HH:mm').format(metric.timestamp)}\n$label: ${value.toStringAsFixed(1)}$unit',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    );
                  })
                  .where((item) => item != null)
                  .cast<LineTooltipItem>()
                  .toList();
            },
            getTooltipColor: (touchedSpot) => Colors.black87,
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true,
            color: getChartColor(),
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: getChartColor().withOpacity(0.1),
            ),
          ),
          LineChartBarData(
            spots: spots.map((spot) => FlSpot(spot.x, previousAvg)).toList(),
            isCurved: true,
            curveSmoothness: 0.35,
            preventCurveOverShooting: true,
            color: Colors.grey[400]!,
            barWidth: 2,
            isStrokeCapRound: true,
            dotData: FlDotData(show: false),
            dashArray: [5, 5],
          ),
        ],
      ),
    );
  }
}
