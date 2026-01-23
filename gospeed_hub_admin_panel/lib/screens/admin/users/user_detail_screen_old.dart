import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../controllers/admin/user_detail_controller.dart';
import '../../../theme/theme.dart';
import '../../../services/toast_service.dart';

/// User detail screen showing comprehensive user information
/// Uses single scrollable page with section-based cards
class UserDetailScreen extends StatelessWidget {
  final String userId;
  final bool isAdminUser;
  final Map<String, dynamic>? initialUserData;

  const UserDetailScreen({
    Key? key,
    required this.userId,
    this.isAdminUser = false,
    this.initialUserData,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Initialize controller
    final controller = Get.put(
      UserDetailController(
        userId: userId,
        isAdminUser: isAdminUser,
      ),
      tag: userId,
    );

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Obx(() {
        if (controller.isLoadingUser.value && controller.userData.value == null) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.errorMessage.value.isNotEmpty && controller.userData.value == null) {
          return _buildErrorView(context, controller);
        }

        return CustomScrollView(
          slivers: [
            _buildSliverAppBar(context, controller),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Profile Header Section
                    _buildProfileHeader(context, controller),
                    const SizedBox(height: 24),
                    
                    // Account Information Card
                    _buildAccountInfoCard(context, controller),
                    const SizedBox(height: 16),
                    
                    // Points Summary Card
                    if (controller.pointsData.value != null)
                      _buildPointsCard(context, controller),
                    if (controller.pointsData.value != null)
                      const SizedBox(height: 16),
                    
                    // Teams Information Card
                    _buildTeamsCard(context, controller),
                    const SizedBox(height: 16),
                    
                    // Referral Information Card
                    if (controller.referralData.value != null)
                      _buildReferralCard(context, controller),
                    if (controller.referralData.value != null)
                      const SizedBox(height: 16),
                    
                    // Activity & Transactions Card
                    _buildActivityCard(context, controller),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildErrorView(BuildContext context, UserDetailController controller) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('User Details'),
        backgroundColor: AppTheme.primaryColor,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Error loading user details',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                controller.errorMessage.value,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => controller.refresh(),
                child: const Text('Retry'),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Get.back(),
                child: const Text('Go Back'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context, UserDetailController controller) {
    final userData = controller.userData.value;
    final displayName = controller.getDisplayName();
    final photoURL = userData?['photoURL'] as String?;

    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: AppTheme.primaryColor,
      iconTheme: const IconThemeData(color: Colors.white),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: () => controller.refresh(),
          tooltip: 'Refresh',
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          onSelected: (value) => _handleAction(context, controller, value),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'suspend',
              child: Row(
                children: [
                  Icon(Icons.pause_circle_outline, color: Colors.orange),
                  SizedBox(width: 8),
                  Text('Suspend User'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'ban',
              child: Row(
                children: [
                  Icon(Icons.block, color: Colors.red),
                  SizedBox(width: 8),
                  Text('Ban User'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'adjust_points',
              child: Row(
                children: [
                  Icon(Icons.edit, color: Colors.blue),
                  SizedBox(width: 8),
                  Text('Adjust Points'),
                ],
              ),
            ),
          ],
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          displayName,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            shadows: [
              Shadow(
                offset: Offset(0, 1),
                blurRadius: 3,
                color: Colors.black54,
              ),
            ],
          ),
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppTheme.primaryColor,
                AppTheme.primaryColor.withOpacity(0.8),
              ],
            ),
          ),
          child: Center(
            child: CircleAvatar(
              radius: 50,
              backgroundColor: Colors.white.withOpacity(0.9),
              backgroundImage: photoURL != null && photoURL.isNotEmpty
                  ? NetworkImage(photoURL)
                  : null,
              child: photoURL == null || photoURL.isEmpty
                  ? Text(
                      displayName.substring(0, 1).toUpperCase(),
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, UserDetailController controller) {
    final userData = controller.userData.value;
    if (userData == null) return const SizedBox.shrink();

    final email = controller.getEmail();
    final isOnline = controller.isOnline;
    final createdAt = _parseTimestamp(userData['createdAt']);
    final lastLoginAt = _parseTimestamp(userData['lastLoginAt'] ?? userData['lastSeen']);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              controller.getDisplayName(),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (isOnline)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  CircleAvatar(
                                    radius: 4,
                                    backgroundColor: Colors.green,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Online',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.email, size: 16, color: Colors.grey[600]),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              email,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[700],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 16),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: email));
                              ToastService.showSuccess('Email copied to clipboard');
                            },
                            tooltip: 'Copy email',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    'User ID',
                    userId,
                    Icons.person_outline,
                    onCopy: () {
                      Clipboard.setData(ClipboardData(text: userId));
                      ToastService.showSuccess('User ID copied to clipboard');
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildInfoItem(
                    'Account Created',
                    createdAt != null
                        ? DateFormat('MMM d, y').format(createdAt)
                        : 'Unknown',
                    Icons.calendar_today,
                  ),
                ),
              ],
            ),
            if (lastLoginAt != null) ...[
              const SizedBox(height: 12),
              _buildInfoItem(
                'Last Login',
                DateFormat('MMM d, y • h:mm a').format(lastLoginAt),
                Icons.access_time,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value, IconData icon, {VoidCallback? onCopy}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (onCopy != null)
                    IconButton(
                      icon: const Icon(Icons.copy, size: 14),
                      onPressed: onCopy,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAccountInfoCard(BuildContext context, UserDetailController controller) {
    final userData = controller.userData.value;
    if (userData == null) return const SizedBox.shrink();

    final isAdmin = userData['isAdmin'] == true;
    final role = userData['role'] as String?;
    final permissions = userData['permissions'] as List?;
    final isActive = controller.isActive;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Account Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow('User Type', isAdmin ? 'Admin' : 'Normal User'),
            if (isAdmin) ...[
              const SizedBox(height: 12),
              _buildDetailRow('Role', role ?? 'Admin'),
              if (permissions != null && permissions.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildDetailRow(
                  'Permissions',
                  permissions.join(', '),
                ),
              ],
            ],
            const SizedBox(height: 12),
            _buildDetailRow(
              'Account Status',
              isActive ? 'Active' : 'Inactive',
              valueColor: isActive ? Colors.green : Colors.red,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPointsCard(BuildContext context, UserDetailController controller) {
    final pointsData = controller.pointsData.value;
    if (pointsData == null) return const SizedBox.shrink();

    final seasonalPoints = controller.seasonalPoints;
    final seasonalRank = controller.seasonalRank;
    final currentGameweekPoints = controller.currentGameweekPoints;
    final currentGameweekRank = controller.currentGameweekRank;
    final currentGameweek = controller.currentGameweek.value;
    final breakdown = pointsData['pointsBreakdown'] as Map<String, dynamic>? ?? {};
    final weeklyPerformance = controller.weeklyPerformance;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Points & Performance',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            // Seasonal Stats
            Row(
              children: [
                Expanded(
                  child: _buildStatBox(
                    'Seasonal Points',
                    seasonalPoints.toString(),
                    Icons.stars,
                    Colors.amber,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatBox(
                    'Seasonal Rank',
                    seasonalRank > 0 ? '#$seasonalRank' : 'N/A',
                    Icons.leaderboard,
                    Colors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Current Gameweek Stats
            if (currentGameweek > 0) ...[
              Row(
                children: [
                  Expanded(
                    child: _buildStatBox(
                      'Week $currentGameweek Points',
                      currentGameweekPoints.toString(),
                      Icons.trending_up,
                      Colors.green,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatBox(
                      'Week $currentGameweek Rank',
                      currentGameweekRank > 0 ? '#$currentGameweekRank' : 'N/A',
                      Icons.emoji_events,
                      Colors.orange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            // Points Trends Chart
            if (weeklyPerformance.isNotEmpty) ...[
              const Text(
                'Points Accumulation Trend',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _buildPointsTrendChart(context, weeklyPerformance),
              const SizedBox(height: 20),
            ],
            // Points Breakdown
            if (breakdown.isNotEmpty) ...[
              const Text(
                'Points Breakdown',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              ...breakdown.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatBreakdownKey(entry.key),
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                      Text(
                        entry.value.toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ],
          ],
        ),
      ),
    );
  }
  
  Widget _buildPointsTrendChart(BuildContext context, List<Map<String, dynamic>> weeklyPerformance) {
    // Import fl_chart if not already imported
    try {
      return _buildLineChart(context, weeklyPerformance);
    } catch (e) {
      // Fallback if fl_chart is not available
      return Container(
        height: 200,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Center(
          child: Text(
            'Chart data available: ${weeklyPerformance.length} gameweeks',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
      );
    }
  }
  
  Widget _buildLineChart(BuildContext context, List<Map<String, dynamic>> weeklyPerformance) {
    // Dynamic import check for fl_chart
    try {
      // This will be replaced with actual fl_chart implementation
      return Container(
        height: 300,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[300]!),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              'Points Accumulation Over Time',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[900],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _buildSimpleLineChart(weeklyPerformance),
            ),
          ],
        ),
      );
    } catch (e) {
      return Container(
        height: 200,
        child: Center(
          child: Text('Chart unavailable: $e'),
        ),
      );
    }
  }
  
  Widget _buildSimpleLineChart(List<Map<String, dynamic>> weeklyPerformance) {
    if (weeklyPerformance.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.timeline, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No Performance Data Available',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Performance data will appear here once gameweek scores are available',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    
    // Calculate max points for Y-axis scaling
    final points = weeklyPerformance.map((w) => w['points'] as int? ?? 0).toList();
    final maxPoints = points.isEmpty ? 100 : points.reduce((a, b) => a > b ? a : b);
    
    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxPoints > 0 ? (maxPoints / 5).ceil().toDouble() : 20,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey[200]!,
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  '${value.toInt()}',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: Colors.grey[600],
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 20,
              getTitlesWidget: (value, meta) {
                if (value.toInt() >= 1 && value.toInt() <= weeklyPerformance.length) {
                  return Text(
                    'GW${value.toInt()}',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: Colors.grey[600],
                    ),
                  );
                }
                return const Text('');
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: Colors.grey[300]!),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: weeklyPerformance.asMap().entries.map((entry) {
              final index = entry.key;
              final points = entry.value['points'] as int? ?? 0;
              return FlSpot(index.toDouble() + 1, points.toDouble());
            }).toList(),
            isCurved: true,
            color: AppTheme.accentColor,
            barWidth: 3,
            dotData: FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.accentColor.withOpacity(0.1),
            ),
          ),
        ],
        minY: 0,
        maxY: maxPoints * 1.1, // Add 10% buffer above max value
      ),
    );
  }

  Widget _buildStatBox(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTeamsCard(BuildContext context, UserDetailController controller) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Teams',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (controller.isLoadingTeams.value)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Text(
                    '${controller.teamsCount} team${controller.teamsCount != 1 ? 's' : ''}',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (controller.isLoadingTeams.value)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (controller.teams.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'No teams found',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
              )
            else
              ...controller.teams.take(5).map((team) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.group, color: AppTheme.primaryColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                team['teamName'] ?? 'Unnamed Team',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (team['formation'] != null)
                                Text(
                                  'Formation: ${team['formation']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildReferralCard(BuildContext context, UserDetailController controller) {
    final referralData = controller.referralData.value;
    if (referralData == null) return const SizedBox.shrink();

    final totalReferrals = referralData['totalReferrals'] ?? 0;
    final inviteCode = referralData['inviteCode'] as String?;
    final referralLevel = referralData['referralLevel'] ?? 0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Referral Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow('Total Referrals', totalReferrals.toString()),
            if (inviteCode != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildDetailRow('Referral Code', inviteCode),
                  ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: inviteCode));
                        ToastService.showSuccess('Referral code copied');
                      },
                      tooltip: 'Copy code',
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints(),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            _buildDetailRow('Referral Level', referralLevel.toString()),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityCard(BuildContext context, UserDetailController controller) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Recent Activity',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            if (controller.isLoadingActivity.value)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (controller.transactions.isEmpty && controller.activityLogs.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'No recent activity',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
              )
            else ...[
              if (controller.transactions.isNotEmpty) ...[
                Text(
                  'Recent Transactions',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
                const SizedBox(height: 12),
                ...controller.transactions.take(5).map((transaction) {
                  final points = transaction['points'] ?? 0;
                  final source = transaction['source'] ?? 'unknown';
                  final createdAt = _parseTimestamp(transaction['createdAt']);
                  
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(
                          points >= 0 ? Icons.add_circle : Icons.remove_circle,
                          color: points >= 0 ? Colors.green : Colors.red,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _formatBreakdownKey(source),
                                style: const TextStyle(fontWeight: FontWeight.w500),
                              ),
                              if (createdAt != null)
                                Text(
                                  DateFormat('MMM d, y • h:mm a').format(createdAt),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '${points >= 0 ? '+' : ''}$points',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: points >= 0 ? Colors.green : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[700],
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  void _handleAction(BuildContext context, UserDetailController controller, String action) {
    switch (action) {
      case 'suspend':
        _showSuspendDialog(context, controller);
        break;
      case 'ban':
        _showBanDialog(context, controller);
        break;
      case 'adjust_points':
        _showAdjustPointsDialog(context, controller);
        break;
    }
  }

  void _showSuspendDialog(BuildContext context, UserDetailController controller) {
    final reasonController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Suspend User'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Are you sure you want to suspend ${controller.getDisplayName()}?'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (required)',
                hintText: 'Enter reason for suspension',
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (reasonController.text.trim().isEmpty) {
                ToastService.showError('Please enter a reason');
                return;
              }
              Navigator.of(ctx).pop();
              await controller.suspendUser(reasonController.text.trim());
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Suspend'),
          ),
        ],
      ),
    );
  }

  void _showBanDialog(BuildContext context, UserDetailController controller) {
    final reasonController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ban User'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Are you sure you want to permanently ban ${controller.getDisplayName()}?',
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (required)',
                hintText: 'Enter reason for ban',
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (reasonController.text.trim().isEmpty) {
                ToastService.showError('Please enter a reason');
                return;
              }
              Navigator.of(ctx).pop();
              await controller.banUser(reasonController.text.trim());
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Ban'),
          ),
        ],
      ),
    );
  }

  void _showAdjustPointsDialog(BuildContext context, UserDetailController controller) {
    final pointsController = TextEditingController();
    final reasonController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adjust Points'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pointsController,
              decoration: const InputDecoration(
                labelText: 'Points',
                hintText: 'Enter points (positive or negative)',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (required)',
                hintText: 'Enter reason for adjustment',
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final points = int.tryParse(pointsController.text.trim());
              if (points == null) {
                ToastService.showError('Please enter a valid number');
                return;
              }
              if (reasonController.text.trim().isEmpty) {
                ToastService.showError('Please enter a reason');
                return;
              }
              Navigator.of(ctx).pop();
              await controller.adjustPoints(points, reasonController.text.trim());
            },
            child: const Text('Adjust'),
          ),
        ],
      ),
    );
  }

  DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {}
    }
    return null;
  }

  String _formatBreakdownKey(String key) {
    // Convert camelCase or snake_case to readable format
    return key
        .replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match.group(1)}')
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isEmpty
            ? ''
            : word[0].toUpperCase() + word.substring(1).toLowerCase())
        .join(' ')
        .trim();
  }
}

