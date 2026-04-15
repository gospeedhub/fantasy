import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/referral_controller.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/main_app_bar.dart';
import '../../routes/app_router.dart';

class NetworkScreen extends GetView<ReferralController> {
  const NetworkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Proactive fetching is now handled in ReferralController.onInit/setupListeners

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'My Refferals',
        showLeading: true,
        showStats: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.referralStats,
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
                    ...network.level1.take(controller.limitLevel1.value).map(
                      (uid) => _buildUserNode(context, uid, 1),
                    ),
                    if (network.level1.length > 5 || controller.limitLevel1.value > 5)
                      _buildPaginationButtons(context, 1, network.level1.length),



                    // Secondary Referrals
                    if (network.level2.isNotEmpty) ...[
                      _buildLevelHeader(
                        context,
                        2,
                        network.level2.length,
                        Colors.orange,
                      ),
                      _buildNetworkTable(context, network.level2, 2),
                      if (network.level2.length > 5 || controller.limitLevel2.value > 5)
                        _buildPaginationButtons(context, 2, network.level2.length),


                      const SizedBox(height: 24),
                    ],

                    // Tertiary Referrals
                    if (network.level3.isNotEmpty) ...[
                      _buildLevelHeader(
                        context,
                        3,
                        network.level3.length,
                        Colors.blue,
                      ),
                      _buildNetworkTable(context, network.level3, 3),
                      if (network.level3.length > 5 || controller.limitLevel3.value > 5)
                        _buildPaginationButtons(context, 3, network.level3.length),


                      const SizedBox(height: 24),
                    ],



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
            'Total Referrals',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(context, mobile: 18, tablet: 20, desktop: 22),
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          Text(
            total.toString(),
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(context, mobile: 28, tablet: 32, desktop: 36),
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
    return Column(
      children: [
        const SizedBox(height: 16),
        Center(
          child: Text(
            level == 1 ? 'PRIMARY  REFERRALS' : (level == 2 ? 'SECONDARY REFERRALS' : 'TERTIARY REFERRALS'),
            style: GoogleFonts.poppins(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: Responsive.responsiveFontSize(context, mobile: 15, tablet: 17, desktop: 19),
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            '$count Referrals',
            style: GoogleFonts.poppins(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: Responsive.responsiveFontSize(context, mobile: 13, tablet: 14, desktop: 15),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildUserNode(BuildContext context, String uid, int level) {
    final user = controller.networkUsers[uid];
    final isDeleted = controller.deletedUsers.containsKey(uid);
    final stats = controller.stats.value;
    final cachedName = stats?.network.userNames[uid];
    
    final displayName = isDeleted
        ? (controller.deletedUsers[uid] ?? 'Deleted Account')
        : (user?.displayName ?? cachedName ?? 'Loading...');

    final inviterName = level > 1 ? controller.getInviterName(uid) : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.15),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
            fontWeight: FontWeight.bold,
            fontSize: Responsive.responsiveFontSize(context, mobile: 16, tablet: 17, desktop: 18),
            color: isDeleted ? Theme.of(context).colorScheme.onSurfaceVariant : null,
          ),
        ),
        subtitle: isDeleted
            ? Text(
                'Account Deleted',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              )
            : null,
        trailing: inviterName != null
            ? Container(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  'Invited by\n$inviterName',
                  textAlign: TextAlign.right,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildNetworkTable(BuildContext context, List<String> uids, int level) {
    final limit = level == 2 ? controller.limitLevel2.value : controller.limitLevel3.value;
    final limitedUids = uids.take(limit).toList();

    return Column(
      children: [
        // Table Header
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  'User Referred',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Invited by',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
        // Table Rows
        ...limitedUids.asMap().entries.map((entry) {
          final uid = entry.value;
          final index = entry.key;
          final isLast = index == limitedUids.length - 1;

          final user = controller.networkUsers[uid];
          final isDeleted = controller.deletedUsers.containsKey(uid);
          final stats = controller.stats.value;
          final cachedName = stats?.network.userNames[uid];
          
          final displayName = isDeleted
              ? (controller.deletedUsers[uid] ?? 'Deleted Account')
              : (user?.displayName ?? cachedName ?? 'Loading...');

          final inviterName = controller.getInviterName(uid) ?? 'Unknown';

          return Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
                ),
                left: BorderSide(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
                ),
                right: BorderSide(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
                ),
              ),
              borderRadius: isLast 
                  ? const BorderRadius.vertical(bottom: Radius.circular(12))
                  : BorderRadius.zero,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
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
                                size: 14,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          displayName,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: isDeleted ? AppTheme.textSecondary : null,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Text(
                    inviterName,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.accentColor,
                    ),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPaginationButtons(BuildContext context, int level, int totalCount) {
    final currentLimit = level == 1
        ? controller.limitLevel1.value
        : (level == 2 ? controller.limitLevel2.value : controller.limitLevel3.value);

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (totalCount > currentLimit)
            TextButton.icon(
              onPressed: () => controller.loadMore(level),
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                'See More',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.accentColor,
              ),
            ),
          if (currentLimit > 5) ...[
            if (totalCount > currentLimit) const SizedBox(width: 16),
            TextButton.icon(
              onPressed: () => controller.showLess(level),
              icon: const Icon(Icons.remove, size: 18),
              label: Text(
                'See Less',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey,
              ),
            ),
          ],
        ],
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
            'You don\'t have any Refferals',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Invite friends to start growing your refferal network!',
            style: GoogleFonts.poppins(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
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
