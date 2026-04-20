import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../services/admin/usage_logs_service.dart';
import '../../../models/admin/usage_log_model.dart';
import '../../../services/admin/admin_error_handler.dart';
import '../../../services/toast_service.dart';
import '../../../services/admin/users_admin_service.dart';
import '../../../theme/theme.dart';

/// Enhanced application usage logs screen with analytics and filtering
class UsageLogsScreen extends StatefulWidget {
  const UsageLogsScreen({super.key});

  @override
  State<UsageLogsScreen> createState() => _UsageLogsScreenState();
}

class _UsageLogsScreenState extends State<UsageLogsScreen> {
  final UsageLogsService _service = Get.find<UsageLogsService>();
  final UsersAdminService _usersService = Get.find<UsersAdminService>();
  List<AppUsageLog> _logs = [];
  Map<String, dynamic> _analytics = {};
  bool _isLoading = true;
  bool _isLoadingAnalytics = true;
  String _searchQuery = '';
  String? _selectedActivityType;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _lastDocId;
  bool _hasMore = true;
  int _totalLogsCount = 0;
  int _rowsPerPage = 50;
  int _currentPage = 0;
  static const List<int> _rowsPerPageOptions = [10, 25, 50, 100];
  Map<String, String> _userNames = {}; // userId -> displayName/email

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    try {
      final users = await _usersService.getUsers(limit: 500);
      setState(() {
        // Create a map of userId -> displayName/email for quick lookup
        for (var user in users) {
          final userId = user['id'] as String?;
          if (userId != null) {
            final displayName = user['displayName'] as String?;
            final email = user['email'] as String?;
            _userNames[userId] = displayName ?? email ?? 'Unknown User';
          }
        }
      });
    } catch (e) {
      print('Error loading users: $e');
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadLogs(),
      _loadTotalLogsCount(),
      _loadAnalytics(),
    ]);
  }

  Future<void> _loadTotalLogsCount() async {
    final count = await _service.getUsageLogsCount(
      activityType: _selectedActivityType,
      startDate: _startDate,
      endDate: _endDate,
    );

    if (!mounted) return;
    setState(() {
      _totalLogsCount = count;
    });
  }

  Future<void> _loadLogsAndCount() async {
    await Future.wait([_loadLogs(), _loadTotalLogsCount()]);
  }

  Future<void> _loadLogs({bool loadMore = false}) async {
    if (!loadMore) {
      setState(() {
        _isLoading = true;
        _logs = [];
        _lastDocId = null;
        _hasMore = true;
        _currentPage = 0;
      });
    } else {
      if (!_hasMore || _isLoading) return;
      setState(() => _isLoading = true);
    }

    try {
      final result = await _service.getUsageLogs(
        limit: _rowsPerPage,
        activityType: _selectedActivityType,
        startDate: _startDate,
        endDate: _endDate,
        startAfter: loadMore ? _lastDocId : null,
      );

      setState(() {
        if (loadMore) {
          _logs.addAll(result['logs'] as List<AppUsageLog>);
        } else {
          _logs = result['logs'] as List<AppUsageLog>;
        }
        _lastDocId = result['lastDocId'] as String?;
        _hasMore = result['hasMore'] as bool? ?? false;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      
      // Check if it's an index error
      String? indexLink;
      String collectionId = 'usageLogs';
      
      if (e is Map) {
        // Error is a Map (from service)
        if (e['indexRequired'] == true) {
          indexLink = e['indexLink'] as String?;
          collectionId = e['collectionId'] as String? ?? 'usageLogs';
          final projectId = 'gospeed-hub';
          final defaultLink = indexLink ?? 
              'https://console.firebase.google.com/project/$projectId/firestore/indexes';
          print('Firestore Index Required for collection: $collectionId');
          print('Index Link: $defaultLink');
          ToastService.showInfo('Index link printed to console. Check terminal for the link.');
          return;
        }
      } else {
        // Error is an Exception
        final errorString = e.toString();
        if (errorString.contains('index') || errorString.contains('Index')) {
          final projectId = 'gospeed-hub';
          final defaultLink = 'https://console.firebase.google.com/project/$projectId/firestore/indexes';
          print('Firestore Index Required for collection: $collectionId');
          print('Index Link: $defaultLink');
          ToastService.showInfo('Index link printed to console. Check terminal for the link.');
          return;
        }
      }
      
      AdminErrorHandler.handleError(e, context: 'load usage logs');
    }
  }

  Future<void> _loadMoreLogs() async {
    if (!_hasMore || _isLoading) return;
    await _loadLogs(loadMore: true);
  }

  Future<void> _loadAnalytics() async {
    setState(() => _isLoadingAnalytics = true);
    try {
      final results = await Future.wait([
        _service.getUsageAnalytics(
          startDate: _startDate,
          endDate: _endDate,
        ),
        _usersService.getUserCounts(),
      ]);

      final analytics = Map<String, dynamic>.from(
        results[0],
      );
      final userCounts = results[1] as Map<String, int>;
      final summary = Map<String, dynamic>.from(
        analytics['summary'] as Map<String, dynamic>? ?? {},
      );
      summary['uniqueUsers'] = userCounts['total'] ?? 0;
      analytics['summary'] = summary;

      setState(() {
        _analytics = analytics;
        _isLoadingAnalytics = false;
      });
    } catch (e) {
      setState(() => _isLoadingAnalytics = false);
      print('Failed to load analytics: $e');
    }
  }

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final firstDate = now.subtract(const Duration(days: 365));
    final lastDate = now;

    // Get initial dates
    DateTime? startDate = _startDate;
    DateTime? endDate = _endDate;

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

    setState(() {
      _startDate = pickedStartDate;
      _endDate = pickedEndDate;
    });
    await _loadData();
  }

  List<AppUsageLog> get _filteredLogs {
    var filtered = _logs;

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((log) {
        final screen = log.screen?.toLowerCase() ?? '';
        final action = log.action?.toLowerCase() ?? '';
        final error = log.errorMessage?.toLowerCase() ?? '';
        final userId = log.userId.toLowerCase();
        // Get user name for this log
        final userName = _userNames[log.userId]?.toLowerCase() ?? '';
        final query = _searchQuery.toLowerCase();
        return screen.contains(query) ||
            action.contains(query) ||
            error.contains(query) ||
            userId.contains(query) ||
            userName.contains(query);
      }).toList();
    }

    return filtered;
  }

  List<AppUsageLog> get _pagedLogs {
    final filtered = _filteredLogs;
    final start = _currentPage * _rowsPerPage;
    if (start >= filtered.length) {
      return [];
    }
    final end = (start + _rowsPerPage) > filtered.length
        ? filtered.length
        : (start + _rowsPerPage);
    return filtered.sublist(start, end);
  }

  int get _loadedTotalPages {
    final totalItems = _filteredLogs.length;
    if (totalItems == 0) return 1;
    return (totalItems / _rowsPerPage).ceil();
  }

  int get _totalPages {
    final effectiveTotalItems =
        _searchQuery.isNotEmpty ? _filteredLogs.length : _totalLogsCount;
    if (effectiveTotalItems <= 0) return 1;
    return (effectiveTotalItems / _rowsPerPage).ceil();
  }

  bool get _canGoPreviousPage => _currentPage > 0;

  bool get _canGoNextPage {
    if ((_currentPage + 1) < _totalPages) {
      return true;
    }
    if (_searchQuery.isNotEmpty) {
      return false;
    }
    return _hasMore;
  }

  Future<void> _ensurePageDataLoaded(int targetPageIndex) async {
    if (_searchQuery.isNotEmpty) return;

    final targetStart = targetPageIndex * _rowsPerPage;
    while (_hasMore && _logs.length <= targetStart && !_isLoading) {
      await _loadMoreLogs();
    }
  }

  Future<void> _jumpToPage(int targetPageIndex) async {
    if (_isLoading) return;

    final boundedTarget = targetPageIndex.clamp(0, _totalPages - 1);
    await _ensurePageDataLoaded(boundedTarget);

    if (!mounted) return;
    final maxAvailablePage = max(0, _loadedTotalPages - 1);
    setState(() {
      _currentPage = min(boundedTarget, maxAvailablePage);
    });
  }

  Future<void> _goToNextPage() async {
    if (!_canGoNextPage || _isLoading) return;
    await _jumpToPage(_currentPage + 1);
  }

  void _goToPreviousPage() {
    if (!_canGoPreviousPage) return;
    setState(() => _currentPage--);
  }

  Future<void> _showPageJumpDialog() async {
    if (_totalPages <= 1) return;
    final controller = TextEditingController(
      text: (_currentPage + 1).toString(),
    );

    final selectedPage = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Jump to page'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: '1-$_totalPages',
            border: const OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null) {
                Navigator.pop(ctx);
                return;
              }
              Navigator.pop(ctx, value);
            },
            child: const Text('Go'),
          ),
        ],
      ),
    );

    if (selectedPage == null) return;
    await _jumpToPage(selectedPage - 1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Header and Filters
            Padding(
              padding: Responsive.responsivePadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                          children: [
                            TextSpan(text: 'Usage Logs'),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: EdgeInsets.only(left: 8),
                                child: Tooltip(
                                  message:
                                      'These logs show activity from the past 24 hours.',
                                  child: Icon(
                                    Icons.help_outline,
                                    size: 18,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: _loadData,
                        tooltip: 'Refresh',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Analytics Summary Cards
                  if (!_isLoadingAnalytics && _analytics.isNotEmpty)
                    _buildAnalyticsCards(context),

                  const SizedBox(height: 16),

                  // Search Bar
                  TextField(
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'Search by user name, action, screen or error...',
                      hintStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.search, color: Colors.black54),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, color: Colors.black54),
                              onPressed: () {
                                setState(() {
                                  _searchQuery = '';
                                  _currentPage = 0;
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                        _currentPage = 0;
                      });
                    },
                  ),
                  const SizedBox(height: 12),

                  // Filters Row
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      // Pagination Control (rows per page + page navigation)
                      _buildPaginationControl(),

                      // Activity Type Filter
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedActivityType,
                            isDense: true,
                            icon: const Icon(Icons.arrow_drop_down,
                                color: Colors.black87, size: 20),
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 14,
                            ),
                            dropdownColor: Colors.white,
                            hint: const Text('Activity Type',
                                style: TextStyle(fontSize: 14, color: Colors.black87)),
                            items: const [
                              DropdownMenuItem(
                                value: null,
                                child: Text('All Activities',
                                    style: TextStyle(fontSize: 14, color: Colors.black87)),
                              ),
                              DropdownMenuItem(
                                value: 'screen_view',
                                child: Text('Screen Views',
                                    style: TextStyle(fontSize: 14, color: Colors.black87)),
                              ),
                              DropdownMenuItem(
                                value: 'action',
                                child: Text('Actions',
                                    style: TextStyle(fontSize: 14, color: Colors.black87)),
                              ),
                              DropdownMenuItem(
                                value: 'error',
                                child: Text('Errors',
                                    style: TextStyle(fontSize: 14, color: Colors.black87)),
                              ),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedActivityType = value;
                                _currentPage = 0;
                              });
                              _loadLogsAndCount();
                            },
                          ),
                        ),
                      ),

                      // Date Range Filter
                      OutlinedButton.icon(
                        onPressed: _selectDateRange,
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          _startDate != null && _endDate != null
                              ? '${_formatDate(_startDate!)} - ${_formatDate(_endDate!)}'
                              : 'Date Range',
                          style: const TextStyle(fontSize: 14, color: Colors.black87),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          backgroundColor: Colors.white,
                          side: BorderSide(color: Colors.grey[300]!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),

                      // Clear Filters
                      if (_selectedActivityType != null ||
                          _startDate != null ||
                          _endDate != null)
                        OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _selectedActivityType = null;
                              _startDate = null;
                              _endDate = null;
                              _currentPage = 0;
                            });
                            _loadData();
                          },
                          icon: const Icon(Icons.clear, size: 16),
                          label: const Text('Clear',
                              style: TextStyle(fontSize: 14)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            side: BorderSide(color: Colors.grey[300]!),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Logs List
            Expanded(
              child: _isLoading && _logs.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredLogs.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.inbox_outlined,
                                  size: 64, color: Colors.grey[400]),
                              const SizedBox(height: 16),
                              Text(
                                'No logs found',
                                style: TextStyle(
                                  fontSize: Responsive.responsiveFontSize(context),
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadData,
                          child: ListView.builder(
                            padding: Responsive.responsivePadding(context),
                            itemCount: _pagedLogs.length,
                            itemBuilder: (context, index) {
                              final log = _pagedLogs[index];
                              return _buildLogCard(log);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaginationControl() {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Rows',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[700],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _rowsPerPage,
              isDense: true,
              icon: const Icon(Icons.arrow_drop_down, size: 18),
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 13,
              ),
              dropdownColor: Colors.white,
              items: _rowsPerPageOptions
                  .map(
                    (value) => DropdownMenuItem<int>(
                      value: value,
                      child: Text(value.toString()),
                    ),
                  )
                  .toList(),
              onChanged: (value) async {
                if (value == null || value == _rowsPerPage) return;
                setState(() {
                  _rowsPerPage = value;
                  _currentPage = 0;
                });
                await _loadLogs();
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 1,
            height: 18,
            color: Colors.grey[300],
          ),
          IconButton(
            onPressed: _canGoPreviousPage ? _goToPreviousPage : null,
            icon: const Icon(Icons.chevron_left, size: 18),
            splashRadius: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
          ),
          InkWell(
            onTap: _showPageJumpDialog,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                '${_currentPage + 1} / $_totalPages',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _canGoNextPage ? _goToNextPage : null,
            icon: const Icon(Icons.chevron_right, size: 18),
            splashRadius: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsCards(BuildContext context) {
    final summary = _analytics['summary'] as Map<String, dynamic>? ?? {};
    final totalLogs = summary['totalLogs'] as int? ?? 0;
    final screenViews = summary['screenViews'] as int? ?? 0;
    final actions = summary['actions'] as int? ?? 0;
    final errors = summary['errors'] as int? ?? 0;
    final uniqueUsers = summary['uniqueUsers'] as int? ?? 0;

    final chips = [
      _buildStatChip('Total', _formatKpiValue(totalLogs), Icons.list_alt, Colors.blue),
      _buildStatChip('Views', _formatKpiValue(screenViews), Icons.visibility, Colors.green),
      _buildStatChip('Actions', _formatKpiValue(actions), Icons.touch_app, Colors.orange),
      _buildStatChip('Errors', _formatKpiValue(errors), Icons.error, Colors.red),
      _buildStatChip('Users', _formatKpiValue(uniqueUsers), Icons.people, Colors.purple),
    ];

    if (!Responsive.isMobile(context)) {
      return Row(
        children: [
          for (var i = 0; i < chips.length; i++) ...[
            Expanded(child: chips[i]),
            if (i < chips.length - 1) const SizedBox(width: 8),
          ],
        ],
      );
    }

    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ...chips.expand((chip) => [chip, const SizedBox(width: 8)]),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, IconData icon, Color color) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogCard(AppUsageLog log) {
    final userName = _userNames[log.userId] ?? log.userId;
    final activityColor = _getActivityColor(log.activityType);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: activityColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: activityColor.withOpacity(0.12),
          child: Icon(
            _getActivityIcon(log.activityType),
            color: activityColor,
            size: 20,
          ),
        ),
        title: Text(
          log.screen ?? 'Unknown Screen',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              [
                userName,
                _formatActivityType(log.activityType),
                if (log.platform != null) _formatPlatform(log.platform!),
                _formatDateTime(log.timestamp),
              ].where((part) => part.isNotEmpty).join(' • '),
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            if (log.action != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Action: ${log.action}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
          ],
        ),
        trailing: log.success
            ? const Icon(Icons.check_circle, color: Colors.green, size: 20)
            : const Icon(Icons.error, color: Colors.red, size: 20),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow('User ID', log.userId),
                _buildDetailRow('Session ID', log.sessionId),
                _buildDetailRow('Activity Type', log.activityType),
                if (log.action != null)
                  _buildDetailRow('Action', log.action!),
                if (log.errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.red, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            log.errorMessage!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (log.metadata != null && log.metadata!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Metadata:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ...log.metadata!.entries.map((entry) => Padding(
                              padding: const EdgeInsets.only(left: 8, top: 2),
                              child: Text(
                                '${entry.key}: ${entry.value}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            )),
                      ],
                    ),
                  ),
                if (log.platform != null || (log.deviceInfo != null && log.deviceInfo!['platform'] != null))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Icon(
                          _getPlatformIcon(log.platform ?? log.deviceInfo?['platform'] ?? 'unknown'),
                          size: 16,
                          color: Colors.black54,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Platform: ${_formatPlatform(log.platform ?? log.deviceInfo?['platform'] ?? 'unknown')}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, color: Colors.black87),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getActivityIcon(String activityType) {
    switch (activityType) {
      case 'screen_view':
        return Icons.visibility;
      case 'action':
        return Icons.touch_app;
      case 'error':
        return Icons.error;
      default:
        return Icons.info;
    }
  }

  Color _getActivityColor(String activityType) {
    switch (activityType) {
      case 'screen_view':
        return Colors.green;
      case 'action':
        return Colors.orange;
      case 'error':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  String _formatActivityType(String activityType) {
    switch (activityType) {
      case 'screen_view':
        return 'Screen View';
      case 'action':
        return 'Action';
      case 'error':
        return 'Error';
      default:
        return activityType;
    }
  }

  String _formatPlatform(String platform) {
    final lower = platform.toLowerCase();
    if (lower == 'web') return 'Web';
    if (lower == 'android') return 'Android';
    if (lower == 'ios') return 'iOS';
    if (platform.isEmpty) return 'Unknown';
    return platform[0].toUpperCase() + platform.substring(1).toLowerCase();
  }

  IconData _getPlatformIcon(String platform) {
    final lower = platform.toLowerCase();
    if (lower == 'web') return Icons.web;
    if (lower == 'android') return Icons.android;
    if (lower == 'ios') return Icons.apple;
    return Icons.device_unknown;
  }

  String _formatDateTime(DateTime dateTime) {
    final localDateTime = dateTime.toLocal();
    final now = DateTime.now();
    final difference = now.difference(localDateTime);

    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        if (difference.inMinutes == 0) {
          return 'Just now';
        }
        return '${difference.inMinutes}m ago';
      }
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${localDateTime.day}/${localDateTime.month}/${localDateTime.year} ${localDateTime.hour}:${localDateTime.minute.toString().padLeft(2, '0')}';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatKpiValue(int value) {
    if (value < 1000) {
      return value.toString();
    }

    if (value < 1000000) {
      final compact = value / 1000;
      return '${_trimTrailingZeros(compact)}K';
    }

    final compact = value / 1000000;
    return '${_trimTrailingZeros(compact)}M';
  }

  String _trimTrailingZeros(double value) {
    final str = value.toStringAsFixed(2);
    return str.replaceFirst(RegExp(r'\.?0+$'), '');
  }

}
