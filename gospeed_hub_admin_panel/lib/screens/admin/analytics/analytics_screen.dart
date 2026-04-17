import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../controllers/admin/admin_analytics_controller.dart';
import '../../../models/admin/session_analytics_models.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/date_range_filter_service.dart';
import '../../../services/admin/analytics_service.dart';
import '../../../widgets/admin/analytics_chart_widgets.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<AdminAnalyticsController>()
        ? Get.find<AdminAnalyticsController>()
        : Get.put(AdminAnalyticsController());

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.loadAllAnalytics,
          child: Obx(() {
            if (controller.isLoading.value &&
                controller.overview.value == null) {
              return const Center(child: CircularProgressIndicator());
            }

            final overview = controller.overview.value;
            final errorMessage = controller.errorMessage.value;

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context, controller),
                  const SizedBox(height: 24),
                  if (errorMessage.isNotEmpty) _buildErrorBanner(errorMessage),
                  if (overview != null)
                    _buildSummarySection(context, overview, controller),
                  const SizedBox(height: 24),
                  if (overview != null) ...[
                    _buildChartsGrid(context, overview, controller),
                    const SizedBox(height: 24),
                  ],
                  _buildDeviceTypeSection(controller),
                  const SizedBox(height: 24),
                  _buildDeviceDetailsSection(controller),
                  const SizedBox(height: 24),
                  _buildLeaderboardSection(controller),
                  const SizedBox(height: 24),
                  _buildRecentSessions(controller),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AdminAnalyticsController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'User Engagement Analytics',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Track logins, time online, and high-engagement users in real time.',
          style: TextStyle(color: Colors.black54, fontSize: 15),
        ),
        const SizedBox(height: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRangeChips(context, controller),
            // Show custom date range display if selected (below the filters)
            Obx(() {
              if (controller.selectedRange.value == 'custom' &&
                  controller.customStartDate.value != null &&
                  controller.customEndDate.value != null) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.accentColor.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 14,
                          color: AppTheme.accentColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${DateFormat('MMM d, y').format(controller.customStartDate.value!)} - ${DateFormat('MMM d, y').format(controller.customEndDate.value!)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.accentColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            }),
          ],
        ),
      ],
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Colors.orange),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: const TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );
  }

  Widget _buildRangeChips(
    BuildContext context,
    AdminAnalyticsController controller,
  ) {
    return Obx(() {
      final ranges = {
        'hourly': DateRangeFilterService.getRangeDisplayName('hourly'),
        'daily': DateRangeFilterService.getRangeDisplayName('daily'),
        'weekly': DateRangeFilterService.getRangeDisplayName('weekly'),
        'monthly': DateRangeFilterService.getRangeDisplayName('monthly'),
        'custom': DateRangeFilterService.getRangeDisplayName('custom'),
      };

      return IntrinsicWidth(
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(
              dropdownMenuTheme: DropdownMenuThemeData(
                menuStyle: MenuStyle(
                  backgroundColor: WidgetStateProperty.all(Colors.white),
                ),
              ),
            ),
            child: DropdownButtonFormField<String>(
              value: controller.selectedRange.value,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: true,
                fillColor: Colors.white,
              ),
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              dropdownColor: Colors.white,
              icon: Icon(Icons.arrow_drop_down, color: AppTheme.accentColor),
              items: ranges.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(
                    entry.value,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  if (value == 'custom') {
                    _showCustomDateRangePicker(context, controller);
                  } else {
                    controller.setRange(value);
                  }
                }
              },
            ),
          ),
        ),
      );
    });
  }

  void _showCustomDateRangePicker(
    BuildContext context,
    AdminAnalyticsController controller,
  ) async {
    final now = DateTime.now();
    final firstDate = now.subtract(const Duration(days: 365));
    final lastDate = now;

    // Get initial dates
    DateTime? startDate = controller.customStartDate.value;
    DateTime? endDate = controller.customEndDate.value;

    // If no dates set, default to last 7 days
    if (startDate == null || endDate == null) {
      endDate = now;
      startDate = now.subtract(const Duration(days: 7));
    }

    // Show date picker for start date with white background theme
    final pickedStartDate = await showDatePicker(
      context: context,
      initialDate: startDate,
      firstDate: firstDate,
      lastDate: endDate,
      helpText: 'Select Start Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.accentColor,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
              surface: Colors.white,
            ),
            dialogBackgroundColor: Colors.white,
            textTheme: Theme.of(context).textTheme.apply(
              bodyColor: Colors.black87,
              displayColor: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedStartDate == null) return;

    // Show date picker for end date with white background theme
    final pickedEndDate = await showDatePicker(
      context: context,
      initialDate: endDate.isAfter(pickedStartDate) ? endDate : pickedStartDate,
      firstDate: pickedStartDate,
      lastDate: lastDate,
      helpText: 'Select End Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.accentColor,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
              surface: Colors.white,
            ),
            dialogBackgroundColor: Colors.white,
            textTheme: Theme.of(context).textTheme.apply(
              bodyColor: Colors.black87,
              displayColor: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedEndDate == null) return;

    // Validate the range
    final validationError = DateRangeFilterService.validateCustomRange(
      startDate: pickedStartDate,
      endDate: pickedEndDate,
    );

    if (validationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validationError),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Set the custom date range
    controller.setCustomDateRange(pickedStartDate, pickedEndDate);
  }

  Widget _buildSummarySection(
    BuildContext context,
    SessionAnalyticsOverview overview,
    AdminAnalyticsController controller,
  ) {
    final summary = overview.summary;
    final totalDaysRaw =
        overview.rangeEnd.difference(overview.rangeStart).inDays + 1;
    final totalDays = totalDaysRaw <= 0 ? 1 : totalDaysRaw;
    final avgStayPerUserSeconds = summary.uniqueUsers > 0
        ? summary.totalDurationSeconds ~/ summary.uniqueUsers
        : 0;
    final avgStayPerDaySeconds = summary.totalDurationSeconds ~/ totalDays;
    final cards = [
      _SummaryMetric(
        title: 'Sessions',
        value: _formatNumber(summary.totalSessions),
        subtitle: 'Total login sessions',
        icon: Icons.login,
        color: Colors.indigo,
      ),
      _SummaryMetric(
        title: 'Active Users',
        value: _formatNumber(summary.uniqueUsers),
        subtitle: 'Unique users',
        icon: Icons.people_alt,
        color: Colors.green,
      ),
      _SummaryMetric(
        title: 'Avg Session Duration',
        value: _formatDuration(summary.avgSessionSeconds),
        subtitle: 'Average time per session',
        icon: Icons.schedule,
        color: Colors.orange,
      ),
      _SummaryMetric(
        title: 'Peak Session',
        value: _formatDuration(summary.longestSessionSeconds),
        subtitle: 'Longest single session',
        icon: Icons.timer,
        color: Colors.pink,
      ),
      _SummaryMetric(
        title: 'Returning Users',
        value: _formatNumber(summary.multiLoginUsers),
        subtitle: 'Users with multiple logins',
        icon: Icons.repeat,
        color: Colors.teal,
      ),
      _SummaryMetric(
        title: 'Active Now',
        value: _formatNumber(controller.onlineUsersCount.value),
        subtitle: 'Currently online',
        icon: Icons.wifi_tethering,
        color: Colors.deepPurple,
      ),
      _SummaryMetric(
        title: 'Avg Time per User',
        value: _formatDuration(avgStayPerUserSeconds),
        subtitle: 'Average engagement per user',
        icon: Icons.person_pin_circle,
        color: Colors.blueGrey,
      ),
      _SummaryMetric(
        title: 'Daily Average',
        value: _formatDuration(avgStayPerDaySeconds),
        subtitle: 'Average time per day',
        icon: Icons.calendar_today,
        color: Colors.brown,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        final crossAxisCount = isWide ? 3 : 2;
        final itemWidth =
            (constraints.maxWidth - (16 * (crossAxisCount - 1))) /
            crossAxisCount;

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: cards.asMap().entries.map((entry) {
            final metric = entry.value;

            // Make "Active Now" card reactive to online users count changes
            if (metric.title == 'Active Now') {
              return SizedBox(
                width: itemWidth < 240 ? constraints.maxWidth : itemWidth,
                child: Obx(
                  () => _SummaryCard(
                    metric: _SummaryMetric(
                      title: metric.title,
                      value: _formatNumber(controller.onlineUsersCount.value),
                      subtitle: metric.subtitle,
                      icon: metric.icon,
                      color: metric.color,
                    ),
                  ),
                ),
              );
            }

            return SizedBox(
              width: itemWidth < 240 ? constraints.maxWidth : itemWidth,
              child: _SummaryCard(metric: metric),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildChartsGrid(
    BuildContext context,
    SessionAnalyticsOverview overview,
    AdminAnalyticsController controller,
  ) {
    final buckets = overview.buckets;
    final summary = overview.summary;

    if (buckets.isEmpty) {
      return _EmptyStateCard(
        icon: Icons.timeline,
        title: 'No session activity available',
        description:
            'Data will appear once users start logging in within the selected range.',
      );
    }

    // Calculate previous period (same duration, shifted back)
    final rangeDuration = overview.rangeEnd.difference(overview.rangeStart);
    final previousRangeEnd = DateTime(
      overview.rangeStart.year,
      overview.rangeStart.month,
      overview.rangeStart.day,
    ).subtract(const Duration(days: 1));
    final previousRangeStart = previousRangeEnd.subtract(rangeDuration);

    // Fetch previous period data for real comparison using FutureBuilder
    return FutureBuilder<SessionAnalyticsOverview?>(
      future: _fetchPreviousPeriodData(
        previousRangeStart,
        previousRangeEnd,
        overview.groupBy,
      ),
      builder: (context, snapshot) {
        final previousOverview = snapshot.data;

        final currentTotalSessions = summary.totalSessions;
        final previousTotalSessions =
            previousOverview?.summary.totalSessions ?? 0;
        final sessionsChange = _calculateChangePercent(
          currentTotalSessions,
          previousTotalSessions,
        );

        final currentAvgDuration = summary.avgSessionSeconds;
        final previousAvgDuration =
            previousOverview?.summary.avgSessionSeconds ?? 0;
        final durationChange = _calculateChangePercent(
          currentAvgDuration,
          previousAvgDuration,
        );

        final currentUniqueUsers = summary.uniqueUsers;
        final previousUniqueUsers = previousOverview?.summary.uniqueUsers ?? 0;
        final usersChange = _calculateChangePercent(
          currentUniqueUsers,
          previousUniqueUsers,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date range display
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                '${DateFormat.yMMMd().format(overview.rangeStart)} — ${DateFormat.yMMMd().format(overview.rangeEnd)}',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            // Charts - Full Width Layout
            Column(
              children: [
                // Session Volume Card - Full Width
                MetricChartCard(
                  title: 'Session Volume',
                  value: _formatNumber(summary.totalSessions),
                  changePercent: sessionsChange,
                  isPositiveChange:
                      currentTotalSessions >= previousTotalSessions,
                  chart: _buildSessionVolumeMiniChart(
                    buckets,
                    overview.groupBy,
                    overview.rangeStart,
                    overview.rangeEnd,
                  ),
                ),
                const SizedBox(height: 16),
                // Average Session Duration Card - Full Width
                MetricChartCard(
                  title: 'Avg Session Duration',
                  value: _formatDuration(summary.avgSessionSeconds),
                  changePercent: durationChange,
                  isPositiveChange: currentAvgDuration >= previousAvgDuration,
                  chart: SessionDurationChart(
                    buckets: buckets,
                    groupBy: overview.groupBy,
                    rangeStart: overview.rangeStart,
                    rangeEnd: overview.rangeEnd,
                  ),
                ),
                const SizedBox(height: 16),
                // Unique Users Card - Full Width
                MetricChartCard(
                  title: 'Unique Users',
                  value: _formatNumber(summary.uniqueUsers),
                  changePercent: usersChange,
                  isPositiveChange: currentUniqueUsers >= previousUniqueUsers,
                  chart: UniqueUsersChart(
                    buckets: buckets,
                    groupBy: overview.groupBy,
                    rangeStart: overview.rangeStart,
                    rangeEnd: overview.rangeEnd,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// Fetch previous period data for comparison
  Future<SessionAnalyticsOverview?> _fetchPreviousPeriodData(
    DateTime startDate,
    DateTime endDate,
    String groupBy,
  ) async {
    try {
      final analyticsService = Get.find<AnalyticsService>();
      return await analyticsService.getSessionOverviewAnalytics(
        range: 'custom',
        groupBy: groupBy,
        startDate: startDate.toIso8601String(),
        endDate: endDate.toIso8601String(),
      );
    } catch (e) {
      // If previous period fetch fails, return null (will show no comparison)
      print('Error fetching previous period data: $e');
      return null;
    }
  }

  Widget _buildSessionVolumeMiniChart(
    List<SessionAnalyticsBucket> buckets,
    String groupBy,
    DateTime rangeStart,
    DateTime rangeEnd,
  ) {
    // Fill in missing periods to ensure smooth curves
    // Use the same function from analytics_chart_widgets.dart
    final filledBuckets = _fillMissingPeriodsForSessionVolume(
      buckets,
      rangeStart,
      rangeEnd,
      groupBy,
    );

    final spots = filledBuckets
        .asMap()
        .entries
        .map(
          (entry) =>
              FlSpot(entry.key.toDouble(), entry.value.sessionCount.toDouble()),
        )
        .toList();

    final maxSessions = filledBuckets.isNotEmpty
        ? filledBuckets
                  .map((bucket) => bucket.sessionCount)
                  .reduce((a, b) => a > b ? a : b)
                  .toDouble() *
              1.2
        : 10.0;

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxSessions / 3).clamp(1.0, double.infinity),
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
        maxY: maxSessions,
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
                      '${formatChartDate(bucket.periodStart, groupBy)}\n${bucket.sessionCount} sessions',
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
            curveSmoothness: 0.35, // Smooth curve interpolation
            preventCurveOverShooting:
                true, // Prevent overshooting for better curves
            color: AppTheme.accentColor,
            barWidth: 3,
            isStrokeCapRound: true, // Rounded line caps for smoother appearance
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.accentColor.withOpacity(0.1),
            ),
          ),
        ],
      ),
    );
  }

  /// Fill missing periods for session volume chart
  /// Always samples by day for smooth curves, regardless of groupBy
  List<SessionAnalyticsBucket> _fillMissingPeriodsForSessionVolume(
    List<SessionAnalyticsBucket> buckets,
    DateTime rangeStart,
    DateTime rangeEnd,
    String groupBy,
  ) {
    if (buckets.isEmpty) return buckets;

    // Create a map of existing buckets by period key
    final Map<String, SessionAnalyticsBucket> bucketMap = {};
    for (var bucket in buckets) {
      String key;
      if (groupBy == 'day') {
        key =
            '${bucket.periodStart.year}-${bucket.periodStart.month.toString().padLeft(2, '0')}-${bucket.periodStart.day.toString().padLeft(2, '0')}';
      } else if (groupBy == 'week') {
        final weekStart = bucket.periodStart.subtract(
          Duration(days: bucket.periodStart.weekday - 1),
        );
        key =
            '${weekStart.year}-${weekStart.month.toString().padLeft(2, '0')}-${weekStart.day.toString().padLeft(2, '0')}';
      } else if (groupBy == 'month') {
        key =
            '${bucket.periodStart.year}-${bucket.periodStart.month.toString().padLeft(2, '0')}';
      } else if (groupBy == 'hour') {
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
          'value': bucket != null ? bucket.sessionCount.toDouble() : 0.0,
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

            // Calculate ratio for proportional scaling
            final ratio = currentMonthBucket.sessionCount > 0
                ? interpolatedValue / currentMonthBucket.sessionCount
                : 0.0;

            filledBuckets.add(
              SessionAnalyticsBucket(
                periodStart: current,
                sessionCount: interpolatedValue.round(),
                loginCount: (currentMonthBucket.loginCount * ratio).round(),
                uniqueUsers: (currentMonthBucket.uniqueUsers * ratio).round(),
                avgDurationSeconds: currentMonthBucket
                    .avgDurationSeconds, // Keep original average
                totalDurationSeconds:
                    (currentMonthBucket.totalDurationSeconds * ratio).round(),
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
          final weekStart = current.subtract(
            Duration(days: current.weekday - 1),
          );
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

  static String? _calculateChangePercent(int current, int previous) {
    if (previous == 0) return null;
    final change = ((current - previous) / previous * 100);
    final isPositive = change >= 0;
    return '${isPositive ? '+' : ''}${change.toStringAsFixed(1)}%';
  }

  String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toString();
  }

  String _formatDuration(int seconds) {
    if (seconds >= 3600) {
      final hours = seconds ~/ 3600;
      final minutes = (seconds % 3600) ~/ 60;
      return '${hours}h ${minutes}m';
    } else if (seconds >= 60) {
      return '${seconds ~/ 60}m';
    }
    return '${seconds}s';
  }

  Widget _buildDeviceTypeSection(AdminAnalyticsController controller) {
    return Obx(() {
      final counts = controller.deviceTypeCounts;
      final isLoading = controller.isDeviceCountsLoading.value;

      if (isLoading && counts.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade300),
            boxShadow: [
              BoxShadow(
                color: Colors.black12.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Center(child: CircularProgressIndicator()),
        );
      }

      if (counts.isEmpty) {
        return const SizedBox.shrink();
      }

      // Calculate total
      final total = counts.values.fold<int>(0, (sum, count) => sum + count);

      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
          boxShadow: [
            BoxShadow(
              color: Colors.black12.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.devices, color: Colors.grey[800], size: 24),
                const SizedBox(width: 12),
                const Text(
                  'Platform Type',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const Spacer(),
                Text(
                  'Total: ${_formatNumber(total)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final itemCount = counts.containsKey('Other') ? 4 : 3;
                final itemWidth =
                    (constraints.maxWidth - (16 * (itemCount - 1))) / itemCount;

                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: itemWidth < 200 ? constraints.maxWidth : itemWidth,
                      child: _DeviceTypeCard(
                        platform: 'Android',
                        count: counts['Android'] ?? 0,
                        total: total,
                        icon: Icons.android,
                        color: const Color(0xFF3DDC84),
                        isSelected:
                            controller.selectedPlatform.value.toLowerCase() ==
                            'android',
                        onTap: () => controller.setSelectedPlatform('android'),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth < 200 ? constraints.maxWidth : itemWidth,
                      child: _DeviceTypeCard(
                        platform: 'iOS',
                        count: counts['iOS'] ?? 0,
                        total: total,
                        icon: Icons.phone_iphone,
                        color: const Color(0xFF000000),
                        isSelected:
                            controller.selectedPlatform.value.toLowerCase() ==
                            'ios',
                        onTap: () => controller.setSelectedPlatform('ios'),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth < 200 ? constraints.maxWidth : itemWidth,
                      child: _DeviceTypeCard(
                        platform: 'Web',
                        count: counts['Web'] ?? 0,
                        total: total,
                        icon: Icons.language,
                        color: const Color(0xFF4285F4),
                        isSelected:
                            controller.selectedPlatform.value.toLowerCase() ==
                            'web',
                        onTap: () => controller.setSelectedPlatform('web'),
                      ),
                    ),
                    if (counts.containsKey('Other'))
                      SizedBox(
                        width: itemWidth < 200
                            ? constraints.maxWidth
                            : itemWidth,
                        child: _DeviceTypeCard(
                          platform: 'Other',
                          count: counts['Other'] ?? 0,
                          total: total,
                          icon: Icons.device_unknown,
                          color: Colors.grey[600]!,
                          isSelected:
                              controller.selectedPlatform.value.toLowerCase() ==
                              'other',
                          onTap: () => controller.setSelectedPlatform('other'),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      );
    });
  }

  Widget _buildLeaderboardSection(AdminAnalyticsController controller) {
    return Obx(() {
      final users = controller.heavyUsers;

      if (controller.isLeaderboardLoading.value && users.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }

      if (users.isEmpty) {
        return _EmptyStateCard(
          icon: Icons.leaderboard_outlined,
          title: 'No heavy users yet',
          description:
              'As soon as users accumulate multiple sessions, their names will appear here.',
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Responsive layout: stack on small screens, row on larger screens
              LayoutBuilder(
                builder: (context, constraints) {
                  final isSmallScreen = constraints.maxWidth < 600;

                  if (isSmallScreen) {
                    // Stack layout for small screens with dropdown
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Engagement Leaderboard',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildMetricDropdown(context, controller),
                      ],
                    );
                  } else {
                    // Row layout for larger screens with toggle buttons
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'Engagement Leaderboard',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: Colors.black87,
                          ),
                        ),
                        Flexible(
                          child: Obx(
                            () => ToggleButtons(
                              borderRadius: BorderRadius.circular(24),
                              constraints: const BoxConstraints(
                                minHeight: 40,
                                minWidth: 100,
                              ),
                              isSelected: [
                                controller.leaderboardMetric.value ==
                                    'duration',
                                controller.leaderboardMetric.value == 'logins',
                                controller.leaderboardMetric.value == 'avg',
                              ],
                              color: Colors.black87,
                              selectedColor: Colors.white,
                              fillColor: AppTheme.accentColor,
                              borderColor: Colors.grey[300]!,
                              selectedBorderColor: AppTheme.accentColor,
                              onPressed: (index) {
                                controller.setLeaderboardMetric(
                                  index == 0
                                      ? 'duration'
                                      : index == 1
                                      ? 'logins'
                                      : 'avg',
                                );
                              },
                              children: const [
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    'By Duration',
                                    style: TextStyle(
                                      color: Colors.black87,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    'By Logins',
                                    style: TextStyle(
                                      color: Colors.black87,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    'By Avg Stay',
                                    style: TextStyle(
                                      color: Colors.black87,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                },
              ),
              const SizedBox(height: 20),
              Column(
                children: users
                    .map(
                      (user) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Obx(
                          () => _LeaderboardTile(
                            user: user,
                            metric: controller.leaderboardMetric.value,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildMetricDropdown(
    BuildContext context,
    AdminAnalyticsController controller,
  ) {
    final metricLabels = {
      'duration': 'By Duration',
      'logins': 'By Logins',
      'avg': 'By Avg Stay',
    };

    return Obx(
      () => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: DropdownButtonFormField<String>(
          value: controller.leaderboardMetric.value,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          icon: Icon(Icons.arrow_drop_down, color: AppTheme.accentColor),
          items: metricLabels.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(entry.value),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              controller.setLeaderboardMetric(value);
            }
          },
        ),
      ),
    );
  }

  Widget _buildRecentSessions(AdminAnalyticsController controller) {
    return Obx(() {
      final sessions = controller.recentSessions;

      if (controller.isSessionsLoading.value && sessions.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }

      if (sessions.isEmpty) {
        return _EmptyStateCard(
          icon: Icons.list_rounded,
          title: 'No sessions captured yet',
          description:
              'We will start logging recent sessions here once users log in.',
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Recent Sessions',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 20),
              Column(
                children: sessions
                    .map(
                      (session) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _SessionTile(session: session),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      );
    });
  }

  static String _formatDurationStatic(int seconds) {
    final duration = Duration(seconds: seconds);
    if (duration.inHours >= 1) {
      final minutes = duration.inMinutes.remainder(60);
      return '${duration.inHours}h ${minutes}m';
    }
    if (duration.inMinutes >= 1) {
      final mins = duration.inMinutes;
      final secs = duration.inSeconds.remainder(60);
      return '${mins}m ${secs}s';
    }
    return '${duration.inSeconds}s';
  }

  Widget _buildDeviceDetailsSection(AdminAnalyticsController controller) {
    return Obx(() {
      final analytics = controller.deviceAnalytics.value;
      final selectedPlatform = controller.selectedPlatform.value;
      final isLoading = controller.isDeviceAnalyticsLoading.value;

      if (selectedPlatform.isEmpty) {
        return const SizedBox.shrink();
      }

      if (isLoading) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: const Center(child: CircularProgressIndicator()),
        );
      }

      if (analytics == null) {
        return const SizedBox.shrink();
      }

      // Find the selected platform stats
      final platformStats = analytics.platforms.firstWhere(
        (p) => p.platform.toLowerCase() == selectedPlatform.toLowerCase(),
        orElse: () => PlatformStats(
          platform: selectedPlatform,
          userCount: 0,
          sessionCount: 0,
          deviceCount: 0,
          osVersions: {},
          deviceModels: {},
        ),
      );

      // Get device details for the selected platform
      final deviceDetails =
          analytics.deviceDetails[selectedPlatform.toLowerCase()] ?? [];

      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
          boxShadow: [
            BoxShadow(
              color: Colors.black12.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _getPlatformIcon(selectedPlatform),
                  color: _getPlatformColor(selectedPlatform),
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  '${selectedPlatform.toUpperCase()} Device Details',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => controller.setSelectedPlatform(''),
                  tooltip: 'Close details',
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Platform summary stats
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _buildStatCard(
                  'Users',
                  platformStats.userCount.toString(),
                  Icons.people,
                ),
                _buildStatCard(
                  'Sessions',
                  platformStats.sessionCount.toString(),
                  Icons.login,
                ),
                _buildStatCard(
                  'Devices',
                  platformStats.deviceCount.toString(),
                  Icons.devices,
                ),
              ],
            ),
            const SizedBox(height: 24),
            // OS Versions
            if (platformStats.osVersions.isNotEmpty) ...[
              const Text(
                'Operating System Versions',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: platformStats.osVersions.entries.map((entry) {
                  return Chip(
                    label: Text(
                      'version: ${entry.key} - sessions: ${entry.value}',
                    ),
                    backgroundColor: Colors.grey[100],
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
            ],
            // Device Models
            if (platformStats.deviceModels.isNotEmpty) ...[
              const Text(
                'Device Models',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: platformStats.deviceModels.entries.map((entry) {
                  return Chip(
                    label: Text('${entry.key}: ${entry.value}'),
                    backgroundColor: Colors.grey[100],
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
            ],
            // Detailed device list
            if (deviceDetails.isNotEmpty) ...[
              const Text(
                'Device Details',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              ...deviceDetails.map(
                (device) => _DeviceDetailCard(device: device),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildStatCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.grey[700], size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _getPlatformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'android':
        return Icons.android;
      case 'ios':
        return Icons.phone_iphone;
      case 'web':
        return Icons.language;
      default:
        return Icons.device_unknown;
    }
  }

  Color _getPlatformColor(String platform) {
    switch (platform.toLowerCase()) {
      case 'android':
        return const Color(0xFF3DDC84);
      case 'ios':
        return const Color(0xFF000000);
      case 'web':
        return const Color(0xFF4285F4);
      default:
        return Colors.grey[600]!;
    }
  }
}

class _DeviceTypeCard extends StatelessWidget {
  final String platform;
  final int count;
  final int total;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback? onTap;

  const _DeviceTypeCard({
    required this.platform,
    required this.count,
    required this.total,
    required this.icon,
    required this.color,
    this.isSelected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final percentage = total > 0 ? (count / total * 100) : 0.0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        platform,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[900],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$count users',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: percentage / 100,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                      minHeight: 8,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${percentage.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  _SummaryMetric({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.metric});

  final _SummaryMetric metric;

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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  metric.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  metric.value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  metric.subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(metric.icon, color: metric.color, size: 32),
        ],
      ),
    );
  }
}

class _LeaderboardTile extends StatelessWidget {
  const _LeaderboardTile({required this.user, required this.metric});

  final HeavySessionUser user;
  final String metric;

  @override
  Widget build(BuildContext context) {
    // Determine what to display on the right based on metric
    String displayValue;
    String displayLabel;

    if (metric == 'logins') {
      displayValue = user.sessionCount.toString();
      displayLabel = 'Total logins';
    } else if (metric == 'avg') {
      displayValue = AnalyticsScreen._formatDurationStatic(
        user.avgSessionSeconds,
      );
      displayLabel = 'Avg session time';
    } else {
      // duration (default)
      displayValue = AnalyticsScreen._formatDurationStatic(
        user.totalDurationSeconds,
      );
      displayLabel = 'Total time online';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppTheme.accentColor.withOpacity(0.1),
            child: Text(
              user.displayName.isNotEmpty
                  ? user.displayName[0].toUpperCase()
                  : '?',
              style: TextStyle(
                color: AppTheme.accentColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  style: TextStyle(color: Colors.grey[700], fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sessions: ${user.sessionCount} • Avg duration: ${AnalyticsScreen._formatDurationStatic(user.avgSessionSeconds)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[700],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                displayValue,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                displayLabel,
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session});

  final SessionRecord session;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppTheme.accentColor.withOpacity(0.1),
            child: Text(
              session.displayName.isNotEmpty
                  ? session.displayName[0].toUpperCase()
                  : '?',
              style: TextStyle(
                color: AppTheme.accentColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.displayName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  session.email,
                  style: TextStyle(color: Colors.grey[700], fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _buildInfoChip(
                      icon: Icons.login,
                      label: 'Login: ${session.loginMethod.toUpperCase()}',
                    ),
                    if (session.startedAt != null)
                      _buildInfoChip(
                        icon: Icons.access_time,
                        label:
                            'Started: ${DateFormat.yMMMd().add_jm().format(session.startedAt!)}',
                      ),
                    _buildInfoChip(
                      icon: Icons.touch_app,
                      label: 'Activity: ${session.totalActions}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: session.isActive ? Colors.green[50] : Colors.grey[100],
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              session.isActive ? 'Active' : 'Completed',
              style: TextStyle(
                color: session.isActive ? Colors.green[700] : Colors.grey[700],
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({required IconData icon, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey[700]),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        children: [
          Icon(icon, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }
}

class _DeviceDetailCard extends StatelessWidget {
  const _DeviceDetailCard({required this.device});

  final DeviceDetail device;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.phone_android, color: Colors.grey[700], size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.deviceName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Model: ${device.deviceModel} • OS: ${device.osVersion}',
                  style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${device.userCount} users',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              Text(
                '${device.sessionCount} sessions',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
