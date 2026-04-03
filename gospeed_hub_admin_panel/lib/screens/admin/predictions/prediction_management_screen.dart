import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../controllers/admin/admin_prediction_controller.dart';

class PredictionManagementScreen extends StatelessWidget {
  const PredictionManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(AdminPredictionController());

    return Container(
      color: Colors.grey[50],
      child: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          children: [
            _buildHeader(context, controller),
            Expanded(
              child: SingleChildScrollView(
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
                    _buildMatchList(context, controller),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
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
                    value: 'scheduled',
                    label: Text('Auto'),
                    icon: Icon(Icons.auto_mode),
                  ),
                  ButtonSegment(
                    value: 'forced_open',
                    label: Text('Open'),
                    icon: Icon(Icons.lock_open),
                  ),
                  ButtonSegment(
                    value: 'forced_closed',
                    label: Text('Closed'),
                    icon: Icon(Icons.lock),
                  ),
                ],
                selected: {controller.predictionStatus.value},
                onSelectionChanged: (Set<String> newSelection) {
                  final String selectedStatus = newSelection.first;
                  if (selectedStatus != 'scheduled') {
                    _showReasonDialog(context, controller, selectedStatus);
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
          Obx(() => controller.predictionStatus.value == 'forced_open'
              ? Column(
                  children: [
                    const Divider(height: 32),
                    Row(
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
                    ),
                  ],
                )
              : const SizedBox.shrink()),
        ],
      ),
    );
  }

  Widget _buildMatchList(
    BuildContext context,
    AdminPredictionController controller,
  ) {
    if (controller.upcomingMatches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48.0),
          child: Column(
            children: [
              Icon(Icons.event_busy, size: 48, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'No upcoming matches found',
                style: TextStyle(color: Colors.grey[600], fontSize: 16),
              ),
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
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: Responsive.isDesktop(context)
            ? 3
            : (Responsive.isTablet(context) ? 2 : 1),
        childAspectRatio: 2.2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: controller.upcomingMatches.length,
      itemBuilder: (context, index) {
        final match = controller.upcomingMatches[index];
        return _buildMatchCard(context, controller, match);
      },
    );
  }

  Widget _buildMatchCard(
    BuildContext context,
    AdminPredictionController controller,
    dynamic match,
  ) {
    final fixtureId = match['fixtureId']?.toString() ?? '';
    final isHidden = match['isHidden'] ?? false;
    
    // Extract clean team names, handling cases where the team might be an object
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isHidden ? Colors.red.withOpacity(0.3) : Colors.grey[200]!,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'GW $gameweek',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
              ),
              Row(
                children: [
                  const Text('Hidden', style: TextStyle(fontSize: 12)),
                  Transform.scale(
                    scale: 0.7,
                    child: Switch.adaptive(
                      value: isHidden,
                      onChanged: (value) =>
                          controller.toggleMatchVisibility(fixtureId, value),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$homeTeam vs $awayTeam',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            dateDisplay,
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      ),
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
}
