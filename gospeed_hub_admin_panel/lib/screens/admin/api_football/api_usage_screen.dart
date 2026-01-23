import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../utils/responsive.dart';
import '../../../services/admin/api_football_service.dart';
import '../../../services/admin/date_range_filter_service.dart';
import '../../../services/admin/admin_error_handler.dart';
import '../../../widgets/admin/admin_stat_card.dart';
import '../../../widgets/admin/analytics_chart_widgets.dart';
import '../../../models/admin/api_usage_model.dart';
import '../../../theme/theme.dart';

/// Football API usage management screen
class ApiUsageScreen extends StatefulWidget {
  const ApiUsageScreen({super.key});

  @override
  State<ApiUsageScreen> createState() => _ApiUsageScreenState();
}

class _ApiUsageScreenState extends State<ApiUsageScreen> {
  String _selectedRange = 'monthly';
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  ApiUsageStats? _stats;
  List<ApiUsageLog> _logs = [];
  bool _isLoadingData = false;
  String? _errorMessage;

  DateTime get _startDate {
    final dates = DateRangeFilterService.calculateDateRange(
      range: _selectedRange,
      customStartDate: _customStartDate,
      customEndDate: _customEndDate,
    );
    return dates['startDate']!;
  }

  DateTime get _endDate {
    final dates = DateRangeFilterService.calculateDateRange(
      range: _selectedRange,
      customStartDate: _customStartDate,
      customEndDate: _customEndDate,
    );
    return dates['endDate']!;
  }

  Future<void> _loadData() async {
    if (_isLoadingData) return; // Prevent multiple simultaneous loads

    setState(() {
      _isLoadingData = true;
      _errorMessage = null;
    });

    try {
      ApiFootballService service;
      try {
        service = Get.find<ApiFootballService>();
      } catch (e) {
        // Service not found, try to register it
        Get.put(ApiFootballService());
        service = Get.find<ApiFootballService>();
      }

      final results = await Future.wait([
        service.getUsageStats(startDate: _startDate, endDate: _endDate),
        service.getRequestLogs(
          limit: 1000, // Increased to show all requests in the chart
          startDate: _startDate,
          endDate: _endDate,
        ),
      ]);

      if (mounted) {
        setState(() {
          _stats = results[0] as ApiUsageStats;
          _logs = results[1] as List<ApiUsageLog>;
          _isLoadingData = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      final errorMsg = AdminErrorHandler.getErrorMessage(
        e,
        context: 'load API usage data',
      );
      if (mounted) {
        setState(() {
          _isLoadingData = false;
          _errorMessage = errorMsg;
        });
        // Only show toast if we already have stats (subsequent load failure)
        // For initial load, the error screen will show
        if (_stats != null) {
          AdminErrorHandler.handleError(e, context: 'refresh API usage data');
        }
      }
      print('Error loading API usage data: $e');
    }
  }

  Future<void> _showCustomDateRangePicker() async {
    final now = DateTime.now();
    final firstDate = now.subtract(const Duration(days: 365));
    final lastDate = now;

    DateTime? startDate = _customStartDate;
    DateTime? endDate = _customEndDate;

    if (startDate == null || endDate == null) {
      endDate = now;
      startDate = now.subtract(const Duration(days: 7));
    }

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

    setState(() {
      _selectedRange = 'custom';
      _customStartDate = pickedStartDate;
      _customEndDate = pickedEndDate;
    });

    // Load data in background without reloading screen
    _loadData();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: _isLoadingData && _stats == null
            ? const Center(child: CircularProgressIndicator())
            : _stats == null && _errorMessage != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red[400],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Error loading API usage data',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _errorMessage ?? 'Please try refreshing',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.black54,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadData,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            : _stats == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                children: [
                  _buildContent(),
                  if (_isLoadingData)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withOpacity(0.1),
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildContent() {
    final stats = _stats!;
    final logs = _logs;

    return SingleChildScrollView(
      padding: Responsive.responsivePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'API-Football Usage',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Track API requests, usage statistics, and costs in real time.',
            style: TextStyle(color: Colors.black54, fontSize: 15),
          ),
          const SizedBox(height: 16),
          // Date range filter - matching analytics design
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildRangeChips(),
              if (_selectedRange == 'custom' &&
                  _customStartDate != null &&
                  _customEndDate != null)
                Padding(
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
                          '${DateFormat('MMM d, y').format(_customStartDate!)} - ${DateFormat('MMM d, y').format(_customEndDate!)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.accentColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'API-Football Usage Statistics',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 24,
                tablet: 28,
                desktop: 32,
              ),
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 24),
          GridView.count(
            crossAxisCount: Responsive.gridCrossAxisCount(
              context,
              mobile: 2,
              tablet: 3,
              desktop: 4,
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: Responsive.isMobile(context) ? 1.8 : 2.0,
            children: [
              AdminStatCard(
                title: 'Total Requests',
                value: stats.totalRequests.toString(),
                icon: Icons.api,
                color: Colors.blue,
              ),
              AdminStatCard(
                title: 'Success Rate',
                value: '${stats.successRate.toStringAsFixed(1)}%',
                icon: Icons.check_circle,
                color: Colors.green,
              ),
              AdminStatCard(
                title: 'Quota Used',
                value: '${stats.quotaUsagePercentage.toStringAsFixed(1)}%',
                icon: Icons.data_usage,
                color: Colors.orange,
              ),
              AdminStatCard(
                title: 'Total Cost',
                value: '\$${stats.totalCost.toStringAsFixed(2)}',
                icon: Icons.attach_money,
                color: Colors.purple,
              ),
            ],
          ),
          const SizedBox(height: 32),
          // API Usage Trends Chart
          Text(
            'API Usage Trends',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 20,
                tablet: 24,
                desktop: 28,
              ),
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          logs.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.api, size: 48, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'No API requests found',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'API usage data will appear here once requests are made to the API-Football service.',
                          style: TextStyle(fontSize: 14, color: Colors.black54),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : MetricChartCard(
                  title: 'API Requests',
                  value: logs.length.toString(),
                  subtitle:
                      '${DateFormat('MMM d, y').format(_startDate)} - ${DateFormat('MMM d, y').format(_endDate)}',
                  chart: ApiUsageTrendsChart(
                    logs: logs,
                    rangeStart: _startDate,
                    rangeEnd: _endDate,
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildRangeChips() {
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
            value: _selectedRange,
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
                setState(() {
                  if (value == 'custom') {
                    _showCustomDateRangePicker();
                  } else {
                    _selectedRange = value;
                    _customStartDate = null;
                    _customEndDate = null;
                  }
                });
                // Load data in background when filter changes
                if (value != 'custom') {
                  _loadData();
                }
              }
            },
          ),
        ),
      ),
    );
  }
}
