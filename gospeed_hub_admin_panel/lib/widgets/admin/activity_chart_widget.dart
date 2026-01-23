import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../models/admin/analytics_model.dart';
import '../../services/admin/date_range_filter_service.dart';
import '../../theme/theme.dart';

/// Widget displaying user activity trends chart
class ActivityChartWidget extends StatelessWidget {
  final List<UserActivityData> data;
  final String selectedRange; // Changed from selectedPeriod to selectedRange
  final bool isLoading;
  final Function(String) onRangeChanged; // Changed from onPeriodChanged
  final DateTime? customStartDate;
  final DateTime? customEndDate;
  final Function()? onCustomRangeTap;

  const ActivityChartWidget({
    super.key,
    required this.data,
    required this.selectedRange,
    required this.isLoading,
    required this.onRangeChanged,
    this.customStartDate,
    this.customEndDate,
    this.onCustomRangeTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      // Prevent this container from affecting other widgets
      // Use explicit constraints to prevent size changes
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'User Activity Trends',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: _buildRangeDropdown(),
              ),
            ],
          ),
          // Show custom date range display if selected
          if (selectedRange == 'custom' &&
              customStartDate != null &&
              customEndDate != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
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
                      '${DateFormat('MMM d, y').format(customStartDate!)} - ${DateFormat('MMM d, y').format(customEndDate!)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.accentColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (onCustomRangeTap != null) ...[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onCustomRangeTap,
                        child: Icon(
                          Icons.edit,
                          size: 14,
                          color: AppTheme.accentColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 32),
          if (data.isEmpty)
            SizedBox(
              height: 400,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(48.0),
                  child: Text(
                    'No data available',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
              ),
            )
          else
            // Use ClipRect to prevent overflow instead of Container clipBehavior
            ClipRect(
              child: Container(
                height: 400,
                width: double.infinity,
                constraints: const BoxConstraints(
                  minHeight: 400,
                  maxHeight: 400,
                  minWidth: double.infinity,
                ),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                  // Chart with proper constraints - fills the container
                  SizedBox(
                    height: 400,
                    width: double.infinity,
                    child: LineChart(
                      _buildChartData(),
                    ),
                  ),
                ],
              ),
              ),
            ),
          const SizedBox(height: 24),
          _buildLegend(),
        ],
      ),
    );
  }

  Widget _buildRangeDropdown() {
    final ranges = {
      'hourly': DateRangeFilterService.getRangeDisplayName('hourly'),
      'daily': DateRangeFilterService.getRangeDisplayName('daily'),
      'weekly': DateRangeFilterService.getRangeDisplayName('weekly'),
      'monthly': DateRangeFilterService.getRangeDisplayName('monthly'),
      'custom': DateRangeFilterService.getRangeDisplayName('custom'),
    };

    return Builder(
      builder: (context) => SizedBox(
        width: 150, // Fixed width instead of full width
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
              value: selectedRange,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              dropdownColor: Colors.white, // White background for dropdown menu
              icon: Icon(
                Icons.arrow_drop_down,
                color: AppTheme.accentColor,
              ),
              items: ranges.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(
                    entry.value,
                    style: const TextStyle(
                      color: Colors.black87, // Ensure text is visible
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  if (value == 'custom' && onCustomRangeTap != null) {
                    onCustomRangeTap!();
                  } else {
                    onRangeChanged(value);
                  }
                }
              },
            ),
          ),
        ),
      ),
    );
  }

  LineChartData _buildChartData() {
    final maxValue = _getMaxValue();
    final interval = _calculateInterval(maxValue);
    
    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: true,
        horizontalInterval: interval,
        verticalInterval: _getVerticalInterval(),
        getDrawingHorizontalLine: (value) {
          return FlLine(
            color: Colors.grey[200]!,
            strokeWidth: 1,
          );
        },
        getDrawingVerticalLine: (value) {
          return FlLine(
            color: Colors.grey[100]!,
            strokeWidth: 1,
            dashArray: [4, 4],
          );
        },
      ),
      titlesData: FlTitlesData(
        show: true,
        rightTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 50,
            interval: interval,
            getTitlesWidget: (value, meta) {
              return Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Text(
                  value.toInt().toString(),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
              );
            },
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 35,
            interval: _getBottomInterval(),
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index >= 0 && index < data.length) {
                final date = data[index].date;
                // Format based on selected range
                String label;
                switch (selectedRange) {
                  case 'hourly':
                    // Show hour: "2 PM" or "14:00"
                    label = DateFormat('h a').format(date); // "2 PM"
                    break;
                  case 'daily':
                    label = DateFormat('MMM d').format(date); // "Dec 3"
                    break;
                  case 'weekly':
                    label = DateFormat('MMM d').format(date); // "Dec 1"
                    break;
                  case 'monthly':
                    label = DateFormat('MMM d').format(date); // "Dec 3" - show day, not just month
                    break;
                  default:
                    label = DateFormat('MMM d').format(date); // Custom range - show full date
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }
              return const Text('');
            },
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 50,
            interval: interval,
            getTitlesWidget: (value, meta) {
              return Text(
                value.toInt().toString(),
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              );
            },
          ),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border(
          bottom: BorderSide(color: Colors.grey[300]!, width: 1.5),
          left: BorderSide(color: Colors.grey[300]!, width: 1.5),
          top: BorderSide(color: Colors.grey[200]!),
          right: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      minX: 0,
      maxX: data.isEmpty ? 1 : (data.length - 1).toDouble(),
      minY: 0, // Always start from zero, never go below
      maxY: maxValue > 0 ? _roundUpToNiceNumber(maxValue * 1.15) : 10,
      baselineY: 0, // Explicitly set baseline to zero
      clipData: FlClipData.all(), // Clip data to prevent overflow
      lineBarsData: [
        // Registration line (green) - shown first
        LineChartBarData(
          spots: data.asMap().entries.map((entry) {
            // Ensure value is never negative - clamp to zero minimum
            final rawValue = entry.value.registrations;
            final value = math.max(0.0, rawValue.toDouble()); // Use math.max to ensure >= 0
            return FlSpot(entry.key.toDouble(), value);
          }).toList(),
          isCurved: true,
          curveSmoothness: 0.4, // Balanced curve smoothness
          color: Colors.green,
          barWidth: 3.5,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: false, // Hide dots to clean up the graph
          ),
          belowBarData: BarAreaData(
            show: true,
            color: Colors.green.withOpacity(0.15),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.green.withOpacity(0.2),
                Colors.green.withOpacity(0.05),
                Colors.transparent,
              ],
            ),
          ),
        ),
        // Login line (blue) - shown second
        LineChartBarData(
          spots: data.asMap().entries.map((entry) {
            // Ensure value is never negative - clamp to zero minimum
            final rawValue = entry.value.logins;
            final value = math.max(0.0, rawValue.toDouble()); // Use math.max to ensure >= 0
            return FlSpot(entry.key.toDouble(), value);
          }).toList(),
          isCurved: true,
          curveSmoothness: 0.4, // Balanced curve smoothness
          color: Colors.blue,
          barWidth: 3.5,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: false, // Hide dots to clean up the graph
          ),
          belowBarData: BarAreaData(
            show: true,
            color: Colors.blue.withOpacity(0.15),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.blue.withOpacity(0.2),
                Colors.blue.withOpacity(0.05),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ],
      lineTouchData: LineTouchData(
        enabled: true,
        handleBuiltInTouches: true,
        touchSpotThreshold: 20, // Larger threshold for easier hover detection
        touchTooltipData: LineTouchTooltipData(
          // Constrain tooltip to stay within chart bounds
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          tooltipRoundedRadius: 10,
          tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          tooltipMargin: 4, // Reduced margin to keep tooltip closer to chart
          maxContentWidth: 140, // Limit tooltip width
          // Prevent tooltip from affecting layout by constraining it
          getTooltipColor: (touchedSpot) => Colors.black87,
          // Ensure tooltip doesn't cause layout shifts
          rotateAngle: 0,
          getTooltipItems: (List<LineBarSpot> touchedSpots) {
            if (touchedSpots.isEmpty) return [];
            
            // Get the index from the first touched spot
            final firstSpot = touchedSpots.first;
            final index = firstSpot.x.toInt();
            
            if (index < 0 || index >= data.length) return [];
            
            final date = data[index].date;
            final loginValue = data[index].logins;
            final regValue = data[index].registrations;
            
            // Return one tooltip item per touched spot
            // Since we have 2 lines, we need to return 2 items if both are touched
            return touchedSpots.map((spot) {
              // Determine which line this spot belongs to based on barIndex
              // barIndex 0 = registrations (green), barIndex 1 = logins (blue)
              final isLogin = spot.barIndex == 1;
              final value = isLogin ? loginValue : regValue;
              final label = isLogin ? 'Logins' : 'Registrations';
              
              return LineTooltipItem(
                '${DateFormat('MMM d, yyyy').format(date)}\n'
                '$label: $value',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            }).toList();
          },
        ),
        // Disable long press to prevent layout shifts
        longPressDuration: const Duration(milliseconds: 100),
      ),
    );
  }

  double _calculateInterval(double maxValue) {
    if (maxValue <= 0) return 1;
    if (maxValue <= 5) return 1;
    if (maxValue <= 10) return 2;
    if (maxValue <= 20) return 5;
    if (maxValue <= 50) return 10;
    if (maxValue <= 100) return 20;
    if (maxValue <= 200) return 50;
    return (maxValue / 5).ceilToDouble();
  }

  double _roundUpToNiceNumber(double value) {
    if (value <= 0) return 10;
    final magnitude = (math.log(value) / math.ln10).floor();
    final power = math.pow(10, magnitude).toDouble();
    final normalized = value / power;
    double nice;
    if (normalized <= 1) nice = 1;
    else if (normalized <= 2) nice = 2;
    else if (normalized <= 5) nice = 5;
    else nice = 10;
    return nice * power;
  }

  double _getVerticalInterval() {
    final length = data.length;
    if (length <= 7) return 1;
    if (length <= 14) return 2;
    if (length <= 28) return 4;
    return (length / 7).ceilToDouble();
  }

  double _getBottomInterval() {
    final length = data.length;
    // Adjust interval based on selected range
    switch (selectedRange) {
      case 'hourly':
        // For hourly, show every 2-3 hours (24 hours total)
        if (length <= 12) return 1;
        if (length <= 24) return 2;
        return 3;
      case 'daily':
        // For daily, show every day if <= 7, otherwise every 2-3 days
        if (length <= 7) return 1;
        if (length <= 14) return 2;
        return (length / 7).ceilToDouble();
      case 'weekly':
        // For weekly, show every day (7 days)
        return 1;
      case 'monthly':
        // For monthly, show every day (30 days) - adjust interval to avoid crowding
        if (length <= 7) return 1;
        if (length <= 14) return 2;
        if (length <= 30) return 3;
        return (length / 10).ceilToDouble();
      default:
        // Custom range - adaptive based on length
        if (length <= 7) return 1;
        if (length <= 14) return 2;
        if (length <= 28) return 4;
        return (length / 7).ceilToDouble();
    }
  }

  double _getMaxValue() {
    if (data.isEmpty) return 10;
    int max = 0;
    for (var item in data) {
      max = max > item.logins ? max : item.logins;
      max = max > item.registrations ? max : item.registrations;
    }
    return max.toDouble();
  }

  Widget _buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLegendItem('Logins', Colors.blue),
        const SizedBox(width: 24),
        _buildLegendItem('Registrations', Colors.green),
      ],
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[700],
          ),
        ),
      ],
    );
  }
}

