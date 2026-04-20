import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../controllers/admin/user_detail_controller.dart';
import '../../../controllers/admin/users_management_controller.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/date_range_filter_service.dart';
import '../../../services/toast_service.dart';

/// Inline user detail view for admin panel
/// Shows user details within the admin panel, not as a separate screen
class UserDetailView extends StatelessWidget {
  final String userId;
  final bool isAdminUser;
  final Map<String, dynamic>? initialUserData;
  final VoidCallback onBack;

  const UserDetailView({
    Key? key,
    required this.userId,
    this.isAdminUser = false,
    this.initialUserData,
    required this.onBack,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Initialize controller
    final controller = Get.put(
      UserDetailController(userId: userId, isAdminUser: isAdminUser),
      tag: userId,
    );

    return Container(
      color: Colors.grey[50],
      child: Obx(() {
        if (controller.isLoadingUser.value &&
            controller.userData.value == null) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.errorMessage.value.isNotEmpty &&
            controller.userData.value == null) {
          return _buildErrorView(context, controller);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Back button and header
              _buildHeader(context, controller),
              const SizedBox(height: 24),

              // Profile Header Section
              _buildProfileHeader(context, controller),
              const SizedBox(height: 16),

              // Account Information Card
              _buildAccountInfoCard(context, controller),
              const SizedBox(height: 16),

              // User Activity Metrics Card (moved right after account info)
              _buildAnalyticsCard(context, controller),
              const SizedBox(height: 16),

              // Points Summary Card
              if (controller.pointsData.value != null)
                _buildPointsCard(context, controller),
              if (controller.pointsData.value != null)
                const SizedBox(height: 16),

              // Teams Information Card (only for non-admin users)
              if (!isAdminUser) ...[
                _buildTeamsCard(context, controller),
                const SizedBox(height: 16),
              ],

              // Referral Information Card (only for non-admin users)
              if (!isAdminUser) ...[
                _buildReferralCard(context, controller),
                const SizedBox(height: 16),
              ],

              // Activity & Transactions Card (commented out - can be added later when needed)
              // _buildActivityCard(context, controller),
              // const SizedBox(height: 24),
              const SizedBox(height: 24),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildHeader(BuildContext context, UserDetailController controller) {
    final displayName = controller.getDisplayName();

    return Row(
      children: [
        IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.grey[900]),
          onPressed: onBack,
          tooltip: 'Back to users list',
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            displayName,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey[900],
            ),
          ),
        ),
        Obx(() {
          if (!controller.canManageUser) return const SizedBox.shrink();
          
          return PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) => _handleAction(context, controller, value),
            itemBuilder: (context) {
              final isAdmin = controller.userData.value?['isAdmin'] == true;
              final isSuspended = controller.isSuspended;
              final isBanned = controller.isBanned;
              
              final items = <PopupMenuItem<String>>[];

              // Only show "Invite as Admin" for non-admin users
              if (!isAdmin && !isAdminUser) {
                items.add(
                  const PopupMenuItem(
                    value: 'invite_admin',
                    child: Row(
                      children: [
                        Icon(Icons.person_add, color: Colors.blue),
                        SizedBox(width: 8),
                        Text('Invite as Admin'),
                      ],
                    ),
                  ),
                );
              }

              if (isBanned) {
                items.add(
                  const PopupMenuItem(
                    value: 'unban',
                    child: Row(
                      children: [
                        Icon(Icons.lock_open, color: Colors.green),
                        SizedBox(width: 8),
                        Text('Unblock User'),
                      ],
                    ),
                  ),
                );
              } else if (isSuspended) {
                items.addAll([
                  const PopupMenuItem(
                    value: 'unsuspend',
                    child: Row(
                      children: [
                        Icon(Icons.play_circle_outline, color: Colors.green),
                        SizedBox(width: 8),
                        Text('Unsuspend User'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'ban',
                    child: Row(
                      children: [
                        Icon(Icons.block, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Block User'),
                      ],
                    ),
                  ),
                ]);
              } else {
                items.addAll([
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
                        Text('Block User'),
                      ],
                    ),
                  ),
                ]);
              }

              return items;
            },
          );
        }),
      ],
    );
  }

