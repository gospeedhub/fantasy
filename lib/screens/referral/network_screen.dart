import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/referral_controller.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/main_app_bar.dart';

class NetworkScreen extends GetView<ReferralController> {
  const NetworkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Start fetching user details when screen opens
    controller.fetchNetworkUsers();

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'My Network',
        showLeading: true,
        showStats: false,
      ),
      body: Obx(() {
        final stats = controller.stats.value;
        final isLoading = controller.isLoadingNetwork.value;

        if (stats == null) {
          return const Center(child: CircularProgressIndicator());
        }

        final network = stats.network;
        if (network.total == 0) {
          return Responsive.centeredContainer(
            context: context,
            child: _buildEmptyState(context),
          );
        }

        return RefreshIndicator(
          onRefresh: () => controller.fetchNetworkUsers(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Responsive.centeredContainer(
              context: context,
              child: Padding(
                padding: Responsive.responsivePadding(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildNetworkSummary(context, network.total),
                    const SizedBox(height: 24),

                    // Primary Referrals
                    _buildLevelHeader(
                      context,
                      1,
                      network.level1.length,
                      Colors.green,
                    ),
                    ...network.level1.map(
                      (uid) => _buildUserNode(context, uid, 1),
                    ),

                    const SizedBox(height: 24),

                    // Secondary Referrals
                    _buildLevelHeader(
                      context,
                      2,
                      network.level2.length,
                      Colors.orange,
                    ),
                    ...network.level2.map(
                      (uid) => _buildUserNode(context, uid, 2),
                    ),

                    const SizedBox(height: 24),

                    // Tertiary Referrals
                    _buildLevelHeader(
                      context,
                      3,
                      network.level3.length,
                      Colors.blue,
                    ),
                    ...network.level3.map(
                      (uid) => _buildUserNode(context, uid, 3),
                    ),

                    // Deleted Accounts Section
                    if (controller.deletedUsers.isNotEmpty) ...[
                      const SizedBox(height: 32),
                      _buildDeletedSection(context),
                    ],

                    if (isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator()),
                      ),

                    const SizedBox(height: 100), // Space for FAB
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildNetworkSummary(BuildContext context, int total) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total Network Size',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          Text(
            total.toString(),
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppTheme.accentColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLevelHeader(
    BuildContext context,
    int level,
    int count,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withOpacity(0.5)),
            ),
            child: Text(
              level == 1 ? 'PRIMARY' : (level == 2 ? 'SECONDARY' : 'TERTIARY'),
              style: GoogleFonts.poppins(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '$count Users',
            style: GoogleFonts.poppins(
              color: AppTheme.textSecondary,
              fontSize: 14,
            ),
          ),
          const Expanded(child: Divider(indent: 12)),
        ],
      ),
    );
  }

  Widget _buildUserNode(BuildContext context, String uid, int level) {
    final user = controller.networkUsers[uid];
    final isDeleted = controller.deletedUsers.containsKey(uid);
    final displayName = isDeleted
        ? (controller.deletedUsers[uid] ?? 'Deleted Account')
        : (user?.displayName ?? 'Loading...');

    return Container(
      margin: const EdgeInsets.only(bottom: 8, left: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
        ),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isDeleted
              ? Colors.grey.withOpacity(0.1)
              : AppTheme.accentColor.withOpacity(0.1),
          backgroundImage: user?.photoURL != null
              ? NetworkImage(user!.photoURL!)
              : null,
          child: user?.photoURL == null
              ? Icon(
                  isDeleted ? Icons.person_off : Icons.person,
                  color: isDeleted ? Colors.grey : AppTheme.accentColor,
                )
              : null,
        ),
        title: Text(
          displayName,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: isDeleted ? AppTheme.textSecondary : null,
          ),
        ),
        subtitle: Text(
          isDeleted ? 'Account Deleted' : (user?.email ?? 'Member'),
          style: GoogleFonts.poppins(fontSize: 12),
        ),
      ),
    );
  }

  Widget _buildDeletedSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
            const SizedBox(width: 8),
            Text(
              'Users who deleted their account',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: Colors.redAccent,
                fontSize: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...controller.deletedUsers.keys.map(
          (uid) => _buildUserNode(context, uid, 0),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.account_tree_outlined,
            size: 80,
            color: Theme.of(
              context,
            ).colorScheme.onSurfaceVariant.withOpacity(0.5),
          ),
          const SizedBox(height: 20),
          Text(
            'Your network is empty',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Invite friends to start growing your network!',
            style: GoogleFonts.poppins(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 30),
          ElevatedButton(
            onPressed: () => Get.back(),
            child: const Text('Go Back'),
          ),
        ],
      ),
    );
  }
}
