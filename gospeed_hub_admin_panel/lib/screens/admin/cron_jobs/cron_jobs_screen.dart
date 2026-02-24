import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../utils/responsive.dart';
import '../../../services/admin/cron_jobs_service.dart';
import '../../../services/admin/admin_error_handler.dart';
import '../../../services/toast_service.dart';
import '../../../models/admin/cron_job_model.dart';

/// Cron jobs management screen
class CronJobsScreen extends StatefulWidget {
  const CronJobsScreen({super.key});

  @override
  State<CronJobsScreen> createState() => _CronJobsScreenState();
}

class _CronJobsScreenState extends State<CronJobsScreen>
    with TickerProviderStateMixin {
  final CronJobsService _service = Get.find<CronJobsService>();
  List<CronJob> _allJobs = [];
  List<CronJob> _filteredJobs = [];
  bool _isLoading = true;
  final Map<String, bool> _triggeringJobs = {};
  final TextEditingController _searchController = TextEditingController();
  String? _selectedStatusFilter;
  int _currentPage = 0;
  final int _itemsPerPage = 4;

  // Real-time updates via Firestore snapshots (no polling needed)
  StreamSubscription<List<CronJob>>? _jobsSubscription;
  late final AnimationController _animationController;

  // Track previous running state to detect when jobs finish
  final Map<String, bool> _previousRunningState = {};
  final Map<String, String?> _previousLastStatus = {};
  final Map<String, DateTime?> _previousLastExecutionTime = {};
  // Track manually triggered jobs to show toast when they finish
  final Set<String> _pendingTriggeredJobs = {};

  // Status options for filtering
  final List<String> _statusOptions = [
    'All',
    'active',
    'paused',
    'running',
    'success',
    'failed',
    'pending',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_filterJobs);

    // For spinning running icon
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    // Load initial data
    _loadJobs();

    // Start listening to Firestore snapshots for real-time updates (no polling)
    _setupFirestoreListener();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _jobsSubscription?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  /// Setup Firestore snapshot listener for real-time updates
  void _setupFirestoreListener() {
    _jobsSubscription?.cancel();
    _jobsSubscription = _service.getCronJobsStream().listen(
      (jobs) {
        if (mounted) {
          _updateJobsFromStream(jobs);
        }
      },
      onError: (error) {
        print('Error in cron jobs stream: $error');
        if (mounted) {
          // On stream error, fall back to manual load
          _loadJobs();
        }
      },
    );
  }

  /// Update jobs from Firestore stream (real-time updates)
  void _updateJobsFromStream(List<CronJob> jobs) {
    // Check for jobs that finished running and show toast notifications
    for (final job in jobs) {
      final wasRunning = _previousRunningState[job.jobId] ?? false;
      final isRunning = job.isCurrentlyRunning;

      // Job finished running
      if (wasRunning && !isRunning) {
        if (_pendingTriggeredJobs.contains(job.jobId)) {
          _pendingTriggeredJobs.remove(job.jobId);
          if (job.lastStatus == 'success') {
            ToastService.showSuccess('${job.jobName} completed successfully');
          } else if (job.hasError) {
            ToastService.showError(
              '${job.jobName} failed: ${job.lastErrorMessage ?? "Unknown error"}',
            );
          }
        }
      }

      // Update previous state
      _previousRunningState[job.jobId] = isRunning;
      _previousLastStatus[job.jobId] = job.lastStatus;
      _previousLastExecutionTime[job.jobId] = job.lastExecutionTime;
    }

    setState(() {
      _allJobs = jobs;
      _filterJobs(resetPage: false); // Don't reset page on automatic updates
    });
  }

  void _filterJobs({bool resetPage = true}) {
    setState(() {
      _filteredJobs = _allJobs.where((job) {
        // Search filter
        final searchQuery = _searchController.text.toLowerCase();
        final matchesSearch =
            searchQuery.isEmpty ||
            job.jobName.toLowerCase().contains(searchQuery) ||
            job.description.toLowerCase().contains(searchQuery);

        // Status filter
        final matchesStatus =
            _selectedStatusFilter == null ||
            _selectedStatusFilter == 'All' ||
            _getJobStatus(job) == _selectedStatusFilter;

        return matchesSearch && matchesStatus;
      }).toList();
      // Only reset page when explicitly filtering (user action), not on silent refresh
      if (resetPage) {
        _currentPage = 0;
      } else {
        // Ensure current page is valid after filtering
        final maxPage = (_filteredJobs.length / _itemsPerPage).ceil();
        if (_currentPage >= maxPage && maxPage > 0) {
          _currentPage = maxPage - 1;
        }
      }
    });
  }

  String _getJobStatus(CronJob job) {
    if (!job.isActive) return 'paused';
    if (job.isCurrentlyRunning) return 'running';
    if (job.hasError) return 'failed';
    if (job.lastStatus == 'success') return 'success';
    if (job.lastStatus == null || job.lastStatus == 'pending') return 'pending';
    return 'active';
  }

  Future<void> _loadJobs() async {
    setState(() => _isLoading = true);
    try {
      final jobs = await _service.getCronJobs();
      // Initialize previous state tracking on first load
      if (_previousRunningState.isEmpty) {
        for (final job in jobs) {
          _previousRunningState[job.jobId] = job.isCurrentlyRunning;
          _previousLastStatus[job.jobId] = job.lastStatus;
          _previousLastExecutionTime[job.jobId] = job.lastExecutionTime;
        }
      }
      setState(() {
        _allJobs = jobs;
        _filteredJobs = jobs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      AdminErrorHandler.handleError(e, context: 'load cron jobs');
    }
  }

  Future<void> _triggerJob(String jobId) async {
    setState(() => _triggeringJobs[jobId] = true);
    try {
      await _service.triggerCronJob(jobId);
      ToastService.showSuccess('Cron job triggered successfully');
      // Track this job so we can show a toast when it finishes
      _pendingTriggeredJobs.add(jobId);
      // Firestore snapshot will automatically update when job status changes
      // No need to manually refresh
    } catch (e) {
      AdminErrorHandler.handleError(e, context: 'trigger cron job');
      _pendingTriggeredJobs.remove(jobId); // Remove if trigger failed
    } finally {
      if (mounted) {
        setState(() => _triggeringJobs[jobId] = false);
      }
    }
  }

  Future<void> _toggleJob(String jobId, bool isActive) async {
    try {
      if (isActive) {
        await _service.disableCronJob(jobId);
      } else {
        await _service.enableCronJob(jobId);
      }
      ToastService.showSuccess('Cron job ${isActive ? 'disabled' : 'enabled'}');
      // Firestore snapshot will automatically update, no manual refresh needed
    } catch (e) {
      AdminErrorHandler.handleError(e, context: 'update cron job');
    }
  }

  Future<void> _updateNextRunTime(
    String jobId,
    DateTime? currentNextRun,
  ) async {
    final now = DateTime.now();
    // Backend sends nextExecutionTime as UTC ISO string, which is parsed as UTC DateTime
    // Convert to local time for the date/time pickers so users see times in their timezone
    final baseDateTime = (currentNextRun ?? now.add(const Duration(hours: 1)))
        .toLocal();

    // Pick date
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: baseDateTime,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (pickedDate == null) return;

    // Pick time
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(baseDateTime.toLocal()),
    );
    if (pickedTime == null) return;

    // Combine picked local date & time
    // DateTime constructor with just components creates a local DateTime (not UTC)
    // This represents the user's local time selection
    final localDateTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    try {
      // Service converts local DateTime to UTC before sending to backend
      // Backend stores and schedules in UTC, then frontend converts back to local for display
      await _service.updateCronJobSchedule(jobId, localDateTime);
      ToastService.showSuccess(
        'Cron job scheduled successfully for ${DateFormat('MMM d, y HH:mm').format(localDateTime)}',
      );
      // Firestore snapshot will automatically update, no manual refresh needed
    } catch (e) {
      AdminErrorHandler.handleError(e, context: 'update schedule');
    }
  }

  Future<void> _showManualTriggerDialog() async {
    final TextEditingController weekController = TextEditingController();
    String selectedAction = 'weekly'; // 'weekly' or 'complete'

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Manual Trigger'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Select Action:'),
                  RadioListTile<String>(
                    title: const Text('Calculate Weekly Points'),
                    subtitle: const Text(
                      'Triggers points calculation for specific gameweek',
                    ),
                    value: 'weekly',
                    groupValue: selectedAction,
                    onChanged: (value) =>
                        setState(() => selectedAction = value!),
                  ),
                  RadioListTile<String>(
                    title: const Text('Complete Recalculation'),
                    subtitle: const Text(
                      'Full pipeline: Points -> Teams -> Standings',
                    ),
                    value: 'complete',
                    groupValue: selectedAction,
                    onChanged: (value) =>
                        setState(() => selectedAction = value!),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: weekController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Gameweek',
                      hintText: 'Enter gameweek number (e.g. 1)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final weekText = weekController.text.trim();
                    final week = int.tryParse(weekText);

                    if (week == null || week < 1 || week > 38) {
                      ToastService.showError(
                        'Please enter a valid gameweek (1-38)',
                      );
                      return;
                    }

                    Navigator.pop(context); // Close dialog

                    try {
                      // Show loading
                      ToastService.showInfo(
                        'Triggering ${selectedAction == 'weekly' ? 'weekly calculation' : 'complete recalculation'} for GW$week...',
                      );

                      bool success = false;
                      if (selectedAction == 'weekly') {
                        success = await _service.triggerWeeklyCalculation(week);
                      } else {
                        success = await _service.triggerCompleteRecalculation(
                          week,
                        );
                      }

                      if (success) {
                        ToastService.showSuccess(
                          'Triggered successfully! Check logs for progress.',
                        );
                      }
                    } catch (e) {
                      AdminErrorHandler.handleError(
                        e,
                        context: 'manual trigger',
                      );
                    }
                  },
                  child: const Text('Trigger'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<CronJob> get _paginatedJobs {
    final startIndex = _currentPage * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(
      0,
      _filteredJobs.length,
    );
    return _filteredJobs.sublist(startIndex, endIndex);
  }

  int get _totalPages => (_filteredJobs.length / _itemsPerPage).ceil();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: Column(
          children: [
            // Header and filters
            Padding(
              padding: Responsive.responsivePadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Cron Jobs',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _showManualTriggerDialog,
                        icon: const Icon(Icons.build_circle, size: 18),
                        label: const Text('Manual Actions'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[600],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Search bar
                  TextField(
                    controller: _searchController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'Search cron jobs...',
                      hintStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Colors.black54,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.clear,
                                color: Colors.black54,
                              ),
                              onPressed: () {
                                _searchController.clear();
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
                        borderSide: BorderSide(color: Colors.blue[400]!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Status filter
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text(
                        'Filter by:',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(width: 8),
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
                            value: _selectedStatusFilter ?? 'All',
                            isDense: true,
                            icon: const Icon(
                              Icons.arrow_drop_down,
                              color: Colors.black87,
                            ),
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 14,
                              height: 1.2,
                            ),
                            dropdownColor: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            items: _statusOptions.map((status) {
                              return DropdownMenuItem(
                                value: status,
                                child: Text(
                                  status == 'All'
                                      ? 'All'
                                      : status[0].toUpperCase() +
                                            status.substring(1),
                                  style: const TextStyle(
                                    color: Colors.black87,
                                    fontSize: 14,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedStatusFilter = value == 'All'
                                    ? null
                                    : value;
                                _currentPage = 0;
                              });
                              _filterJobs();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Running jobs summary
            if (!_isLoading && _allJobs.any((job) => job.isCurrentlyRunning))
              Container(
                margin: EdgeInsets.symmetric(
                  horizontal: Responsive.responsivePadding(context).left,
                ),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Row(
                  children: [
                    RotationTransition(
                      turns: _animationController,
                      child: Icon(
                        Icons.sync,
                        color: Colors.blue[700],
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_allJobs.where((job) => job.isCurrentlyRunning).length} job(s) currently running',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (!_isLoading && _allJobs.any((job) => job.isCurrentlyRunning))
              const SizedBox(height: 8),
            // Jobs list with pagination
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredJobs.isEmpty
                  ? Center(
                      child: Text(
                        'No cron jobs found',
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(context),
                          color: Colors.black87,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadJobs,
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView.builder(
                              padding: Responsive.responsivePadding(context),
                              itemCount: _paginatedJobs.length,
                              itemBuilder: (context, index) {
                                final job = _paginatedJobs[index];
                                return _buildCronJobCard(context, job);
                              },
                            ),
                          ),
                          // Pagination controls
                          if (_totalPages > 1)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border(
                                  top: BorderSide(color: Colors.grey[200]!),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.chevron_left,
                                      color: Colors.black87,
                                    ),
                                    onPressed: _currentPage > 0
                                        ? () {
                                            setState(() {
                                              _currentPage--;
                                            });
                                          }
                                        : null,
                                  ),
                                  Text(
                                    'Page ${_currentPage + 1} of $_totalPages',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.chevron_right,
                                      color: Colors.black87,
                                    ),
                                    onPressed: _currentPage < _totalPages - 1
                                        ? () {
                                            setState(() {
                                              _currentPage++;
                                            });
                                          }
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCronJobCard(BuildContext context, CronJob job) {
    final status = _getJobStatus(job);
    final statusIcon = _getStatusIcon(status);
    final statusColor = _getStatusColor(status);
    final isRunning = job.isCurrentlyRunning;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isRunning ? Colors.blue[300]! : Colors.grey[200]!,
          width: isRunning ? 2 : 1,
        ),
        boxShadow: isRunning
            ? [
                BoxShadow(
                  color: Colors.blue.withOpacity(0.1),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            job.jobName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        // Running status badge
                        if (isRunning)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.blue[300]!),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: RotationTransition(
                                    turns: _animationController,
                                    child: Icon(
                                      Icons.sync,
                                      size: 12,
                                      color: Colors.blue[700],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Running',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.blue[700],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        // Finished status badge
                        // if (!isRunning && job.lastExecutionTime != null && status == 'success')
                        //   Container(
                        //     padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        //     decoration: BoxDecoration(
                        //       color: Colors.green[50],
                        //       borderRadius: BorderRadius.circular(12),
                        //       border: Border.all(color: Colors.green[300]!),
                        //     ),
                        //     child: Row(
                        //       mainAxisSize: MainAxisSize.min,
                        //       children: [
                        //         Icon(
                        //           Icons.check_circle,
                        //           size: 12,
                        //           color: Colors.green[700],
                        //         ),
                        //         const SizedBox(width: 4),
                        //         Text(
                        //           'Finished',
                        //           style: TextStyle(
                        //             fontSize: 11,
                        //             fontWeight: FontWeight.w600,
                        //             color: Colors.green[700],
                        //           ),
                        //         ),
                        //       ],
                        //     ),
                        //   ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      job.description,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Status and execution info
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        // Last execution info
                        if (job.lastExecutionTime != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                status == 'success'
                                    ? Icons.check_circle
                                    : status == 'failed'
                                    ? Icons.error
                                    : Icons.info,
                                size: 14,
                                color: status == 'success'
                                    ? Colors.green
                                    : status == 'failed'
                                    ? Colors.red
                                    : Colors.grey,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Last: ${_formatDateTime(job.lastExecutionTime!)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[700],
                                ),
                              ),
                              if (job.lastDuration != null &&
                                  job.lastDuration! > 0) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '(${_formatDuration(job.lastDuration!)})',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        // Next execution time
                        if (job.nextExecutionTime != null && !isRunning)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule,
                                size: 14,
                                color: Colors.blue[600],
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Next: ${_formatDateTime(job.nextExecutionTime!)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.blue[700],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Schedule and stats
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            job.scheduleDescription != null
                                ? 'Schedule: ${job.scheduleDescription}'
                                : 'Schedule: ${job.schedule}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                        Text(
                          'Success: ${job.successCount} | Failed: ${job.failureCount}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    // Change schedule button
                    if (job.nextExecutionTime != null && !isRunning) ...[
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => _updateNextRunTime(
                          job.jobId,
                          job.nextExecutionTime,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.blue[300]!),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.edit,
                                size: 14,
                                color: Colors.blue[700],
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Change Schedule',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.blue[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Status icon and actions on the right
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: _getStatusTooltip(status),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: status == 'running'
                          ? RotationTransition(
                              turns: _animationController,
                              child: Icon(
                                statusIcon,
                                color: statusColor,
                                size: 24,
                              ),
                            )
                          : Icon(statusIcon, color: statusColor, size: 24),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(
                      job.isActive ? Icons.pause : Icons.play_arrow,
                      color: Colors.black87,
                    ),
                    onPressed: () => _toggleJob(job.jobId, job.isActive),
                    tooltip: job.isActive ? 'Disable' : 'Enable',
                  ),
                  _triggeringJobs[job.jobId] == true
                      ? const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(
                            Icons.play_circle_outline,
                            color: Colors.black87,
                          ),
                          onPressed: () => _triggerJob(job.jobId),
                          tooltip: 'Trigger Now',
                        ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'running':
        return Icons.sync;
      case 'paused':
        return Icons.pause_circle;
      case 'failed':
        return Icons.error;
      case 'success':
        return Icons.check_circle;
      case 'pending':
        return Icons.schedule;
      case 'active':
      default:
        return Icons.play_circle;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'running':
        return Colors.blue;
      case 'paused':
        return Colors.grey;
      case 'failed':
        return Colors.red;
      case 'success':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'active':
      default:
        return Colors.green;
    }
  }

  String _getStatusTooltip(String status) {
    switch (status) {
      case 'running':
        return 'Job is currently running';
      case 'paused':
        return 'Job is paused/disabled';
      case 'failed':
        return 'Last execution failed';
      case 'success':
        return 'Last execution succeeded';
      case 'pending':
        return 'Job is pending execution';
      case 'active':
      default:
        return 'Job is active';
    }
  }

  String _formatDateTime(DateTime dateTime) {
    // Backend sends times as UTC ISO strings, which DateTime.parse() correctly parses as UTC
    // Convert UTC to local timezone for display so users see the time they selected
    final local = dateTime.toLocal();
    return DateFormat('MMM d, y HH:mm').format(local);
  }

  String _formatDuration(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    if (seconds < 60) {
      return '${seconds}s';
    } else if (seconds < 3600) {
      final minutes = seconds ~/ 60;
      final remainingSeconds = seconds % 60;
      return remainingSeconds > 0
          ? '${minutes}m ${remainingSeconds}s'
          : '${minutes}m';
    } else {
      final hours = seconds ~/ 3600;
      final remainingMinutes = (seconds % 3600) ~/ 60;
      return remainingMinutes > 0
          ? '${hours}h ${remainingMinutes}m'
          : '${hours}h';
    }
  }
}
