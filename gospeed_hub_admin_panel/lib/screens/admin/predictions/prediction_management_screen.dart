import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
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
        length: 5,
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
                              const SizedBox(height: 16),
                              Text(
                                'Match Management',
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
                              labelStyle: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                              unselectedLabelStyle: const TextStyle(
                                fontWeight: FontWeight.normal,
                                fontSize: 15,
                              ),
                              tabs: const [
                                Tab(text: 'Upcoming Matches'),
                                Tab(text: 'Open Matches'),
                                Tab(text: 'Scheduled Matches'),
                                Tab(text: 'Hidden Matches'),
                                Tab(text: 'FIFA 2026 Bracket'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ];
                  },
                  body: TabBarView(
                    children: [
                      _buildGroupedMatchList(
                        context,
                        controller,
                        filter: 'upcoming',
                      ),
                      _buildGroupedMatchList(
                        context,
                        controller,
                        filter: 'open',
                      ),
                      _buildGroupedMatchList(
                        context,
                        controller,
                        filter: 'scheduled',
                      ),
                      _buildGroupedMatchList(
                        context,
                        controller,
                        filter: 'hidden',
                      ),
                      _buildBracketConfigTab(context, controller),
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

  Widget _buildBracketConfigTab(
    BuildContext context,
    AdminPredictionController controller,
  ) {
    return _BracketConfigTab(controller: controller);
  }

  Widget _buildHeader(
    BuildContext context,
    AdminPredictionController controller,
  ) {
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
          Row(
            children: [
              IconButton(
                onPressed: controller.loadData,
                icon: const Icon(Icons.refresh, size: 24),
                color: AppTheme.accentColor,
                tooltip: 'Refresh',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGroupedMatchList(
    BuildContext context,
    AdminPredictionController controller, {
    required String filter,
  }) {
    List<dynamic> matches;

    switch (filter) {
      case 'open':
        matches = controller.upcomingMatches
            .where((m) => !(m['isHidden'] ?? false) && _isMatchWindowOpen(m))
            .toList();
        break;
      case 'scheduled':
        // Show scheduled matches that are NOT currently open (as they move to 'Open' tab when live)
        matches = controller.upcomingMatches
            .where(
              (m) =>
                  !(m['isHidden'] ?? false) &&
                  m['predictionStatus'] == 'scheduled' &&
                  !_isMatchWindowOpen(m),
            )
            .toList();
        break;
      case 'hidden':
        matches = controller.upcomingMatches
            .where((m) => (m['isHidden'] ?? false))
            .toList();
        break;
      case 'upcoming':
      default:
        // Show standard matches that are NOT currently open and NOT scheduled
        matches = controller.upcomingMatches
            .where(
              (m) =>
                  !(m['isHidden'] ?? false) &&
                  !_isMatchWindowOpen(m) &&
                  m['predictionStatus'] != 'scheduled',
            )
            .toList();
    }

    if (matches.isEmpty) {
      String message;
      IconData icon;
      switch (filter) {
        case 'open':
          message = 'No matches currently open';
          icon = Icons.lock_open;
          break;
        case 'scheduled':
          message = 'No pending schedules';
          icon = Icons.calendar_today;
          break;
        case 'hidden':
          message = 'No hidden matches';
          icon = Icons.visibility_off;
          break;
        default:
          message = 'No upcoming matches';
          icon = Icons.sports_soccer;
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: Colors.grey[300]),
              const SizedBox(height: 16),
              Text(
                message,
                style: TextStyle(color: Colors.grey[600], fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    // Group matches by Gameweek
    final Map<String, List<dynamic>> groupedMatches = {};
    for (var match in matches) {
      final gw =
          match['week']?.toString() ??
          match['gameweek']?.toString() ??
          'Unknown';
      if (!groupedMatches.containsKey(gw)) {
        groupedMatches[gw] = [];
      }
      groupedMatches[gw]!.add(match);
    }

    // Sort Gameweeks numerically
    final sortedGWs = groupedMatches.keys.toList()
      ..sort((a, b) {
        final aNum = int.tryParse(a) ?? 0;
        final bNum = int.tryParse(b) ?? 0;
        return aNum.compareTo(bNum);
      });

    return CustomScrollView(
      slivers: [
        for (var gw in sortedGWs) ...[
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              color: Colors.grey[50],
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Gameweek $gw',
                      style: TextStyle(
                        color: AppTheme.accentColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Divider(color: Colors.grey[300])),
                ],
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final match = groupedMatches[gw]![index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: _buildMatchCard(context, controller, match),
              );
            }, childCount: groupedMatches[gw]!.length),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Widget _buildMatchCard(
    BuildContext context,
    AdminPredictionController controller,
    dynamic match,
  ) {
    final String homeTeam = match['homeTeamName'] ?? 'Home';
    final String awayTeam = match['awayTeamName'] ?? 'Away';
    final String dateStr = match['kickoff'] ?? match['matchDate'] ?? '';
    final String status = match['predictionStatus'] ?? 'auto_24h';
    final bool isHidden = match['isHidden'] ?? false;

    DateTime? kickoff;
    if (dateStr.isNotEmpty) {
      try {
        kickoff = DateTime.parse(dateStr).toLocal();
      } catch (_) {}
    }

    // Determine current "Open" state
    final bool isCurrentlyOpen = _isMatchWindowOpen(match);

    // Check if scheduled window has passed
    bool isScheduledPassed = false;
    if (status == 'scheduled') {
      try {
        final endVal = match['predictionClosingTime'];
        if (endVal != null) {
          DateTime? end;
          if (endVal is String) {
            end = DateTime.tryParse(endVal);
          } else if (endVal is Map) {
            final seconds = endVal['_seconds'] ?? endVal['seconds'];
            final nanoseconds =
                endVal['_nanoseconds'] ?? endVal['nanoseconds'] ?? 0;
            if (seconds != null) {
              end = DateTime.fromMillisecondsSinceEpoch(
                seconds * 1000 + (nanoseconds / 1000000).toInt(),
              );
            }
          }
          if (end != null && DateTime.now().isAfter(end.toLocal())) {
            isScheduledPassed = true;
          }
        }
      } catch (_) {}
    }

    final bool showAsClosed = status == 'forced_closed' || isScheduledPassed;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Team Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.sports_soccer,
                            size: 16,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$homeTeam vs $awayTeam',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            kickoff != null
                                ? DateFormat(
                                    'EEE, MMM d • HH:mm',
                                  ).format(kickoff)
                                : 'TBD',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Prediction Mode Badge (Shows HIDDEN if matches is hidden, else shows mode)
                      isHidden
                          ? _buildStatusBadge('hidden')
                          : _buildStatusBadge(status),
                    ],
                  ),
                ),

                // OPEN / CLOSED Indicator (Shows HIDDEN if match is hidden)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isHidden
                        ? Colors.grey.withOpacity(0.1)
                        : (isCurrentlyOpen
                              ? Colors.green.withOpacity(0.1)
                              : (showAsClosed
                                    ? Colors.red.withOpacity(0.1)
                                    : Colors.orange.withOpacity(0.1))),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isHidden
                          ? Colors.grey.withOpacity(0.3)
                          : (isCurrentlyOpen
                                ? Colors.green.withOpacity(0.3)
                                : (showAsClosed
                                      ? Colors.red.withOpacity(0.3)
                                      : Colors.orange.withOpacity(0.3))),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isHidden
                              ? Colors.grey
                              : (isCurrentlyOpen
                                    ? Colors.green
                                    : (showAsClosed
                                          ? Colors.red
                                          : Colors.orange)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isHidden
                            ? 'HIDDEN'
                            : (showAsClosed
                                  ? 'CLOSED'
                                  : (isCurrentlyOpen ? 'OPEN' : 'NOT OPEN')),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isHidden
                              ? Colors.grey[700]
                              : (isCurrentlyOpen
                                    ? Colors.green[700]
                                    : (showAsClosed
                                          ? Colors.red[700]
                                          : Colors.orange[700])),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),
                _buildMatchActionMenu(context, controller, match),
              ],
            ),
          ),

          // Status Strip (Only show for scheduled matches)
          if (status == 'scheduled')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(top: BorderSide(color: Colors.grey[100]!)),
              ),
              child: Row(
                children: [Expanded(child: _buildScheduleInfo(match))],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String text;
    IconData icon;

    switch (status) {
      case 'forced_open':
        color = Colors.green;
        text = 'OPENED';
        icon = Icons.lock_open;
        break;
      case 'forced_closed':
        color = Colors.red;
        text = 'CLOSED';
        icon = Icons.lock;
        break;
      case 'scheduled':
        color = Colors.orange;
        text = 'SCHEDULED';
        icon = Icons.calendar_today;
        break;
      case 'hidden':
        color = Colors.grey;
        text = 'HIDDEN';
        icon = Icons.visibility_off;
        break;
      case 'auto_24h':
      default:
        color = Colors.blue;
        text = 'AUTO (OPENS 24 HOURS TO MATCH KICKOFF)';
        icon = Icons.auto_mode;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleInfo(dynamic match) {
    final startVal = match['predictionOpeningTime'];
    final endVal = match['predictionClosingTime'];

    if (startVal == null || endVal == null) return const SizedBox();

    DateTime? parseVal(dynamic val) {
      if (val == null) return null;
      if (val is String) return DateTime.tryParse(val);
      if (val is Map && val.containsKey('_seconds')) {
        return DateTime.fromMillisecondsSinceEpoch(val['_seconds'] * 1000);
      }
      return null;
    }

    try {
      final start = parseVal(startVal);
      final end = parseVal(endVal);

      if (start == null || end == null) return const SizedBox();

      final format = DateFormat('MMM d, HH:mm');

      return Row(
        children: [
          Icon(Icons.history_toggle_off, size: 12, color: Colors.grey[600]),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              '${format.format(start.toLocal())} → ${format.format(end.toLocal())}',
              style: TextStyle(fontSize: 11, color: Colors.grey[700]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    } catch (_) {
      return const SizedBox();
    }
  }

  bool _isMatchWindowOpen(dynamic match) {
    final String status = match['predictionStatus'] ?? 'auto_24h';
    final now = DateTime.now();

    if (status == 'forced_open') return true;
    if (status == 'forced_closed') return false;

    if (status == 'scheduled') {
      try {
        DateTime? parseVal(dynamic val) {
          if (val == null) return null;
          if (val is String) return DateTime.tryParse(val);
          if (val is Map && val.containsKey('_seconds')) {
            return DateTime.fromMillisecondsSinceEpoch(val['_seconds'] * 1000);
          }
          return null;
        }

        final start = parseVal(match['predictionOpeningTime']);
        final end = parseVal(match['predictionClosingTime']);

        if (start == null || end == null) return false;

        return now.isAfter(start.toLocal()) && now.isBefore(end.toLocal());
      } catch (_) {
        return false;
      }
    }

    // Default auto_24h logic (Sync with backend)
    try {
      final kickoffStr = match['kickoff'] ?? match['matchDate'] ?? '';
      if (kickoffStr.isEmpty) return false;
      final kickoff = DateTime.parse(kickoffStr).toLocal();
      final hoursUntil = kickoff.difference(now).inHours;
      return hoursUntil <= 24 && hoursUntil > 0;
    } catch (_) {
      return false;
    }
  }

  Widget _buildMatchActionMenu(
    BuildContext context,
    AdminPredictionController controller,
    dynamic match,
  ) {
    final fixtureId = match['fixtureId']?.toString() ?? '';
    final isHidden = match['isHidden'] ?? false;
    final String currentStatus = match['predictionStatus'] ?? 'auto_24h';

    final bool isActuallyOpen = _isMatchWindowOpen(match);
    final bool canHide = !isActuallyOpen && currentStatus != 'scheduled';
    final bool canChangeStatus = !isHidden;

    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        if (value == 'toggle_visibility') {
          if (!canHide && !isHidden) {
            ToastService.showError(
              'Cannot hide a match while it is OPEN or SCHEDULED.',
            );
            return;
          }
          controller.updateMatchSettings(
            matchId: fixtureId,
            isHidden: !isHidden,
          );
        } else if (value == 'auto_24h') {
          if (!canChangeStatus) {
            ToastService.showError(
              'Show the match first to change its status.',
            );
            return;
          }
          controller.updateMatchSettings(
            matchId: fixtureId,
            status: 'auto_24h',
          );
        } else if (value == 'forced_open') {
          if (!canChangeStatus) {
            ToastService.showError(
              'Show the match first to change its status.',
            );
            return;
          }
          controller.updateMatchSettings(
            matchId: fixtureId,
            status: 'forced_open',
          );
        } else if (value == 'forced_closed') {
          if (!canChangeStatus) {
            ToastService.showError(
              'Show the match first to change its status.',
            );
            return;
          }
          controller.updateMatchSettings(
            matchId: fixtureId,
            status: 'forced_closed',
          );
        } else if (value == 'scheduled') {
          if (!canChangeStatus) {
            ToastService.showError(
              'Show the match first to change its status.',
            );
            return;
          }
          _showMatchScheduleDialog(context, controller, match);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'toggle_visibility',
          enabled: isHidden || canHide,
          child: Opacity(
            opacity: (!isHidden && !canHide) ? 0.5 : 1.0,
            child: Row(
              children: [
                Icon(
                  isHidden ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                  color: isHidden ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 12),
                Text(isHidden ? 'Show Match' : 'Hide Match'),
              ],
            ),
          ),
        ),
        const PopupMenuDivider(),
        _buildPopupMenuItem(
          value: 'auto_24h',
          icon: Icons.auto_mode,
          text: 'Auto (24h Window)',
          isSelected: currentStatus == 'auto_24h',
          isEnabled: canChangeStatus,
        ),
        _buildPopupMenuItem(
          value: 'forced_open',
          icon: Icons.lock_open,
          text: 'Open Now',
          isSelected: currentStatus == 'forced_open',
          isEnabled: canChangeStatus,
        ),
        _buildPopupMenuItem(
          value: 'forced_closed',
          icon: Icons.lock,
          text: 'Close Now',
          isSelected: currentStatus == 'forced_closed',
          isEnabled: canChangeStatus,
        ),
        _buildPopupMenuItem(
          value: 'scheduled',
          icon: Icons.calendar_today,
          text: 'Schedule Window',
          isSelected: currentStatus == 'scheduled',
          isEnabled: canChangeStatus,
        ),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupMenuItem({
    required String value,
    required IconData icon,
    required String text,
    required bool isSelected,
    bool isEnabled = true,
  }) {
    return PopupMenuItem(
      value: value,
      enabled: isEnabled,
      child: Opacity(
        opacity: isEnabled ? 1.0 : 0.5,
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? AppTheme.accentColor : Colors.grey[600],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: isEnabled
                      ? (isSelected ? AppTheme.accentColor : Colors.black87)
                      : Colors.grey,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check, size: 16, color: AppTheme.accentColor),
          ],
        ),
      ),
    );
  }

  void _showMatchScheduleDialog(
    BuildContext context,
    AdminPredictionController controller,
    dynamic match,
  ) {
    final fixtureId = match['fixtureId']?.toString() ?? '';
    final now = DateTime.now();

    // Initial State
    DateTime openDate = match['predictionOpeningTime'] != null
        ? DateTime.parse(match['predictionOpeningTime'].toString()).toLocal()
        : now.add(const Duration(hours: 1));

    DateTime closeDate = match['predictionClosingTime'] != null
        ? DateTime.parse(match['predictionClosingTime'].toString()).toLocal()
        : now.add(const Duration(days: 1));

    final dateFormat = DateFormat('yyyy-MM-dd');
    final timeFormat = DateFormat('HH:mm');

    // Controllers for typing
    final openDateController = TextEditingController(
      text: dateFormat.format(openDate),
    );
    final openTimeController = TextEditingController(
      text: timeFormat.format(openDate),
    );
    final closeDateController = TextEditingController(
      text: dateFormat.format(closeDate),
    );
    final closeTimeController = TextEditingController(
      text: timeFormat.format(closeDate),
    );

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
            match['predictionStatus'] == 'scheduled'
                ? 'Edit Schedule'
                : 'Schedule Prediction Window',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'You can type directly into the fields or click the icons to pick.',
                ),
                const SizedBox(height: 24),

                // Opening Section
                _buildHybridField(
                  context,
                  label: 'Opening Window',
                  dateController: openDateController,
                  timeController: openTimeController,
                  onPickDate: () async {
                    final picked = await _pickDateOnly(context, openDate);
                    if (picked != null) {
                      setState(() {
                        openDate = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          openDate.hour,
                          openDate.minute,
                        );
                        openDateController.text = dateFormat.format(openDate);
                      });
                    }
                  },
                  onPickTime: () async {
                    final picked = await _pickTimeOnly(context, openDate);
                    if (picked != null) {
                      setState(() {
                        openDate = DateTime(
                          openDate.year,
                          openDate.month,
                          openDate.day,
                          picked.hour,
                          picked.minute,
                        );
                        openTimeController.text = timeFormat.format(openDate);
                      });
                    }
                  },
                ),

                const SizedBox(height: 24),

                // Closing Section
                _buildHybridField(
                  context,
                  label: 'Closing Window',
                  dateController: closeDateController,
                  timeController: closeTimeController,
                  onPickDate: () async {
                    final picked = await _pickDateOnly(context, closeDate);
                    if (picked != null) {
                      setState(() {
                        closeDate = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          closeDate.hour,
                          closeDate.minute,
                        );
                        closeDateController.text = dateFormat.format(closeDate);
                      });
                    }
                  },
                  onPickTime: () async {
                    final picked = await _pickTimeOnly(context, closeDate);
                    if (picked != null) {
                      setState(() {
                        closeDate = DateTime(
                          closeDate.year,
                          closeDate.month,
                          closeDate.day,
                          picked.hour,
                          picked.minute,
                        );
                        closeTimeController.text = timeFormat.format(closeDate);
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                try {
                  // Parse typed values
                  final finalOpen = _parseHybrid(
                    openDateController.text,
                    openTimeController.text,
                  );
                  final finalClose = _parseHybrid(
                    closeDateController.text,
                    closeTimeController.text,
                  );

                  if (finalClose.isBefore(finalOpen)) {
                    ToastService.showError(
                      'Closing time must be after opening time',
                    );
                    return;
                  }

                  if (finalClose.isBefore(DateTime.now())) {
                    ToastService.showError(
                      'Closing time cannot be in the past',
                    );
                    return;
                  }

                  Navigator.pop(context);
                  controller.updateMatchSettings(
                    matchId: fixtureId,
                    status: 'scheduled',
                    openingTime: finalOpen,
                    closingTime: finalClose,
                  );
                } catch (e) {
                  ToastService.showError(
                    'Invalid date or time format. Please use YYYY-MM-DD and HH:MM',
                  );
                }
              },
              child: const Text('Save Schedule'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHybridField(
    BuildContext context, {
    required String label,
    required TextEditingController dateController,
    required TextEditingController timeController,
    required VoidCallback onPickDate,
    required VoidCallback onPickTime,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: Colors.blueGrey,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Date Field
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: dateController,
                decoration: InputDecoration(
                  hintText: 'YYYY-MM-DD',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    onPressed: onPickDate,
                  ),
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                style: const TextStyle(fontSize: 14),
              ),
            ),
            const SizedBox(width: 8),
            // Time Field
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: timeController,
                decoration: InputDecoration(
                  hintText: 'HH:mm',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.access_time, size: 18),
                    onPressed: onPickTime,
                  ),
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ],
    );
  }

  DateTime _parseHybrid(String dateStr, String timeStr) {
    // Simple parsing logic
    final dateParts = dateStr.split('-');
    if (dateParts.length != 3) throw Exception('Invalid date');

    final year = int.parse(dateParts[0]);
    final month = int.parse(dateParts[1]);
    final day = int.parse(dateParts[2]);

    final timeParts = timeStr.split(':');
    if (timeParts.length != 2) throw Exception('Invalid time');

    final hour = int.parse(timeParts[0]);
    final minute = int.parse(timeParts[1]);

    return DateTime(year, month, day, hour, minute);
  }

  Future<DateTime?> _pickDateOnly(
    BuildContext context,
    DateTime initial,
  ) async {
    final now = DateTime.now();
    return await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now.subtract(
        const Duration(days: 365),
      ), // Allow viewing past matches but not scheduling past window
      lastDate: now.add(const Duration(days: 365)),
      initialEntryMode:
          DatePickerEntryMode.calendarOnly, // In visual mode, keep it simple
    );
  }

  Future<TimeOfDay?> _pickTimeOnly(
    BuildContext context,
    DateTime initial,
  ) async {
    return await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      initialEntryMode:
          TimePickerEntryMode.dialOnly, // In visual mode, keep it simple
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
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return maxHeight != oldDelegate.maxHeight ||
        minHeight != oldDelegate.minHeight ||
        child != oldDelegate.child;
  }
}

class _BracketConfigTab extends StatefulWidget {
  final AdminPredictionController controller;

  const _BracketConfigTab({required this.controller});

  @override
  State<_BracketConfigTab> createState() => _BracketConfigTabState();
}

class _BracketConfigTabState extends State<_BracketConfigTab> {
  late bool isOpen;
  late DateTime opensAt;
  late DateTime closesAt;

  final openDateController = TextEditingController();
  final openTimeController = TextEditingController();
  final closeDateController = TextEditingController();
  final closeTimeController = TextEditingController();

  final dateFormat = DateFormat('yyyy-MM-dd');
  final timeFormat = DateFormat('hh:mm a');

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  void _initializeData() {
    isOpen = widget.controller.bracketConfig['isPredictionOpen'] ?? false;

    DateTime now = DateTime.now();
    // Round to the hour for cleaner "o'clock" times
    DateTime nowRounded = DateTime(now.year, now.month, now.day, now.hour);

    final dynamic rawOpensAt = widget.controller.bracketConfig['windowOpensAt'];
    if (rawOpensAt != null && rawOpensAt is Timestamp) {
      opensAt = rawOpensAt.toDate().toLocal();
      // If it's in the past, reset to now (rounded)
      if (opensAt.isBefore(nowRounded)) {
        opensAt = nowRounded;
      }
    } else {
      opensAt = nowRounded;
    }

    final dynamic rawClosesAt =
        widget.controller.bracketConfig['windowClosesAt'];
    if (rawClosesAt != null && rawClosesAt is Timestamp) {
      closesAt = rawClosesAt.toDate().toLocal();
      // Ensure closing is at least 1 day after opening
      if (closesAt.isBefore(opensAt)) {
        closesAt = opensAt.add(const Duration(days: 1));
      }
    } else {
      closesAt = opensAt.add(const Duration(days: 1));
    }

    openDateController.text = dateFormat.format(opensAt);
    openTimeController.text = timeFormat.format(opensAt);
    closeDateController.text = dateFormat.format(closesAt);
    closeTimeController.text = timeFormat.format(closesAt);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Obx(() {
            if (widget.controller.isBracketConfigLoading.value) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(100.0),
                  child: CircularProgressIndicator(),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.grey[200]!),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.settings_outlined,
                              color: Colors.blueGrey,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'FIFA 2026 Configuration',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'FIFA 2026 Prediction Window',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: const Text(
                            'When active, users can submit and modify their FIFA 2026 bracket predictions.',
                          ),
                          value: isOpen,
                          activeColor: AppTheme.accentColor,
                          onChanged: (val) {
                            setState(() => isOpen = val);
                            // Auto-save if toggling OFF, otherwise wait for user to set times
                            if (!val) {
                              _saveConfig();
                            }
                          },
                        ),
                        if (isOpen) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Divider(),
                          ),
                          _buildHybridField(
                            context,
                            label: 'Opening Time',
                            dateController: openDateController,
                            timeController: openTimeController,
                            onPickDate: () async {
                              final picked = await _pickDateOnly(
                                context,
                                opensAt,
                              );
                              if (picked != null) {
                                setState(() {
                                  opensAt = DateTime(
                                    picked.year,
                                    picked.month,
                                    picked.day,
                                    opensAt.hour,
                                    opensAt.minute,
                                  );
                                  openDateController.text = dateFormat.format(
                                    opensAt,
                                  );
                                });
                              }
                            },
                            onPickTime: () async {
                              final picked = await _pickTimeOnly(
                                context,
                                opensAt,
                              );
                              if (picked != null) {
                                setState(() {
                                  opensAt = DateTime(
                                    opensAt.year,
                                    opensAt.month,
                                    opensAt.day,
                                    picked.hour,
                                    picked.minute,
                                  );
                                  openTimeController.text = timeFormat.format(
                                    opensAt,
                                  );
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 24),
                          _buildHybridField(
                            context,
                            label: 'Closing Time',
                            dateController: closeDateController,
                            timeController: closeTimeController,
                            onPickDate: () async {
                              final picked = await _pickDateOnly(
                                context,
                                closesAt,
                              );
                              if (picked != null) {
                                setState(() {
                                  closesAt = DateTime(
                                    picked.year,
                                    picked.month,
                                    picked.day,
                                    closesAt.hour,
                                    closesAt.minute,
                                  );
                                  closeDateController.text = dateFormat.format(
                                    closesAt,
                                  );
                                });
                              }
                            },
                            onPickTime: () async {
                              final picked = await _pickTimeOnly(
                                context,
                                closesAt,
                              );
                              if (picked != null) {
                                setState(() {
                                  closesAt = DateTime(
                                    closesAt.year,
                                    closesAt.month,
                                    closesAt.day,
                                    picked.hour,
                                    picked.minute,
                                  );
                                  closeTimeController.text = timeFormat.format(
                                    closesAt,
                                  );
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 40),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _saveConfig,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.accentColor,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Save Configuration',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (isOpen) ...[
                  const SizedBox(height: 24),
                  Card(
                    elevation: 0,
                    color: Colors.orange.withOpacity(0.05),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: Colors.orange.withOpacity(0.2)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.notification_important_outlined,
                                color: Colors.orange,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'User Notifications',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange[900],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'The prediction window is currently open. You can notify all users via push notification to encourage participation.',
                            style: TextStyle(color: Colors.black87),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: () async {
                              // Ensure config is actually saved as open in the database
                              // before trying to trigger the notification
                              final isCurrentlyOpen = widget.controller.bracketConfig['isPredictionOpen'] == true;
                              if (!isCurrentlyOpen) {
                                ToastService.showError(
                                  'Please Save your configuration as "Active" before sending notifications.',
                                );
                                return;
                              }
                              await widget.controller.notifyUsersBracketOpen();
                            },
                            icon: const Icon(Icons.send_rounded),
                            label: const Text('Send Notifications Now'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          }),
        ),
      ),
    );
  }

  Future<void> _saveConfig() async {
    try {
      final finalOpen = _parseHybrid(
        openDateController.text,
        openTimeController.text,
      );
      final finalClose = _parseHybrid(
        closeDateController.text,
        closeTimeController.text,
      );

      if (finalClose.isBefore(finalOpen)) {
        ToastService.showError('Closing time must be after opening time');
        return;
      }

      if (isOpen && finalClose.isBefore(DateTime.now())) {
        ToastService.showError('Closing time cannot be in the past');
        return;
      }

      await widget.controller.saveBracketConfig(
        isOpen: isOpen,
        opensAt: finalOpen,
        closesAt: finalClose,
      );
    } catch (e) {
      if (e is FormatException) {
        ToastService.showError(
          'Numbers only in date/time fields. Format: YYYY-MM-DD and HH:MM AM/PM',
        );
      } else {
        ToastService.showError(
          'Please ensure all date and time fields are filled correctly.',
        );
      }
    }
  }
}

Widget _buildHybridField(
  BuildContext context, {
  required String label,
  required TextEditingController dateController,
  required TextEditingController timeController,
  required VoidCallback onPickDate,
  required VoidCallback onPickTime,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: Colors.blueGrey,
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          // Date Field
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: dateController,
              decoration: InputDecoration(
                hintText: 'YYYY-MM-DD',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.calendar_today, size: 18),
                  onPressed: onPickDate,
                ),
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              style: const TextStyle(fontSize: 14),
            ),
          ),
          const SizedBox(width: 8),
          // Time Field
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: timeController,
              decoration: InputDecoration(
                hintText: '12:00 PM',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.access_time, size: 18),
                  onPressed: onPickTime,
                ),
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    ],
  );
}

DateTime _parseHybrid(String dateStr, String timeStr) {
  final dateParts = dateStr.split('-');
  if (dateParts.length != 3) throw Exception('Invalid date format');

  final year = int.parse(dateParts[0]);
  final month = int.parse(dateParts[1]);
  final day = int.parse(dateParts[2]);

  // Use the existing timeFormat to parse AM/PM strings
  final timeFormat = DateFormat('hh:mm a');
  final parsedTime = timeFormat.parse(timeStr.trim());

  return DateTime(year, month, day, parsedTime.hour, parsedTime.minute);
}

Future<DateTime?> _pickDateOnly(BuildContext context, DateTime initial) async {
  final now = DateTime.now();
  return await showDatePicker(
    context: context,
    initialDate: initial.isBefore(now) ? now : initial,
    firstDate: now.subtract(const Duration(days: 365)),
    lastDate: now.add(const Duration(days: 365)),
    initialEntryMode: DatePickerEntryMode.calendarOnly,
  );
}

Future<TimeOfDay?> _pickTimeOnly(BuildContext context, DateTime initial) async {
  return await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
    initialEntryMode: TimePickerEntryMode.dialOnly,
  );
}