  Widget _buildErrorView(
    BuildContext context,
    UserDetailController controller,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'Error loading user details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              controller.errorMessage.value,
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => controller.refresh(),
              child: const Text('Retry'),
            ),
            const SizedBox(height: 16),
            TextButton(onPressed: onBack, child: const Text('Go Back')),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(
    BuildContext context,
    UserDetailController controller,
  ) {
    final userData = controller.userData.value;
    if (userData == null) return const SizedBox.shrink();

    final email = controller.getEmail();
    final isOnline = controller.isOnline;
    final photoURL = userData['photoURL'] as String?;
    final createdAt = _parseTimestamp(userData['createdAt']);
    final lastLoginAt = _parseTimestamp(
      userData['lastLoginAt'] ?? userData['lastSeen'],
    );

    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile picture
            CircleAvatar(
              radius: 40,
              backgroundColor: Colors.grey[200],
              backgroundImage: photoURL != null && photoURL.isNotEmpty
                  ? NetworkImage(photoURL)
                  : null,
              child: photoURL == null || photoURL.isEmpty
                  ? Text(
                      controller.getDisplayName().substring(0, 1).toUpperCase(),
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[700],
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 20),
            // Name and info row aligned to the right of profile picture
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          controller.getDisplayName(),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[900],
                          ),
                        ),
                      ),
                      if (isOnline)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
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
                  const SizedBox(height: 12),
                  // Email, Account Created, Last Login in one row
                  Row(
                    children: [
                      // Email
                      Expanded(
                        child: _buildCompactInfoItem(
                          'Email',
                          email,
                          Icons.email,
                          onCopy: () {
                            Clipboard.setData(ClipboardData(text: email));
                            ToastService.showSuccess(
                              'Email copied to clipboard',
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Account Created
                      Expanded(
                        child: _buildCompactInfoItem(
                          'Account Created',
                          createdAt != null
                              ? DateFormat('MMM d, y').format(createdAt)
                              : 'Unknown',
                          Icons.calendar_today,
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Last Login
                      Expanded(
                        child: _buildCompactInfoItem(
                          'Last Login',
                          lastLoginAt != null
                              ? DateFormat(
                                  'MMM d, y • h:mm a',
                                ).format(lastLoginAt)
                              : 'Never',
                          Icons.access_time,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(
    String label,
    String value,
    IconData icon, {
    VoidCallback? onCopy,
  }) {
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
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[900],
                      ),
                    ),
                  ),
                  if (onCopy != null)
                    IconButton(
                      icon: const Icon(Icons.copy, size: 14),
                      onPressed: onCopy,
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints(),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactInfoItem(
    String label,
    String value,
    IconData icon, {
    VoidCallback? onCopy,
    Color? valueColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: Colors.grey[600]),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[600],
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
                tooltip: 'Copy',
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: valueColor ?? Colors.grey[900],
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildAccountInfoCard(
    BuildContext context,
    UserDetailController controller,
  ) {
    final userData = controller.userData.value;
    if (userData == null) return const SizedBox.shrink();

    final isAdmin = userData['isAdmin'] == true;
    final role = userData['role'] as String?;
    final permissions = userData['permissions'] as List?;
    final isActive = controller.isActive;

    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Account Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[900],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                // User Type
                Expanded(
                  child: _buildCompactInfoItem(
                    'User Type',
                    isAdmin ? 'Admin' : 'Normal User',
                    Icons.person,
                  ),
                ),
                if (isAdmin) ...[
                  const SizedBox(width: 16),
                  // Role
                  Expanded(
                    child: _buildCompactInfoItem(
                      'Role',
                      role ?? 'Admin',
                      Icons.badge,
                    ),
                  ),
                ],
                const SizedBox(width: 16),
                // Account Status
                Expanded(
                  child: Obx(() {
                    String statusText = 'Active';
                    Color statusColor = Colors.green;
                    IconData statusIcon = Icons.check_circle;

                    if (controller.isBanned) {
                      statusText = 'Blocked';
                      statusColor = Colors.red;
                      statusIcon = Icons.block;
                    } else if (controller.isSuspended) {
                      final suspendedUntil = controller.userData.value?['suspendedUntil'];
                      if (suspendedUntil != null) {
                        final date = _parseTimestamp(suspendedUntil);
                        if (date != null) {
                          statusText = 'Suspended until ${DateFormat('MMM d, y').format(date)}';
                        } else {
                          statusText = 'Suspended';
                        }
                      } else {
                        statusText = 'Suspended';
                      }
                      statusColor = Colors.orange;
                      statusIcon = Icons.pause_circle_filled;
                    } else if (!isActive) {
                      statusText = 'Inactive';
                      statusColor = Colors.grey;
                      statusIcon = Icons.remove_circle;
                    }

                    return _buildCompactInfoItem(
                      'Account Status',
                      statusText,
                      statusIcon,
                      valueColor: statusColor,
                    );
                  }),
                ),
              ],
            ),
            if (isAdmin && permissions != null && permissions.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildCompactInfoItem(
                'Permissions',
                permissions.join(', '),
                Icons.security,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPointsCard(
    BuildContext context,
    UserDetailController controller,
  ) {
    final pointsData = controller.pointsData.value;
    if (pointsData == null) return const SizedBox.shrink();

    final seasonalPoints = controller.seasonalPoints;
    final seasonalRank = controller.seasonalRank;
    final currentGameweekPoints = controller.currentGameweekPoints;
    final currentGameweekRank = controller.currentGameweekRank;
    final currentGameweek = controller.currentGameweek.value;
    final breakdown =
        pointsData['pointsBreakdown'] as Map<String, dynamic>? ?? {};
    final weeklyPerformance = controller.weeklyPerformance;

    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Points & Performance',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[900],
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
            // Current Gameweek Stats
            if (currentGameweek > 0) ...[
              const SizedBox(height: 16),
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
            ],
            // Points Trends Chart
            if (weeklyPerformance.isNotEmpty) ...[
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Points Accumulation Trend',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[900],
                    ),
                  ),
                  _buildChartRangeFilter(context, controller),
                ],
              ),
              const SizedBox(height: 12),
              Obx(() => _buildPointsTrendChart(context, controller)),
              const SizedBox(height: 20),
            ],
            // Points Breakdown
            if (breakdown.isNotEmpty) ...[
              Text(
                'Points Breakdown',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[900],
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
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[900],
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

  Widget _buildStatBox(String label, String value, IconData icon, Color color) {
    return Container(
      height: 116,
      padding: const EdgeInsets.all(16),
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Title and icon row at top
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                  softWrap: true,
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, color: color, size: 32),
            ],
          ),
          const SizedBox(height: 8),
          // Value at bottom
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamsCard(
    BuildContext context,
    UserDetailController controller,
  ) {
    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Teams',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[900],
              ),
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
                    'No team found',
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
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[900],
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

  Widget _buildReferralCard(
    BuildContext context,
    UserDetailController controller,
  ) {
    final referralData = controller.referralData.value;
    final totalNetwork = referralData != null
        ? (referralData['totalNetwork'] ?? 0)
        : 0;

    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Referral Network',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[900],
              ),
            ),
            const SizedBox(height: 16),
            if (controller.isLoadingReferrals.value)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else
              _buildDetailRow(
                'Total Network',
                totalNetwork.toString(),
                valueColor: Colors.grey[900],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityCard(
    BuildContext context,
    UserDetailController controller,
  ) {
    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent Activity',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[900],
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
            else if (controller.transactions.isEmpty &&
                controller.activityLogs.isEmpty)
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
              // Show ALL activities from appUsageLogs (sorted by timestamp, most recent first)
              // Combine all activity logs and transactions, then sort by timestamp
              ...(() {
                final allActivities = <Map<String, dynamic>>[];

                // Add all activity logs (screen views, actions, sessions, etc.)
                for (var log in controller.activityLogs) {
                  final activityType =
                      log['activityType'] as String? ?? 'unknown';
                  final screen = log['screen'] as String?;
                  final action = log['action'] as String?;
                  final timestamp = log['timestamp'];

                  // Create activity entry
                  allActivities.add({
                    'type': 'activity',
                    'activityType': activityType,
                    'screen': screen,
                    'action': action,
                    'timestamp': timestamp,
                    'success': log['success'] as bool? ?? true,
                    'metadata': log,
                  });
                }

                // Add transactions
                for (var transaction in controller.transactions) {
                  allActivities.add({
                    'type': 'transaction',
                    'source': transaction['source'] ?? 'unknown',
                    'points': transaction['points'] ?? 0,
                    'timestamp': transaction['createdAt'],
                    'metadata': transaction,
                  });
                }

                // Sort by timestamp (most recent first)
                allActivities.sort((a, b) {
                  final aTime = _parseTimestamp(a['timestamp']);
                  final bTime = _parseTimestamp(b['timestamp']);
                  if (aTime == null && bTime == null) return 0;
                  if (aTime == null) return 1;
                  if (bTime == null) return -1;
                  return bTime.compareTo(aTime);
                });

                // Take most recent 15 activities
                return allActivities.take(15).map((activity) {
                  final timestamp = _parseTimestamp(activity['timestamp']);

                  if (activity['type'] == 'transaction') {
                    // Display transaction
                    final points = activity['points'] as int? ?? 0;
                    final source = activity['source'] as String? ?? 'unknown';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(
                            points >= 0
                                ? Icons.add_circle
                                : Icons.remove_circle,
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
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey[900],
                                  ),
                                ),
                                if (timestamp != null)
                                  Text(
                                    DateFormat(
                                      'MMM d, y • h:mm a',
                                    ).format(timestamp),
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
                  } else {
                    // Display activity log
                    final activityType =
                        activity['activityType'] as String? ?? 'unknown';
                    final screen = activity['screen'] as String?;
                    final action = activity['action'] as String?;
                    final success = activity['success'] as bool? ?? true;

                    // Determine activity description
                    String activityDescription;
                    IconData activityIcon;
                    Color activityColor;

                    if (activityType == 'screen') {
                      activityDescription = screen != null
                          ? 'Viewed $screen'
                          : 'Screen view';
                      activityIcon = Icons.visibility;
                      activityColor = Colors.blue;
                    } else if (activityType == 'action') {
                      activityDescription = action != null
                          ? _formatActionName(action)
                          : 'Action performed';
                      activityIcon = success ? Icons.check_circle : Icons.error;
                      activityColor = success ? Colors.green : Colors.red;
                    } else if (activityType == 'session_start') {
                      activityDescription = 'Session started';
                      activityIcon = Icons.login;
                      activityColor = Colors.blue;
                    } else if (activityType == 'session_end') {
                      activityDescription = 'Session ended';
                      activityIcon = Icons.logout;
                      activityColor = Colors.grey;
                    } else if (activityType == 'server_action') {
                      final description =
                          activity['description'] as String? ??
                          activity['action'] as String? ??
                          'Server action';
                      activityDescription = description;
                      activityIcon = Icons.settings;
                      activityColor = Colors.purple;
                    } else {
                      activityDescription = _formatActionName(activityType);
                      activityIcon = Icons.info;
                      activityColor = Colors.grey;
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(activityIcon, color: activityColor, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activityDescription,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey[900],
                                  ),
                                ),
                                if (screen != null && activityType != 'screen')
                                  Text(
                                    'Screen: $screen',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                if (timestamp != null)
                                  Text(
                                    DateFormat(
                                      'MMM d, y • h:mm a',
                                    ).format(timestamp),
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
                    );
                  }
                }).toList();
              })(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAnalyticsCard(
    BuildContext context,
    UserDetailController controller,
  ) {
    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'User Activity Metrics',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[900],
                  ),
                ),
                _buildDateRangeFilter(context, controller),
              ],
            ),
            // Show custom date range display if selected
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
            const SizedBox(height: 16),
            Obx(() {
              final sessions = controller.userSessions;

              // Calculate session metrics
              final totalSessions = sessions.length;
              final totalDuration = sessions.fold<int>(
                0,
                (sum, session) =>
                    sum + (session['durationSeconds'] as int? ?? 0),
              );
              final avgDuration = totalSessions > 0
                  ? totalDuration ~/ totalSessions
                  : 0;

              // Find peak session (longest session)
              final peakSession = sessions.isNotEmpty
                  ? sessions.reduce((a, b) {
                      final aDuration = a['durationSeconds'] as int? ?? 0;
                      final bDuration = b['durationSeconds'] as int? ?? 0;
                      return aDuration > bDuration ? a : b;
                    })
                  : null;
              final peakDuration = peakSession != null
                  ? (peakSession['durationSeconds'] as int? ?? 0)
                  : 0;

              // Count total activities from sessions (sum of totalActions from all sessions)
              // This matches how analytics screen calculates total activities
              final totalActivities = sessions.fold<int>(
                0,
                (sum, session) => sum + (session['totalActions'] as int? ?? 0),
              );

              // Calculate daily average (total time / number of days with activity)
              final sessionDates = sessions
                  .map((s) {
                    final timestamp = s['startedAt'];
                    if (timestamp == null) return null;
                    final date = _parseTimestamp(timestamp);
                    return date != null
                        ? DateTime(date.year, date.month, date.day)
                        : null;
                  })
                  .where((d) => d != null)
                  .toSet();
              final activeDays = sessionDates.length > 0
                  ? sessionDates.length
                  : 1;
              final dailyAverage = totalDuration ~/ activeDays;

              // Count only actual logins (exclude auto-restore sessions like 'google_silent')
              // Auto-restore sessions are created when app reopens with valid token, not actual logins
              final totalLogins = sessions.where((session) {
                final loginMethod = session['loginMethod'] as String?;
                return loginMethod != null && loginMethod != 'google_silent';
              }).length;

              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatBox(
                          'Total Logins',
                          totalLogins.toString(),
                          Icons.login,
                          Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatBox(
                          'Time Online',
                          _formatDuration(totalDuration),
                          Icons.access_time,
                          Colors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatBox(
                          'Avg Duration',
                          _formatDuration(avgDuration),
                          Icons.timer,
                          Colors.orange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatBox(
                          'Peak Session',
                          _formatDuration(peakDuration),
                          Icons.timer_outlined,
                          Colors.pink,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatBox(
                          'Total Activities',
                          totalActivities.toString(),
                          Icons.touch_app,
                          Colors.teal,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatBox(
                          'Daily Average',
                          _formatDuration(dailyAverage),
                          Icons.calendar_today,
                          Colors.brown,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);
    if (duration.inHours >= 1) {
      final minutes = duration.inMinutes.remainder(60);
      return '${duration.inHours}h ${minutes}m';
    }
    if (duration.inMinutes >= 1) {
      return '${duration.inMinutes}m';
    }
    return '${seconds}s';
  }

  Widget _buildDetailRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 14, color: Colors.grey[700])),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: valueColor ?? Colors.grey[900],
          ),
        ),
      ],
    );
  }

  void _handleAction(
    BuildContext context,
    UserDetailController controller,
    String action,
  ) {
    switch (action) {
      case 'invite_admin':
        _showInviteAdminDialog(context, controller);
        break;
      case 'suspend':
        _showSuspendDialog(context, controller);
        break;
      case 'unsuspend':
        _showUnsuspendDialog(context, controller);
        break;
      case 'ban':
        _showBanDialog(context, controller);
        break;
      case 'unban':
        _showUnbanDialog(context, controller);
        break;
    }
  }

  void _showInviteAdminDialog(
    BuildContext context,
    UserDetailController controller,
  ) {
    final email = controller.getEmail();
    if (email.isEmpty) {
      ToastService.showError('User email not available');
      return;
    }

    final formKey = GlobalKey<FormState>();
    String selectedRole = 'admin';
    final usersController = Get.find<UsersManagementController>();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Invite as Admin'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Invite ${controller.getDisplayName()} to become an admin?',
                ),
                const SizedBox(height: 16),
                Text(
                  'Email: $email',
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: const InputDecoration(
                    labelText: 'Role',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'support', child: Text('Support')),
                    DropdownMenuItem(
                      value: 'moderator',
                      child: Text('Moderator'),
                    ),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                    DropdownMenuItem(
                      value: 'super_admin',
                      child: Text('Super Admin'),
                    ),
                  ],
                  onChanged: (value) {
                    selectedRole = value ?? 'admin';
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            Obx(
              () => ElevatedButton(
                onPressed: usersController.isInviting.value
                    ? null
                    : () async {
                        await usersController.inviteAdmin(email, selectedRole);
                        if (!usersController.isInviting.value) {
                          Navigator.of(ctx).pop();
                        }
                      },
                child: usersController.isInviting.value
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Send Invite'),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showSuspendDialog(
    BuildContext context,
    UserDetailController controller,
  ) {
    final reasonController = TextEditingController();
    Duration? selectedDuration = const Duration(days: 7);
    
    final durations = {
      '24 Hours': const Duration(hours: 24),
      '3 Days': const Duration(days: 3),
      '7 Days': const Duration(days: 7),
      '30 Days': const Duration(days: 30),
      'Permanent': null,
    };

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Suspend User'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Are you sure you want to suspend ${controller.getDisplayName()}?',
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: '7 Days',
              decoration: const InputDecoration(
                labelText: 'Duration',
                prefixIcon: Icon(Icons.timer_outlined),
              ),
              items: durations.keys.map((String key) {
                return DropdownMenuItem<String>(
                  value: key,
                  child: Text(key),
                );
              }).toList(),
              onChanged: (value) {
                selectedDuration = durations[value!];
              },
            ),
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
              await controller.suspendUser(
                reasonController.text.trim(),
                duration: selectedDuration,
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Suspend'),
          ),
        ],
      ),
    );
  }

  void _showUnsuspendDialog(
    BuildContext context,
    UserDetailController controller,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsuspend User'),
        content: Text(
          'Are you sure you want to unsuspend ${controller.getDisplayName()}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await controller.unsuspendUser();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Unsuspend'),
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
        title: const Text('Block User'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Are you sure you want to block ${controller.getDisplayName()}?',
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (required)',
                hintText: 'Enter reason for block',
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
            child: const Text('Block User'),
          ),
        ],
      ),
    );
  }

  void _showUnbanDialog(
    BuildContext context,
    UserDetailController controller,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unblock User'),
        content: Text(
          'Are you sure you want to unblock ${controller.getDisplayName()}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await controller.unbanUser();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Unblock'),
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
    return key
        .replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match.group(1)}')
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? ''
              : word[0].toUpperCase() + word.substring(1).toLowerCase(),
        )
        .join(' ')
        .trim();
  }

  String _formatActionName(String action) {
    // Format action names to be more readable
    return action
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? ''
              : word[0].toUpperCase() + word.substring(1).toLowerCase(),
        )
        .join(' ')
        .trim();
  }

  Widget _buildChartRangeFilter(
    BuildContext context,
    UserDetailController controller,
  ) {
    return Obx(() {
      final currentGw = controller.currentGameweek.value;
      
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey[100],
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
          child: DropdownButton<String>(
            value: controller.chartRangeFilter.value,
            underline: Container(),
            isDense: true,
            dropdownColor: Colors.white,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[900],
              fontWeight: FontWeight.w500,
            ),
            items: [
              const DropdownMenuItem(value: 'all', child: Text('All')),
              if (currentGw >= 20)
                const DropdownMenuItem(value: 'last20', child: Text('Last 20')),
              if (currentGw >= 10)
                const DropdownMenuItem(value: 'last10', child: Text('Last 10')),
              if (currentGw >= 5)
                const DropdownMenuItem(value: 'last5', child: Text('Last 5')),
              const DropdownMenuItem(
                value: 'custom',
                child: Text('Custom Range'),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                if (value == 'custom') {
                  _showCustomGameweekRangeDialog(context, controller);
                } else {
                  controller.clearCustomRange();
                  controller.chartRangeFilter.value = value;
                }
              }
            },
          ),
        ),
      );
    });
  }

  void _showCustomGameweekRangeDialog(
    BuildContext context,
    UserDetailController controller,
  ) {
    final weeklyPerformance = controller.weeklyPerformance;
    if (weeklyPerformance.isEmpty) {
      ToastService.showError('No gameweek data available');
      return;
    }

    // Extract available gameweeks
    final availableGameweeks =
        weeklyPerformance
            .map((p) => p['gameweek'] as int? ?? 0)
            .where((gw) => gw > 0)
            .toSet()
            .toList()
          ..sort();

    if (availableGameweeks.isEmpty) {
      ToastService.showError('No valid gameweek data');
      return;
    }

    int? startGameweek = controller.customStartGameweek.value;
    int? endGameweek = controller.customEndGameweek.value;

    if (startGameweek == null || !availableGameweeks.contains(startGameweek)) {
      startGameweek = availableGameweeks.first;
    }
    if (endGameweek == null || !availableGameweeks.contains(endGameweek)) {
      endGameweek = availableGameweeks.last;
    }

    showDialog(
      context: context,
      builder: (ctx) => Theme(
        data: Theme.of(context).copyWith(
          dialogBackgroundColor: Colors.white,
          colorScheme: ColorScheme.light(
            primary: AppTheme.accentColor,
            onPrimary: Colors.white,
            onSurface: Colors.black87,
            surface: Colors.white,
          ),
          dropdownMenuTheme: DropdownMenuThemeData(
            menuStyle: MenuStyle(
              backgroundColor: WidgetStateProperty.all(Colors.white),
            ),
          ),
        ),
        child: AlertDialog(
          title: Text(
            'Select Gameweek Range',
            style: TextStyle(color: Colors.grey[900]),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: startGameweek,
                decoration: InputDecoration(
                  labelText: 'Start Gameweek',
                  labelStyle: TextStyle(color: Colors.grey[700]),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppTheme.accentColor),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                dropdownColor: Colors.white,
                menuMaxHeight: 300,
                style: TextStyle(color: Colors.grey[900]),
                items: availableGameweeks.map((gw) {
                  return DropdownMenuItem(
                    value: gw,
                    child: Text(
                      'GW$gw',
                      style: TextStyle(color: Colors.grey[900]),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    startGameweek = value;
                    if (endGameweek != null && value > endGameweek!) {
                      endGameweek = value;
                    }
                  }
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                value: endGameweek,
                decoration: InputDecoration(
                  labelText: 'End Gameweek',
                  labelStyle: TextStyle(color: Colors.grey[700]),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppTheme.accentColor),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                dropdownColor: Colors.white,
                menuMaxHeight: 300,
                style: TextStyle(color: Colors.grey[900]),
                items: availableGameweeks
                    .where(
                      (gw) => startGameweek == null || gw >= startGameweek!,
                    )
                    .map((gw) {
                      return DropdownMenuItem(
                        value: gw,
                        child: Text(
                          'GW$gw',
                          style: TextStyle(color: Colors.grey[900]),
                        ),
                      );
                    })
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    endGameweek = value;
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                controller.clearCustomRange();
                controller.chartRangeFilter.value = 'all';
                Navigator.of(ctx).pop();
              },
              child: Text('Clear', style: TextStyle(color: Colors.grey[700])),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: TextStyle(color: Colors.grey[700])),
            ),
            ElevatedButton(
              onPressed: () {
                if (startGameweek != null && endGameweek != null) {
                  if (startGameweek! > endGameweek!) {
                    ToastService.showError(
                      'Start gameweek must be less than or equal to end gameweek',
                    );
                    return;
                  }
                  controller.setCustomGameweekRange(
                    startGameweek!,
                    endGameweek!,
                  );
                  Navigator.of(ctx).pop();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
              ),
              child: const Text('Apply', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPointsTrendChart(
    BuildContext context,
    UserDetailController controller,
  ) {
    final filteredPerformance = controller.filteredWeeklyPerformance;
    try {
      return _buildLineChart(context, filteredPerformance);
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
            'Chart data available: ${filteredPerformance.length} gameweeks',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
      );
    }
  }

  Widget _buildLineChart(
    BuildContext context,
    List<Map<String, dynamic>> weeklyPerformance,
  ) {
    try {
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
            Expanded(child: _buildSimpleLineChart(weeklyPerformance)),
          ],
        ),
      );
    } catch (e) {
      return Container(
        height: 200,
        child: Center(child: Text('Chart unavailable: $e')),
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
              style: TextStyle(fontSize: 16, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text(
              'Performance data will appear here once gameweek scores are available',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    // Calculate max points for Y-axis scaling
    final points = weeklyPerformance
        .map((w) => w['points'] as int? ?? 0)
        .toList();
    final maxPoints = points.isEmpty
        ? 100
        : points.reduce((a, b) => a > b ? a : b);

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: true,
          verticalInterval: weeklyPerformance.length <= 10 ? 1 : (weeklyPerformance.length / 7).ceil().toDouble(),
          horizontalInterval: maxPoints > 0
              ? (maxPoints / 5).ceil().toDouble()
              : 20,
          getDrawingHorizontalLine: (value) {
            return FlLine(color: Colors.grey[200]!, strokeWidth: 1);
          },
          getDrawingVerticalLine: (value) {
            return FlLine(color: Colors.grey[200]!, strokeWidth: 1);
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
              reservedSize: 22,
              interval: weeklyPerformance.length <= 10 ? 1 : (weeklyPerformance.length / 7).ceil().toDouble(),
              getTitlesWidget: (value, meta) {
                // Return empty string for fractional values to avoid repetitive labels
                if (value % 1 != 0) return const SizedBox.shrink();
                
                final index = value.toInt() - 1;
                if (index >= 0 && index < weeklyPerformance.length) {
                  final gameweek =
                      weeklyPerformance[index]['gameweek'] as int? ??
                      (index + 1);
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'GW$gameweek',
                      style: GoogleFonts.poppins(
                        fontSize: 9,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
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
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: AppTheme.accentColor,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.accentColor.withOpacity(0.1),
            ),
          ),
        ],
        minX: 1,
        maxX: weeklyPerformance.length.toDouble(),
        minY: 0,
        maxY: maxPoints > 0 ? maxPoints * 1.2 : 100, // Add 20% buffer above max value
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: true,
          touchSpotThreshold: 20,
          getTouchLineStart: (data, index) => 0,
          getTouchLineEnd: (data, index) => double.infinity,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (touchedSpot) => Colors.grey[900]!,
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              if (touchedSpots.isEmpty) return [];
              return touchedSpots.map((LineBarSpot touchedSpot) {
                final index = touchedSpot.x.toInt() - 1;
                if (index >= 0 && index < weeklyPerformance.length) {
                  final gameweek =
                      weeklyPerformance[index]['gameweek'] as int? ??
                      (index + 1);
                  final points = touchedSpot.y.toInt();
                  return LineTooltipItem(
                    'GW$gameweek\n$points pts',
                    TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      height: 1.2,
                    ),
                  );
                }
                return LineTooltipItem(
                  '${touchedSpot.y.toInt()} pts',
                  TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    height: 1.2,
                  ),
                );
              }).toList();
            },
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            tooltipMargin: 10,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
          ),
        ),
      ),
    );
  }

  Widget _buildDateRangeFilter(
    BuildContext context,
    UserDetailController controller,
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
                  horizontal: 12,
                  vertical: 8,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: true,
                fillColor: Colors.white,
              ),
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              dropdownColor: Colors.white,
              icon: Icon(
                Icons.arrow_drop_down,
                color: AppTheme.accentColor,
                size: 20,
              ),
              items: ranges.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(
                    entry.value,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 13,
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
    UserDetailController controller,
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
      initialDate: endDate,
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

    // Validate the date range
    final validationError = DateRangeFilterService.validateCustomRange(
      startDate: pickedStartDate,
      endDate: pickedEndDate,
    );

    if (validationError != null) {
      ToastService.showError(validationError);
      return;
    }

    // Set the custom date range
    controller.setCustomDateRange(pickedStartDate, pickedEndDate);
  }
}
