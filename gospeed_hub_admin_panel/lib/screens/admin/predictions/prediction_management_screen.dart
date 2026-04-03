import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../services/toast_service.dart';
import '../../../controllers/admin/admin_prediction_controller.dart';

class PredictionManagementScreen extends StatelessWidget {
  const PredictionManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(AdminPredictionController());

    return Container(
      color: Colors.grey[50],
      child: DefaultTabController(
        length: 2,
        child: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }

          return Column(
            children: [
              _buildHeader(context, controller),
              Expanded(
                child: NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) {
                    return [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: Responsive.responsivePadding(context),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildGlobalControls(context, controller),
                              const SizedBox(height: 32),
                              Text(
                                'Upcoming Matches',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey[900],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _SliverAppBarDelegate(
                          minHeight: 64.0,
                          maxHeight: 64.0,
                          child: Container(
                            color: Colors.grey[50],
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.centerLeft,
                            child: TabBar(
                              isScrollable: true,
                              labelColor: AppTheme.accentColor,
                              unselectedLabelColor: Colors.grey[600],
                              indicatorColor: AppTheme.accentColor,
                              indicatorWeight: 3,
                              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 16),
                              tabs: const [
                                Tab(text: 'Visible matches'),
                                Tab(text: 'Hidden matches'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ];
                  },
                  body: TabBarView(
                    children: [
                      _buildMatchList(context, controller, showHidden: false),
                      _buildMatchList(context, controller, showHidden: true),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AdminPredictionController controller) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Prediction Management',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 24,
                tablet: 28,
                desktop: 32,
              ),
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            onPressed: controller.loadData,
            icon: const Icon(Icons.refresh, size: 24),
            color: AppTheme.accentColor,
            tooltip: 'Refresh',
          ),
        ],
      ),
    );
  }

  Widget _buildGlobalControls(
    BuildContext context,
    AdminPredictionController controller,
  ) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Global Prediction Status',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manually open or close all predictions for all users.',
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              Obx(() => SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'auto_24h',
                    label: Text('open 24 Hours before kickoff'),
                    icon: Icon(Icons.auto_mode),
                    tooltip: '24h window before kickoff',
                  ),
                  ButtonSegment(
                    value: 'scheduled',
                    label: Text('Schedule'),
                    icon: Icon(Icons.calendar_today),
                    tooltip: 'Explicit opening/closing times',
                  ),
                  ButtonSegment(
                    value: 'forced_open',
                    label: Text('Open now'),
                    icon: Icon(Icons.lock_open),
                  ),
                  ButtonSegment(
                    value: 'forced_closed',
                    label: Text('Close now'),
                    icon: Icon(Icons.lock),
                  ),
                ],
                selected: {controller.predictionStatus.value},
                onSelectionChanged: (Set<String> newSelection) {
                  final String selectedStatus = newSelection.first;
                  if (selectedStatus == 'forced_open' || selectedStatus == 'forced_closed') {
                    _showReasonDialog(context, controller, selectedStatus);
                  } else if (selectedStatus == 'scheduled') {
                    _showScheduleDialog(context, controller);
                  } else {
                    controller.updatePredictionStatus(selectedStatus);
                  }
                },
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: _getStatusColor(controller.predictionStatus.value),
                  selectedForegroundColor: Colors.white,
                ),
              )),
            ],
          ),
          Obx(() {
            if (controller.predictionStatus.value == 'scheduled') {
              final dateFormat = DateFormat('EEE, MMM d, HH:mm');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Active Schedule',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${controller.openingTime.value != null ? dateFormat.format(controller.openingTime.value!) : 'Not set'} - ${controller.closingTime.value != null ? dateFormat.format(controller.closingTime.value!) : 'Not set'}',
                            style: TextStyle(color: Colors.grey[600], fontSize: 14),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () => _showScheduleDialog(context, controller),
                        icon: const Icon(Icons.edit_calendar),
                        label: const Text('Edit Schedule'),
                      ),
                    ],
                  ),
                ],
              );
            }
            if (controller.predictionStatus.value == 'forced_open') {
              return Column(
                children: [
                  const Divider(height: 32),
                  _buildNotificationSection(context, controller),
                ],
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
    );
  }


  Widget _buildTimePickerField(
    BuildContext context, {
    required String label,
    required DateTime? value,
    VoidCallback? onTap,
    required DateFormat format,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today, size: 16, color: AppTheme.accentColor),
                const SizedBox(width: 8),
                Text(
                  value != null ? format.format(value) : 'Not set',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationSection(
    BuildContext context,
    AdminPredictionController controller,
  ) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'User Notifications',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Notify all users that predictions are now open.',
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        ElevatedButton.icon(
          onPressed: controller.isSendingNotification.value
              ? null
              : controller.sendNotifications,
          icon: controller.isSendingNotification.value
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Icon(Icons.notifications_active_outlined),
          label: Text(controller.isSendingNotification.value
              ? 'Sending...'
              : 'Notify Users'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.accentColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  Future<DateTime?> _pickDateTime(BuildContext context, DateTime? initialDate) async {
    final DateTime now = DateTime.now();
    final DateTime initial = initialDate ?? now;
    
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    
    if (date == null) return null;
    
    if (!context.mounted) return null;
    
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    
    if (time == null) return null;
    
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
  }

  Widget _buildMatchList(
    BuildContext context,
    AdminPredictionController controller, {
    required bool showHidden,
  }) {
    final matches = controller.upcomingMatches
        .where((m) => (m['isHidden'] ?? false) == showHidden)
        .toList();

    if (matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                showHidden ? Icons.visibility_off : Icons.visibility,
                size: 48,
                color: Colors.grey[300],
              ),
              const SizedBox(height: 16),
              Text(
                showHidden ? 'No hidden matches' : 'No visible matches',
                style: TextStyle(color: Colors.grey[600], fontSize: 16),
              ),
              if (!showHidden && controller.upcomingMatches.isEmpty) ...[
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: controller.loadData,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 100),
      itemCount: matches.length,
      separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey[200]),
      itemBuilder: (context, index) {
        final match = matches[index];
        return _buildMatchTile(context, controller, match);
      },
    );
  }

  Widget _buildMatchTile(
    BuildContext context,
    AdminPredictionController controller,
    dynamic match,
  ) {
    final fixtureId = match['fixtureId']?.toString() ?? '';
    final isHidden = match['isHidden'] ?? false;
    
    final homeTeam = match['homeTeamName'] ?? 
                    (match['homeTeam'] is Map ? match['homeTeam']['name'] : match['homeTeam']?.toString()) ?? 
                    'Home';
    final awayTeam = match['awayTeamName'] ?? 
                    (match['awayTeam'] is Map ? match['awayTeam']['name'] : match['awayTeam']?.toString()) ?? 
                    'Away';
                    
    final dateStr = match['kickoff'] ?? match['matchDate'] ?? '';
    final gameweek = match['week']?.toString() ?? match['gameweek']?.toString() ?? '?';

    DateTime? matchDate;
    if (dateStr.isNotEmpty) {
      try {
        matchDate = DateTime.parse(dateStr).toLocal();
      } catch (_) {}
    }

    final dateDisplay = matchDate != null
        ? DateFormat('EEE, MMM d • HH:mm').format(matchDate)
        : dateStr;

    return Container(
      color: Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        leading: Container(
          width: 50,
          height: 100, // Minimal height as requested
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('GW', style: TextStyle(fontSize: 10, color: Colors.blue, fontWeight: FontWeight.bold)),
              Text(gameweek, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.blue)),
            ],
          ),
        ),
        title: Text(
          '$homeTeam vs $awayTeam',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.access_time, size: 14, color: Colors.grey[500]),
                const SizedBox(width: 4),
                Text(
                  dateDisplay,
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isHidden ? 'unhide' : 'hide',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isHidden ? Colors.red : Colors.green,
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: isHidden,
              onChanged: (value) => controller.toggleMatchVisibility(fixtureId, value),
              activeColor: AppTheme.accentColor,
            ),
          ],
        ),
      ),
    );
  }



  void _showReasonDialog(
    BuildContext context,
    AdminPredictionController controller,
    String status,
  ) {
    final TextEditingController reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        String? errorText;

        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: Text('Override Reason (${status.replaceAll('forced_', '').toUpperCase()})'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Please provide a reason for this manual override:'),
                const SizedBox(height: 16),
                TextField(
                  controller: reasonController,
                  onChanged: (_) {
                    if (errorText != null) {
                      setState(() => errorText = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'e.g., Early opening for special event',
                    errorText: errorText,
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (reasonController.text.trim().isEmpty) {
                    setState(() => errorText = 'Please provide a reason');
                    return;
                  }
                  Navigator.pop(context);
                  controller.updatePredictionStatus(
                    status,
                    reason: reasonController.text.trim(),
                  );
                },
                child: const Text('Confirm'),
              ),
            ],
          ),
        );
      },
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'forced_open':
        return Colors.green;
      case 'forced_closed':
        return Colors.red;
      case 'scheduled':
      default:
        return AppTheme.accentColor;
    }
  }

  void _showScheduleDialog(
    BuildContext context,
    AdminPredictionController controller,
  ) {
    final now = DateTime.now();
    DateTime? tempOpen = controller.openingTime.value ?? now.add(const Duration(hours: 1));
    DateTime? tempClose = controller.closingTime.value ?? now.add(const Duration(days: 1));
    final dateFormat = DateFormat('EEE, MMM d, yyyy HH:mm');

    // Check if we are editing an ALREADY ACTIVE schedule
    final bool isAlreadyStarted = controller.predictionStatus.value == 'scheduled' &&
        controller.openingTime.value != null &&
        controller.openingTime.value!.isBefore(now.add(const Duration(minutes: 1))) &&
        (controller.closingTime.value == null || controller.closingTime.value!.isAfter(now));

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(isAlreadyStarted ? 'Edit Active Schedule' : 'Schedule Prediction Window'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isAlreadyStarted 
                ? 'The prediction window is currently active. You can adjust the closing time.'
                : 'Set the times when predictions will be open for users.'),
              const SizedBox(height: 24),
              _buildTimePickerField(
                context,
                label: 'Opening Time',
                value: tempOpen,
                onTap: isAlreadyStarted ? null : () {
                  _pickDateTime(context, tempOpen).then((picked) {
                    if (picked != null) {
                      setState(() => tempOpen = picked);
                    }
                  });
                },
                format: dateFormat,
              ),
              if (isAlreadyStarted)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text('Start time cannot be edited while active', 
                    style: TextStyle(fontSize: 11, color: Colors.grey[600], fontStyle: FontStyle.italic)),
                ),
              const SizedBox(height: 16),
              _buildTimePickerField(
                context,
                label: 'Closing Time',
                value: tempClose,
                onTap: () {
                  _pickDateTime(context, tempClose).then((picked) {
                    if (picked != null) {
                      setState(() => tempClose = picked);
                    }
                  });
                },
                format: dateFormat,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            Obx(() => ElevatedButton(
              onPressed: controller.isUpdatingStatus.value
                  ? null
                  : () {
                      final validationNow = DateTime.now();
                      if (tempOpen == null || tempClose == null) {
                        ToastService.showError('Please set both opening and closing times');
                        return;
                      }
                      
                      // 1. Opening time validation (Only if NOT already started)
                      if (!isAlreadyStarted && tempOpen!.isBefore(validationNow.subtract(const Duration(minutes: 1)))) {
                        ToastService.showError('Opening time cannot be in the past');
                        return;
                      }
                      
                      // 2. Closing time MUST be in the future
                      if (tempClose!.isBefore(validationNow)) {
                        ToastService.showError('Closing time must be in the future');
                        return;
                      }

                      // 3. Closing time MUST be after opening time
                      if (tempClose!.isBefore(tempOpen!)) {
                        ToastService.showError('Closing time must be after opening time');
                        return;
                      }

                      Navigator.pop(context);
                      controller.updatePredictionStatus(
                        'scheduled',
                        openTime: tempOpen,
                        closeTime: tempClose,
                      );
                    },
              child: controller.isUpdatingStatus.value
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save Schedule'),
            )),
          ],
        ),
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate({
    required this.minHeight,
    required this.maxHeight,
    required this.child,
  });
  final double minHeight;
  final double maxHeight;
  final Widget child;

  @override
  double get minExtent => minHeight;
  @override
  double get maxExtent => math.max(maxHeight, minHeight);

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return maxHeight != oldDelegate.maxHeight ||
        minHeight != oldDelegate.minHeight ||
        child != oldDelegate.child;
  }
}
